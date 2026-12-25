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
DEPTH = (0, .006, .020, .050, .095)                            # Reihen der Mundhoehle nach hinten
TONGUE = [(0, -.255, .548), (0, -.342, .552), (0, -.394, .550)]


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
    """Mundhoehle: geschlossen liegen Gaumen und Mundboden fast aufeinander. Dazu die Gewichte."""
    bm = bmesh.new()
    n = len(edge)
    rows, weight = [], []
    for y in DEPTH:
        t = y / DEPTH[-1]
        co = edge.copy()
        co[:, 0] *= 1 - .25 * t
        co[:, 1] = co[:, 1] * (1 - t) + edge[:, 1].min() * t + y
        co[:, 2] += np.where(side > 0, .012, side * .016) * smoothstep(0, .03, y)   # Gaumen hoch, Boden tief
        rows.append([bm.verts.new(c) for c in co])
        weight.append(jaw_share(edge, side) * (1 - .5 * (t == 1)))
    for a, b in zip(rows[:-1], rows[1:]):
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((a[i], b[i], b[j], a[j]))
    bm.faces.new(rows[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.verts.index_update()
    ob, jaw = _finish(bm, "arctic_fox_mouth"), np.concatenate(weight)
    lip = jaw * np.concatenate([lip_part(edge) * (1 - smoothstep(0, .05, y)) for y in DEPTH])
    return ob, {"jaw": jaw - lip, "lip_lower": lip, "head": 1 - jaw}


def build_tongue():
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=20, v_segments=14, radius=1)
    a, b = np.array(TONGUE[0]), np.array(TONGUE[-1])
    for v in bm.verts:
        x, z, y = v.co                                         # Pole vorn und hinten
        width = .027 * (1 - .10 * y)
        groove = .0022 * np.exp(-(x / .22) ** 2) if z > 0 else 0
        v.co = (a + b) / 2 + np.array([x * width, -y * .0695, z * .0075 - groove + .002 * y])
    return _finish(bm, "arctic_fox_tongue")


def tongue_weights(co):
    tip = smoothstep(-.328, -.362, co[:, 1])
    return {"tongue_01": 1 - tip, "tongue_02": tip}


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
    chin = smoothstep(.040, .008, ellipsoid(q, (0, -.360, .535), (.058, .078, .030)))
    return below * chin
