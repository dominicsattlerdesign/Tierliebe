"""Form des Baby-Hamsters: alle Proportionen, Fell-Laengen und Fell-Richtungen.

Tritt beim Bauen an die Stelle von foxbuild/shape.py und hat deshalb dieselben Funktionen und Koordinaten: Z oben,
Blick nach -Y. Mund, Lider und Augen liegen am selben Ort wie beim Fuchs, damit seine Werkzeuge passen.
Der Hamster ist hier etwa 1 hoch; wie klein er im Spiel ist, bestimmt der Kaefig.
"""
import numpy as np
from .sdf import *

# --- Gesicht -----------------------------------------------------------------
EYE_C = np.array([0.128, -0.296, 0.652])
EYE_R = 0.076
SOCKET_R = 0.0795
EYE_YAW = 24.0
GAZE_YAW = 17.0
NOSE_C = np.array([0.0, -0.434, 0.600])
MOUTH = np.array([[0, .578], [0, .556], [.010, .549], [.022, .546], [.034, .549], [.043, .556], [.047, .562]])

BOUNDS = ((-.40, -.52, -.04), (.40, .56, 1.06))
HEAD_SCALE = 1.09
BODY_SQUASH = 0.28

# --- Koerper -----------------------------------------------------------------
TAIL = [(0, .405, .250), (0, .478, .262)]
TAIL_R = [.030, .017]
EAR_A, EAR_B = np.array([.182, -.070, .800]), np.array([.272, -.055, .900])


def mirror(p):
    q = p.copy()
    q[:, 0] = np.abs(q[:, 0])
    return q


def d_tail(p):
    return cone(p, *TAIL, *TAIL_R)


def ear_frame():
    up = normalize(EAR_B - EAR_A)
    front = normalize(np.array([.42, -1.0, .10]))
    side = normalize(np.cross(up, front))
    front = np.cross(side, up)
    return side, front, up


def ear_local(q):
    s, f, u = ear_frame()
    v = q - EAR_A
    return np.stack([v @ s, v @ f, v @ u], 1)


def d_ear_cup(l):
    return ellipsoid(l, (0, .042, .068), (.053, .044, .053)) - .012


def d_ear(q):
    """Kleines rundes Ohr, vorne flach ausgehoehlt."""
    l = ear_local(q)
    outer = smin(ellipsoid(l, (0, 0, .060), (.077, .036, .077)), cone(l, (0, -.01, -.03), (0, 0, .04), .056, .042), .03)
    return smax(outer, -ellipsoid(l, (0, .042, .068), (.053, .044, .053)), .014)


def d_leg_front(q):
    d = cone(q, (.128, -.100, .235), (.132, -.150, .065), .052, .036)
    d = smin(d, ellipsoid(q, (.133, -.182, .034), (.040, .056, .032)), .025)
    for dx in (-.026, 0, .026):
        d = smin(d, ellipsoid(q, (.133 + dx, -.228 + abs(dx) * .4, .026), (.0155, .028, .022)), .006)
    return d


def d_leg_hind(q):
    d = ellipsoid(q, (.178, .190, .195), (.092, .130, .130))
    d = smin(d, ellipsoid(q, (.182, .120, .034), (.044, .092, .032)), .035)
    for dx in (-.028, 0, .028):
        d = smin(d, ellipsoid(q, (.182 + dx, .042 + abs(dx) * .4, .027), (.0165, .032, .023)), .006)
    return d


def d_torso(q):
    d = ellipsoid(q, (0, .105, .330), (.248, .285, .252))
    d = smin(d, ellipsoid(q, (0, .205, .305), (.246, .215, .232)), .06)
    return smin(d, ellipsoid(q, (0, -.060, .325), (.224, .172, .222)), .08)


def d_head(q):
    d = ellipsoid(q, (0, -.145, .655), (.274, .236, .246))
    d = smin(d, ellipsoid(q, (.182, -.205, .560), (.142, .142, .124)), .05)      # dicke Hamsterbacken
    muzzle = ellipsoid(q, (.031, -.362, .564), (.054, .060, .039))
    muzzle = smin(muzzle, ellipsoid(q, (0, -.362, .592), (.050, .066, .036)), .03)
    muzzle = smin(muzzle, ellipsoid(q, (0, -.346, .531), (.042, .056, .025)), .010)
    return smin(d, muzzle, .055)


def fox(p):
    """Gesamt-SDF; heisst wie beim Fuchs, weil die gemeinsamen Werkzeuge sie so aufrufen."""
    q = mirror(p)
    body = smin(d_torso(q), d_leg_front(q), .040)
    body = smin(body, d_leg_hind(q), .050)
    body = smin(body, d_tail(p), .025)
    body = smin(body, cone(q, (0, -.05, .42), (0, -.11, .55), .150, .160), .06)
    d = smin(body, smin(d_head(q), d_ear(q), .035), .045)
    return smax(d, -(np.linalg.norm(q - EYE_C, axis=1) - SOCKET_R), .018)


def proportions(p):
    """Letzter Schritt fuer alle Teile und Knochen: Rumpf stauchen, Kopf vergroessern."""
    p = np.array(p, float)
    out = p.copy()
    head = smoothstep(.44, .52, p[:, 2]) * smoothstep(.36, .20, p[:, 1])
    out += (p - np.array([0, -.10, .50])) * (HEAD_SCALE - 1) * head[:, None]
    out[:, 2] -= BODY_SQUASH * (np.clip(p[:, 2], .07, .45) - .07)
    return out


# --- Regionen -> Felllaenge und Fellrichtung -----------------------------------
FUR = {"face": .018, "back_of_head": .060, "cheek": .085, "ear": .012, "back": .080, "belly": .060, "chest": .085,
       "rump": .090, "leg": .012, "tail": .006}


def region_weights(p):
    q = mirror(p)
    ds = {"head": d_head(q), "ear": d_ear(q) - .004, "torso": d_torso(q), "tail": d_tail(p) - .004,
          "front": d_leg_front(q), "hind": d_leg_hind(q) + .012}
    w = {k: np.exp(-np.maximum(v, 0) / .012) + 1e-9 for k, v in ds.items()}
    s = sum(w.values())
    return {k: v / s for k, v in w.items()}


def fur_length(p, n):
    q, w = mirror(p), region_weights(p)
    mix = lambda a, b, t: a + (b - a) * t
    head = mix(FUR["face"], FUR["back_of_head"], smoothstep(-.34, -.12, p[:, 1]))
    head = mix(head, FUR["cheek"], smoothstep(.17, .26, q[:, 0]) * smoothstep(.70, .58, p[:, 2]))
    torso = mix(FUR["belly"], FUR["back"], smoothstep(.16, .30, p[:, 2]))
    torso = mix(torso, FUR["rump"], smoothstep(.20, .36, p[:, 1]))
    torso = np.maximum(torso, FUR["chest"] * smoothstep(-.02, -.14, p[:, 1]) * smoothstep(.20, .32, p[:, 2]))
    hind = mix(FUR["leg"], FUR["back"], smoothstep(.07, .16, p[:, 2]))
    front = mix(FUR["leg"], .030, smoothstep(.09, .18, p[:, 2]))
    l = w["head"] * head + w["ear"] * FUR["ear"] + w["torso"] * torso + w["tail"] * FUR["tail"] + w["front"] * front + w["hind"] * hind
    l *= .16 + .84 * smoothstep(.055, .12, p[:, 2])                # Pfoetchen fast kahl
    eye = np.linalg.norm(q - EYE_C, axis=1) - EYE_R
    muzzle = ellipsoid(q, (0, -.385, .565), (.095, .10, .070))
    l *= .24 + .76 * smoothstep(.012, .080, eye)
    l *= .30 + .70 * smoothstep(-.005, .05, muzzle)
    l = np.maximum(l, .0032)
    l *= smoothstep(.022, .044, np.linalg.norm(q - NOSE_C, axis=1))
    l *= smoothstep(.004, .03, p[:, 2]) * smoothstep(.004, .010, eye)
    return l * (1 - .8 * ear_inside(q))


def ear_inside(q):
    l = ear_local(q)
    return smoothstep(.0, -.012, d_ear_cup(l)) * smoothstep(-.012, .004, l[:, 1]) * smoothstep(.0, .03, l[:, 2]) * smoothstep(.03, .0, d_ear(q))


def comb(p, n):
    """Tangentiale Fellrichtung; Laenge = wie eng das Fell anliegt."""
    q, w = mirror(p), region_weights(p)
    head = normalize(q - np.array([0, -.50, .60])) + np.array([.0, .3, -.15])
    torso = np.tile(normalize(np.array([0.0, .75, -.55])), (len(p), 1))
    torso[:, 1] -= 1.0 * smoothstep(-.02, -.12, p[:, 1])
    v = (w["head"][:, None] * normalize(head) + w["ear"][:, None] * ear_frame()[2] + w["torso"][:, None] * normalize(torso)
         + (w["front"] + w["hind"])[:, None] * np.array([0, .25, -1.]) + w["tail"][:, None] * np.array([0, 1., 0]))
    v[:, 0] *= np.where(p[:, 0] >= 0, 1., -1.)
    v -= n * np.sum(v * n, 1, keepdims=True)
    lift = .32 * w["torso"] + .3 * w["head"] * smoothstep(.17, .25, q[:, 0])
    return normalize(v) * (1 - lift)[:, None]


def mouth_distance(p):
    a = np.stack([np.abs(p[:, 0]), p[:, 2]], 1)
    best = np.full(len(p), 1e3)
    for u, v in zip(MOUTH[:-1], MOUTH[1:]):
        best = np.minimum(best, segment_param(a, u, v)[1])
    best[p[:, 1] > -.31] = 1e3
    return best


def ambient_occlusion(p, n):
    ao = np.zeros(len(p))
    for h, w in ((.012, .20), (.03, .22), (.06, .25), (.11, .20)):
        ao += w * np.clip(1 - fox(p + n * h) / h, 0, 1)
    ground = np.clip(1 - p[:, 2] / .10, 0, 1) * np.clip(-n[:, 2] * .5 + .4, 0, 1)
    return np.clip(1 - ao, .15, 1) * (1 - .35 * ground)


# --- Farben --------------------------------------------------------------------
GOLD, HONEY, CREAM, PINK = (np.array(c) for c in ([.985, .705, .385], [.870, .530, .255], [1., .985, .955], [.985, .735, .700]))


def tint(p):
    """Faerbung, mit der das weisse Fell malgenommen wird: goldener Ruecken, helles Gesicht und heller Bauch."""
    q, w = mirror(p), region_weights(p)
    wob = .010 * np.sin(p[:, 1] * 61 + 3 * np.sin(p[:, 2] * 37)) + .008 * np.sin(p[:, 2] * 83 + p[:, 0] * 47)
    ramp = lambda c, m: c[None] * m[:, None]
    stripe = np.exp(-((q[:, 0] + wob) / .055) ** 2) * smoothstep(.40, .55, p[:, 2]) * smoothstep(-.20, -.02, p[:, 1])
    dark = np.clip(.75 * stripe + .28 * smoothstep(.62, .92, p[:, 2]) * w["head"], 0, 1)
    col = GOLD + (HONEY - GOLD) * dark[:, None]
    face = smoothstep(.100, .045, ellipsoid(q, (0, -.40, .570), (.050, .10, .060)) + wob)          # Schnaeuzchen
    face = np.maximum(face, smoothstep(.030, -.030, ellipsoid(q, (.185, -.265, .515), (.115, .130, .095)) + wob))   # Backen
    face = np.maximum(face, .85 * np.exp(-((q[:, 0] - .085) / .026) ** 2 - ((p[:, 2] - .775) / .016) ** 2) * smoothstep(-.2, -.3, p[:, 1]))
    belly = smoothstep(.235, .150, p[:, 2] + wob + .10 * smoothstep(-.02, .30, p[:, 1]))
    belly = np.maximum(belly, smoothstep(.0, -.10, p[:, 1]) * smoothstep(.50, .42, p[:, 2] + wob) * smoothstep(.20, .13, q[:, 0]))
    light = np.clip(np.maximum(face * smoothstep(.35, .42, p[:, 2]), belly), 0, 1)
    col = col + (CREAM - col) * light[:, None]
    paw = np.maximum(smoothstep(.090, .060, p[:, 2] + .5 * wob), w["tail"] * smoothstep(.41, .44, p[:, 1]))
    pink = np.clip(np.maximum(paw, .85 * ear_inside(q)), 0, 1)
    return col + (PINK - col) * pink[:, None]


# --- Formschluessel (Mimik) -----------------------------------------------------
def shape_keys(p):
    q = mirror(p)
    sgn = np.where(p[:, 0] >= 0, 1., -1.)
    front = smoothstep(-.18, -.28, p[:, 1])

    def build(parts):
        d = np.zeros_like(p)
        for c, r, v in parts:
            blob = np.exp(-np.sum(((q - np.asarray(c)) / np.asarray(r)) ** 2, 1)) * front
            d += blob[:, None] * np.asarray(v, float)
        d[:, 0] *= sgn
        return d

    return {
        "mouth_smile": build([((.070, -.39, .563), (.030, .06, .028), (.012, .014, .021)),
                              ((.125, -.33, .555), (.055, .08, .040), (.008, -.014, .017))]),
        "mouth_frown": build([((.055, -.40, .560), (.026, .06, .024), (.001, .003, -.017)),
                              ((.0, -.42, .548), (.020, .06, .018), (0, 0, .008))]),
        "brow_raise": build([((.125, -.33, .775), (.08, .10, .035), (0, -.006, .022))]),
        "brow_worry": build([((.065, -.35, .765), (.045, .10, .035), (-.006, -.010, .025)),
                             ((.180, -.30, .760), (.045, .10, .035), (0, -.004, -.018))]),
        "cheeks_full": build([((.185, -.25, .530), (.090, .12, .085), (.045, -.020, -.004))]),
    }
