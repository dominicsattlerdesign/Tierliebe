"""Form des Baby-Goldfischs. Dieselben Funktionen und Koordinaten wie foxbuild/shape.py: Z oben, Blick nach -Y.

Mund, Lider und Augen liegen dort, wo die gemeinsamen Werkzeuge sie erwarten. Erst proportions() schiebt alles so,
dass der Ursprung in der Koerpermitte liegt: Ein Fisch schwimmt, er steht nicht.
"""
import numpy as np
from .sdf import *

EYE_C = np.array([.166, -.288, .668])
EYE_R = .092
SOCKET_R = .0955
EYE_YAW = 31.0
GAZE_YAW = 20.0
NOSE_C = np.array([0., -.43, .60])
# Kleines Laecheln; der erste, senkrechte Abschnitt ist beim Fuchs die Nasenrinne und hier winzig
MOUTH = np.array([[0, .5462], [0, .546], [.012, .5464], [.024, .5485], [.034, .5525], [.041, .5575], [.045, .5625]])
BOUNDS = ((-.38, -.50, .24), (.38, .56, .96))
CENTER = np.array([0., .04, .60])


def mirror(p):
    q = p.copy()
    q[:, 0] = np.abs(q[:, 0])
    return q


def d_head(q):
    d = ellipsoid(q, (0, -.135, .622), (.276, .278, .272))
    d = smin(d, ellipsoid(q, (.150, -.215, .545), (.125, .135, .112)), .06)                # Baeckchen
    lips = ellipsoid(q, (0, -.388, .556), (.060, .046, .036))
    return smin(d, lips, .045)


def d_trunk(q):
    d = ellipsoid(q, (0, .035, .590), (.250, .335, .290))
    d = smin(d, ellipsoid(q, (0, .010, .525), (.222, .285, .238)), .05)                      # runder Bauch
    stem = [(0, .22, .610), (0, .36, .622), (0, .475, .628)]
    flat = q * [1.55, 1, 1]                                                                # Schwanzstiel ist seitlich flacher
    return smin(d, chain(flat, stem, [.175, .098, .066], .05), .10)


def fox(p):
    """Gesamt-SDF; heisst wie beim Fuchs, weil die gemeinsamen Werkzeuge sie so aufrufen."""
    q = mirror(p)
    d = smin(d_head(q), d_trunk(q), .09)
    # Kiemendeckel: eine weiche Kante hinter der Wange
    gill = np.abs(np.linalg.norm((q - [.10, -.115, .575])[:, 1:], axis=1) - .185)
    d = d + .0065 * smoothstep(.020, .0, gill) * smoothstep(-.03, .02, q[:, 1]) * smoothstep(.12, .19, q[:, 0])
    return smax(d, -(np.linalg.norm(q - EYE_C, axis=1) - SOCKET_R), .018)


def proportions(p):
    return np.array(p, float) - CENTER


def mouth_distance(p):
    a = np.stack([np.abs(p[:, 0]), p[:, 2]], 1)
    best = np.full(len(p), 1e3)
    for u, v in zip(MOUTH[1:-1], MOUTH[2:]):
        best = np.minimum(best, segment_param(a, u, v)[1])
    best[p[:, 1] > -.31] = 1e3
    return best


def ambient_occlusion(p, n):
    ao = np.zeros(len(p))
    for h, w in ((.012, .20), (.03, .22), (.06, .22)):
        ao += w * np.clip(1 - fox(p + n * h) / h, 0, 1)
    return np.clip(1 - ao, .25, 1)


# --- Mimik ---------------------------------------------------------------------------------------------------------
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
        "mouth_smile": build([((.050, -.40, .562), (.026, .06, .026), (.012, .010, .019)),
                              ((.115, -.35, .540), (.050, .08, .040), (.008, -.012, .014))]),
        "mouth_frown": build([((.046, -.40, .558), (.024, .06, .022), (.001, .003, -.016)),
                              ((.0, -.42, .546), (.018, .06, .016), (0, 0, .007))]),
        "brow_raise": build([((.150, -.33, .790), (.08, .10, .035), (0, -.005, .020))]),
        "brow_worry": build([((.085, -.36, .775), (.045, .10, .035), (-.005, -.010, .024)),
                             ((.205, -.29, .770), (.045, .10, .035), (0, -.004, -.018))]),
    }
