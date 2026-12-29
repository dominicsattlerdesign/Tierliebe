"""Form der Katze: rundes Gesicht mit kurzer Schnauze, grosse Ohren, langer weicher Schwanz, silbergraues Tigerfell.

Es bleibt die Form des Fuchses (dieselben Koordinaten und Werkzeuge); install() tauscht nur im Speicher aus, was bei
einer Katze anders ist. Mund, Lider und Augen liegen fast am selben Ort, damit die Werkzeuge des Fuchses passen.
"""
import numpy as np
from .sdf import *

EYE_C, EYE_R, SOCKET_R = np.array([.122, -.290, .648]), .084, .0875
EYE_YAW, GAZE_YAW = 23.0, 16.0
NOSE_C = np.array([0., -.424, .596])
MOUTH = np.array([[0, .574], [0, .557], [.010, .549], [.024, .545], [.037, .549], [.047, .557], [.051, .564]])
BOUNDS = ((-.40, -.52, -.04), (.40, .98, 1.12))
HEAD_SCALE, BODY_SQUASH = 1.12, .22
TAIL = [(0, .29, .31), (0, .39, .335), (0, .50, .40), (0, .580, .505), (0, .610, .625), (0, .595, .740), (0, .625, .845)]
TAIL_R = [.044, .050, .056, .060, .060, .052, .030]
EAR_A, EAR_B = np.array([.152, -.115, .800]), np.array([.235, -.105, .985])
FUR = {"face": .013, "back_of_head": .040, "cheek": .092, "ear": .020, "mane": .105, "chest": .125, "back": .046, "belly": .056,
       "front_leg": .018, "hind_leg": .026, "breeches": .080, "tail_root": .060, "tail": .100}

WHITE, SILVER, STRIPE, PINK = (np.array(c) for c in ([1., .985, .960], [.815, .800, .805], [.610, .580, .580], [.985, .700, .690]))
LID = (.46, .425, .395)

# Fellfarben, multipliziert mit dem weissen Grundfell
COATS = {
    "silver": dict(base=SILVER, stripe=STRIPE),
    "red": dict(base=(.985, .755, .520), stripe=(.880, .530, .300)),
    "brown": dict(base=(.800, .680, .545), stripe=(.520, .405, .320), white=.75),
    "black": dict(base=(.255, .243, .262), stripe=(.255, .243, .262), white=0.),
    "tuxedo": dict(base=(.255, .243, .262), stripe=(.255, .243, .262)),
    "white": dict(base=(1., .985, .960), stripe=(1., .985, .960)),
    "calico": dict(base=(1., .985, .960), stripe=(1., .985, .960), patches=((.960, .640, .380), (.340, .310, .315))),
    "siamese": dict(base=(.985, .935, .850), stripe=(.985, .935, .850), points=(.500, .400, .355), white=0.),
}
coat = COATS["silver"]


def wear(name):
    """Faerbt ab jetzt mit diesem Fell."""
    global coat
    coat = COATS[name]


def install(shape):
    mirror, ear_local = shape.mirror, shape.ear_local
    fox_length = shape.fur_length

    def d_ear_cup(l):
        return cone(l, (0, 0, 0), (0, 0, .125), .100, .024)

    def d_ear(q):
        """Breites Dreieck mit weicher Spitze, vorn ausgehoehlt."""
        l = ear_local(q)
        tri = cone(l, (0, 0, -.02), (0, 0, .160), .136, .034)
        flat = np.abs(l[:, 1]) - .046 * (1 - .50 * np.clip(l[:, 2] / .18, 0, 1))
        inner = smax(d_ear_cup(l), -l[:, 1] + .002, .022)
        return smax(smax(tri, flat, .022), -inner, .012)

    def d_head(q):
        d = ellipsoid(q, (0, -.150, .672), (.284, .236, .232))
        d = smin(d, ellipsoid(q, (.130, -.210, .592), (.140, .148, .118)), .06)      # runde Baeckchen
        muzzle = ellipsoid(q, (.036, -.352, .563), (.058, .064, .039))                # Schnurrhaarkissen
        muzzle = smin(muzzle, ellipsoid(q, (0, -.350, .588), (.046, .072, .032)), .028)
        muzzle = smin(muzzle, ellipsoid(q, (0, -.344, .531), (.044, .058, .026)), .010)
        return smin(d, muzzle, .040)

    def d_torso(q):
        d = ellipsoid(q, (0, .090, .305), (.186, .220, .172))
        d = smin(d, ellipsoid(q, (0, -.045, .345), (.188, .160, .176)), .08)
        d = smin(d, ellipsoid(q, (0, .19, .285), (.182, .152, .164)), .06)
        return smin(d, cone(q, (0, -.12, .42), (0, -.170, .30), .080, .030), .06)

    def fur_length(p, n):
        # Die Barthaare des Fuchses (langer Schopf) hat sie nicht
        return np.maximum(fox_length(p, n) - .052 * shape._crown(mirror(p)), 0)

    def tint(p):
        """Silbergrau getigert; weisse Schnauze, Brust, Bauch und Soeckchen, rosa Ohren und Ballen."""
        q, w = mirror(p), shape.region_weights(p)
        x, y, z = q.T
        wob = .012 * np.sin(y * 33 + 2 * np.sin(z * 21)) + .008 * np.sin(z * 51 + p[:, 0] * 37)
        band = lambda v, sharp=.30: smoothstep(-sharp, sharp, v)
        head = np.clip(w["head"] + w["ear"], 0, 1)
        # Stirn: das M der Tigerkatzen, dahinter Streifen ueber den Kopf
        brow = smoothstep(.735, .765, z) * smoothstep(-.02, -.10, y)
        bars = band(np.cos(x * 74) - .30) * brow * smoothstep(.155, .125, x)
        cheeks = band(np.sin((z + .32 * x) * 62 + 1.2) - .35) * smoothstep(.185, .215, x) * smoothstep(-.30, -.22, y) * smoothstep(.72, .67, z)
        back_head = band(np.sin(z * 46 + 7 * x) - .45) * smoothstep(-.10, .0, y)
        # Ruecken: Aalstrich und Rippenstreifen, die nach unten auslaufen
        spine = smoothstep(.034, .016, x + wob) * smoothstep(.36, .42, z)
        ribs = band(np.sin((y + .22 * (.40 - z)) * 44 + 1.4 * np.sin(z * 14)) - .25) * smoothstep(.17, .27, z + wob)
        legs = band(np.sin(z * 62 + 2.5 * y) - .35) * smoothstep(.095, .13, z)
        pts = np.array(TAIL)
        along = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))])
        best, at = np.full(len(p), 1e9), np.zeros(len(p))
        for i, (a, b) in enumerate(zip(pts[:-1], pts[1:])):
            t, d = segment_param(p, a, b)
            m = d < best
            best[m], at[m] = d[m], along[i] + t[m] * (along[i + 1] - along[i])
        rings = np.maximum(band(np.sin(at * 62) - .15), smoothstep(along[-1] - .09, along[-1] - .05, at))
        stripe = (head * np.maximum(np.maximum(bars, cheeks), back_head) + w["torso"] * np.maximum(spine, ribs)
                  + (w["front"] + w["hind"]) * legs + w["tail"] * rings)
        base, dark = np.array(coat["base"]), np.array(coat["stripe"])
        col = base + (dark - base) * np.clip(stripe, 0, 1)[:, None]
        over = lambda col, tone, amount: col + (np.array(tone) - col) * np.clip(amount, 0, 1)[:, None]
        if "patches" in coat:
            # Glueckskatze: grosse Flecken, links und rechts verschieden
            X = p[:, 0]
            soft = 1.6 * wob + .010 * np.sin(X * 40 + 3 * np.sin(z * 30))
            blob = lambda cx, cy, cz, r: smoothstep(.030, -.012, np.linalg.norm(p - [cx, cy, cz], axis=1) - r + soft)
            orange = np.max([blob(.20, -.13, .82, .165), blob(-.16, .08, .40, .130), blob(.13, .27, .36, .125), blob(-.20, -.02, .60, .10)], 0)
            black = np.max([blob(-.19, -.15, .84, .160), blob(.17, .03, .42, .115), blob(-.08, .24, .44, .105), blob(.10, .06, .80, .105)], 0)
            tail = w["tail"]
            orange = np.maximum(orange * (1 - tail), tail * band(np.sin(at * 17 + .4)))
            black = np.maximum(black * (1 - tail), tail * band(np.sin(at * 17 + 3.4)))
            col = over(over(col, coat["patches"][0], orange), coat["patches"][1], black)
        if "points" in coat:
            # Siam: Gesicht, Ohren, Pfoten und Schwanz dunkel, weich auslaufend
            mask = head * smoothstep(.09, -.06, ellipsoid(q, (0, -.36, .600), (.120, .120, .085)))
            ears = smoothstep(.825, .915, z) * head + w["ear"] * smoothstep(.80, .88, z)
            feet = smoothstep(.190, .070, z) * np.clip(w["front"] + w["hind"], 0, 1)
            col = over(col, coat["points"], np.max([.92 * mask, ears, .95 * feet, w["tail"] * smoothstep(.02, .22, at)], 0))
        # Weiss
        muzzle = smoothstep(.035, .0, ellipsoid(q, (0, -.40, .548), (.115, .11, .062)) + .4 * wob)
        chin = smoothstep(.535, .500, z + wob) * smoothstep(-.02, -.12, y)
        bib = smoothstep(-.02, -.10, y + .5 * x + wob) * smoothstep(.55, .50, z) * (1 - head)
        belly = smoothstep(.215, .165, z + wob) * w["torso"]
        socks = smoothstep(.105, .080, z + wob) * np.clip(w["front"] + w["hind"], 0, 1)
        blaze = head * smoothstep(.022, .010, x + .5 * wob - .05 * smoothstep(.66, .60, z)) * smoothstep(.74, .70, z) * smoothstep(-.2, -.3, y)
        white = np.clip(np.max([head * muzzle, chin, bib, belly, socks, blaze], 0), 0, 1) * coat.get("white", 1.)
        col = col + (WHITE - col) * white[:, None]
        l = ear_local(q)
        inner = w["ear"] * smoothstep(.004, -.014, d_ear_cup(l)) * smoothstep(-.012, .006, l[:, 1]) * smoothstep(.0, .03, l[:, 2])
        pads = smoothstep(.016, .006, z)
        return col + (PINK - col) * np.clip(np.maximum(.75 * inner, .8 * pads), 0, 1)[:, None]

    for name, value in globals().items():
        if name.isupper():
            setattr(shape, name, value)
    shape.GOLD = SILVER
    for f in (d_ear_cup, d_ear, d_head, d_torso, fur_length, tint):
        setattr(shape, f.__name__, f)
