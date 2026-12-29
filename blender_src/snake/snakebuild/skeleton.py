"""Skelett und Gewichte der Schlange.

Augen, Lider, Mund und Zunge heissen wie beim Fuchs. Der Koerper besteht aus spine_01 ... spine_26, die alle direkt an root
haengen: Ihre Lage rechnet im Spiel snake_body.gd aus dem Weg, den der Kopf genommen hat. Die Clips bewegen nur Hals und
Kopf; coil ist ein Zeiger ohne Haut: So weit er angehoben ist (0 bis 1 Meter), so weit kringelt sie sich ein.
"""
import numpy as np
from . import lashes, mouth, rig, shape
from .mesh import yaw
from .sdf import ellipsoid, smoothstep

SPINES = 26
STEP = (shape.TIP - shape.NECK) / SPINES
SPINE = [f"spine_{i + 1:02d}" for i in range(SPINES)]


def _table():
    e, t = shape.EYE_C, mouth.TONGUE
    a, n = shape.AXIS, shape.NECK
    b = {
        "root": ((0, n, a), (0, n + .12, a), None, False),
        "coil": ((0, n, a), (0, n, a + .08), "root", False),
        "neck": ((0, n, a), (0, -.02, a + .01), "root", False),
        "nod": ((0, -.02, a + .01), (0, -.02, a + .09), "neck", False),
        "head": ((0, -.02, a + .01), (0, -.18, a + .03), "nod", True),
        "jaw": ((0, -.205, .555), (0, -.39, .530), "head", True),
        "lip_lower": ((0, -.420, .542), (0, -.450, .542), "jaw", True),
    }
    for i, name in enumerate(SPINE):
        b[name] = ((0, n + i * STEP, a), (0, n + (i + 1) * STEP, a), "root", True)
    for i in range(len(t) - 1):
        b[f"tongue_{i + 1:02d}"] = (t[i], t[i + 1], f"tongue_{i:02d}" if i else "jaw", False)
    for s, x in (("L", 1), ("R", -1)):
        m = lambda *v: (x * v[0], v[1], v[2])
        c = shape.MOUTH[-1]
        b[f"mouth_corner_{s}"] = (m(c[0], -.385, c[1]), m(c[0], -.415, c[1]), "head", True)
        fwd = m(*(e + yaw([0, -.06, 0], shape.EYE_YAW)))
        b[f"eye_{s}"] = (m(*e), m(e[0], e[1] - .06, e[2]), "head", False)
        for part in ("eye_rim", "eyelid_upper", "eyelid_lower"):
            b[f"{part}_{s}"] = (m(*e), fwd, "head", False)
    for name, _, _, root, end in lashes.bones():
        b[name] = (tuple(root), tuple(end), "head", False)
    return b


def _jaw_share(co, side):
    """Wie beim Fuchs, nur ist der Unterkiefer so breit wie das ganze Schnaeuzchen."""
    q = shape.mirror(co)
    dz = np.where(side == 0, co[:, 2] - mouth.lip_line(q[:, 0]), side * 1.)
    r = np.minimum(q[:, 0] / mouth.CORNER, 1)
    low = .25 + .75 * np.sqrt(1 - r ** 2)
    high = .25 * smoothstep(.7, 1, r) * smoothstep(.022, 0, np.where(side == 0, dz, 0))
    soft = .001 + .014 * smoothstep(.060, .085, q[:, 0])
    t = smoothstep(soft, -soft, dz)
    chin = smoothstep(.085, .010, ellipsoid(q, (0, -.350, .525), (.095, .105, .036)))
    return (high * (1 - t) + low * t) * chin


rig.bone_table = _table
mouth.jaw_share = _jaw_share
mouth.CENTER, mouth.RADII = np.array([0, .5525]), np.array([.100, .031])


def body_weights(co, lip):
    """Jeder Ring haengt an den zwei naechsten Gliedern; Kiefer, Lippe und Mundwinkel wie beim Fuchs."""
    y = co[:, 1]
    head = smoothstep(shape.NECK + .07, shape.NECK - .13, y)
    at = np.clip((y - shape.NECK) / STEP - .5, 0, SPINES - 1)
    out = {name: np.clip(1 - np.abs(at - i), 0, 1) * (1 - head) for i, name in enumerate(SPINE)}
    chin = _jaw_share(co, lip)
    low = chin * mouth.lip_part(co)
    corners = mouth.corner_part(co)
    keep = (1 - chin) * (1 - corners["L"] - corners["R"])
    out = {k: v * keep for k, v in out.items()}
    rest = 1 - corners["L"] - corners["R"]
    out |= {"head": head * keep, "jaw": (chin - low) * rest, "lip_lower": low * rest,
            "mouth_corner_L": corners["L"], "mouth_corner_R": corners["R"]}
    names = list(out)
    W = np.stack([out[k] for k in names], 1)
    order = np.argsort(-W, 1)
    np.put_along_axis(W, order[:, 4:], 0, 1)
    W /= np.maximum(W.sum(1, keepdims=True), 1e-9)
    return {k: W[:, i] for i, k in enumerate(names)}
