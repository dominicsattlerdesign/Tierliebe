"""Flossen nach Mass. Jede ist ein Segel wie beim Goldfisch (fishbuild/fins.py), hier nur mit Kennwerten."""
import os
import numpy as np
from . import w

gold = w.fins
smooth = w.sdf.smoothstep
co_of = w.mesh.get_co
NONE = lambda u: 1.


def ripple(count, depth):
    return gold._ripple(count, depth)


def tail(low, high, radius, width=.105, ruffle=NONE, bow=0., at=.455):
    """Faecher in der Mittelebene von low bis high Grad; radius(u) laengs der Kante, bow = seitlicher Schwung."""
    def tip(u):
        a = np.radians(low + (high - low) * u)
        r = radius(u)
        return (bow * np.sin(2 * np.pi * u), at + r * np.cos(a), .628 + r * np.sin(a))
    ob = gold._sheet("tail", lambda u: (0, at + .012 * np.sin(np.pi * u), .628 + width * (u - .5)), tip,
                     lambda u: (0, .03 * np.cos(np.pi * (u - .5)), .06 * (u - .5)), ruffle)
    return ob, gold._along(co_of(ob.data), [.43, .54, .69, .86], gold.BONES)


def _depth():
    return np.tile(np.linspace(0, 1, gold.NV + 1), gold.NU + 1)


def dorsal(start, length, height, sweep=.12, lean=.10, ruffle=NONE):
    """height(u) von vorn nach hinten; sweep zieht die Kante nach hinten, lean am hinteren Ende noch mehr."""
    top = lambda y: .5 * (gold._surface_z(y, 1) + gold._surface_z(y + .01, 1))
    root = lambda u: start + length * u
    ob = gold._sheet("dorsal", lambda u: (0, root(u), top(root(u)) - .010), lambda u: (0, root(u) + sweep + lean * u, top(root(u)) + height(u)),
                     lambda u: (0, -.03, .015), ruffle)
    far = .85 * smooth(.2, 1, _depth())
    behind = smooth(.10, .30, co_of(ob.data)[:, 1]) * (1 - far)
    return ob, {"body": (1 - far) - behind, "tail_01": behind, "dorsal": far}


def anal(start, length, depth, sweep=.10, lean=.08, ruffle=NONE):
    root = lambda u: start + length * u
    under = lambda u: gold._surface_low(.0, root(u))
    ob = gold._sheet("anal", lambda u: (0, root(u), under(u) + .012), lambda u: (0, root(u) + sweep + lean * u, under(u) - depth(u)),
                     lambda u: (0, -.02, 0), ruffle)
    far = .8 * smooth(.1, 1, _depth())
    y = co_of(ob.data)[:, 1]
    front = smooth(.22, .05, y) * (1 - far)
    return ob, {"body": front, "tail_01": (1 - far) - front, "anal": far}


def pectorals(reach, low=-50, high=38, at=(.045, .515), out=.155, root=.075, ruffle=NONE):
    x = gold._surface_x(*at) - .012
    made = []
    for side, s in ((1, "L"), (-1, "R")):
        def tip(u):
            a = np.radians(low + (high - low) * u)
            r = reach * (1 - .22 * (2 * u - 1.1) ** 2)
            return (side * (x + out + .02 * u), at[0] + .055 + r * np.cos(a) * .80, at[1] - .035 + r * np.sin(a) * .80)
        ob = gold._sheet(f"pec_{side}", lambda u: (side * x, at[0] + .012 * u, at[1] + root * (u - .5)), tip, lambda u: (side * .045, -.02, .0), ruffle)
        far = smooth(.30, .85, _depth())
        made.append((ob, {f"pec_01_{s}": 1 - far, f"pec_02_{s}": far}))
    return made


def pelvics(reach, low=-72, high=-14, at=.110, root=.075, x=.075, ruffle=NONE):
    made = []
    for side, s in ((1, "L"), (-1, "R")):
        def tip(u):
            a = np.radians(low + (high - low) * u)
            r = reach * (1 - .15 * (2 * u - 1) ** 2)
            return (side * (x + .32 * reach), at + r * np.cos(a), gold._surface_low(x, at) - .02 + r * np.sin(a))
        ob = gold._sheet(f"pelvic_{side}", lambda u: (side * x, at + root * u, gold._surface_low(x, at + root * u) + .012), tip, lambda u: (side * .025, -.02, 0), ruffle)
        far = smooth(.30, .85, _depth())
        made.append((ob, {f"pelvic_01_{s}": 1 - far, f"pelvic_02_{s}": far}))
    return made


def texture(name, folder, paint, size=512):
    """paint(u, v, ray) -> (Farbe, Deckkraft); v laeuft von der Wurzel zur Spitze, ray = Naehe zu einem Strahl."""
    import bpy
    v, u = (np.mgrid[0:size, 0:size] + .5) / size
    rays = .5 + .5 * np.cos(2 * np.pi * 14 * (u + .006 * np.sin(v * 9)))
    fork = .5 + .5 * np.cos(2 * np.pi * 28 * u)
    ray = np.clip(rays ** 3 * (1 - .5 * v) + .45 * fork ** 4 * smooth(.45, .8, v), 0, 1)
    color, alpha = paint(u, v, ray)
    color = color * (1 - .14 * ray * (1 - .3 * v))[..., None]
    img = bpy.data.images.new(f"{name}_fin", size, size, alpha=True)
    img.pixels.foreach_set(np.concatenate([np.clip(color, 0, 1), np.clip(alpha, 0, 1)[..., None]], -1).astype(np.float32).ravel())
    img.filepath_raw = os.path.join(folder, f"{name}_fin.png")
    img.file_format = "PNG"
    img.save()
    return img


def ramp(v, stops):
    """Farbverlauf: [(Stelle, Farbe), ...]."""
    at = [s for s, _ in stops]
    return np.stack([np.interp(v, at, [c[i] for _, c in stops]) for i in range(3)], -1)
