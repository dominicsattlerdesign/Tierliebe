"""Skelett und Gewichte des Vogels. Augen, Lider, Kiefer und Beine heissen wie beim Fuchs, damit seine Werkzeuge passen."""
import numpy as np
from . import beak, lashes, plumage, rig, shape
from .mesh import yaw
from .sdf import smoothstep

LEG = {"hind_upper_leg": ((.090, .055, .195), (.094, .002, .128)), "hind_lower_leg": ((.094, .002, .128), tuple(beak.ANKLE)),
       "hind_paw": (tuple(beak.ANKLE), (.094, -.030, .020))}


def _table():
    e = shape.EYE_C
    b = {
        "root": ((0, 0, 0), (0, .12, 0), None, False),
        "hips": ((0, .060, .230), (0, .010, .290), "root", True),
        "chest": ((0, .010, .290), (0, -.040, .390), "hips", True),
        "ribcage": ((0, .01, .29), (0, -.06, .29), "chest", True),                         # atmen und aufplustern
        "neck": ((0, -.040, .390), (0, -.075, .480), "chest", True),
        "nod": ((0, -.075, .480), (0, -.075, .540), "neck", False),
        "head": ((0, -.075, .480), (0, -.110, .860), "nod", True),
        "jaw": ((0, -.300, .535), (0, -.400, .505), "head", True),
        "lip_lower": ((0, -.420, .505), (0, -.450, .512), "jaw", False),
        "tongue_01": ((0, -.320, .526), (0, -.375, .527), "jaw", False),
        "tongue_02": ((0, -.375, .527), (0, -.424, .522), "tongue_01", False),
        "crest": (tuple(plumage.CREST + [0, 0, -.03]), tuple(plumage.CREST + [0, .04, .04]), "head", False),
        "tail_01": ((0, .150, .212), (0, .330, .164), "hips", False),
        "tail_02": ((0, .330, .164), (0, .560, .100), "tail_01", False),
    }
    for s, x in (("L", 1), ("R", -1)):
        m = lambda v: (x * v[0], v[1], v[2])
        for name, ends in LEG.items():
            parent = {"hind_upper_leg": "hips", "hind_lower_leg": f"hind_upper_leg_{s}", "hind_paw": f"hind_lower_leg_{s}"}[name]
            b[f"{name}_{s}"] = (m(ends[0]), m(ends[1]), parent, True)
        for kind, way in (("front", -1), ("back", 1)):
            root, mid, end = (m((.094, .045 + way * y, .018)) for y in ((.022, .062, .100) if way < 0 else (.022, .045, .070)))
            b[f"toes_{kind}_{s}"] = (root, mid, f"hind_paw_{s}", False)
            b[f"toes_{kind}_tip_{s}"] = (mid, end, f"toes_{kind}_{s}", False)
        b[f"tail_side_{s}"] = (m((.03, .165, .208)), m((.055, .40, .145)), "tail_01", False)
        sh = plumage.SHOULDER
        b[f"wing_{s}"] = (m(sh), m(sh + [.05, 0, 0]), "chest", False)
        for i in range(plumage.RAYS):
            at, frame = plumage.folded(float(i))
            d = frame[:, 0]
            b[f"ray_{i + 1}_{s}"] = (m(at), m(at + .13 * d), f"wing_{s}", False)
            b[f"raytip_{i + 1}_{s}"] = (m(at + .13 * d), m(at + .22 * d), f"ray_{i + 1}_{s}", False)
        fwd = m(e + yaw([0, -.06, 0], shape.EYE_YAW))
        b[f"eye_{s}"] = (m(e), m(e + [0, -.06, 0]), "head", False)
        for part in ("eye_rim", "eyelid_upper", "eyelid_lower"):
            b[f"{part}_{s}"] = (m(e), fwd, "head", False)
    for name, _, _, root, end in lashes.bones():
        b[name] = (tuple(root), tuple(end), "head", False)
    return b


rig.bone_table = _table


def body_weights(co):
    q = shape.mirror(co)
    z, y = co[:, 2], co[:, 1]
    up = z - .35 * (y + .04)                                                              # der Hals liegt schraeg
    head = smoothstep(.435, .515, up)
    neck = smoothstep(.375, .455, up) * (1 - head)
    chest = smoothstep(.215, .330, up) * (1 - head - neck)
    leg = .85 * smoothstep(.045, -.005, shape.d_thigh(q)) * smoothstep(.215, .125, z)
    low = leg * smoothstep(.115, .085, z)
    hips = np.clip(1 - head - neck - chest, 0, 1)
    breath = .75 * smoothstep(.10, .20, z) * smoothstep(.02, .06, np.maximum(shape.d_thigh(q), 0) + .03)
    out = {"head": head, "neck": neck, "ribcage": (chest + hips) * breath, "chest": chest * (1 - breath), "hips": hips * (1 - breath)}
    out = {k: v * (1 - leg) for k, v in out.items()}
    for s, side in (("L", 1), ("R", -1)):
        on = co[:, 0] * side > 0
        out[f"hind_upper_leg_{s}"], out[f"hind_lower_leg_{s}"] = (leg - low) * on, low * on
    names = list(out)
    W = np.stack([out[k] for k in names], 1)
    order = np.argsort(-W, 1)
    np.put_along_axis(W, order[:, 4:], 0, 1)
    W /= np.maximum(W.sum(1, keepdims=True), 1e-9)
    return {k: W[:, i] for i, k in enumerate(names)}
