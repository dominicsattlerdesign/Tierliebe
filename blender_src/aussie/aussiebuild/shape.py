"""Form des Australian Shepherds: kraeftige Schnauze, Kippohren, sportlicher Koerper mit Halskrause und Fahne.

Es bleibt die Form des Fuchses (dieselben Koordinaten und Werkzeuge); install() tauscht nur im Speicher aus, was beim
Hund anders ist. Das Fell hat hier keine Farbe: masks() sagt, wo Flecken, Weiss und die Fellbereiche liegen, gefaerbt
wird es im Spiel (game/pet/coat_painter.gd).
"""
import numpy as np
from .sdf import *

EYE_C, EYE_R, SOCKET_R = np.array([.116, -.296, .650]), .079, .0825
EYE_YAW, GAZE_YAW = 21.0, 16.0
NOSE_C = np.array([0., -.456, .610])
BOUNDS = ((-.44, -.54, -.04), (.44, .98, 1.12))
HEAD_SCALE, BODY_SQUASH = 1.06, .06
TAIL = [(0, .30, .33), (0, .40, .345), (0, .505, .40), (0, .585, .50), (0, .615, .625), (0, .590, .745), (0, .525, .840)]
TAIL_R = [.050, .068, .088, .102, .098, .070, .014]
# Ohr: vom Ansatz hinauf zum Knick, dann klappt die Spitze nach aussen und vorn
EAR_A, EAR_B = np.array([.160, -.105, .795]), np.array([.342, -.225, .752])
EAR_FOLD = np.array([.232, -.110, .888])
FUR = {"face": .012, "back_of_head": .078, "cheek": .098, "ear": .050, "mane": .175, "chest": .170, "back": .088, "belly": .090,
       "front_leg": .030, "hind_leg": .034, "breeches": .140, "tail_root": .080, "tail": .165}

GOLD = (1., .985, .960)
PINK = np.array([1., .985, .960])
LID = (.73, .70, .65)


def _frame(a, b, out):
    up = normalize(b - a)
    side = normalize(np.cross(up, normalize(np.array(out, float))))
    return side, np.cross(side, up), up


BASE = _frame(EAR_A, EAR_FOLD, [.30, -1.0, .10])                      # vorn = Ohrmuschel
FLAP = _frame(EAR_FOLD, EAR_B, [.50, -.78, .40])                      # vorn = Oberseite der Klappe
BASE_LONG, FLAP_LONG = np.linalg.norm(EAR_FOLD - EAR_A), np.linalg.norm(EAR_B - EAR_FOLD)


def _in(frame, origin, q):
    v = q - origin
    return np.stack([v @ f for f in frame], 1)


def install_ear_bones(rig):
    """Zweiter Ohrknochen genau am Knick, damit die Klappe daran wippt."""
    usual = rig.bone_table

    def bone_table():
        b = usual()
        for s, x in (("L", 1), ("R", -1)):
            m = lambda v: (x * v[0], v[1], v[2])
            b[f"ear_01_{s}"] = (m(EAR_A), m(EAR_FOLD), "head", True)
            b[f"ear_02_{s}"] = (m(EAR_FOLD), m(EAR_B), f"ear_01_{s}", True)
        return b
    rig.bone_table = bone_table


def install(shape):
    mirror = shape.mirror
    fox_length, fox_comb = shape.fur_length, shape.comb

    def ear_local(q):
        """(quer, vorn, laengs) am Ohr entlang, um den Knick herum gemessen."""
        a, b = _in(BASE, EAR_A, q), _in(FLAP, EAR_FOLD, q)
        t = smoothstep(-.02, .02, (q - EAR_FOLD) @ normalize(BASE[2] + FLAP[2]))[:, None]
        b = b + [0, 0, BASE_LONG]
        return a * (1 - t) + b * t

    def d_ear_cup(l):
        return cone(l, (0, 0, .01), (0, 0, .105), .070, .040)

    def d_ear(q):
        a, b = _in(BASE, EAR_A, q), _in(FLAP, EAR_FOLD, q)
        base = smax(cone(a, (0, 0, -.03), (0, 0, BASE_LONG), .104, .082), np.abs(a[:, 1]) - .030, .022)
        cup = smax(d_ear_cup(a), -a[:, 1] + .002, .022)
        base = smax(base, -cup, .014)
        flap = smax(cone(b, (0, 0, -.004), (0, 0, FLAP_LONG - .050), .098, .062), np.abs(b[:, 1]) - .0215, .020)
        return smin(base, flap, .030)

    def d_head(q):
        d = ellipsoid(q, (0, -.145, .672), (.258, .228, .226))
        d = smin(d, ellipsoid(q, (.122, -.200, .592), (.128, .140, .112)), .06)      # Backen
        d = smin(d, cone(q, (.185, -.120, .590), (.262, -.070, .520), .070, .012), .045)
        # Schnauze: breiter und laenger als beim Fuchs, mit weichem Stopp
        muzzle = ellipsoid(q, (.036, -.368, .569), (.063, .074, .046))
        muzzle = smin(muzzle, ellipsoid(q, (0, -.362, .600), (.058, .088, .042)), .03)
        muzzle = smin(muzzle, ellipsoid(q, (0, -.350, .531), (.047, .062, .027)), .010)
        return smin(d, muzzle, .042)

    def d_torso(q):
        d = ellipsoid(q, (0, .090, .318), (.158, .222, .150))
        d = smin(d, ellipsoid(q, (0, -.045, .345), (.168, .158, .172)), .08)
        d = smin(d, ellipsoid(q, (0, .195, .305), (.158, .145, .142)), .06)
        d = smin(d, cone(q, (0, -.12, .42), (0, -.178, .285), .082, .018), .05)
        return smin(d, cone(q, (.06, -.11, .42), (.070, -.142, .300), .062, .012), .035)

    def d_leg_hind(q):
        d = ellipsoid(q, (.104, .190, .215), (.068, .100, .118))
        d = smin(d, cone(q, (.110, .215, .15), (.108, .225, .055), .054, .045), .04)
        d = smin(d, ellipsoid(q, (.110, .185, .042), (.057, .083, .044)), .03)
        for dx in (-.036, 0, .036):
            d = smin(d, ellipsoid(q, (.110 + dx, .118 + abs(dx) * .35, .033), (.0215, .030, .029)), .006)
        return d

    def fur_length(p, n):
        q = mirror(p)
        w = shape.region_weights(p)
        l = np.maximum(fox_length(p, n) - .052 * shape._crown(q), 0)
        # Fahnen an der Rueckseite der Vorderbeine
        feather = w["front"] * smoothstep(-.03, .02, p[:, 1]) * smoothstep(.09, .16, p[:, 2]) * smoothstep(.34, .26, p[:, 2])
        l = np.maximum(l, .085 * feather)
        # Behang am Ohr, zur Spitze laenger; die Muschel bleibt kurz
        along = shape.ear_local(q)
        inner = smoothstep(.006, -.012, d_ear_cup(along)) * smoothstep(.0, .012, along[:, 1])
        l = np.where(w["ear"] > .5, l * (1 - .7 * inner) * (.50 + .95 * smoothstep(.13, .26, along[:, 2])), l)
        return l

    def comb(p, n):
        w = shape.region_weights(p)["ear"][:, None]
        q = mirror(p)
        t = smoothstep(BASE_LONG - .03, BASE_LONG + .03, shape.ear_local(q)[:, 2])[:, None]
        v = BASE[2] * (1 - t) + (FLAP[2] + [0, 0, -.35]) * t
        v = v * np.stack([np.where(p[:, 0] >= 0, 1., -1.)] + [np.ones(len(p))] * 2, 1)
        v = v - n * np.sum(v * n, 1, keepdims=True)
        out = fox_comb(p, n)
        w = np.clip(w * 1.5 - .4, 0, 1)
        return out * (1 - w) + normalize(v) * .8 * w

    for name, value in globals().items():
        if name.isupper():
            setattr(shape, name, value)
    for f in (ear_local, d_ear_cup, d_ear, d_head, d_torso, d_leg_hind, fur_length, comb):
        setattr(shape, f.__name__, f)
    shape.masks = lambda p: masks(shape, p)


# --- Fellmasken -------------------------------------------------------------------------------------------------------
_VOLUME = np.random.default_rng(23).random((64, 64, 64)).astype(np.float32)


def _noise(p, scale, move=0.):
    """Weiches Rauschen, ungefaehr -1 bis 1."""
    p = p * scale + 17.3 + move
    i = np.floor(p).astype(np.int32)
    f = p - i
    f = f * f * (3 - 2 * f)
    r = 0
    for c in np.ndindex(2, 2, 2):
        w = np.prod([np.abs(1 - c[k] - f[:, k]) for k in range(3)], 0)
        r = r + w * _VOLUME[tuple((i[:, k] + c[k]) % 64 for k in range(3))]
    return 2 * r - 1


def _merle(p, scale, share, seed):
    """Zerrissene Flecken: grobe Inseln, deren Rand feines Rauschen ausfranst, dazu Sprenkel dazwischen."""
    bend = np.stack([_noise(p, scale * 1.7, seed + k * 9.1) for k in range(3)], 1) * .30 / scale
    q = p + bend
    field = _noise(q, scale, seed) + .55 * _noise(q, scale * 2.3, seed + 4) + .30 * _noise(q, scale * 5.5, seed + 7) + .20 * _noise(p, scale * 13, seed + 11)
    level = np.quantile(field, 1 - share)
    big = smoothstep(level - .07, level + .09, field)
    dots = _noise(q, scale * 4.2, seed + 21) + .5 * _noise(p, scale * 11, seed + 25)
    dots = smoothstep(.74, .92, dots) * smoothstep(level - .85, level - .35, field)
    return np.maximum(big, .85 * dots)


def masks(shape, p):
    """Je Punkt neun Masken: drei Merle-Zeichnungen; Weiss, Kupfer, Rosa; Ruecken, Kopf, Gesicht; Brust, Beine, Pfoten."""
    q, w = shape.mirror(p), shape.region_weights(p)
    x, y, z = q.T
    wob = .012 * _noise(p, 26, 3) + .008 * _noise(p, 61, 5)
    head, ear = np.clip(w["head"] + w["ear"], 0, 1), w["ear"]
    legs = np.clip(w["front"] + w["hind"], 0, 1)
    neck = smoothstep(.40, .47, z) * smoothstep(.62, .54, z) * smoothstep(.002, .03, shape.d_head(q))
    # Weiss: Blesse, Schnauze, Kragen, Brust, Bauch, Struempfe und Schwanzspitze
    blaze = smoothstep(.026, .012, x + wob - .034 * smoothstep(.70, .60, z) - .010 * smoothstep(.80, .90, z)) * smoothstep(-.10, -.18, y) * smoothstep(.905, .87, z + wob)
    muzzle = smoothstep(.030, .0, ellipsoid(q, (0, -.41, .568), (.092, .105, .060)) + .6 * wob)
    chin = smoothstep(.530, .495, z + wob) * smoothstep(-.10, -.20, y)
    bib = smoothstep(.0, -.09, y + .55 * x + 1.3 * wob) * smoothstep(.56, .51, z) * (1 - w["head"])
    collar = smoothstep(.035, .012, np.abs(z - .455 - .12 * (y + .02) + wob * 1.4) - .012) * smoothstep(.17, .10, y) * (1 - w["head"])
    belly = smoothstep(.235, .185, z + 1.4 * wob) * w["torso"]
    socks = np.maximum(smoothstep(.185, .150, z + 1.6 * wob) * w["front"], smoothstep(.135, .100, z + 1.6 * wob) * w["hind"])
    tip = w["tail"] * smoothstep(.755, .800, z + 1.6 * wob)
    white = np.clip(np.max([(1 - ear) * blaze, w["head"] * muzzle, chin * w["head"], bib, .97 * collar, belly, socks, tip], 0), 0, 1)
    # Kupfer: Punkte ueber den Augen, Backen, Ohrraender, Beine zwischen Koerper und Strumpf
    brow = smoothstep(.030, .012, np.linalg.norm((q - [.082, -.345, .762]) / [1.25, 1.6, .85], axis=1) + .5 * wob)
    cheek = smoothstep(.050, .015, np.linalg.norm((q - [.150, -.285, .553]) / [1.35, 1.5, .85], axis=1) - .030 + wob) * w["head"]
    cheek = np.maximum(cheek, smoothstep(.030, .005, ellipsoid(q, (0, -.375, .575), (.128, .10, .070)) + .7 * wob) * w["head"])
    shin = np.maximum(smoothstep(.285, .230, z + 1.4 * wob) * w["front"], smoothstep(.235, .180, z + 1.4 * wob) * w["hind"])
    pants = smoothstep(.255, .300, y + wob) * smoothstep(.34, .29, z + wob) * np.clip(w["hind"] + w["torso"], 0, 1)
    under = w["tail"] * smoothstep(.40, .36, z + wob) * smoothstep(.36, .32, y)
    copper = np.clip(np.max([brow, cheek, shin, .85 * pants, .6 * under], 0), 0, 1)
    l = shape.ear_local(q)
    inner = ear * smoothstep(.004, -.014, shape.d_ear_cup(l)) * smoothstep(.0, .012, l[:, 1])
    pads = smoothstep(.016, .006, z)
    # Bereiche zum Selberfaerben
    face = w["head"] * smoothstep(-.215, -.275, y + .5 * wob) * smoothstep(.80, .745, z + wob)
    chest = np.clip(np.maximum(smoothstep(.02, -.07, y + .35 * x + wob) * smoothstep(.57, .52, z), .9 * belly) * (1 - w["head"]) * (1 - legs * smoothstep(.30, .24, z)), 0, 1)
    paws = smoothstep(.118, .092, z + 1.2 * wob)
    leg = np.clip(legs * smoothstep(.315, .265, z + wob), 0, 1) * (1 - paws)
    crown = np.clip(head * (1 - face), 0, 1) * (1 - smoothstep(.0, .035, shape.d_head(q)) * (1 - ear))
    back = np.clip(1 - np.max([head, chest, legs * smoothstep(.315, .265, z + wob), paws], 0), 0, 1)
    return np.stack([_merle(p, 7.5, .36, 0.), _merle(p, 12.5, .40, 31.), _merle(p, 5.0, .45, 62.),
                     white, copper, np.clip(np.maximum(.75 * inner, .8 * pads), 0, 1),
                     back, crown, face, chest, leg, paws], 1)
