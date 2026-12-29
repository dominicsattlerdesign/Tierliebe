"""Form des Baby-Aras. Dieselben Funktionen und Koordinaten wie foxbuild/shape.py: Z oben, Blick nach -Y, Fuesse auf 0.

Augen und Lider liegen dort, wo die gemeinsamen Werkzeuge sie erwarten; proportions() hebt den Kopf danach an.
"""
import numpy as np
from .sdf import *

EYE_C = np.array([.166, -.288, .668])
EYE_R = .090
SOCKET_R = .0935
EYE_YAW = 33.0
GAZE_YAW = 20.0
NOSE_C = np.array([0., -.43, .60])
# Einen weichen Mund gibt es nicht; die gemeinsamen Werkzeuge erwarten die Linie trotzdem
MOUTH = np.array([[0, .546], [0, .546], [.045, .5625]])
BOUNDS = ((-.40, -.50, .02), (.40, .42, .98))
HEAD_LIFT = .055
HEAD_C = np.array([0., -.135, .645])


def mirror(p):
    q = p.copy()
    q[:, 0] = np.abs(q[:, 0])
    return q


def d_head(q):
    d = ellipsoid(q, HEAD_C, (.268, .262, .262))
    d = smin(d, ellipsoid(q, (.150, -.195, .545), (.122, .135, .108)), .06)                # Baeckchen
    d = smin(d, ellipsoid(q, (.142, -.248, .672), (.128, .112, .128)), .04)                 # weicher Wulst, in dem das Auge liegt
    return smin(d, ellipsoid(q, (0, -.315, .575), (.085, .070, .070)), .05)                 # Ansatz des Schnabels


def d_trunk(q):
    d = ellipsoid(q, (0, .010, .285), (.200, .200, .205))
    d = smin(d, ellipsoid(q, (0, -.070, .325), (.176, .165, .155)), .06)                    # Brust
    return smin(d, cone(q, (0, .10, .235), (0, .225, .190), .125, .058), .09)               # Buerzel


def d_thigh(q):
    return ellipsoid(q, (.094, .030, .150), (.062, .074, .078))


def fox(p):
    """Gesamt-SDF; heisst wie beim Fuchs, weil die gemeinsamen Werkzeuge sie so aufrufen."""
    q = mirror(p)
    d = smin(d_trunk(q), d_thigh(q), .035)
    d = smin(d, cone(q, (0, -.062, .385), (0, -.115, .52), .176, .190), .07)
    d = smin(d, d_head(q), .05)
    return smax(d, -(np.linalg.norm(q - EYE_C, axis=1) - SOCKET_R), .018)


def proportions(p):
    p = np.array(p, float)
    out = p.copy()
    out[:, 2] += HEAD_LIFT * smoothstep(.36, .52, p[:, 2])
    return out


def ambient_occlusion(p, n):
    ao = np.zeros(len(p))
    for h, w in ((.012, .20), (.03, .22), (.06, .22)):
        ao += w * np.clip(1 - fox(p + n * h) / h, 0, 1)
    return np.clip(1 - ao, .25, 1)


# --- Mimik: Der Schnabel ist hart, deshalb laechelt der Vogel mit Backen und Brauen ---------------------------------
def shape_keys(p):
    q = mirror(p)
    sgn = np.where(p[:, 0] >= 0, 1., -1.)
    front = smoothstep(-.14, -.26, p[:, 1])

    def build(parts):
        d = np.zeros_like(p)
        for c, r, v in parts:
            blob = np.exp(-np.sum(((q - np.asarray(c)) / np.asarray(r)) ** 2, 1)) * front
            d += blob[:, None] * np.asarray(v, float)
        d[:, 0] *= sgn
        return d

    return {
        "mouth_smile": build([((.130, -.34, .545), (.060, .09, .045), (.010, -.014, .020))]),
        "mouth_frown": build([((.110, -.35, .540), (.050, .09, .040), (.002, .006, -.014))]),
        "brow_raise": build([((.150, -.33, .795), (.08, .10, .035), (0, -.005, .020))]),
        "brow_worry": build([((.085, -.36, .780), (.045, .10, .035), (-.005, -.010, .024)),
                             ((.205, -.29, .775), (.045, .10, .035), (0, -.004, -.018))]),
    }
