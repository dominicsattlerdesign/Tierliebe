"""Skelett und Gewichte des Fischs. Augen, Lider, Mund und Zunge heissen wie beim Fuchs; nod kippt den ganzen Fisch."""
import numpy as np
from . import lashes, mouth, rig, shape
from .mesh import yaw
from .sdf import smoothstep


def _table():
    e, t, c = shape.EYE_C, mouth.TONGUE, shape.CENTER
    b = {
        "root": (c, c + [0, .12, 0], None, False),
        "nod": (c, c + [0, 0, .08], "root", False),
        "body": (c, c + [0, .12, 0], "nod", True),
        "ribcage": ((0, .02, .56), (0, -.06, .56), "body", True),
        "head": ((0, .02, .61), (0, -.16, .62), "body", True),
        "tail_01": ((0, .14, .61), (0, .32, .62), "body", True),
        "tail_02": ((0, .32, .62), (0, .47, .628), "tail_01", True),
        "fin_01": ((0, .47, .628), (0, .61, .628), "tail_02", False),
        "fin_02": ((0, .61, .628), (0, .77, .628), "fin_01", False),
        "fin_03": ((0, .77, .628), (0, .95, .628), "fin_02", False),
        "dorsal": ((0, .08, .86), (0, .22, 1.00), "body", False),
        "anal": ((0, .32, .46), (0, .42, .34), "tail_01", False),
        "jaw": ((0, -.205, .555), (0, -.39, .530), "head", True),
        "lip_lower": ((0, -.400, .548), (0, -.430, .548), "jaw", True),
    }
    for i in range(len(t) - 1):
        b[f"tongue_{i + 1:02d}"] = (t[i], t[i + 1], f"tongue_{i:02d}" if i else "jaw", False)
    for s, x in (("L", 1), ("R", -1)):
        m = lambda *v: (x * v[0], v[1], v[2])
        b[f"mouth_corner_{s}"] = (m(.045, -.385, .562), m(.045, -.415, .562), "head", True)
        fwd = m(*(e + yaw([0, -.06, 0], shape.EYE_YAW)))
        b[f"eye_{s}"] = (m(*e), m(e[0], e[1] - .06, e[2]), "head", False)
        for part in ("eye_rim", "eyelid_upper", "eyelid_lower"):
            b[f"{part}_{s}"] = (m(*e), fwd, "head", False)
        b[f"gill_{s}"] = (m(.20, -.02, .575), m(.25, .05, .575), "head", True)
        b[f"pec_01_{s}"] = (m(.222, .045, .515), m(.300, .150, .490), "body", False)
        b[f"pec_02_{s}"] = (m(.300, .150, .490), m(.365, .270, .470), f"pec_01_{s}", False)
        b[f"pelvic_01_{s}"] = (m(.085, .140, .350), m(.115, .205, .270), "body", False)
        b[f"pelvic_02_{s}"] = (m(.115, .205, .270), m(.145, .270, .190), f"pelvic_01_{s}", False)
    for name, _, _, root, end in lashes.bones():
        b[name] = (tuple(root), tuple(end), "head", False)
    return b


rig.bone_table = _table


def body_weights(co, lip):
    """Weiche Wirbelsaeule laengs y; Kiefer, Lippe und Mundwinkel wie beim Fuchs."""
    q = shape.mirror(co)
    y = co[:, 1]
    tail2 = smoothstep(.22, .40, y)
    tail1 = smoothstep(.04, .24, y) * (1 - tail2)
    head = smoothstep(.10, -.08, y)
    w = {"tail_02": tail2, "tail_01": tail1, "head": head}
    w["body"] = np.clip(1 - head - tail1 - tail2, 0, 1)
    breath = .7 * smoothstep(.60, .46, co[:, 2]) * w["body"]
    w["ribcage"], w["body"] = breath, w["body"] - breath
    d = np.linalg.norm((q - [.10, -.115, .575])[:, 1:], axis=1)
    cover = .8 * smoothstep(.195, .150, d) * smoothstep(-.09, .02, y) * smoothstep(.14, .20, q[:, 0])
    chin = mouth.jaw_share(co, lip)
    low = chin * mouth.lip_part(co)
    corners = mouth.corner_part(co)
    keep = (1 - chin) * (1 - corners["L"] - corners["R"])
    out = {k: v * (1 - cover) * keep for k, v in w.items()}
    for s, side in (("L", 1), ("R", -1)):
        out[f"gill_{s}"] = cover * (co[:, 0] * side > 0) * keep
        out[f"mouth_corner_{s}"] = corners[s]
    rest = 1 - corners["L"] - corners["R"]
    out["jaw"], out["lip_lower"] = (chin - low) * rest, low * rest
    names = list(out)
    W = np.stack([out[k] for k in names], 1)
    order = np.argsort(-W, 1)
    np.put_along_axis(W, order[:, 4:], 0, 1)
    W /= np.maximum(W.sum(1, keepdims=True), 1e-9)
    return {k: W[:, i] for i, k in enumerate(names)}
