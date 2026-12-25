"""Form des Baby-Polarfuchses: alle Proportionen, Fell-Laengen und Fell-Richtungen.

Koordinaten (Blender): Z oben, Blick nach -Y, 1 Einheit ~ Gesamthoehe des Fuchses.
Wer das Aussehen aendern will, aendert nur diese Datei und startet build.py neu.
"""
import numpy as np
from .sdf import *

# --- Gesicht -----------------------------------------------------------------
EYE_C = np.array([0.112, -0.292, 0.643])   # linkes Auge (+X); rechtes gespiegelt
EYE_R = 0.076
SOCKET_R = 0.0795
EYE_YAW = 21.0                              # Lidachse zeigt so weit nach aussen (Kopfwoelbung)
GAZE_YAW = 16.0                             # Iris sitzt mittig in der Augenoeffnung (sonst Schielblick)
NOSE_C = np.array([0.0, -0.437, 0.602])
# Mundlinie in der Frontansicht (|x|, z)
MOUTH = np.array([[0, .574], [0, .556], [.010, .549], [.022, .546], [.034, .549], [.043, .556], [.047, .562]])

# Suchraum fuer die Oberflaeche (muss den ganzen Fuchs enthalten)
BOUNDS = ((-.40, -.52, -.04), (.40, .92, 1.12))

HEAD_SCALE = 1.09                            # Kopf relativ zum Koerper
BODY_SQUASH = 0.16                           # Anteil, um den Beine und Rumpf niedriger werden

# --- Koerper -----------------------------------------------------------------
TAIL = [(0, .30, .30), (0, .41, .315), (0, .53, .37), (0, .625, .48), (0, .670, .61), (0, .645, .745), (0, .575, .865)]
TAIL_R = [.055, .098, .146, .176, .158, .100, .010]
EAR_A, EAR_B = np.array([.138, -.110, .815]), np.array([.215, -.095, .985])


def mirror(p):
    q = p.copy()
    q[:, 0] = np.abs(q[:, 0])
    return q


def d_tail(p):
    return chain(p, TAIL, TAIL_R, .05)


def ear_frame():
    up = normalize(EAR_B - EAR_A)
    front = normalize(np.array([.28, -1.0, .10]))
    side = normalize(np.cross(up, front))
    front = np.cross(side, up)
    return side, front, up


def ear_local(q):
    s, f, u = ear_frame()
    v = q - EAR_A
    return np.stack([v @ s, v @ f, v @ u], 1)


def d_ear_cup(l):
    """Kegel der Ohrmuschel (Ohr-Koordinaten)."""
    return cone(l, (0, 0, 0), (0, 0, .130), .092, .030)


def d_ear(q):
    """Abgerundetes, vorne ausgehoehltes Ohr."""
    l = ear_local(q)
    tri = cone(l, (0, 0, -.02), (0, .0, .142), .128, .056)            # breite Basis, runde Spitze
    flat = np.abs(l[:, 1]) - .052 * (1 - .50 * np.clip(l[:, 2] / .18, 0, 1))
    outer = smax(tri, flat, .022)
    inner = smax(d_ear_cup(l), -l[:, 1] + .002, .022)
    return smax(outer, -inner, .014)


def d_leg_front(q):
    d = cone(q, (.088, -.035, .25), (.092, -.055, .055), .060, .048)
    d = smin(d, ellipsoid(q, (.093, -.082, .042), (.058, .074, .044)), .03)
    for dx in (-.036, 0, .036):
        d = smin(d, ellipsoid(q, (.093 + dx, -.140 + abs(dx) * .35, .033), (.0215, .030, .029)), .006)
    return d


def d_leg_hind(q):
    d = ellipsoid(q, (.108, .185, .205), (.075, .108, .115))
    d = smin(d, cone(q, (.112, .215, .15), (.108, .225, .055), .058, .046), .04)
    d = smin(d, ellipsoid(q, (.110, .185, .042), (.058, .084, .044)), .03)
    for dx in (-.036, 0, .036):
        d = smin(d, ellipsoid(q, (.110 + dx, .118 + abs(dx) * .35, .033), (.0215, .030, .029)), .006)
    return d


def d_torso(q):
    d = ellipsoid(q, (0, .085, .305), (.176, .210, .170))
    d = smin(d, ellipsoid(q, (0, -.045, .345), (.178, .155, .175)), .08)
    d = smin(d, ellipsoid(q, (0, .19, .285), (.172, .148, .158)), .06)
    # flauschiger Brustlatz
    d = smin(d, cone(q, (0, -.13, .42), (0, -.185, .275), .085, .014), .05)
    d = smin(d, cone(q, (.06, -.12, .42), (.075, -.150, .295), .065, .010), .035)
    return d


def d_head(q):
    d = ellipsoid(q, (0, -.150, .665), (.262, .222, .222))
    d = smin(d, ellipsoid(q, (.135, -.195, .585), (.128, .140, .110)), .06)       # Backen
    # Backenfell-Spitzen
    d = smin(d, cone(q, (.195, -.135, .600), (.312, -.085, .535), .078, .006), .045)
    d = smin(d, cone(q, (.180, -.130, .555), (.262, -.085, .455), .070, .006), .035)
    # Schopf
    d = smin(d, ellipsoid(q, (0, -.185, .862), (.060, .075, .048)), .07)      # Ansatz; der Schopf selbst ist langes Fell
    # Schnauze: zwei Lefzen, Nasenruecken, Kinn
    muzzle = ellipsoid(q, (.031, -.362, .564), (.054, .064, .039))
    muzzle = smin(muzzle, ellipsoid(q, (0, -.360, .592), (.052, .072, .036)), .03)
    muzzle = smin(muzzle, ellipsoid(q, (0, -.346, .531), (.042, .056, .025)), .010)
    return smin(d, muzzle, .045)


def fox_solid(p):
    """Gesamt-SDF ohne Augenhoehlen."""
    q = mirror(p)
    body = smin(d_torso(q), d_leg_front(q), .045)
    body = smin(body, d_leg_hind(q), .045)
    body = smin(body, d_tail(p), .045)
    body = smin(body, cone(q, (0, -.05, .42), (0, -.11, .55), .115, .125), .05)
    head = smin(d_head(q), d_ear(q), .05)
    return smin(body, head, .035)


def fox(p):
    """Gesamt-SDF."""
    d, q = fox_solid(p), mirror(p)
    socket = np.linalg.norm(q - EYE_C, axis=1) - SOCKET_R
    return smax(d, -socket, .018)


def proportions(p):
    """Letzter Schritt fuer alle Teile und Knochen: Beine/Rumpf stauchen, Kopf vergroessern."""
    p = np.array(p, float)
    out = p.copy()
    head = smoothstep(.44, .52, p[:, 2]) * smoothstep(.36, .20, p[:, 1])
    pivot = np.array([0, -.10, .50])
    out += (p - pivot) * (HEAD_SCALE - 1) * head[:, None]
    out[:, 2] -= BODY_SQUASH * (np.clip(p[:, 2], .07, .45) - .07)
    return out


# --- Regionen -> Felllaenge und Fellrichtung -----------------------------------
def _face_masks(q):
    eye = np.linalg.norm(q - EYE_C, axis=1) - EYE_R
    muzzle = ellipsoid(q, (0, -.385, .565), (.095, .10, .070))
    nose = np.linalg.norm(q - NOSE_C, axis=1)
    return eye, muzzle, nose


def region_weights(p):
    q = mirror(p)
    ds = {
        "head": d_head(q), "ear": d_ear(q) - .004, "torso": d_torso(q), "tail": d_tail(p),
        "front": d_leg_front(q), "hind": d_leg_hind(q) + .012,
    }
    w = {k: np.exp(-np.maximum(v, 0) / .012) + 1e-9 for k, v in ds.items()}
    s = sum(w.values())
    return {k: v / s for k, v in w.items()}


def _crown(q):
    """Bereich des Schopfs zwischen den Ohren."""
    return np.exp(-(q[:, 0] / .050) ** 2 - ((q[:, 1] + .185) / .060) ** 2) * smoothstep(.84, .88, q[:, 2])


# Felllaengen in Einheiten (1.0 = Hoehe des Fuchses)
FUR = {
    "face": .012, "back_of_head": .038, "cheek": .100, "ear": .026,
    "mane": .175, "chest": .135, "back": .036, "belly": .046,
    "front_leg": .018, "hind_leg": .022, "breeches": .095,
    "tail_root": .060, "tail": .150,
}


def _mane(p):
    """Halskrause: Ring um den Hals, laeuft nach hinten auf den Schultern aus."""
    return smoothstep(.31, .40, p[:, 2]) * smoothstep(.60, .53, p[:, 2]) * smoothstep(.20, .10, p[:, 1])


def _chest(p):
    return smoothstep(.0, -.12, p[:, 1]) * smoothstep(.20, .32, p[:, 2]) * smoothstep(.62, .50, p[:, 2])


def _breeches(p):
    """Laengeres Fell an der Rueckseite der Oberschenkel."""
    return smoothstep(.19, .28, p[:, 1]) * smoothstep(.10, .19, p[:, 2]) * smoothstep(.40, .30, p[:, 2])


def fur_length(p, n):
    q = mirror(p)
    w = region_weights(p)
    mix = lambda a, b, t: a + (b - a) * t
    head = mix(FUR["face"], FUR["back_of_head"], smoothstep(-.36, -.12, p[:, 1]))
    head = mix(head, FUR["cheek"], smoothstep(.17, .25, q[:, 0]) * smoothstep(.72, .60, p[:, 2]))
    torso = mix(FUR["belly"], FUR["back"], smoothstep(.16, .28, p[:, 2]))
    torso = np.maximum(torso, mix(torso, FUR["chest"], _chest(p)))
    torso = np.maximum(torso, mix(torso, FUR["mane"], _mane(p)))
    torso = np.maximum(torso, mix(torso, FUR["breeches"], _breeches(p)))
    hind = mix(FUR["hind_leg"], FUR["breeches"], _breeches(p))
    tail = mix(FUR["tail_root"], FUR["tail"], smoothstep(.36, .54, p[:, 1]))
    l = (w["head"] * head + w["ear"] * FUR["ear"] + w["torso"] * torso + w["tail"] * tail
         + w["front"] * FUR["front_leg"] + w["hind"] * hind)
    # Der Hals gehoert zu keiner Region allein: Krause auch dort, wo rechnerisch schon der Kopf beginnt
    neck = _mane(p) * smoothstep(.004, .035, d_head(q)) * (1 - w["front"])
    l = np.maximum(l, FUR["mane"] * neck)
    l += .060 * _crown(q)
    l *= .20 + .80 * smoothstep(.05, .16, p[:, 2])                 # Pfoten kurz
    eye, muzzle, nose = _face_masks(q)
    l *= .24 + .76 * smoothstep(.012, .080, eye)
    l *= .30 + .70 * smoothstep(-.005, .05, muzzle)
    l = np.maximum(l, .0032)                                       # keine kahlen Stellen im Gesicht
    l *= smoothstep(.030, .055, nose)
    l *= smoothstep(.004, .03, p[:, 2])                            # Sohlen kahl
    l *= smoothstep(.004, .010, eye)                               # Lidrand kahl
    return l


def comb(p, n):
    """Tangentiale Fellrichtung; Laenge = wie eng das Fell anliegt (1 = glatt, kleiner = buschig abstehend)."""
    q = mirror(p)
    w = region_weights(p)
    sgn = np.where(p[:, 0] >= 0, 1., -1.)
    head = normalize(q - np.array([0, -.50, .60])) + np.array([.0, .3, -.15])
    head[:, 2] += .5 * smoothstep(.80, .88, q[:, 2])
    head += _crown(q)[:, None] * np.array([1.2, -2.6, .8])          # Schopf faellt nach vorn
    pts = np.array(TAIL)
    best = np.full(len(p), 1e9)
    tail = np.zeros_like(p)
    for a, b in zip(pts[:-1], pts[1:]):
        _, d = segment_param(p, a, b)
        m = d < best
        best[m] = d[m]
        tail[m] = normalize(b - a)
    ear = np.tile(ear_frame()[2], (len(p), 1))
    torso = np.tile(normalize(np.array([0.0, .75, -.65])), (len(p), 1))
    torso[:, 1] -= 1.0 * smoothstep(-.02, -.12, p[:, 1])           # Brust: nach unten
    leg = np.tile(np.array([0, .15, -1.]), (len(p), 1))
    v = (w["head"][:, None] * normalize(head) + w["ear"][:, None] * ear + w["torso"][:, None] * normalize(torso)
         + (w["front"] + w["hind"])[:, None] * leg)
    # Halskrause faellt nach unten und leicht nach hinten/aussen
    m = (_mane(p) * smoothstep(.004, .035, d_head(q)))[:, None]
    v = v * (1 - m) + m * normalize(np.stack([.5 * q[:, 0] / .15, .35 * np.ones(len(p)) - smoothstep(-.02, -.12, p[:, 1]), -np.ones(len(p))], 1))
    v[:, 0] *= sgn
    v += w["tail"][:, None] * tail
    v -= n * np.sum(v * n, 1, keepdims=True)
    ruff = np.maximum(_mane(p) * smoothstep(.004, .035, d_head(q)), _chest(p) * w["torso"])
    lift = .50 * ruff + .35 * w["tail"] + .3 * w["head"] * smoothstep(.17, .25, q[:, 0])
    return normalize(v) * (1 - lift)[:, None]


def mouth_distance(p):
    """Abstand zur Mundlinie in der Frontansicht (nur Schnauzen-Vorderseite)."""
    a = np.stack([np.abs(p[:, 0]), p[:, 2]], 1)
    best = np.full(len(p), 1e3)
    for u, v in zip(MOUTH[:-1], MOUTH[1:]):
        _, d = segment_param(a, u, v)
        best = np.minimum(best, d)
    best[p[:, 1] > -.31] = 1e3
    return best


def ambient_occlusion(p, n):
    ao = np.zeros(len(p))
    for h, w in ((.012, .20), (.03, .22), (.06, .25), (.11, .20)):
        ao += w * np.clip(1 - fox(p + n * h) / h, 0, 1)
    ground = np.clip(1 - p[:, 2] / .10, 0, 1) * np.clip(-n[:, 2] * .5 + .4, 0, 1)
    return np.clip(1 - ao, .15, 1) * (1 - .35 * ground)


# --- Formschluessel (Mimik) -----------------------------------------------------
def _blob(q, c, r):
    return np.exp(-np.sum(((q - np.asarray(c)) / np.asarray(r)) ** 2, 1))


def shape_keys(p):
    q = mirror(p)
    sgn = np.where(p[:, 0] >= 0, 1., -1.)
    front = smoothstep(-.20, -.30, p[:, 1])

    def build(parts):
        d = np.zeros_like(p)
        for c, r, v in parts:
            d += (_blob(q, c, r) * front)[:, None] * np.asarray(v, float)
        d[:, 0] *= sgn
        return d

    return {
        "mouth_smile": build([((.070, -.39, .563), (.030, .06, .028), (.012, .014, .021)),
                              ((.120, -.34, .560), (.055, .08, .035), (.008, -.016, .017))]),
        "mouth_frown": build([((.055, -.40, .560), (.026, .06, .024), (.001, .003, -.017)),
                              ((.0, -.42, .548), (.020, .06, .018), (0, 0, .008))]),
        "brow_raise": build([((.11, -.33, .765), (.08, .10, .035), (0, -.006, .024))]),
        "brow_worry": build([((.055, -.35, .755), (.045, .10, .035), (-.006, -.010, .027)),
                             ((.165, -.31, .750), (.045, .10, .035), (0, -.004, -.018))]),
    }
