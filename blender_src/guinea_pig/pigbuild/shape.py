"""Form des Langhaar-Meerschweinchens: Proportionen, Fell-Laengen, Fell-Richtungen, Farben.

Tritt beim Bauen an die Stelle von foxbuild/shape.py und hat dieselben Funktionen und Koordinaten: Z oben, Blick
nach -Y. Mund, Lider und Augen liegen am selben Ort wie beim Fuchs, damit seine Werkzeuge passen.
Das lange Haar ist zur Haelfte Form (ein Mantel mit Straehnen, der fast bis zum Boden reicht) und zur Haelfte Fell.
"""
import numpy as np
from .sdf import *

# --- Gesicht -----------------------------------------------------------------
EYE_C = np.array([0.134, -0.292, 0.655])
EYE_R = 0.080
SOCKET_R = 0.0835
EYE_YAW = 27.0
GAZE_YAW = 18.0
NOSE_C = np.array([0.0, -0.440, 0.600])
MOUTH = np.array([[0, .578], [0, .556], [.010, .549], [.022, .546], [.034, .549], [.043, .556], [.047, .562]])

BOUNDS = ((-.46, -.53, -.04), (.46, .72, 1.06))
HEAD_SCALE = 1.08
BODY_SQUASH = 0.24

# --- Koerper -----------------------------------------------------------------
TAIL = [(0, .430, .220), (0, .470, .220)]                             # nur fuers Skelett, liegt im Rumpf
TAIL_R = [.020, .015]
EAR_A, EAR_B = np.array([.186, -.070, .790]), np.array([.300, -.105, .775])


def mirror(p):
    q = p.copy()
    q[:, 0] = np.abs(q[:, 0])
    return q


def d_tail(p):
    return cone(p, *TAIL, *TAIL_R)


def ear_frame():
    up = normalize(EAR_B - EAR_A)
    front = normalize(np.array([.10, -1.0, -.25]))
    side = normalize(np.cross(up, front))
    front = np.cross(side, up)
    return side, front, up


def ear_local(q):
    s, f, u = ear_frame()
    v = q - EAR_A
    return np.stack([v @ s, v @ f, v @ u], 1)


def d_ear_cup(l):
    return ellipsoid(l, (0, .040, .066), (.050, .040, .058)) - .012


def d_ear(q):
    """Weiches Bluetenblatt, das zur Seite haengt."""
    l = ear_local(q)
    outer = smin(ellipsoid(l, (0, 0, .062), (.072, .032, .086)), cone(l, (0, -.01, -.03), (0, 0, .04), .052, .040), .03)
    return smax(outer, -ellipsoid(l, (0, .040, .066), (.050, .040, .058)), .014)


def d_leg_front(q):
    d = cone(q, (.130, -.090, .235), (.137, -.145, .065), .052, .037)
    d = smin(d, ellipsoid(q, (.138, -.178, .034), (.041, .058, .032)), .025)
    for dx in (-.027, 0, .027):
        d = smin(d, ellipsoid(q, (.138 + dx, -.226 + abs(dx) * .4, .026), (.0160, .029, .022)), .006)
    return d


def d_leg_hind(q):
    d = ellipsoid(q, (.180, .300, .190), (.090, .125, .125))
    d = smin(d, ellipsoid(q, (.196, .240, .034), (.045, .094, .032)), .035)
    for dx in (-.029, 0, .029):
        d = smin(d, ellipsoid(q, (.196 + dx, .162 + abs(dx) * .4, .027), (.0170, .033, .023)), .006)
    return d


def locks(q):
    """Straehnen im Mantel: Wellen quer zur Fallrichtung, nach unten staerker."""
    along = q[:, 1] + .22 * np.maximum(.40 - q[:, 2], 0)
    wave = np.sin(along * 52 + 1.4 * np.sin(along * 17)) + .45 * np.sin(along * 93 + 2.1)
    return .0085 * wave * smoothstep(.44, .20, q[:, 2]) * smoothstep(.10, .20, q[:, 0] + .8 * np.maximum(q[:, 1] - .30, 0))


def d_torso(q):
    d = ellipsoid(q, (0, .150, .335), (.258, .385, .255))
    coat = ellipsoid(q, (0, .185, .215), (.305, .395, .180))              # der Haarmantel wird nach unten weiter
    coat = smin(coat, ellipsoid(q, (0, .330, .230), (.262, .300, .190)), .06)
    d = smin(d, coat, .09)
    d = smin(d, ellipsoid(q, (0, -.050, .325), (.228, .180, .222)), .08)
    return smax(d + locks(q), .040 - q[:, 2], .025)


def d_head(q):
    d = ellipsoid(q, (0, -.140, .655), (.272, .244, .240))
    d = smin(d, ellipsoid(q, (.158, -.205, .565), (.146, .150, .124)), .06)
    muzzle = ellipsoid(q, (.036, -.360, .566), (.060, .068, .045))          # stumpfe, breite Schnauze
    muzzle = smin(muzzle, ellipsoid(q, (0, -.355, .602), (.066, .082, .046)), .03)
    muzzle = smin(muzzle, ellipsoid(q, (0, -.344, .531), (.046, .058, .027)), .010)
    return smin(d, muzzle, .060)


def fox(p):
    """Gesamt-SDF; heisst wie beim Fuchs, weil die gemeinsamen Werkzeuge sie so aufrufen."""
    q = mirror(p)
    body = smin(d_torso(q), d_leg_front(q), .030)
    body = smin(body, d_leg_hind(q), .022)
    body = smin(body, cone(q, (0, -.03, .42), (0, -.11, .55), .170, .175), .07)
    d = smin(body, smin(d_head(q), d_ear(q), .035), .055)
    return smax(d, -(np.linalg.norm(q - EYE_C, axis=1) - SOCKET_R), .018)


def _squash(z):
    return z - BODY_SQUASH * (np.clip(z, .07, .45) - .07)


def proportions(p):
    """Letzter Schritt fuer alle Teile und Knochen: Rumpf stauchen, Kopf vergroessern."""
    p = np.array(p, float)
    out = p.copy()
    head = smoothstep(.44, .52, p[:, 2]) * smoothstep(.30, .12, p[:, 1])
    out += (p - np.array([0, -.10, .50])) * (HEAD_SCALE - 1) * head[:, None]
    out[:, 2] += _squash(p[:, 2]) - p[:, 2]
    return out


# --- Regionen -> Felllaenge und Fellrichtung -----------------------------------
FUR = {"face": .016, "back_of_head": .055, "cheek": .085, "ear": .012, "back": .065, "side": .075, "rump": .080, "chest": .080,
       "leg": .012}


def region_weights(p):
    q = mirror(p)
    ds = {"head": d_head(q), "ear": d_ear(q) - .004, "torso": d_torso(q) - .004, "tail": d_tail(p) + .05,
          "front": d_leg_front(q), "hind": d_leg_hind(q) + .010}
    w = {k: np.exp(-np.maximum(v, 0) / .012) + 1e-9 for k, v in ds.items()}
    s = sum(w.values())
    return {k: v / s for k, v in w.items()}


def _crown(q):
    """Schopf auf der Stirn zwischen den Ohren."""
    return np.exp(-(q[:, 0] / .085) ** 2 - ((q[:, 1] + .185) / .110) ** 2) * smoothstep(.78, .85, q[:, 2])


def fur_length(p, n):
    q, w = mirror(p), region_weights(p)
    mix = lambda a, b, t: a + (b - a) * t
    head = mix(FUR["face"], FUR["back_of_head"], smoothstep(-.32, -.08, p[:, 1]))
    head = mix(head, FUR["cheek"], smoothstep(.18, .25, q[:, 0]) * smoothstep(.70, .60, p[:, 2]))
    torso = mix(FUR["back"], FUR["side"], smoothstep(.05, .20, q[:, 0]))
    torso = mix(torso, FUR["rump"], smoothstep(.30, .46, p[:, 1]))
    torso = mix(torso, FUR["chest"], smoothstep(-.06, -.16, p[:, 1]))
    torso *= 1 - .9 * smoothstep(-.6, -.9, n[:, 2])                      # unter dem Bauch unsichtbar
    front = mix(FUR["leg"], .040, smoothstep(.09, .18, p[:, 2]))
    l = w["head"] * head + w["ear"] * FUR["ear"] + w["torso"] * torso + w["tail"] * torso + (w["front"] + w["hind"]) * front
    l = l + .030 * _crown(q)
    eye = np.linalg.norm(q - EYE_C, axis=1) - EYE_R
    muzzle = ellipsoid(q, (0, -.385, .565), (.100, .10, .075))
    l *= .22 + .78 * smoothstep(.012, .085, eye)
    l *= .30 + .70 * smoothstep(-.005, .05, muzzle)
    l = np.maximum(l, .0032)
    l *= smoothstep(.022, .044, np.linalg.norm(q - NOSE_C, axis=1))
    l *= smoothstep(.004, .010, eye)
    l = np.minimum(l, np.maximum(_squash(p[:, 2]) - .004, .003) / .62)     # Spitzen enden ueber dem Boden
    return l * (1 - .8 * ear_inside(q))


def ear_inside(q):
    l = ear_local(q)
    return smoothstep(.0, -.012, d_ear_cup(l)) * smoothstep(-.012, .004, l[:, 1]) * smoothstep(.0, .03, l[:, 2]) * smoothstep(.03, .0, d_ear(q))


def comb(p, n):
    """Tangentiale Fellrichtung; Laenge = wie eng das Fell anliegt. Am Ruecken ein Scheitel, von dort faellt alles."""
    q, w = mirror(p), region_weights(p)
    head = normalize(q - np.array([0, -.50, .62])) + np.array([.10, .35, -.45])
    c = _crown(q)[:, None]
    head = normalize(head) * (1 - c) + np.array([.28, -1.0, -.05]) * c         # der Schopf faellt als Pony nach vorn
    torso = np.stack([.75 * smoothstep(-.01, .03, q[:, 0]), .30 + 1.5 * smoothstep(.36, .56, p[:, 1]), np.full(len(p), -1.0)], 1)
    torso[:, 1] -= .9 * smoothstep(-.02, -.14, p[:, 1])
    body = (w["torso"] + w["tail"])[:, None]
    v = (w["head"][:, None] * normalize(head) + w["ear"][:, None] * ear_frame()[2] + body * normalize(torso)
         + (w["front"] + w["hind"])[:, None] * np.array([0, .25, -1.]))
    v[:, 0] *= np.where(p[:, 0] >= 0, 1., -1.)
    v -= n * np.sum(v * n, 1, keepdims=True)
    return normalize(v) * (1 - .10 * w["head"])[:, None] * 1.25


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
CREAM, CARAMEL, CHOCO, PINK = (np.array(c) for c in ([1., .985, .955], [.960, .660, .380], [.660, .455, .345], [.985, .735, .700]))
GOLD = CREAM                                                           # Grundton fuer den Rand der Textur
LID = (.56, .27, .12)


def tint(p):
    """Dreifarbig: weisse Blesse, Schulter und Vorderleib, karamellfarbene und schokobraune Flecken."""
    q, w = mirror(p), region_weights(p)
    x, y, z = p.T
    wob = .016 * np.sin(y * 31 + 2.5 * np.sin(z * 23)) + .010 * np.sin(z * 57 + x * 41)
    head = np.clip(w["head"] + w["ear"], 0, 1)
    blaze = smoothstep(.030, .052, q[:, 0] + .5 * wob - .10 * np.clip(.66 - z, 0, .12) - .07 * smoothstep(.60, .54, z))
    muzzle = smoothstep(.0, .035, ellipsoid(q, (0, -.40, .562), (.112, .11, .066)) + .5 * wob)
    chin = smoothstep(.475, .525, z + wob - .2 * np.maximum(-.18 - y, 0))
    mask = head * blaze * muzzle * chin * smoothstep(.06, .00, y + wob)
    saddle = (1 - head) * smoothstep(.10, .16, y + wob + .10 * np.where(x > 0, 1, -1) * np.clip(q[:, 0] * 6, 0, 1))
    rump = (1 - head) * smoothstep(.33, .39, y + wob - .06 * np.where(x > 0, 1, -1) * np.clip(q[:, 0] * 6, 0, 1))
    side = smoothstep(-.012, .012, x)[:, None]
    face_col = CHOCO + (CARAMEL - CHOCO) * side
    col = CREAM + (face_col - CREAM) * mask[:, None]
    col = col + (CARAMEL - col) * saddle[:, None]
    col = col + (CHOCO - col) * (rump * (1 - .0 * head))[:, None]
    paw = smoothstep(.075, .050, z + .5 * wob) * np.clip(w["front"] + w["hind"], 0, 1)
    pink = np.clip(np.maximum(paw, .80 * ear_inside(q)), 0, 1)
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
        "brow_raise": build([((.130, -.33, .780), (.08, .10, .035), (0, -.006, .022))]),
        "brow_worry": build([((.065, -.35, .770), (.045, .10, .035), (-.006, -.010, .025)),
                             ((.185, -.30, .765), (.045, .10, .035), (0, -.004, -.018))]),
        "cheeks_full": build([((.165, -.26, .545), (.080, .11, .075), (.020, -.012, -.002))]),
    }
