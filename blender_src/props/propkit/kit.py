"""Bausteine fuer Moebel und Gegenstaende: runde, weiche Formen und schlichte Materialien.

Blender-Achsen: Z oben, Vorderseite nach -Y (in Godot +Z). Einheit Meter. Materialnamen beginnen mit ihrer Art
(wood_, fabric_, plush_, ceramic_, metal_, glass_, plain_). Beim Verbinden wandert die Farbe in die Eckpunkte und es bleibt
ein Material je Art uebrig; game/props/prop_look.gd setzt dafuer die gemeinsamen Godot-Materialien ein.
"""
import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

ROUGH = {"wood": .55, "fabric": .92, "plush": .97, "ceramic": .22, "metal": .28, "glass": .08, "pane": .08, "plain": .6, "leaf": .55, "foliage": .6, "glow": .5}


def srgb(h):
    c = np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)]) / 255
    return tuple(np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)) + (1.,)


def mat(name, color, alpha=1.):
    key = f"{name}_{color}"
    m = bpy.data.materials.get(key)
    if m:
        return m
    m = bpy.data.materials.new(key)
    m.use_nodes = True
    p = m.node_tree.nodes["Principled BSDF"]
    p.inputs["Base Color"].default_value = srgb(color)
    p.inputs["Roughness"].default_value = ROUGH[name.split("_")[0]]
    p.inputs["Metallic"].default_value = .9 if name.startswith("metal") else 0.
    if alpha < 1:
        p.inputs["Alpha"].default_value = alpha
        m.surface_render_method = "BLENDED"
    return m


def _object(bm, material, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1)):
    me = bpy.data.meshes.new("part")
    bm.normal_update()
    bm.to_mesh(me)
    bm.free()
    from mathutils import Euler
    me.transform(Matrix.Translation(loc) @ Euler(np.radians(rot)).to_matrix().to_4x4() @ Matrix.Diagonal((*scale, 1)))
    if Matrix.Diagonal((*scale, 1)).determinant() < 0:
        me.flip_normals()
    for f in me.polygons:
        f.use_smooth = True
    me.materials.append(material)
    ob = bpy.data.objects.new("part", me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def _finish_sheet(bm, thick, material, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1)):
    """Duenne Flaeche mit Dicke versehen, damit sie von beiden Seiten gut aussieht."""
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=thick)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return _object(bm, material, loc, rot, scale)


def box(size, material, loc=(0, 0, 0), r=.02, rot=(0, 0, 0), seg=4):
    """Quader mit runden Kanten."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1)
    for v in bm.verts:
        v.co = Vector(np.array(v.co) * size)
    r = min(r, min(size) * .49)
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=r, segments=seg, profile=.5, affect="EDGES")
    return _object(bm, material, loc, rot)


def pillow(size, material, loc=(0, 0, 0), rot=(0, 0, 0), e=(.45, .35), n=(28, 16)):
    """Kissen: Superellipsoid; e klein = kastiger, 1 = Kugel."""
    f = lambda w, p: np.sign(w) * abs(w) ** p
    bm = bmesh.new()
    rows = []
    for j in range(1, n[1]):
        v = -np.pi / 2 + np.pi * j / n[1]
        rows.append([bm.verts.new((size[0] / 2 * f(np.cos(v), e[0]) * f(np.cos(u), e[1]),
                                   size[1] / 2 * f(np.cos(v), e[0]) * f(np.sin(u), e[1]),
                                   size[2] / 2 * f(np.sin(v), e[0]))) for u in np.linspace(0, 2 * np.pi, n[0], False)])
    _close(bm, rows, (0, 0, -size[2] / 2), (0, 0, size[2] / 2))
    return _object(bm, material, loc, rot)


def ball(size, material, loc=(0, 0, 0), rot=(0, 0, 0), n=(24, 14)):
    size = (size,) * 3 if np.isscalar(size) else size
    return pillow(size, material, loc, rot, (1, 1), n)


def _close(bm, rows, bottom=None, top=None):
    n = len(rows[0])
    for a, b in zip(rows, rows[1:]):
        for i in range(n):
            bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
    if bottom is not None:
        c = bm.verts.new(bottom)
        for i in range(n):
            bm.faces.new((rows[0][(i + 1) % n], rows[0][i], c))
    if top is not None:
        c = bm.verts.new(top)
        for i in range(n):
            bm.faces.new((rows[-1][i], rows[-1][(i + 1) % n], c))


def smooth(points, k=5):
    """Catmull-Rom durch die Punkte."""
    p = np.array(points, float)
    p = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    out = []
    for i in range(1, len(p) - 2):
        for t in np.linspace(0, 1, k, False):
            a, b, c, d = p[i - 1:i + 3]
            out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - a - 3 * c + d) * t ** 3))
    return np.array(out + [p[-2]])


def lathe(profile, material, loc=(0, 0, 0), rot=(0, 0, 0), n=40, k=4, wave=None, scale=(1, 1, 1), ring=False):
    """Drehkoerper aus (Radius, Hoehe), von unten aussen nach oben und innen; wave(winkel, i) aendert den Radius.
    ring = innen offen, das Profil laeuft in sich zurueck."""
    pts = smooth(profile, k) if k > 1 else np.array(profile, float)
    bm = bmesh.new()
    rows = []
    ang = np.linspace(0, 2 * np.pi, n, False)
    for i, (r, z) in enumerate(pts):
        rr = max(r, 1e-4) * (1 + (wave(ang, i / (len(pts) - 1)) if wave else 0 * ang))
        rows.append([bm.verts.new((q * np.cos(a), q * np.sin(a), z)) for q, a in zip(rr, ang)])
    if ring:
        _close(bm, rows + rows[:1])
    else:
        _close(bm, rows, (0, 0, pts[0][1]) if pts[0][0] > 1e-3 else None, (0, 0, pts[-1][1]) if pts[-1][0] > 1e-3 else None)
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=2e-4)
    return _object(bm, material, loc, rot, scale)


def tube(points, radius, material, closed=False, n=12, k=5, loc=(0, 0, 0), rot=(0, 0, 0), flat=1.):
    """Schlauch; radius fest oder je Punkt; flat < 1 = Band."""
    p = np.array(points, float) if k == 1 else (smooth(np.vstack([points, points[:1]]), k)[:-1] if closed else smooth(points, k))
    rad = np.interp(np.linspace(0, 1, len(p)), np.linspace(0, 1, np.size(radius)), np.atleast_1d(radius)) if np.size(radius) > 1 else np.full(len(p), radius)
    bm = bmesh.new()
    rows = []
    side = None
    for i in range(len(p)):
        a, b = p[(i - 1) % len(p)] if closed or i else p[0], p[(i + 1) % len(p)] if closed or i < len(p) - 1 else p[-1]
        d = (b - a) / np.linalg.norm(b - a)
        ref = np.array([0, 0, 1.]) if abs(d[2]) < .9 else np.array([1., 0, 0])
        s = np.cross(d, ref) if side is None or closed else side - d * (side @ d)
        side = s / np.linalg.norm(s)
        up = np.cross(side, d)
        rows.append([bm.verts.new(p[i] + rad[i] * (flat * side * np.cos(q) + up * np.sin(q))) for q in np.linspace(0, 2 * np.pi, n, False)])
    if closed:
        _close(bm, rows + rows[:1])
    else:
        _close(bm, rows, p[0], p[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return _object(bm, material, loc, rot)


def cut(outline, depth, material, loc=(0, 0, 0), rot=(0, 0, 0), bevel=.006, k=4):
    """Ausgestochene Form (Herz, Stern, Fisch) in der XZ-Ebene mit runden Kanten."""
    p = smooth(np.vstack([outline, outline[:1]]), k)[:-1] if k > 1 else np.array(outline)
    cu = bpy.data.curves.new("cut", "CURVE")
    cu.dimensions, cu.fill_mode = "2D", "BOTH"
    s = cu.splines.new("POLY")
    s.points.add(len(p) - 1)
    for q, (x, z) in zip(s.points, p):
        q.co = (x, z, 0, 1)
    s.use_cyclic_u = True
    cu.extrude, cu.bevel_depth, cu.bevel_resolution, cu.offset = max(depth / 2 - bevel, 0), bevel, 2, -bevel
    ob = bpy.data.objects.new("cut", cu)
    bpy.context.scene.collection.objects.link(ob)
    bm = bmesh.new()
    bm.from_mesh(ob.to_mesh())
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-5)
    bmesh.ops.rotate(bm, verts=bm.verts[:], matrix=Matrix.Rotation(np.pi / 2, 3, "X"))
    bpy.data.objects.remove(ob)
    out = _object(bm, material, loc, rot)
    return out


HEART = np.array([(0, -.5), (.28, -.22), (.5, .1), (.42, .4), (.2, .45), (0, .25), (-.2, .45), (-.42, .4), (-.5, .1), (-.28, -.22)])
STAR = np.array([(np.cos(a) * r, np.sin(a) * r) for a, r in zip(np.pi / 2 + np.arange(10) * np.pi / 5, [.5, .27] * 5)])
FISH = np.array([(-.5, 0), (-.3, .2), (0, .27), (.22, .13), (.33, .1), (.5, .25), (.45, 0), (.5, -.25), (.33, -.1), (.22, -.13), (0, -.27), (-.3, -.2)])
BONE = np.array([(-.3, .1), (-.38, .24), (-.52, .16), (-.48, 0), (-.52, -.16), (-.38, -.24), (-.3, -.1), (.3, -.1), (.38, -.24), (.52, -.16), (.48, 0), (.52, .16), (.38, .24), (.3, .1)])
PAW_DOTS = [(-.3, .12, .11), (-.11, .3, .12), (.11, .3, .12), (.3, .12, .11)]


def paw(size, material, loc, rot=(0, 0, 0), depth=.01):
    """Pfotenabdruck als flache Kissen in der XZ-Ebene."""
    base = np.array(loc)
    from mathutils import Euler
    m = np.array(Euler(np.radians(rot)).to_matrix())
    parts = [ball((size * .46, depth, size * .38), material, base + m @ np.array([0, 0, -.12 * size]), rot, (16, 8))]
    for x, z, r in PAW_DOTS:
        parts.append(ball((size * r * 1.7, depth, size * r * 2), material, base + m @ np.array([x, 0, z]) * size, rot, (12, 8)))
    return parts


def join(name, parts):
    """Alles zu einem Objekt; UVs als Wuerfelprojektion, 1 Einheit = 1 Meter."""
    flat = []
    for p in parts:
        flat += p if isinstance(p, list) else [p]
    with bpy.context.temp_override(active_object=flat[0], object=flat[0], selected_objects=flat, selected_editable_objects=flat):
        bpy.ops.object.join()
    ob = flat[0]
    ob.name = ob.data.name = name
    me = ob.data
    uv = me.uv_layers.new(name="UVMap") if not me.uv_layers else me.uv_layers[0]
    for f in me.polygons:
        n = np.abs(f.normal)
        a, b = ((1, 2), (0, 2), (0, 1))[int(np.argmax(n))]
        for li in f.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            uv.data[li].uv = (co[a], co[b])
    _merge_materials(me)
    return ob


def _merge_materials(me):
    old = [(m.name.split("_")[0], m.node_tree.nodes["Principled BSDF"]) for m in me.materials]
    look = [(*p.inputs["Base Color"].default_value[:3], p.inputs["Alpha"].default_value) for _, p in old]
    kinds = sorted({k for k, _ in old})
    loops = np.zeros((len(me.loops), 4), np.float32)
    for f in me.polygons:
        loops[f.loop_start:f.loop_start + f.loop_total] = look[f.material_index]
    index = [kinds.index(old[f.material_index][0]) for f in me.polygons]
    col = me.color_attributes.new("Color", "FLOAT_COLOR", "CORNER")
    col.data.foreach_set("color", loops.ravel())
    me.color_attributes.active_color = col
    me.materials.clear()
    for k in kinds:
        m = bpy.data.materials.new(k)
        m.use_nodes = True
        m.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = ROUGH[k]
        me.materials.append(m)
    me.polygons.foreach_set("material_index", index)
