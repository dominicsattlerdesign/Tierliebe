"""Echte Federn: Schwingen, Decken, Schwanz und Haube. Jede Feder ist ein leicht gewoelbtes Blatt.

Der Fluegel ist ein Faecher aus fuenf Strahlen-Knochen. Modelliert ist er angelegt; FOLDED und SPREAD sagen, wo ein
Strahl angelegt und ausgebreitet liegt, spread_pose() liefert die Drehung und Verschiebung dazwischen.
"""
import bmesh
import numpy as np
from . import shape
from .mesh import _finish
from .sdf import normalize, smoothstep

RAYS = 5
CELLS = ["cap", "red", "yellow", "blue", "tail_red", "tail_blue", "crest", "fluff"]         # Spalten der Farbtafel
SHOULDER = np.array([.160, -.015, .375])
F = normalize(np.array([0, .81, -.60]))                                                    # angelegt: nach hinten unten
P = normalize(np.array([0, .60, .81]))                                                     # quer dazu, zum Ruecken
N = np.array([1., 0, 0])
FLOOR = .105                                                                               # so nah kommen sich die Fluegelspitzen


def _half_width(p):
    """x der Fluegelflaeche ueber dem Koerper."""
    e = 1 - ((p[:, 1] - .02) / .31) ** 2 - ((p[:, 2] - .285) / .285) ** 2
    return .050 + .160 * np.sqrt(np.clip(e, 0, 1)) ** 1.0


def _on_side(a, b, h):
    """Punkt der angelegten Flaeche: a laengs, b quer, h ueber dem Gefieder."""
    h = np.asarray(h, float)
    p = SHOULDER * [0, 1, 1] + np.outer(np.atleast_1d(a), F) + np.outer(np.atleast_1d(b), P)
    p[:, 0] = _half_width(p) + h
    for _ in range(24):                                                                   # anschmiegen, nie versinken
        p[:, 0] += np.clip(h + .006 - shape.fox(p), -.012, .02)
        p[:, 0] = np.maximum(p[:, 0], FLOOR + h - .10 * np.maximum(.24 - p[:, 2], 0))
    return p


def ray_root(r):
    return .055, np.interp(r, [0, 4], [-.070, .078])


def ray_angle(r):
    """Angelegt laufen die Federn zur Spitze hin zusammen."""
    return np.radians(np.interp(r, [0, 4], [11, -13]))


def folded(r):
    """(Ort, Drehmatrix) eines Strahls angelegt; Spalten = laengs, Oberseite, quer."""
    a, b = ray_root(r)
    c, s = np.cos(ray_angle(r)), np.sin(ray_angle(r))
    here, ahead = _on_side([a, a + .14 * c], [b, b + .14 * s], [0, 0])
    d = normalize(ahead - here)
    n = normalize(N - d * (N @ d))
    return here, np.stack([d, n, np.cross(d, n)], 1)


def spread(r):
    """Derselbe Strahl ausgebreitet: aussen zeigen die Schwingen zur Seite, innen nach hinten."""
    u = r / 4
    at = SHOULDER + np.array([.235 - .215 * u, .000 + .035 * u ** 2, .010])
    a = np.radians(-4 + 82 * u ** .85)
    d = np.array([np.cos(a), np.sin(a), 0])
    n = np.array([0, 0, 1.])
    return at, np.stack([d, n, np.cross(d, n)], 1)


def feather(bm, uv, center, side, normal, width, cell, sag=.18, nu=4, nv=9, tip=.62, shade=(0., 1.)):
    """center(t) -> Punkte; side, normal = Richtungen je Punkt oder fest; width in Metern (ganze Breite)."""
    t = np.linspace(0, 1, nv + 1) ** .92
    c = center(t)
    side, normal = np.broadcast_to(side, c.shape), np.broadcast_to(normal, c.shape)
    w = width / 2 * (.45 + .55 * smoothstep(0, .30, t)) * np.sqrt(np.maximum(1 - np.clip((t - tip) / (1 - tip), 0, 1) ** 2.4, 0)) + 4e-4
    rows = []
    for i in range(nv + 1):
        rows.append([bm.verts.new(c[i] + side[i] * x * w[i] - normal[i] * sag * w[i] * x * x) for x in np.linspace(-1, 1, nu + 1)])
    k = CELLS.index(cell)
    for i in range(nv):
        for j in range(nu):
            f = bm.faces.new((rows[i][j], rows[i][j + 1], rows[i + 1][j + 1], rows[i + 1][j]))
            for l, (r, q) in zip(f.loops, ((i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j))):
                l[uv].uv = ((k + .06 + .88 * q / nu) / len(CELLS), shade[0] + (shade[1] - shade[0]) * t[r])
    return np.repeat(t, nu + 1)


# Reihe: (Farbe, Anzahl, Start laengs, Laengen aussen/innen, Breite, Hoehe ueber dem Koerper)
ROWS = [("blue", 9, .035, (.350, .225), .074, .004),
        ("yellow", 8, .005, (.185, .140), .072, .013),
        ("red", 7, -.035, (.135, .110), .076, .021)]


def _ray_weights(r, t, S):
    """Gewichte einer Feder am Ort r des Faechers; die Spitze biegt sich mit einem eigenen Knochen."""
    out = {}
    far = smoothstep(.35, .85, np.atleast_1d(t))
    for i in range(RAYS):
        w = np.clip(1 - np.abs(np.atleast_1d(r) - i), 0, 1) * np.ones(len(far))
        out[f"ray_{i + 1}_{S}"] = w * (1 - far)
        out[f"raytip_{i + 1}_{S}"] = w * far
    return out


def wing(side):
    S = "L" if side > 0 else "R"
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    weights = []
    m = np.array([side, 1, 1])
    for cell, count, start, lengths, width, lift in ROWS:
        for i, r in enumerate(np.linspace(0, 4, count)):
            _, b = ray_root(r)
            angle = ray_angle(r) * (1 if cell == "blue" else .75)
            length = np.interp(r, [0, 1.2, 4], [lengths[0], lengths[0] * .98, lengths[1]])
            h = lift + .0011 * i
            line = lambda t: _on_side(start + length * t * np.cos(angle), b + length * t * np.sin(angle), h + .003 * t)
            c = line(np.linspace(0, 1, 12))
            d = normalize(np.gradient(c, axis=0))
            d9 = lambda t: np.stack([np.interp(t, np.linspace(0, 1, 12), d[:, k]) for k in range(3)], 1)
            t = np.linspace(0, 1, 10) ** .92
            dd = normalize(d9(t))
            nn = normalize(N - dd * (dd @ N)[:, None])
            tt = feather(bm, uv, lambda t: line(t) * m, normalize(np.cross(nn, dd)) * m, nn * m, width, cell, tip=.55)
            weights.append(_ray_weights(r, tt * (1. if cell == "blue" else .45), S))
    # Schulterkappe: ein weiches Kissen, das sich beim Ausbreiten zum Arm streckt
    nu, nv = 14, 10
    k = CELLS.index("cap")
    grid, rr = [], []
    for v in np.linspace(0, 1, nv + 1):
        row = []
        for u in np.linspace(0, 1, nu + 1):
            x, y = 2 * u - 1, 2 * v - 1
            x, y = x * np.sqrt(1 - y * y / 2), y * np.sqrt(1 - x * x / 2)                  # Quadrat -> Scheibe
            dome = np.sqrt(max(1 - x * x - y * y, 0))
            row.append(bm.verts.new(_on_side(-.010 + .078 * y, .005 + .092 * x, -.004 + .036 * dome)[0] * m))
            rr.append(np.clip((x + 1) * 2, 0, 4))
        grid.append(row)
    for i in range(nv):
        for j in range(nu):
            f = bm.faces.new((grid[i][j], grid[i][j + 1], grid[i + 1][j + 1], grid[i + 1][j]))
            for l, (a, b) in zip(f.loops, ((i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j))):
                l[uv].uv = ((k + .06 + .88 * b / nu) / len(CELLS), a / nv)
    weights.append(_ray_weights(np.array(rr), np.zeros(len(rr)), S))
    names = weights[0].keys()
    W = {n: np.concatenate([w[n] for w in weights]) for n in names}
    me_ob = _keep_order(bm, f"parrot_wing_{S}")
    return me_ob, W


def _keep_order(bm, name):
    """Wie _finish, aber ohne Normalen neu zu raten: Federn sind offene Blaetter."""
    import bpy
    from .mesh import _link
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True
    return _link(name, me)


TAIL_ROOT = np.array([0, .205, .198])
TAIL_SLOPE = np.radians(-15)


def tail():
    """Lange Schwanzfedern: die mittleren am laengsten, aussen kuerzer und blauer."""
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    W = []
    for order, j in enumerate((4, -4, 3, -3, 2, -2, 1, -1, 0)):
        k = abs(j)
        a = np.radians(3.4 * j)
        length = (.470, .440, .375, .300, .225)[k]
        d = np.array([np.sin(a), np.cos(a) * np.cos(TAIL_SLOPE), np.sin(TAIL_SLOPE)])
        n = np.array([0, -np.sin(TAIL_SLOPE), np.cos(TAIL_SLOPE)])
        s = normalize(np.cross(d, n))
        root = TAIL_ROOT + np.array([.013 * j, -.045, .012 - .0045 * k])
        center = lambda t: root + np.outer(t * length, d) - np.outer(.030 * t * t, n)
        t = feather(bm, uv, center, s, n, .066 - .003 * k, "tail_red" if k < 3 else "tail_blue", tip=.70, nv=9)
        far, out = smoothstep(.35, .80, t * length / .47), abs(j) / 4
        S = "L" if j > 0 else "R"
        W.append({"tail_01": (1 - far) * (1 - out), "tail_02": far * (1 - out), f"tail_side_{S}": out * np.ones(len(t))})
    # Deckfedern am Ansatz
    for j in (-1.5, 1.5, -.5, .5):
        d = np.array([.16 * j, np.cos(TAIL_SLOPE), np.sin(TAIL_SLOPE)])
        n = np.array([0, -np.sin(TAIL_SLOPE), np.cos(TAIL_SLOPE)])
        root = TAIL_ROOT + np.array([.022 * j, -.075, .042 - .006 * abs(j)])
        t = feather(bm, uv, lambda t: root + np.outer(t * .165, normalize(d)) - np.outer(.035 * t, n), normalize(np.cross(d, n)), n, .070, "red", tip=.5)
        W.append({"tail_01": np.ones(len(t))})
    names = {n for w in W for n in w}
    return _keep_order(bm, "parrot_tail"), {n: np.concatenate([w.get(n, np.zeros(50)) for w in W]) for n in names}


CREST = np.array([0, -.120, .900])


def crest():
    """Ein kleiner Schopf, der sich bei Neugier aufstellt."""
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    W = []
    for x, y, length, lean in ((-.050, .034, .110, -26), (.050, .034, .110, 26), (-.026, .012, .145, -13), (.026, .012, .145, 13), (0, -.018, .170, 0)):
        a = np.radians(lean)
        up = np.array([np.sin(a) * .8, .62, .78])
        top = CREST + [x, y, -.022 - 2.0 * x * x - .10 * abs(y)]
        center = lambda t: top + np.outer(t * length, normalize(up)) + np.outer(t * t * length, np.array([.15 * np.sin(a), .42, -.40]))
        side = normalize(np.array([np.cos(a), 0, -np.sin(a)]))
        t = feather(bm, uv, center, side, np.array([0, -.75, .65]), .060, "crest", tip=.45, sag=.35)
        W.append({"crest": np.ones(len(t))})
    return _keep_order(bm, "parrot_crest"), {"crest": np.concatenate([w["crest"] for w in W])}


def texture(folder, size=1024):
    """Farbtafel: je Spalte eine Federsorte, v von der Wurzel zur Spitze. Kiel in der Mitte, feine schraege Aeste."""
    from . import textures
    v, uu = (np.mgrid[0:size, 0:size] + .5) / size
    k = np.floor(uu * len(CELLS)).astype(int)
    x = ((uu * len(CELLS)) % 1 - .06) / .88 * 2 - 1
    c = np.zeros((size, size, 3))
    #         Wurzel              Mitte               Spitze              ab    bis
    looks = {"cap": ([.900, .105, .060], [.930, .130, .070], [.880, .095, .060], .5, 1.),
             "red": ([.840, .080, .050], [.930, .130, .070], [.960, .230, .090], .55, 1.),
             "yellow": ([.985, .610, .060], [1., .780, .130], [.560, .790, .270], .74, 1.),
             "blue": ([.090, .320, .760], [.085, .400, .860], [.120, .230, .620], .55, 1.),
             "tail_red": ([.880, .095, .060], [.930, .140, .075], [.110, .360, .830], .66, .90),
             "tail_blue": ([.110, .360, .820], [.120, .450, .890], [.150, .620, .880], .5, 1.),
             "crest": ([.930, .130, .070], [.960, .260, .070], [1., .760, .130], .45, .95),
             "fluff": ([.95, .3, .2], [1., .5, .3], [1., .7, .4], .4, 1.)}
    for i, cell in enumerate(CELLS):
        a, b, tip, lo, hi = looks[cell]
        col = np.array(a) + (np.array(b) - a) * smoothstep(.10, .45, v)[..., None]
        col = col + (np.array(tip) - col) * smoothstep(lo, hi, v + .05 * (1 - np.abs(x)))[..., None]
        c = np.where((k == i)[..., None], col, c)
    barbs = .5 + .5 * np.sin(2 * np.pi * (34 * v - 7 * np.abs(x)) + 1.5 * np.sin(9 * x))
    fine = .5 + .5 * np.sin(2 * np.pi * (90 * v - 20 * np.abs(x)))
    quill = np.exp(-(x / .055) ** 2) * smoothstep(1.0, .8, v)
    feathered = (k != 0)
    c = c * (1 - feathered * (.085 * barbs + .04 * fine))[..., None]
    c = c + (np.minimum(c * 1.25 + .10, 1) - c) * (.55 * quill * feathered)[..., None]
    c = c * (1 - .22 * smoothstep(.72, 1.0, np.abs(x)) * feathered)[..., None]             # dunkler Saum trennt Feder von Feder
    c = c * (1 - .20 * smoothstep(.16, .0, v) * feathered)[..., None]
    # Kappe: kleine Schuppenfedern
    row = v * 5
    best = np.zeros_like(v)
    for back in (0, 1):
        r = np.floor(row) - back
        q = (x + 1) * 3.5 - .5 * (r % 2)
        dist = np.hypot((q - np.round(q)) / .62, (row - r) / 1.75)
        best = np.where((dist < 1) & (best == 0), dist, best)
    c = np.where((k == 0)[..., None], c * (1 - .22 * smoothstep(.75, 1., best) + .06 * (best < .6))[..., None], c)
    return textures.save_png("parrot_feather", c, folder)
