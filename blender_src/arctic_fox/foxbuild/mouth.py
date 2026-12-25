"""Mund: Lippen-Mesh mit Schlitz auf der Mundlinie, Mundhoehle und Zunge.

Modelliert ist der Mund geschlossen. Der Knochen `jaw` oeffnet ihn: Unterlippe, Kinn und Boden der
Mundhoehle folgen ihm, Oberlippe und Gaumen bleiben am Kopf. Alles in SDF-Koordinaten.
"""
import bmesh
import bpy
import numpy as np
from . import shape
from .mesh import _finish
from .sdf import ellipsoid, gradient, smoothstep

CENTER, RADII = np.array([0, .553]), np.array([.072, .026])   # Bereich des Lippen-Mesh in der Frontansicht (x, z)
CORNER = shape.MOUTH[-1][0]
RINGS = (.28, .55, .80, 1.0)                              # 0 = Rand zum Koerper, 1 = Lippenkante
DEPTH = (0, .003, .008, .018, .036, .062, .095)                            # Reihen der Mundhoehle nach hinten
TONGUE = [(0, -.255, .548), (0, -.312, .551), (0, -.348, .552), (0, -.378, .551), (0, -.408, .549)]


def lip_line(x):
    """Hoehe der Mundlinie."""
    return np.interp(np.abs(x), shape.MOUTH[1:, 0], shape.MOUTH[1:, 1])


def _on_surface(xz):
    """Punkte der Frontansicht von vorn auf die Schnauze werfen."""
    p = np.stack([xz[:, 0], np.full(len(xz), -.50), xz[:, 1]], 1)
    for _ in range(80):
        p[:, 1] += np.clip(shape.fox(p) * .8, -.02, .02)
    return p


def _ordered_loop(edges):
    follow = {}
    for e in edges:
        for a, b in (e.verts, reversed(e.verts)):
            follow.setdefault(a, []).append(b)
    if any(len(v) != 2 for v in follow.values()):
        raise RuntimeError("Mundausschnitt hat keinen einfachen Rand")
    loop = [next(iter(follow))]
    loop.append(follow[loop[0]][0])
    while True:
        n = [v for v in follow[loop[-1]] if v is not loop[-2]][0]
        if n is loop[0]:
            break
        loop.append(n)
    if len(loop) != len(follow):
        raise RuntimeError("Mundausschnitt hat mehrere Raender")
    return loop


def cut(body):
    """Lippen in das Koerper-Mesh einsetzen. Gibt die Lippenkante zurueck: Positionen und Seite (+1 oben, -1 unten)."""
    bm = bmesh.new()
    bm.from_mesh(body.data)
    lip = bm.verts.layers.int.new("lip")
    inside = [f for f in bm.faces if f.calc_center_median().y < -.33 and f.normal.y < -.25
              and np.sum(((np.array(f.calc_center_median())[[0, 2]] - CENTER) / RADII) ** 2) < 1]
    rim = [e for f in inside for e in f.edges if sum(g in inside for g in e.link_faces) == 1]
    loop = _ordered_loop(rim)
    bmesh.ops.delete(bm, geom=inside, context="FACES")
    xz = np.array([(v.co.x, v.co.z) for v in loop])
    if np.sum(xz[:, 0] * np.roll(xz[:, 1], -1) - xz[:, 1] * np.roll(xz[:, 0], -1)) < 0:
        loop, xz = loop[::-1], xz[::-1]                        # gegen den Uhrzeigersinn: rechts, oben, links, unten
    n = 2 * len(loop)
    outer = np.empty((n, 2))
    outer[::2], outer[1::2] = xz, (xz + np.roll(xz, -1, 0)) / 2
    d = (outer - CENTER) / RADII
    right = int(np.argmin(np.abs(np.arctan2(d[:, 1], d[:, 0]))))
    left = int(np.argmin(np.abs(np.arctan2(d[:, 1], -d[:, 0]))))
    side = np.zeros(n, int)
    x = np.empty(n)
    for start, stop, s in ((right, left, 1), (left, right, -1)):
        count = (stop - start) % n
        for k in range(count + 1):
            i = (start + k) % n
            x[i] = CORNER * s * (.35 * np.cos(np.pi * k / count) + .65 * (1 - 2 * k / count))
            side[i] = 0 if k in (0, count) else s
    line = np.stack([x, lip_line(x)], 1)

    grid = np.stack([outer * (1 - t) + line * t for t in (0, *RINGS)])
    for _ in range(60):                                        # entzerren: Rand und Lippenkante bleiben fest
        grid[1:-1] = (grid[:-2] + grid[2:] + np.roll(grid[1:-1], 1, 1) + np.roll(grid[1:-1], -1, 1)) / 4
    rim_co = np.array([v.co for v in loop])
    solid = np.empty((len(grid), n, 3))
    solid[0, ::2], solid[0, 1::2] = rim_co, (rim_co + np.roll(rim_co, -1, 0)) / 2
    for k, flat in enumerate(grid[1:], 1):
        solid[k] = _on_surface(flat)
    for _ in range(40):                                        # dasselbe raeumlich, auf der Oberflaeche gehalten
        solid[1:-1] = (solid[:-2] + solid[2:] + np.roll(solid[1:-1], 1, 1) + np.roll(solid[1:-1], -1, 1)) / 4
        p = solid[1:-1].reshape(-1, 3)
        g = gradient(shape.fox, p)
        p -= np.clip(shape.fox(p)[:, None] * g / np.maximum(np.sum(g * g, 1, keepdims=True), .2), -.01, .01)
        solid[1:-1] = p.reshape(-1, n, 3)
    rows = []
    for t, co in zip(RINGS, solid[1:]):
        row = [bm.verts.new(c) for c in co]
        if t == 1:
            for v, s in zip(row, side):
                v[lip] = int(s)
            edge = co
        rows.append(row)
    for i, v in enumerate(loop):                               # Uebergang: aus jeder Randkante werden zwei
        w, a = loop[(i + 1) % len(loop)], rows[0]
        p, q, r = a[2 * i], a[2 * i + 1], a[(2 * i + 2) % n]
        for tri in ((v, w, q), (v, q, p), (w, r, q)):
            bm.faces.new(tri)
    for a, b in zip(rows[:-1], rows[1:]):
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((a[i], a[j], b[j], b[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.to_mesh(body.data)
    bm.free()
    for p in body.data.polygons:
        p.use_smooth = True
    return edge, side


def build_cavity(edge, side):
    """Mundhoehle: geschlossen liegen Gaumen und Mundboden fast aufeinander. Dazu die Gewichte.

    UV: u laeuft um den Mund (0 = rechter Winkel, oben, links, unten), v von der Lippe in die Tiefe.
    """
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    n = len(edge)
    start = int(np.nonzero(side == 0)[0][np.argmax(edge[side == 0, 0])])
    rows, weight, corner = [], [], {"L": [], "R": []}
    share, corners = jaw_share(edge, side), corner_part(edge)
    for y in DEPTH:
        t = y / DEPTH[-1]
        co = edge.copy()
        co[:, 0] *= 1 - .25 * t
        co[:, 1] = co[:, 1] * (1 - t) + edge[:, 1].min() * t + y
        co[:, 2] += np.where(side > 0, .012, side * .016) * smoothstep(0, .03, y)   # Gaumen hoch, Boden tief
        rows.append([bm.verts.new(c) for c in co])
        weight.append(share * (1 - .5 * (t == 1)))
        for s in corner:
            corner[s].append(corners[s] * (1 - smoothstep(0, .05, y)))
    for r, (a, b) in enumerate(zip(rows[:-1], rows[1:])):
        for i in range(n):
            j = (i + 1) % n
            f = bm.faces.new((a[i], b[i], b[j], a[j]))
            k = (i - start) % n
            v0, v1 = r / (len(DEPTH) - 1), (r + 1) / (len(DEPTH) - 1)
            for l, c in zip(f.loops, ((k, v0), (k, v1), (k + 1, v1), (k + 1, v0))):
                l[uv].uv = (c[0] / n, c[1])
    back = bm.faces.new(rows[-1])
    for l in back.loops:
        l[uv].uv = (.5, 1)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.verts.index_update()
    ob, jaw = _finish(bm, "arctic_fox_mouth"), np.concatenate(weight)
    lip = jaw * np.concatenate([lip_part(edge) * (1 - smoothstep(0, .05, y)) for y in DEPTH])
    corner = {s: np.concatenate(c) for s, c in corner.items()}
    rest = 1 - corner["L"] - corner["R"]
    return ob, {"jaw": (jaw - lip) * rest, "lip_lower": lip * rest, "head": (1 - jaw) * rest,
                "mouth_corner_L": corner["L"], "mouth_corner_R": corner["R"]}


def build_teeth(edge, side):
    """Kleine, runde Milchzaehne: Eckzaehne oben und unten, Schneidezaehne nur oben. Geschlossen unsichtbar."""
    bm = bmesh.new()
    upper = bm.verts.layers.int.new("upper")
    for s in (1, -1):
        at = side == s
        order = np.argsort(edge[at, 0])
        ex, ey = edge[at, 0][order], edge[at, 1][order]
        fang = .0265 if s > 0 else .0185
        teeth = [(x, .0048, .0135 if s > 0 else .0085) for x in (-fang, fang)]
        if s > 0:
            teeth += [(x * fang, .0027, .0040) for x in (-.62, -.37, -.125, .125, .37, .62)]
        for x, r, h in teeth:
            tooth = bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=8, radius=1)["verts"]
            root = np.array([x, np.interp(x, ex, ey) + (.0105 if s > 0 else .0135), lip_line(x) + s * .003])
            for v in tooth:
                down = (1 - v.co.z) / 2                         # 0 = Wurzel, 1 = Spitze
                slim = 1 - .55 * down ** 1.6 if h > .008 else 1.
                v.co = root + np.array([v.co.x * r * slim, v.co.y * r * .8 * slim + .0015 * down, -s * (down * h - .002)])
                v[upper] = int(s > 0)
    ob = _finish(bm, "arctic_fox_teeth")
    up = np.array([d.value for d in ob.data.attributes["upper"].data], float)
    co = np.array([v.co for v in ob.data.vertices])
    jaw = (1 - up) * jaw_share(co, np.full(len(co), -1))        # wie die Unterlippe an derselben Stelle
    return ob, {"head": 1 - jaw, "jaw": jaw}


def build_tongue():
    """Breite, flache Welpenzunge mit runder Spitze und Mittelfurche. UV: u quer, v von hinten nach vorn."""
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    path = np.array(TONGUE)
    along = np.linspace(0, 1, len(path))
    ring, rows = 20, []
    ts = np.concatenate([np.linspace(0, .72, 13), .72 + .28 * np.sin(np.linspace(0, np.pi / 2, 11)[1:])])
    for t in ts:
        c = np.array([np.interp(t, along, path[:, k]) for k in range(3)])
        tip = np.sqrt(max(1 - max((t - .66) / .34, 0) ** 2.4, 0))
        width = max((.0225 + .0065 * smoothstep(0, .6, t)) * tip, 2e-4)
        thick = max((.0082 - .0036 * smoothstep(.3, .95, t)) * tip ** .7, 1e-4)
        row = []
        for a in np.linspace(0, 2 * np.pi, ring, endpoint=False):
            x, z = np.cos(a), np.sin(a)
            top = max(z, 0)
            dz = z * thick - .0024 * np.exp(-(x / .22) ** 2) * top * tip + .0022 * x * x * tip   # Furche, Raender leicht hoch
            row.append(bm.verts.new(c + [x * width, 0, dz]))
        rows.append(row)
    for i in range(len(rows) - 1):
        for j in range(ring):
            k = (j + 1) % ring
            f = bm.faces.new((rows[i][j], rows[i][k], rows[i + 1][k], rows[i + 1][j]))
            for l, (r, q) in zip(f.loops, ((i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j))):
                l[uv].uv = (q / ring, ts[r])
    for row, v in ((rows[0], 0), (rows[-1], 1)):
        for l in bm.faces.new(row).loops:
            l[uv].uv = (.25, v)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return _finish(bm, "arctic_fox_tongue")


def tongue_weights(co):
    """Weicher Uebergang zwischen den Gliedern, damit sich die Zunge rund biegt."""
    y = np.array(TONGUE)[:, 1]
    mid = (y[:-1] + y[1:]) / 2
    pos = np.interp(-co[:, 1], -mid, np.arange(len(mid)))
    return {f"tongue_{i + 1:02d}": np.clip(1 - np.abs(pos - i), 0, 1) for i in range(len(mid))}


def corner_part(co):
    """Mundwinkel: eigene Hilfsknochen ziehen sie beim Hecheln und Gaehnen."""
    d = np.exp(-((np.abs(co[:, 0]) - CORNER) / .017) ** 2 - ((co[:, 2] - lip_line(CORNER)) / .017) ** 2) * .85
    d = d * smoothstep(-.30, -.36, co[:, 1])
    return {"L": d * (co[:, 0] > 0), "R": d * (co[:, 0] < 0)}


def lip_part(co):
    """Mitte der Unterlippe: der Hilfsknochen lip_lower zieht beim Oeffnen die Herzform rund."""
    return np.exp(-(co[:, 0] / .016) ** 2) * smoothstep(.528, .548, co[:, 2])


def jaw_share(co, side):
    """Wie stark ein Punkt dem Kiefer folgt. side trennt die aufeinanderliegenden Lippenkanten."""
    q = shape.mirror(co)
    dz = np.where(side == 0, co[:, 2] - lip_line(q[:, 0]), side * 1.)
    r = np.minimum(q[:, 0] / CORNER, 1)
    low = .25 + .75 * np.sqrt(1 - r ** 2)                      # Unterlippe: offen ein rundes U
    high = .25 * smoothstep(.7, 1, r) * smoothstep(.022, 0, np.where(side == 0, dz, 0))
    soft = .001 + .012 * smoothstep(.040, .056, q[:, 0])       # neben dem Mundwinkel weicher Uebergang
    t = smoothstep(soft, -soft, dz)
    below = high * (1 - t) + low * t
    chin = smoothstep(.052, .008, ellipsoid(q, (0, -.350, .532), (.060, .095, .032)))
    return below * chin
