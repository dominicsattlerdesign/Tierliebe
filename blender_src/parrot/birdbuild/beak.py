"""Schnabel, Rachen, Zunge und Fuesse: alles, was hart oder kahl ist. Form aus Ringen entlang einer Kurve."""
import bmesh
import numpy as np
from . import shape
from .mesh import _finish, get_co
from .sdf import normalize, smoothstep

RING = 20


def _done(bm, name):
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    return _finish(bm, name)


def _tube(bm, pts, wide, high, uv=None, flat=0., side=np.array([1., 0, 0])):
    """Ringe laengs pts; wide = quer, high = in der Ebene der Kurve. flat drueckt die Unterseite flach."""
    pts = np.asarray(pts, float)
    tan = normalize(np.gradient(pts, axis=0))
    rows = []
    for c, t, w, h in zip(pts, tan, wide, high):
        up = normalize(np.cross(t, side))
        a = np.linspace(0, 2 * np.pi, RING, endpoint=False)
        z = np.sin(a) * h
        z = np.where(z < 0, z * (1 - flat), z)
        rows.append([bm.verts.new(c + side * x + up * y) for x, y in zip(np.cos(a) * w, z)])
    n = len(rows)
    for i in range(n - 1):
        for j in range(RING):
            k = (j + 1) % RING
            f = bm.faces.new((rows[i][j], rows[i][k], rows[i + 1][k], rows[i + 1][j]))
            if uv:
                for l, (r, c) in zip(f.loops, ((i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j))):
                    l[uv].uv = (c / RING, r / (n - 1))
    for row, v in ((rows[0], 0.), (rows[-1], 1.)):
        f = bm.faces.new(row)
        if uv:
            for l in f.loops:
                l[uv].uv = (.25, v)
    return rows


def _bezier(a, b, c, d, n):
    t = np.linspace(0, 1, n)[:, None]
    a, b, c, d = (np.array(v, float) for v in (a, b, c, d))
    return (1 - t) ** 3 * a + 3 * t * (1 - t) ** 2 * b + 3 * t * t * (1 - t) * c + t ** 3 * d


def _round(t, start, power=2.2):
    """1, ab start rund auf 0."""
    return np.sqrt(np.maximum(1 - np.clip((t - start) / (1 - start), 0, 1) ** power, 0)) + 1e-3


def upper():
    """Kraeftiger, kurzer Hakenschnabel mit runder Spitze."""
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    n = 26
    t = np.linspace(0, 1, n)
    pts = _bezier((0, -.335, .588), (0, -.455, .612), (0, -.515, .565), (0, -.462, .487), n)
    slim = 1 - .62 * t ** 1.5
    _tube(bm, pts, .078 * slim * _round(t, .86), .068 * (1 - .50 * t ** 1.2) * _round(t, .84), uv, flat=.12)
    ob = _done(bm, "parrot_beak")
    return ob, {"head": np.ones(len(ob.data.vertices))}


def lower():
    """Unterschnabel: eine kleine Schaufel, die geschlossen unter dem Haken verschwindet."""
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    n = 18
    t = np.linspace(0, 1, n)
    pts = _bezier((0, -.315, .533), (0, -.375, .514), (0, -.418, .512), (0, -.448, .530), n)
    _tube(bm, pts, .058 * (1 - .40 * t ** 1.6) * _round(t, .72), .026 * _round(t, .70), uv, flat=-.10)
    ob = _done(bm, "parrot_beak_lower")
    tip = smoothstep(-.40, -.44, get_co(ob.data)[:, 1])
    return ob, {"jaw": 1 - .5 * tip, "lip_lower": .5 * tip}


def throat():
    """Dunkler Rachen: liegt hinter den Schnaebeln und wird erst beim Oeffnen sichtbar."""
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=20, v_segments=14, radius=1)
    for v in bm.verts:
        v.co = np.array([0, -.352, .542]) + np.array(v.co) * [.050, .056, .030]
    ob = _done(bm, "parrot_throat")
    return ob, {"head": np.ones(len(ob.data.vertices))}


def tongue():
    bm = bmesh.new()
    n = 10
    t = np.linspace(0, 1, n)
    pts = _bezier((0, -.330, .526), (0, -.360, .528), (0, -.395, .524), (0, -.424, .522), n)
    _tube(bm, pts, .021 * _round(t, .5), .011 * _round(t, .5))
    ob = _done(bm, "parrot_tongue")
    tip = smoothstep(-.355, -.40, get_co(ob.data)[:, 1])
    return ob, {"tongue_01": 1 - tip, "tongue_02": tip}


ANKLE = np.array([.094, .045, .052])
TOES = [("front", -16, .100), ("front", 15, .104), ("back", 158, .066), ("back", -150, .068)]      # Richtung (0 = vorn), Laenge


def foot(side):
    """Lauf und vier Zehen, zwei nach vorn und zwei nach hinten, wie bei jedem Papagei."""
    bm = bmesh.new()
    owner = []

    def add(pts, w, h, bone, s=np.array([1., 0, 0])):
        rows = _tube(bm, pts, w, h, side=s)
        owner.extend([(bone, k / (len(rows) - 1)) for k in range(len(rows)) for _ in range(RING)])

    m = np.array([side, 1, 1])
    t = np.linspace(0, 1, 7)
    add(np.linspace(ANKLE + [0, -.018, .075], ANKLE + [0, 0, -.012], 7) * m, .021 - .003 * np.sin(np.pi * t), .021 - .003 * np.sin(np.pi * t), "hind_lower_leg")
    t = np.linspace(-1, 1, 9)
    add((ANKLE + np.stack([0 * t, .034 * t, 0 * t - .026], 1)) * m, .030 * np.sqrt(1.02 - t * t), .023 * np.sqrt(1.02 - t * t), "hind_paw")
    claws = []
    for kind, angle, length in TOES:
        a = np.radians(angle)
        d = np.array([side * np.sin(a), -np.cos(a), 0])
        s = np.array([np.cos(a), side * np.sin(a), 0])
        t = np.linspace(0, 1, 13)
        lump = 1 + .10 * np.cos(2 * np.pi * 2.5 * t)
        z = .018 + .010 * np.sin(np.pi * t) * (1 - t)
        pts = ANKLE * m * [1, 1, 0] + d * (.012 + length * t[:, None]) + np.array([0, 0, 1.]) * z[:, None]
        r = (.0175 - .003 * t) * lump * _round(t, .82)
        add(pts, r, r * .95, f"toes_{kind}", s)
        claws.append((kind, pts[-2], d, s))
    count = len(owner)
    for kind, at, d, s in claws:
        t = np.linspace(0, 1, 6)
        pts = at + d * (.026 * t[:, None] - .004) + np.array([0, 0, 1.]) * (.004 - .016 * t[:, None] ** 2)
        r = .0088 * (1 - t) ** .7 + 6e-4
        add(pts, r, r, f"claw_{kind}", s)
    ob = _done(bm, f"parrot_foot_{side}")
    for p in ob.data.polygons:
        p.material_index = int(min(p.vertices) >= count)
    S = "L" if side > 0 else "R"
    W = {}
    for i, (bone, t) in enumerate(owner):
        if bone.startswith("toes"):
            far = float(smoothstep(.30, .62, t))
            parts = {f"{bone}_{S}": 1 - far, f"{bone}_tip_{S}": far}
        elif bone.startswith("claw"):
            parts = {f"toes_{bone[5:]}_tip_{S}": 1.}
        else:
            parts = {f"{bone}_{S}": 1.}
        for k, w in parts.items():
            W.setdefault(k, np.zeros(len(owner)))[i] = w
    return ob, W


def texture(folder, size=256):
    """Heller Hornschnabel, zur Spitze und am Ansatz dunkler, mit Nasenloechern; daneben gleich der dunkle Unterschnabel."""
    from . import textures
    v, u = (np.mgrid[0:size, 0:size] + .5) / size
    horn, warm, dark = (np.array(c) for c in ([.985, .930, .820], [.940, .790, .610], [.225, .180, .170]))
    top = .5 + .5 * np.sin(2 * np.pi * u)
    c = warm + (horn - warm) * smoothstep(.05, .40, v)[..., None]
    c = c + (dark - c) * (.85 * smoothstep(.80, .99, v + .02 * np.sin(u * 30)))[..., None]
    c = c * (1 - .16 * (1 - top) * (1 - .4 * v))[..., None]
    for at in (.115, .385):
        c = c + (dark - c) * smoothstep(1., .55, np.hypot((u - at) / .030, (v - .315) / .026))[..., None]
    c = c * (1 + .025 * np.sin(v * 90 + 3 * np.sin(u * 12.57)))[..., None]
    return textures.save_png("parrot_beak", c, folder)
