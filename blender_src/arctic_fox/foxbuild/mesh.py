"""Erzeugt die Meshes: Fellkoerper (aus der SDF), Augen, Lider, Glanzpunkte, Nase."""
import bpy
import bmesh
import numpy as np
from . import shape
from .sdf import gradient, normalize


def _link(name, me):
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    return ob


def activate(ob):
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob


def get_co(me):
    a = np.empty(len(me.vertices) * 3)
    me.vertices.foreach_get("co", a)
    return a.reshape(-1, 3)


def set_co(me, co):
    me.vertices.foreach_set("co", co.ravel())
    me.update()


def project(me, rounds, relax=.5):
    """Vertices auf die SDF-Oberflaeche ziehen, dazwischen tangential glaetten."""
    co = get_co(me)
    ed = np.empty(len(me.edges) * 2, int)
    me.edges.foreach_get("vertices", ed)
    ed = ed.reshape(-1, 2)
    deg = np.bincount(ed.ravel(), minlength=len(co))[:, None]
    for i in range(rounds + 10):
        if i < rounds and relax:
            avg = np.stack([np.bincount(ed[:, 0], co[ed[:, 1], k], len(co)) + np.bincount(ed[:, 1], co[ed[:, 0], k], len(co))
                            for k in range(3)], 1) / deg
            co += relax * (avg - co)
        g = gradient(shape.fox, co)
        step = shape.fox(co)[:, None] * g / np.maximum(np.sum(g * g, 1, keepdims=True), .2)
        co -= np.clip(step, -.02, .02)
    set_co(me, co)


def _surface_nets(voxel):
    """Isoflaeche der SDF als Quad-Mesh (ein Vertex je geschnittener Zelle)."""
    lo, hi = (np.array(b) for b in shape.BOUNDS)
    n = np.ceil((hi - lo) / voxel).astype(int) + 1
    axes = [lo[a] + voxel * np.arange(n[a]) for a in range(3)]
    grid = np.stack(np.meshgrid(*axes, indexing="ij"), -1).reshape(-1, 3)
    val = np.concatenate([shape.fox(c) for c in np.array_split(grid, 24)]).reshape(n)
    ins = val < 0
    count = sum(ins[a:n[0] - 1 + a, b:n[1] - 1 + b, c:n[2] - 1 + c].astype(int) for a, b, c in np.ndindex(2, 2, 2))
    cut = (count > 0) & (count < 8)
    index = np.full(cut.shape, -1)
    index[cut] = np.arange(cut.sum())
    verts = lo + voxel * (np.argwhere(cut) + .5)
    faces = []
    for ax in range(3):
        u, v = (ax + 1) % 3, (ax + 2) % 3
        e = np.argwhere(np.diff(ins.astype(int), axis=ax) != 0)          # Gitterkanten mit Vorzeichenwechsel
        e = e[(e[:, u] > 0) & (e[:, v] > 0) & (e[:, u] < n[u] - 1) & (e[:, v] < n[v] - 1)]
        ring = []
        for du, dv in ((0, 0), (1, 0), (1, 1), (0, 1)):
            c = e.copy()
            c[:, u] -= du
            c[:, v] -= dv
            ring.append(index[c[:, 0], c[:, 1], c[:, 2]])
        faces.append(np.stack(ring, 1))
    me = bpy.data.meshes.new("arctic_fox_body")
    me.from_pydata(verts.tolist(), [], np.concatenate(faces).tolist())
    ob = _link("arctic_fox_body", me)
    activate(ob)
    return ob


def _quad_half(voxel, target_faces):
    """Voxel-Mesh auf die SDF ziehen, bei x=0 halbieren und die Haelfte in Quads neu vernetzen.

    Gibt None zurueck, wenn die Haelfte nicht sauber genug fuer QuadriFlow ist.
    """
    ob = _surface_nets(voxel)
    project(ob.data, 4, .5)
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, 0), plane_no=(1, 0, 0),
                           clear_inner=True, dist=1e-3)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=voxel * .12)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(ob.data)
    bm.free()
    try:
        res = bpy.ops.object.quadriflow_remesh(use_mesh_symmetry=False, use_preserve_boundary=True, mode="FACES",
                                               target_faces=target_faces // 2, seed=3)
    except RuntimeError:
        res = {"CANCELLED"}
    if res == {"FINISHED"}:
        return ob
    bpy.data.objects.remove(ob)
    return None


def _mirror_half(ob):
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    for e in bm.edges:
        if e.is_boundary:
            for v in e.verts:
                v.co.x = 0
    bmesh.ops.mirror(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], axis="X", merge_dist=1e-4)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    clean = all(e.is_manifold for e in bm.edges) and all(len(f.verts) == 4 for f in bm.faces)
    bm.to_mesh(ob.data)
    bm.free()
    return clean


def build_body(target_faces):
    """Symmetrisches, geschlossenes Quad-Mesh. QuadriFlow ist empfindlich, daher mehrere Voxelgroessen."""
    for voxel in (.0075, .0070, .0080, .0085, .0090):
        ob = _quad_half(voxel, target_faces)
        if ob and _mirror_half(ob):
            break
        print(f"Voxelgroesse {voxel}: kein sauberes Quad-Mesh, naechster Versuch")
        if ob:
            bpy.data.objects.remove(ob)
    else:
        raise RuntimeError("Kein sauberes Quad-Mesh moeglich - Form in shape.py pruefen.")
    ob.name = ob.data.name = "arctic_fox_body"
    project(ob.data, 6, .4)
    for p in ob.data.polygons:
        p.use_smooth = True
    return ob


def smooth_normals(co):
    return normalize(gradient(shape.fox, co))


def _finish(bm, name):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True
    return _link(name, me)


def yaw(d, deg):
    """Richtung um die Hochachse drehen; positiv = nach +X."""
    a = np.radians(deg)
    return np.array([d[0] * np.cos(a) - d[1] * np.sin(a), d[0] * np.sin(a) + d[1] * np.cos(a), d[2]])


def build_eye(side, name):
    """Augapfel, polare UV von vorn: Mitte der Textur = Blickrichtung."""
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=32, v_segments=20, radius=1)
    c = shape.EYE_C * [side, 1, 1]
    uv = bm.loops.layers.uv.new("UVMap")
    dirs = {v: (v.co.x, -v.co.z, v.co.y) for v in bm.verts}         # Pol zeigt nach vorn (-Y)
    for f in bm.faces:
        for l in f.loops:
            x, y, z = dirs[l.vert]
            a = np.arccos(np.clip(-y, -1, 1)) / np.pi * .5
            h = max(np.hypot(x, z), 1e-6)
            l[uv].uv = (.5 + x / h * a, .5 + z / h * a)
    for v, d in dirs.items():
        d = yaw(np.array(d), side * shape.GAZE_YAW)
        v.co = c + np.array(d) * shape.EYE_R
    return _finish(bm, name)


def build_lid(side, upper, name):
    """Lidschale in geschlossener Stellung; die Ruhepose dreht sie auf (siehe rig.py)."""
    bm = bmesh.new()
    c = shape.EYE_C * [side, 1, 1]
    r = shape.EYE_R + .0022
    nu, nv = 24, 10
    a0, a1 = (-16, 118) if upper else (-14, -118)              # Winkel um die Augen-Querachse, Start = Lidkante
    uv = bm.loops.layers.uv.new("UVMap")
    rows = []
    for j in range(nv + 1):
        t = j / nv
        a = np.radians(a0 + (a1 - a0) * t ** 1.35)       # schmale Reihen an der Lidkante
        rows.append([bm.verts.new(c + r * yaw([np.cos(b), -np.sin(b) * np.cos(a), np.sin(b) * np.sin(a)], side * shape.EYE_YAW))
                     for b in np.linspace(np.radians(4), np.radians(176), nu + 1)])
    for j in range(nv):
        for i in range(nu):
            f = bm.faces.new((rows[j][i], rows[j][i + 1], rows[j + 1][i + 1], rows[j + 1][i]))
            for l, (ii, jj) in zip(f.loops, ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))):
                v = jj / nv
                l[uv].uv = (ii / nu, v)                               # v=0 ist die Lidkante
    ob = _finish(bm, name)
    # Normalen sicher nach aussen
    co = get_co(ob.data) - c
    n = np.array([p.normal[:] for p in ob.data.polygons])
    m = np.array([p.center[:] for p in ob.data.polygons]) - c
    if np.sum(n * m) < 0:
        ob.data.flip_normals()
    return ob


def build_glints():
    """Feste Glanzpunkte: auf beiden Augen gleiche Lichtseite, drehen nicht mit dem Augapfel."""
    bm = bmesh.new()
    for side in (1, -1):
        c = shape.EYE_C * [side, 1, 1]
        for ax, az, rad in ((-20, 24, .0185), (21, -20, .0085), (-4, 33, .0055)):
            d = normalize(np.array([np.sin(np.radians(ax)), -np.cos(np.radians(ax)) * np.cos(np.radians(az)), np.sin(np.radians(az))]))
            u = normalize(np.cross(d, [0, 0, 1.]))
            w = np.cross(u, d)
            pts = [bm.verts.new(c + (shape.EYE_R + .0010) * normalize(d + (u * np.cos(t) + w * np.sin(t) * 1.12) * rad / shape.EYE_R))
                   for t in np.linspace(0, 2 * np.pi, 20, endpoint=False)]
            mid = bm.verts.new(c + (shape.EYE_R + .0014) * d)
            for i in range(20):
                f = bm.faces.new((mid, pts[i], pts[(i + 1) % 20]))
                f.normal_update()
                if np.dot(f.normal, d) < 0:
                    f.normal_flip()
    me = bpy.data.meshes.new("arctic_fox_eye_glints")
    bm.to_mesh(me)
    bm.free()
    return _link("arctic_fox_eye_glints", me)


def build_nose():
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=32, v_segments=20, radius=1)
    for v in bm.verts:
        x, y, z = v.co
        w = 1.0 + .30 * z - .10 * z * z                                   # oben breit, unten schmal
        dent = sum(np.exp(-(((x - s * .42) / .20) ** 2 + ((z + .12) / .20) ** 2)) for s in (1, -1)) if y < 0 else 0
        slot = np.exp(-(x / .07) ** 2) * (1 if z < .1 and y < 0 else 0)
        k = 1 - .32 * dent - .10 * slot
        v.co = shape.NOSE_C + np.array([x * w * .034, y * k * .024, z * .0235 + abs(x) ** 2 * .004])
    return _finish(bm, "arctic_fox_nose")
