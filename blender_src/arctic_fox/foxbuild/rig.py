"""Skelett, Gewichte und Ruhepose. Knochennamen sind Godot-tauglich (_L/_R, keine Punkte)."""
import bpy
import numpy as np
from mathutils import Matrix, Vector
from . import lashes, mouth, shape
from .mesh import activate, get_co, yaw
from .sdf import smoothstep

LID_OPEN = {"upper": 84.0, "lower": 84.0}   # Grad, um die die Lider in Ruhe geoeffnet sind


def bone_table():
    e, n = shape.EYE_C, shape.TAIL
    ea, eb = shape.EAR_A, shape.EAR_B
    em = (ea + eb) / 2
    # Name: (Kopf, Ende, Elternknochen, verformt Fell)
    b = {
        "root": ((0, 0, 0), (0, .12, 0), None, False),
        "hips": ((0, .20, .30), (0, .10, .315), "root", True),
        "spine": ((0, .10, .315), (0, .01, .33), "hips", True),
        "chest": ((0, .01, .33), (0, -.055, .40), "spine", True),
        "ribcage": ((0, .02, .30), (0, -.05, .30), "chest", True),      # Endknochen: atmen per Skalierung
        "neck": ((0, -.055, .40), (0, -.10, .52), "chest", True),
        "nod": ((0, -.10, .52), (0, -.10, .58), "neck", False),          # Kopfbewegung der Gesten, addiert sich zur Haltung
        "head": ((0, -.10, .52), (0, -.12, .86), "nod", True),
        "jaw": ((0, -.205, .555), (0, -.39, .530), "head", True),
        "nose": (tuple(shape.NOSE_C + [0, .03, 0]), tuple(shape.NOSE_C + [0, -.02, 0]), "head", False),
    }
    t = mouth.TONGUE
    b["lip_lower"] = ((0, -.400, .550), (0, -.430, .550), "jaw", True)
    for i in range(len(t) - 1):
        b[f"tongue_{i + 1:02d}"] = (t[i], t[i + 1], f"tongue_{i:02d}" if i else "jaw", False)
    for i in range(len(n) - 1):
        b[f"tail_{i + 1:02d}"] = (n[i], n[i + 1], f"tail_{i:02d}" if i else "hips", True)
    for s, x in (("L", 1), ("R", -1)):
        m = lambda v: (x * v[0], v[1], v[2])
        b[f"ear_01_{s}"] = (m(ea), m(em), "head", True)
        b[f"ear_02_{s}"] = (m(em), m(eb), f"ear_01_{s}", True)
        b[f"mouth_corner_{s}"] = (m((.047, -.385, .562)), m((.047, -.415, .562)), "head", True)
        fwd = m(e + yaw([0, -.06, 0], shape.EYE_YAW))
        b[f"eye_{s}"] = (m(e), m(e + [0, -.06, 0]), "head", False)
        b[f"eye_rim_{s}"] = (m(e), fwd, "head", False)
        b[f"eyelid_upper_{s}"] = (m(e), fwd, "head", False)
        b[f"eyelid_lower_{s}"] = (m(e), fwd, "head", False)
        b[f"front_upper_leg_{s}"] = (m((.088, -.020, .285)), m((.090, -.035, .165)), "chest", True)
        b[f"front_lower_leg_{s}"] = (m((.090, -.035, .165)), m((.092, -.055, .060)), f"front_upper_leg_{s}", True)
        b[f"front_paw_{s}"] = (m((.092, -.055, .060)), m((.093, -.145, .030)), f"front_lower_leg_{s}", True)
        b[f"hind_upper_leg_{s}"] = (m((.108, .185, .270)), m((.112, .165, .160)), "hips", True)
        b[f"hind_lower_leg_{s}"] = (m((.112, .165, .160)), m((.108, .228, .070)), f"hind_upper_leg_{s}", True)
        b[f"hind_paw_{s}"] = (m((.108, .228, .070)), m((.110, .120, .030)), f"hind_lower_leg_{s}", True)
    for name, _, _, root, end in lashes.bones():
        b[name] = (tuple(root), tuple(end), "head", False)
    return b


def build_armature():
    arm = bpy.data.armatures.new("fox_skeleton")
    ob = bpy.data.objects.new("fox_rig", arm)
    bpy.context.collection.objects.link(ob)
    activate(ob)
    bpy.ops.object.mode_set(mode="EDIT")
    for name, (h, t, parent, deform) in bone_table().items():
        eb = arm.edit_bones.new(name)
        h, t = (tuple(v) for v in shape.proportions([h, t]))
        eb.head, eb.tail = h, t
        # Lokale X-Achse = Fuchs-Querachse: positive X-Drehung ist bei allen Gelenken dieselbe Bewegung
        y = (Vector(t) - Vector(h)).normalized()
        eb.align_roll(Vector((1, 0, 0)).cross(y))
        eb.use_deform = deform
        if parent:
            eb.parent = arm.edit_bones[parent]
            eb.use_connect = (Vector(h) - eb.parent.tail).length < 1e-5
    bpy.ops.object.mode_set(mode="OBJECT")
    return ob


def bind_body(body, rig, co):
    """co: Vertices vor shape.proportions (die Masken rechnen in SDF-Koordinaten).

    Automatische Bone-Heat-Gewichte, danach gezielte Korrekturen; max. 4 Einfluesse."""
    activate(body)
    rig.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.parent_set(type="ARMATURE_AUTO")
    names = [g.name for g in body.vertex_groups]
    W = np.zeros((len(co), len(names)))
    for v in body.data.vertices:
        for g in v.groups:
            W[v.index, g.group] = g.weight
    empty = int((W.sum(1) < 1e-4).sum())
    ix = {k: i for i, k in enumerate(names)}
    q = shape.mirror(co)
    # Kopf bleibt formstabil: Hals/Brust/Beine duerfen Gesicht und Backenfell nicht mitziehen
    face = smoothstep(.030, .0, shape.d_head(q)) * smoothstep(.455, .53, co[:, 2])
    keep = [ix["head"], ix["jaw"]] + [i for k, i in ix.items() if k.startswith("ear")]
    for i in range(len(names)):
        if i not in keep:
            moved = W[:, i] * face
            W[:, i] -= moved
            W[:, ix["head"]] += moved
    # Ohren: nur das Ohr selbst, nicht Stirn oder Augenhoehle
    in_ear = smoothstep(.005, .060, shape.ear_local(q)[:, 2]) * smoothstep(.040, .010, shape.d_ear(q))
    for k, i in ix.items():
        if k.startswith("ear"):
            moved = W[:, i] * (1 - in_ear)
            W[:, i] -= moved
            W[:, ix["head"]] += moved
    # Brustkorb: Teil der Rumpfgewichte auf den Atemknochen, Beine und Hals bleiben ruhig
    q_leg = np.minimum(shape.d_leg_front(q), shape.d_leg_hind(q))
    breath = .8 * smoothstep(.0, .05, q_leg) * smoothstep(.12, .20, co[:, 2]) * smoothstep(.47, .38, co[:, 2]) \
        * smoothstep(.27, .12, co[:, 1])
    W[:, ix["ribcage"]] = 0
    for k in ("hips", "spine", "chest"):
        moved = W[:, ix[k]] * breath
        W[:, ix[k]] -= moved
        W[:, ix["ribcage"]] += moved
    # Kiefer: nur Kinn und Unterlippe
    lip = np.empty(len(co), int)
    body.data.attributes["lip"].data.foreach_get("value", lip)
    chin = mouth.jaw_share(co, lip)
    for k in ("jaw", "lip_lower", "mouth_corner_L", "mouth_corner_R"):
        W[:, ix["head"]] += W[:, ix[k]]
        W[:, ix[k]] = 0
    W = W * (1 - chin[:, None])
    total = np.maximum(W.sum(1) + chin, 1e-6)
    lower_lip = chin * mouth.lip_part(co)
    W[:, ix["lip_lower"]] = lower_lip * total
    W[:, ix["jaw"]] = (chin - lower_lip) * total
    for s, w in mouth.corner_part(co).items():
        total = np.maximum(W.sum(1), 1e-6)
        W *= 1 - w[:, None]
        W[:, ix[f"mouth_corner_{s}"]] = w * total
    # auf 4 Einfluesse begrenzen, normalisieren
    order = np.argsort(-W, 1)
    np.put_along_axis(W, order[:, 4:], 0, 1)
    W /= np.maximum(W.sum(1, keepdims=True), 1e-9)
    for g in list(body.vertex_groups):
        body.vertex_groups.remove(g)
    for i, k in enumerate(names):
        g = body.vertex_groups.new(name=k)
        for v in np.nonzero(W[:, i] > 1e-4)[0]:
            g.add([int(v)], float(W[v, i]), "REPLACE")
    return empty


def bind_weights(ob, rig, weights):
    """weights: Knochen -> Gewicht je Vertex. Ohne rig nur Gruppen anlegen."""
    for bone, w in weights.items():
        g = ob.vertex_groups.new(name=bone)
        for i in np.nonzero(w > 1e-4)[0]:
            g.add([int(i)], float(w[i]), "REPLACE")
    if rig:
        ob.parent = rig
        ob.modifiers.new("Armature", "ARMATURE").object = rig


def bind_rigid(ob, rig, bone):
    g = ob.vertex_groups.new(name=bone)
    g.add(range(len(ob.data.vertices)), 1.0, "REPLACE")
    ob.parent = rig
    ob.modifiers.new("Armature", "ARMATURE").object = rig


def open_lid(ob, side, upper):
    """Lid in die offene Ruhestellung drehen (Mesh-Ruhepose = offen)."""
    c = Vector(shape.EYE_C * [side, 1, 1])
    ang = np.radians(LID_OPEN["upper"] if upper else -LID_OPEN["lower"])
    ob.data.transform(Matrix.Translation(c) @ Matrix.Rotation(-ang, 4, Vector(yaw([1, 0, 0], side * shape.EYE_YAW))) @ Matrix.Translation(-c))


def add_shape_keys(body, co):
    """co: Vertices vor shape.proportions."""
    body.shape_key_add(name="Basis")
    for name, d in shape.shape_keys(co).items():
        k = body.shape_key_add(name=name)
        k.data.foreach_set("co", shape.proportions(co + d).ravel())
        k.value = 0
