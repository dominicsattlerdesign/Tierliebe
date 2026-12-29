"""Form der Baby-Schlange. Dieselben Funktionen und Koordinaten wie foxbuild/shape.py: Z oben, Blick nach -Y.

Kopf, Mund, Lider und Augen liegen dort, wo die gemeinsamen Werkzeuge sie erwarten; der Koerper liegt als gerades Rohr
dahinter. Kringel, Wellen und Klettern legt erst das Spiel hinein (animals/snake/snake_body.gd). proportions() schiebt
alles so, dass der Ursprung am Halsansatz in der Rohrmitte liegt.
"""
import numpy as np
from .sdf import *

EYE_C = np.array([.170, -.262, .652])
EYE_R = .098
SOCKET_R = .1015
EYE_YAW = 34.0
GAZE_YAW = 22.0
NOSE_C = np.array([0., -.45, .595])
# Breites, sanftes Laecheln
MOUTH = np.array([[0, .5402], [0, .540], [.018, .5405], [.036, .5435], [.052, .5495], [.064, .5575], [.071, .5655]])
HEAD_SCALE = 1.0
AXIS = .575                                                                  # Hoehe der Rohrmitte
NECK, TIP = .10, 3.12                                                        # y von Halsansatz und Schwanzspitze
CENTER = np.array([0., NECK, AXIS])
BOUNDS = ((-.38, -.52, .30), (.38, TIP + .06, .90))
# Laengs des Koerpers: (y, Radius)
GIRTH = np.array([[-.05, .125], [.10, .108], [.30, .108], [.60, .124], [1.00, .138], [1.50, .138], [1.95, .122],
                  [2.35, .096], [2.70, .064], [2.95, .036], [3.08, .020], [TIP, .012]])


def mirror(p):
    q = p.copy()
    q[:, 0] = np.abs(q[:, 0])
    return q


def radius(y):
    """Dicke an der Stelle y, weich gemittelt."""
    y = np.asarray(y, float)
    return sum(np.interp(y + d, *GIRTH.T) for d in (-.12, -.06, 0, .06, .12)) / 5


def d_head(q):
    d = ellipsoid(q, (0, -.150, .605), (.262, .262, .205))
    d = smin(d, ellipsoid(q, (.140, -.205, .555), (.132, .150, .105)), .06)                 # Baeckchen
    snout = ellipsoid(q, (0, -.352, .562), (.120, .100, .068))
    d = smin(d, snout, .06)
    # Nasenloecher: zwei winzige Mulden
    hole = np.linalg.norm((q - [.036, -.447, .592]) * [1, .7, 1.2], axis=1)
    return d + .010 * smoothstep(.017, .003, hole)


def d_tube(p):
    y = p[:, 1]
    r = radius(np.clip(y, -.05, TIP))
    # unten etwas flacher: Dort liegt sie auf
    z = p[:, 2] - AXIS
    wide = np.sqrt((p[:, 0] / 1.04) ** 2 + (z / np.where(z < 0, .94, 1.)) ** 2)
    d = wide - r
    end = np.linalg.norm(np.stack([p[:, 0], y - (TIP - .012), z], 1), axis=1) - .012
    return np.where(y > TIP - .012, end, np.where(y < -.05, np.maximum(d, -.05 - y), d * .97))


def fox(p):
    """Gesamt-SDF; heisst wie beim Fuchs, weil die gemeinsamen Werkzeuge sie so aufrufen."""
    q = mirror(p)
    d = smin(d_head(q), d_tube(p), .09)
    return smax(d, -(np.linalg.norm(q - EYE_C, axis=1) - SOCKET_R), .018)


def proportions(p):
    return np.array(p, float) - CENTER


def mouth_distance(p):
    a = np.stack([np.abs(p[:, 0]), p[:, 2]], 1)
    best = np.full(len(p), 1e3)
    for u, v in zip(MOUTH[1:-1], MOUTH[2:]):
        best = np.minimum(best, segment_param(a, u, v)[1])
    best[p[:, 1] > -.30] = 1e3
    return best


def ambient_occlusion(p, n):
    ao = np.zeros(len(p))
    for h, w in ((.012, .20), (.03, .22), (.06, .20)):
        ao += w * np.clip(1 - fox(p + n * h) / h, 0, 1)
    under = .28 * smoothstep(-.2, -.95, n[:, 2])                              # Unterseite: Dort ist der Boden
    return np.clip(1 - ao, .25, 1) * (1 - under)


# --- Mimik ---------------------------------------------------------------------------------------------------------
def shape_keys(p):
    q = mirror(p)
    sgn = np.where(p[:, 0] >= 0, 1., -1.)
    front = smoothstep(-.16, -.27, p[:, 1])

    def build(parts):
        d = np.zeros_like(p)
        for c, r, v in parts:
            blob = np.exp(-np.sum(((q - np.asarray(c)) / np.asarray(r)) ** 2, 1)) * front
            d += blob[:, None] * np.asarray(v, float)
        d[:, 0] *= sgn
        return d

    return {
        "mouth_smile": build([((.074, -.40, .562), (.030, .07, .028), (.012, .010, .019)),
                              ((.135, -.34, .545), (.055, .08, .040), (.008, -.012, .013))]),
        "mouth_frown": build([((.070, -.40, .558), (.028, .07, .024), (.001, .003, -.017)),
                              ((.0, -.44, .540), (.026, .06, .018), (0, 0, .007))]),
        "brow_raise": build([((.155, -.31, .775), (.08, .10, .035), (0, -.005, .020))]),
        "brow_worry": build([((.090, -.34, .765), (.045, .10, .035), (-.005, -.010, .024)),
                             ((.215, -.27, .755), (.045, .10, .035), (0, -.004, -.018))]),
    }
