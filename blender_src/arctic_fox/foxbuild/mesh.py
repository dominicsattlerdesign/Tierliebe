"""Erzeugt die Meshes: Fellkoerper (aus der SDF), Augen, Lider, Glanzpunkte, Nase."""
import bpy
import bmesh
import numpy as np
from . import shape
from .sdf import gradient, normalize, smoothstep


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


def project(me, rounds, relax=.5, seam=False):
    """Vertices auf die SDF-Oberflaeche ziehen, dazwischen tangential glaetten.

    seam: Vertices auf x = 0 bleiben auf der Mittelebene (fuer das halbe Mesh).
    """
    co = get_co(me)
    ed = np.empty(len(me.edges) * 2, int)
    me.edges.foreach_get("vertices", ed)
    ed = ed.reshape(-1, 2)
    deg = np.bincount(ed.ravel(), minlength=len(co))[:, None]
    mid = np.abs(co[:, 0]) < 1e-6 if seam else np.zeros(len(co), bool)
    for i in range(rounds + 10):
        co[mid, 0] = 0
        if i < rounds and relax:
            avg = np.stack([np.bincount(ed[:, 0], co[ed[:, 1], k], len(co)) + np.bincount(ed[:, 1], co[ed[:, 0], k], len(co))
                            for k in range(3)], 1) / deg
            co += relax * (avg - co)
        g = gradient(shape.fox, co)
        step = shape.fox(co)[:, None] * g / np.maximum(np.sum(g * g, 1, keepdims=True), .2)
        co -= np.clip(step, -.02, .02)
    co[mid, 0] = 0
    set_co(me, co)


def _close_ambiguous(ins):
    """Diagonal belegte Gitterflaechen und Zellen auffuellen; sie wuerden nicht-manifolde Kanten erzeugen."""
    for _ in range(20):
        add = np.zeros_like(ins)
        for ax in range(3):
            g, a = np.moveaxis(ins, ax, 0), np.moveaxis(add, ax, 0)
            p, q, r, t = g[:, :-1, :-1], g[:, 1:, 1:], g[:, 1:, :-1], g[:, :-1, 1:]
            bad = (p & q & ~r & ~t) | (~p & ~q & r & t)
            for i, j in np.ndindex(2, 2):
                a[:, i:g.shape[1] - 1 + i, j:g.shape[2] - 1 + j] |= bad
        n = ins.shape
        part = lambda m, o: m[o[0]:n[0] - 1 + o[0], o[1]:n[1] - 1 + o[1], o[2]:n[2] - 1 + o[2]]
        corners = list(np.ndindex(2, 2, 2))
        total = sum(part(ins, o).astype(int) for o in corners)
        for o in corners[:4]:
            opp = tuple(1 - k for k in o)
            both, none = part(ins, o) & part(ins, opp), ~part(ins, o) & ~part(ins, opp)
            bad = (both & (total == 2)) | (none & (total == 6))
            for c in corners:
                part(add, c)[...] |= bad
        if not (add & ~ins).any():
            break
        ins = ins | add
    return ins


def _surface_nets(voxel):
    """Rechte Haelfte (x >= 0) der SDF-Isoflaeche als Quad-Mesh, ein Vertex je geschnittener Zelle.

    Das Gitter liegt so, dass die mittleren Zellen genau auf x = 0 sitzen: Der Rand ist ohne Schnitt gerade.
    """
    lo, hi = (np.array(b) for b in shape.BOUNDS)
    lo[0] = -1.5 * voxel
    n = np.ceil((hi - lo) / voxel).astype(int) + 1
    axes = [lo[a] + voxel * np.arange(n[a]) for a in range(3)]
    grid = np.stack(np.meshgrid(*axes, indexing="ij"), -1).reshape(-1, 3)
    val = np.concatenate([shape.fox(c) for c in np.array_split(grid, 24)]).reshape(n)
    ins = _close_ambiguous(val < 0)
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
    faces = np.concatenate(faces)
    faces = faces[verts[faces][:, :, 0].min(1) > -voxel * .5]
    me.from_pydata(verts.tolist(), [], faces.tolist())
    ob = _link("arctic_fox_body", me)
    activate(ob)
    return ob


def _quad_half(voxel, target_faces):
    """Halbes Voxel-Mesh auf die SDF ziehen und gleichmaessig in Quads neu vernetzen.

    Gibt None zurueck, wenn die Haelfte nicht sauber genug fuer QuadriFlow ist.
    """
    ob = _surface_nets(voxel)
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.to_mesh(ob.data)
    bm.free()
    project(ob.data, 4, .5, seam=True)
    bm = bmesh.new()
    bm.from_mesh(ob.data)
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
    # Flaechen, die ganz in der Spiegelebene liegen, laegen nach dem Spiegeln doppelt
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if all(v.co.x == 0 for v in f.verts)], context="FACES")
    bmesh.ops.mirror(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], axis="X", merge_dist=1e-4)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    clean = all(e.is_manifold for e in bm.edges) and all(len(f.verts) == 4 for f in bm.faces)
    bm.to_mesh(ob.data)
    bm.free()
    return clean


def _count_folds(me):
    bm = bmesh.new()
    bm.from_mesh(me)
    n = sum(len(e.link_faces) == 2 and e.link_faces[0].normal.dot(e.link_faces[1].normal) < -.5 for e in bm.edges)
    bm.free()
    return n


def build_body(target_faces):
    """Symmetrisches, geschlossenes Quad-Mesh. QuadriFlow ist empfindlich, daher mehrere Voxelgroessen."""
    for voxel in (.0080, .0075, .0085, .0090, .0070):
        ob = _quad_half(voxel, target_faces)
        if ob and _mirror_half(ob):
            project(ob.data, 6, .4)
            folds = _count_folds(ob.data)
            if folds == 0:
                break
            print(f"{folds} gefaltete Kanten")
        print(f"Voxelgroesse {voxel}: kein sauberes Quad-Mesh, naechster Versuch")
        if ob:
            bpy.data.objects.remove(ob)
    else:
        raise RuntimeError("Kein sauberes Quad-Mesh moeglich - Form in shape.py pruefen.")
    ob.name = ob.data.name = "arctic_fox_body"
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
        for ax, az, rad in ((-13, 20, .0170), (15, -19, .0075)):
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


def build_eye_rim():
    """Glatter, dunkler Lidrand: Rohr auf der Kante zwischen Augenhoehle und Kopf, oben kraeftiger."""
    bm = bmesh.new()
    count, ring = 72, 8
    ts = np.linspace(0, 2 * np.pi, count, endpoint=False)
    for side in (1, -1):
        c = shape.EYE_C * [side, 1, 1]
        a = yaw([0, -1, 0], side * shape.EYE_YAW)
        w = np.array([0, 0, 1.])
        u = np.cross(w, a) * -side                                      # t=0 zeigt zum aeusseren Augenwinkel
        around = np.cos(ts)[:, None] * u + np.sin(ts)[:, None] * w
        at = lambda th: c + (shape.SOCKET_R + .0050) * (np.cos(th)[:, None] * a + np.sin(th)[:, None] * around)
        lo, hi = np.full(count, np.radians(15)), np.full(count, np.radians(115))
        for _ in range(30):
            mid = (lo + hi) / 2
            out = shape.fox(at(mid)) > 0
            lo, hi = np.where(out, mid, lo), np.where(out, hi, mid)
        f = np.fft.rfft((lo + hi) / 2)
        f[10:] = 0                                                       # Kurve glaetten
        th = np.fft.irfft(f, count)
        pts = at(th)
        rad = .0008 + .0042 * smoothstep(-.1, 1., np.sin(ts) * .75 + np.cos(ts) * .65)   # Wimpernstrich nur oben aussen
        n = normalize(pts - c)
        tan = normalize(np.roll(pts, -1, 0) - np.roll(pts, 1, 0))
        b = np.cross(tan, n)
        rows = [[bm.verts.new(pts[i] + rad[i] * (np.cos(p) * n[i] + np.sin(p) * b[i]))
                 for p in np.linspace(0, 2 * np.pi, ring, endpoint=False)] for i in range(count)]
        for i in range(count):
            for j in range(ring):
                bm.faces.new((rows[i][j], rows[(i + 1) % count][j], rows[(i + 1) % count][(j + 1) % ring], rows[i][(j + 1) % ring]))
    return _finish(bm, "arctic_fox_eye_rim")


def join(objects):
    """Objekte in das erste zusammenfuehren (Materialien und Gewichte bleiben erhalten)."""
    bpy.ops.object.select_all(action="DESELECT")
    for ob in objects:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.join()
    return objects[0]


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
