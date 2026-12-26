"""Flossen als weiche Segel: jede ein Gitter aus Strahlen (u = entlang der Wurzel, v = von der Wurzel zur Spitze).

UV = (u, v) fuer die Strahlentextur, zweite UV = (Schwung, Takt): Damit laesst der Flossen-Shader im Spiel die Raender
nachwehen; die grossen Schwuenge machen die Knochen.
"""
import bmesh
import numpy as np
from . import shape, textures
from .mesh import _finish, get_co
from .sdf import normalize, smoothstep

NU, NV = 40, 12
BONES = ["tail_02", "fin_01", "fin_02", "fin_03"]


def _sheet(name, base, tip, bend, edge=None):
    """base(u), tip(u): Punkte; bend(u) = Bauch des Strahls; edge(u) kuerzt Strahlen (Wellenrand)."""
    bm = bmesh.new()
    uv, wave = bm.loops.layers.uv.new("UVMap"), bm.loops.layers.uv.new("wave")
    us, vs = np.linspace(0, 1, NU + 1), np.linspace(0, 1, NV + 1)
    grid = []
    for u in us:
        a, b, c = np.array(base(u), float), np.array(tip(u), float), np.array(bend(u), float)
        k = edge(u) if edge else 1.
        t = vs[:, None] * k
        grid.append([bm.verts.new(p) for p in (1 - t) ** 2 * a + 2 * t * (1 - t) * ((a + b) / 2 + c) + t ** 2 * b])
    for i in range(NU):
        for j in range(NV):
            f = bm.faces.new((grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]))
            for l, (x, y) in zip(f.loops, ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))):
                l[uv].uv = (us[x], vs[y])
                l[wave].uv = (vs[y] ** 1.6, 1 - us[x])                    # V spiegelt der glTF-Export
    return _finish(bm, name)


def _ripple(count, depth):
    return lambda u: 1 - depth * (.5 + .5 * np.cos(2 * np.pi * count * u))


def _tail(side):
    """Eine Haelfte des doppelten Schleierschwanzes: oben und unten lang, in der Mitte eingeschnitten."""
    def tip(u):
        a = np.radians(-62 + 124 * u)                                    # Faecher von unten nach oben
        fork = 1 - .40 * np.exp(-((u - .5) / .17) ** 2)
        r = (.50 + .05 * u) * fork
        out = .115 + .10 * np.sin(np.pi * u) + .05 * (1 - u)
        return (side * out, .455 + r * np.cos(a) * 1.02, .628 + r * np.sin(a) * .92)
    return _sheet(f"tail_{side}", lambda u: (side * .004, .452 + .016 * np.sin(np.pi * u), .628 + .105 * (u - .5)),
                  tip, lambda u: (side * .035, -.02, .05 * (u - .5)), _ripple(4, .045))


def _dorsal():
    top = lambda y: .5 * (_surface_z(y, 1) + _surface_z(y + .01, 1))
    return _sheet("dorsal", lambda u: (0, -.03 + .30 * u, top(-.03 + .30 * u) - .010),
                  lambda u: (0, .10 + .40 * u, top(-.03 + .30 * u) + .23 * np.sin(np.pi * (.20 + .66 * (1 - u))) ** .8 + .015),
                  lambda u: (0, -.045, .02), _ripple(3, .05))


def _surface_z(y, sign):
    z = np.linspace(.60, .60 + sign * .40, 400)
    return z[np.argmax(shape.fox(np.stack([0 * z, 0 * z + y, z], 1)) > 0)]


def _surface_x(y, z):
    x = np.linspace(.0, .40, 400)
    return x[np.argmax(shape.fox(np.stack([x, 0 * x + y, 0 * x + z], 1)) > 0)]


PEC, PELVIC, ANAL = (.045, .515), (.110, .395), (.300, .500)                 # (y, z) der Wurzeln


def _pectoral(side):
    x = _surface_x(*PEC) - .012
    root = lambda u: (side * x, PEC[0] + .012 * u, PEC[1] + .075 * (u - .5))
    def tip(u):
        a = np.radians(-50 + 88 * u)
        r = .265 * (1 - .22 * (2 * u - 1.1) ** 2)
        return (side * (x + .155 + .02 * u), PEC[0] + .055 + r * np.cos(a) * .80, PEC[1] - .035 + r * np.sin(a) * .80)
    return _sheet(f"pec_{side}", root, tip, lambda u: (side * .045, -.02, .0), _ripple(3, .045))


def _pelvic(side):
    x = .085
    z = PELVIC[1]
    def tip(u):
        a = np.radians(-72 + 58 * u)
        r = .235 * (1 - .15 * (2 * u - 1) ** 2)
        return (side * (x + .075), PELVIC[0] + r * np.cos(a), z - .045 + r * np.sin(a))
    return _sheet(f"pelvic_{side}", lambda u: (side * x, PELVIC[0] + .075 * u, _surface_low(x, PELVIC[0] + .075 * u) + .012), tip,
                  lambda u: (side * .025, -.02, 0), _ripple(3, .05))


def _surface_low(x, y):
    z = np.linspace(.60, .24, 400)
    return z[np.argmax(shape.fox(np.stack([0 * z + x, 0 * z + y, z], 1)) > 0)]


def _anal(side):
    def tip(u):
        a = np.radians(-66 + 48 * u)
        return (side * .06, ANAL[0] + .03 + .20 * np.cos(a), .455 + .20 * np.sin(a))
    return _sheet(f"anal_{side}", lambda u: (side * .012, ANAL[0] + .075 * u, _surface_low(.0, ANAL[0] + .075 * u) + .012), tip,
                  lambda u: (0, -.01, 0), _ripple(3, .05))


def _along(co, stops, names):
    """Weiche Gewichte laengs y: stops = Mitten der Knochen."""
    pos = np.interp(co[:, 1], stops, np.arange(len(stops)))
    return {n: np.clip(1 - np.abs(pos - i), 0, 1) for i, n in enumerate(names)}


def build():
    """Liefert [(Objekt, Gewichte)]."""
    out = []
    for side, s in ((1, "L"), (-1, "R")):
        ob = _tail(side)
        out.append((ob, _along(get_co(ob.data), [.43, .54, .69, .86], BONES)))
        for ob, first in ((_pectoral(side), "pec"), (_pelvic(side), "pelvic")):
            t = np.tile(np.linspace(0, 1, NV + 1), NU + 1)
            far = smoothstep(.30, .85, t)
            out.append((ob, {f"{first}_01_{s}": 1 - far, f"{first}_02_{s}": far}))
        ob = _anal(side)
        out.append((ob, {"anal": np.ones(len(ob.data.vertices))}))
    ob = _dorsal()
    t = np.tile(np.linspace(0, 1, NV + 1), NU + 1)
    far = .85 * smoothstep(.2, 1, t)
    behind = smoothstep(.10, .30, get_co(ob.data)[:, 1]) * (1 - far)
    out.append((ob, {"body": (1 - far) * .5 + .5 * (1 - far) - behind, "tail_01": behind, "dorsal": far}))
    return out


def texture(folder, size=512):
    """Strahlen, zur Spitze hin heller und durchscheinender; Deckkraft liegt im Alphakanal."""
    import bpy
    v, u = (np.mgrid[0:size, 0:size] + .5) / size
    rays = .5 + .5 * np.cos(2 * np.pi * 15 * (u + .006 * np.sin(v * 9)))
    fork = .5 + .5 * np.cos(2 * np.pi * 30 * u)
    ray = np.clip(rays ** 3 * (1 - .5 * v) + .45 * fork ** 4 * smoothstep(.45, .8, v), 0, 1)
    deep, mid, tip = (np.array(c) for c in ([.950, .290, .030], [.990, .460, .100], [1., .860, .680]))
    c = deep + (mid - deep) * smoothstep(.0, .55, v)[..., None]
    c = c + (tip - c) * (.92 * smoothstep(.42, 1.0, v + .05 * np.sin(u * 40)))[..., None]
    c = c * (1 - .15 * ray * (1 - .3 * v))[..., None]
    alpha = 1 - .46 * smoothstep(.12, .95, v) + .20 * ray * smoothstep(.2, .6, v)
    alpha = np.clip(alpha, 0, 1)
    img = bpy.data.images.new("goldfish_fin", size, size, alpha=True)
    px = np.concatenate([np.clip(c, 0, 1), alpha[..., None]], -1).astype(np.float32)
    img.pixels.foreach_set(px.ravel())
    import os
    img.filepath_raw = os.path.join(folder, "goldfish_fin.png")
    img.file_format = "PNG"
    img.save()
    return img
