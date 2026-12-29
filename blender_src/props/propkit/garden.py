"""Der Garten: Kulisse, Hausfassade und alles, was man hineinstellen kann. Alles in Metern des Wohnzimmers.

Orte stehen wie im Spiel als (x, z) von der Gartenmitte aus; +z zeigt zum Haus. Wo Kulisse im Weg steht, wo Blumen zum
Schnuppern sind und wo Schatten ist, schreibt layout() nach game/world/garden_layout.gd, damit Bild und Regeln immer
zusammenpassen. Hoehen der Sitzplaetze stehen auch in game/data/items/garden_*.tres (perches).
"""
import os

import numpy as np
from .kit import *
from .cat import _rope
from .furniture import _petbed

GOLD, TEAL, CORAL, CREAM, LILAC, MINT, PINK = "F2BC4B", "5FA8A8", "EC8C78", "FBF3E6", "B9A5DB", "A9D2C4", "F3A9BE"
WOOD, DARK, LIGHT = "D9A066", "A8703F", "E8BE8A"
GREENS = ("6FAE5C", "86C06B", "5C9C58", "9BCB74")
SIZE = (24., 18.)
DOOR_X = 2.75
POND = ((-7.6, -4.4), (2.1, 1.5))
HILL = ((7.4, -5.3), 3.3, .62)                                          # Mitte, Radius, Hoehe
TREES = {"tree_a": ((-8.8, 2.2), 1.0), "tree_b": ((9.6, 3.0), .85), "tree_c": ((7.4, -6.2), .8)}
BEDS = [((-6.2, 8.1), 6.6, 1.1), ((8.6, 8.1), 4.4, 1.1), ((-11.1, -.6), 1.1, 2.8)]          # an Haus und Zaun: Mitte, Breite, Tiefe
BUSHES = [((-11.0, -7.9), 1.05), ((-9.4, -8.3), .8), ((-3.2, -8.3), .85), ((-1.9, -8.5), .7), ((3.4, -8.4), .8), ((11.1, -7.9), 1.), ((11.2, -1.2), .75), ((-11.2, 5.2), .85), ((11.2, 5.6), .8)]
STONES = [((-4.9, -5.7), .42), ((-5.2, -3.3), .3), ((4.3, -7.6), .4), ((10.6, -4.3), .45)]
# Die Ponyweide hinter dem hinteren Zaun: (links, hinten, Breite, Tiefe); das Tor sitzt im Gartenzaun dazwischen
PADDOCK = (-12., -17.74, 24., 8.5)
GATE, GATE_WIDTH = (.7, -9.12), 1.7
# Rundweg fuers Fuehren am Strick, vom Tor durch den Garten und zurueck
LEAD = [(.7, -8.0), (.5, -6.7), (-.6, -5.6), (-2.2, -4.6), (-3.4, -3.2), (-3.9, -1.5), (-4.4, .3), (-5.0, 2.0), (-5.0, 3.7), (-3.7, 5.0), (-1.8, 5.5), (.3, 5.3), (2.2, 5.2), (4.4, 5.0), (6.2, 4.3), (7.3, 2.9), (7.3, 1.2), (6.3, -.2), (4.9, -1.5), (3.7, -3.0), (2.8, -4.7), (1.7, -6.2), (.9, -7.2), (.7, -8.0)]
PATH = [(2.75, 7.9), (2.7, 6.9), (2.45, 5.9), (2.0, 5.0), (1.35, 4.2), (.55, 3.5), (-.35, 2.9), (-1.3, 2.35), (-2.25, 1.75), (-3.1, 1.0), (-3.85, .15), (-4.5, -.75), (-5.1, -1.7), (3.0, 4.3), (3.8, 3.5), (4.6, 2.7), (5.4, 1.85), (6.1, .95), (6.7, 0.0), (7.1, -1.05)]


def G(x, z, y=0.):
    return (x, -z, y)


def rise(x, z):
    """Hoehe der Wiese; dieselbe Formel wie Garden.height_at()."""
    (cx, cz), r, h = HILL
    d = min(np.hypot(x - cx, z - cz) / r, 1)
    return h * (1 - d * d) ** 2


def _balls(r, seed=0, count=6):
    """Kugeln einer Krone: (Mitte, Halbachsen, Farbnummer)."""
    rng = np.random.default_rng(seed)
    out = [((0, 0, 0), np.array([.85, .85, .725]) * r, 0)]
    for i in range(count):
        a, u = i * 2 * np.pi / count + rng.uniform(-.2, .2), rng.uniform(-.25, .45)
        s = r * rng.uniform(.95, 1.25) / 2
        out.append(((np.cos(a) * r * .62, np.sin(a) * r * .62, u * r), np.array([s, s, s * .9]), i % 3 + 1))
    return out + [((0, 0, r * .62), np.array([.525, .525, .4]) * r, 3)]


def _crown(at, r, colors=GREENS, kind="plush_leaf", seed=0, n=(13, 9), count=6):
    """Runde Baumkrone oder Busch aus weichen Kugeln."""
    return [ball(tuple(half * 2), mat(kind, colors[c]), np.array(at) + mid, n=n) for mid, half, c in _balls(r, seed, count)]


def _on_crown(r, seed, count, d):
    """Wo ein Strahl aus der Mitte in Richtung d die Krone verlaesst."""
    d, best = np.array(d) / np.linalg.norm(d), 0
    for mid, half, _ in _balls(r, seed, count):
        o, v = -np.array(mid) / half, d / half
        a, b, c = v @ v, o @ v, o @ o - 1
        if b * b - a * c > 0:
            best = max(best, (-b + np.sqrt(b * b - a * c)) / a)
    return d * best


def _tree(at, s, seed, fruit=None):
    x, y, z = at
    p = [tube([(x, y, z - .1), (x + .04 * s, y, z + .7 * s), (x - .03 * s, y + .03, z + 1.7 * s), (x, y, z + 2.4 * s)], [.27 * s, .19 * s, .16 * s, .12 * s], mat("wood_bark", "9C6B46"), n=12, k=4)]
    p += [tube([(x, y, z + 1.45 * s), (x + d * .35 * s, y - .05, z + 1.9 * s), (x + d * .75 * s, y - .1, z + 2.3 * s)], [.10 * s, .06 * s], mat("wood_bark", "9C6B46"), n=8, k=3) for d in (-1, 1)]
    p += _crown((x, y, z + 3.05 * s), 1.15 * s, seed=seed, n=(16, 11), count=7)
    if fruit:
        rng = np.random.default_rng(seed + 5)
        for i in range(12):
            a, v = i * 2.4, rng.uniform(-.55, .75)
            p.append(ball(.17 * s, mat("ceramic_fruit", fruit), np.array([x, y, z + 3.05 * s]) + _on_crown(1.15 * s, seed, 7, (np.cos(a) * np.cos(v), np.sin(a) * np.cos(v), np.sin(v))) * .98, n=(9, 7)))
    return p


def _flower(at, h, color, kind=0, heart="F6D58A"):
    """Kleine Blume: 0 = Margerite, 1 = Tulpe, 2 = Lavendel."""
    x, y, z = at
    p = [tube([(x, y, z), (x + .01, y, z + h)], .014, mat("leaf_stem", "6FA052"), n=4, k=1)]
    if kind == 1:
        return p + [lathe([(.02, h - .02), (.062, h + .02), (.058, h + .09), (.03, h + .12)], mat("leaf_t" + color, color), (x, y, z), n=8, k=1)]
    if kind == 2:
        return p + [ball((.055, .055, .16), mat("leaf_t" + color, color), (x, y, z + h + .04), n=(6, 5))]
    out = [cut(np.array([(np.cos(a) * r, np.sin(a) * r) for a, r in zip(np.arange(10) * np.pi / 5, [.095, .045] * 5)]), .02, mat("leaf_t" + color, color), (x, y, z + h), (-68, 0, x * 170 % 360), bevel=.004, k=1)]
    return p + out + [ball((.06, .06, .045), mat("leaf_t" + heart, heart), (x, y, z + h + .012), n=(6, 4))]


def _tuft(at, h, seed):
    """Grasbueschel aus drei Halmen."""
    rng = np.random.default_rng(seed)
    out = []
    for i in range(4):
        a, lean = rng.uniform(0, 6.28), rng.uniform(.3, .7) * h
        d = np.array([np.cos(a), np.sin(a), 0])
        out.append(tube([np.array(at), np.array(at) + d * lean * .35 + [0, 0, h * .6], np.array(at) + d * lean + [0, 0, h]], [.020, .014, .002], mat("leaf_grass", GREENS[seed % 4]), n=3, k=1))
    return out


def _stone(at, r, seed, color="C9C2B8"):
    rng = np.random.default_rng(seed)
    return pillow((r * 2 * rng.uniform(.9, 1.15), r * 2 * rng.uniform(.8, 1.05), r * 1.2), mat("plain_stone" + color, color), (at[0], at[1], at[2] + r * .34), (0, 0, rng.uniform(0, 180)), (.75, .8), (14, 9))


FLOWER_COLORS = [("F3A9BE", 0), ("EC8C78", 1), ("B9A5DB", 2), ("FBF3E6", 0), ("F2BC4B", 1), ("8FA8DC", 0), ("F0708A", 1)]


def _bed(center, w, d, seed):
    """Beet mit runden Randsteinen und vielen Blumen."""
    (x, z), rng = center, np.random.default_rng(seed)
    p = [pillow((w - .1, d - .1, .26), mat("plush_soil", "9A6E4C"), G(x, z, .03), e=(.5, .25), n=(24, 8))]
    around = 2 * (w + d)
    for i in range(int(around / .3)):                                  # Randsteine
        t = i * .3
        if t < w: q = (x - w / 2 + t, z - d / 2)
        elif t < w + d: q = (x + w / 2, z - d / 2 + t - w)
        elif t < 2 * w + d: q = (x + w / 2 - (t - w - d), z + d / 2)
        else: q = (x - w / 2, z + d / 2 - (t - 2 * w - d))
        p.append(ball((.27, .27, .22), mat("plain_edge" + str(i % 3), ("D8CDBE", "C9BDAE", "E2D8CA")[i % 3]), G(*q, .05), n=(8, 5)))
    for i in range(int(w * d * 7)):
        fx, fz = x + rng.uniform(-.5, .5) * (w - .42), z + rng.uniform(-.5, .5) * (d - .42)
        c, kind = FLOWER_COLORS[(int((fx + fz * .6 + 40) / .8) + int(rng.uniform(0, 1.6))) % len(FLOWER_COLORS)]
        p += _flower(G(fx, fz, .12), rng.uniform(.2, .42), c, kind)
    for i in range(int(w * d * 3)):
        p += _tuft(G(x + rng.uniform(-.5, .5) * (w - .5), z + rng.uniform(-.5, .5) * (d - .4), .12), rng.uniform(.16, .28), i)
    return p


def _pond():
    (cx, cz), (rx, rz) = POND
    p = [lathe([(1, .0), (1.02, .035), (.97, .045), (1e-4, .046)], mat("ceramic_water", "8CCFE0"), G(cx, cz), n=36, k=1, scale=(rx, rz, 1)), lathe([(.72, .047), (.70, .05), (1e-4, .051)], mat("ceramic_water2", "74BFD8"), G(cx - .1, cz + .05), n=30, k=1, scale=(rx, rz, 1))]
    for i in range(26):                                                 # Ufersteine; vorn rechts bleibt eine flache Stelle zum Trinken
        a = i * 2 * np.pi / 26
        flat = -.5 < a < 1.0
        r = .10 if flat else .19 + .06 * np.sin(i * 2.3)
        p.append(ball((r * 2.1, r * 1.9, r * (1. if flat else 1.5)), mat("plain_rim" + str(i % 3), ("C9C2B8", "D8D0C4", "B9B2AA")[i % 3]), G(cx + np.cos(a) * rx * 1.05, cz + np.sin(a) * rz * 1.08, .05), (0, 0, i * 40), n=(10, 7)))
    for x, z, r in ((-.9, -.5, .24), (-.45, -.75, .18), (.6, -.6, .22)):
        p.append(lathe([(r, .055), (r * .96, .068), (1e-4, .066)], mat("leaf_pad", "6FAE5C"), G(cx + x, cz + z), n=14, k=1))
    p.append(ball((.2, .2, .13), mat("leaf_lily", "F3C3D2"), G(cx - .88, cz - .5, .12), n=(8, 6)))
    rng = np.random.default_rng(4)
    for i in range(16):                                                 # Schilf am hinteren Rand
        a = np.pi + .35 + i * .16
        at = G(cx + np.cos(a) * rx * 1.12, cz + np.sin(a) * rz * 1.18)
        h = rng.uniform(.55, .95)
        p.append(tube([at, (at[0] + .03, at[1], h)], .018, mat("leaf_reed", "7DAE5E"), n=4, k=1))
        if i % 3 == 0:
            p.append(tube([(at[0] + .03, at[1], h - .06), (at[0] + .035, at[1], h + .18)], .038, mat("leaf_cane", "9A6B45"), n=7, k=1))
    return p


def _fence():
    """Gartenzaun rundum; am Haus schliesst er seitlich an. Hinten eine Luecke fuers Weidetor."""
    w, d = SIZE[0] / 2 + .12, SIZE[1] / 2 + .12
    wood, rail = mat("wood_picket", "F0DCBC"), mat("wood_rail", "E2C69C")
    p = []
    gap = GATE_WIDTH / 2 + .1
    runs = [((-w, -d), (GATE[0] - gap, -d)), ((GATE[0] + gap, -d), (w, -d)), ((-w, -d), (-w, d)), ((w, -d), (w, d)), ((-w, d), (-7.6, d)), ((7.6, d), (w, d))]
    for (x0, z0), (x1, z1) in runs:
        ln = np.hypot(x1 - x0, z1 - z0)
        ux, uz = (x1 - x0) / ln, (z1 - z0) / ln
        yaw = -np.degrees(np.arctan2(uz, ux))
        for h in (.30, .66):
            p.append(box((ln, .05, .08), rail, G((x0 + x1) / 2, (z0 + z1) / 2, h), .012, (0, 0, yaw), 1))
        n = int(round(ln / .27))
        for i in range(n + 1):
            x, z = x0 + ux * ln * i / n, z0 + uz * ln * i / n
            post = i % 8 == 0 or i == n
            p.append(box((.13, .13, 1.02) if post else (.125, .045, .82 + .05 * np.sin(i * 1.2)), rail if post else wood, G(x, z, .51 if post else .44), .02, (0, 0, yaw), 1))
            if post:
                p.append(ball(.17, mat("ceramic_knob", CORAL if i % 16 == 0 else CREAM), G(x, z, 1.07), n=(9, 6)))
    return p


def _wing(s):
    """Ein Fluegel des Weidetors; s = -1 links, 1 rechts. Heisst wing_..., damit SwingDoor ihn findet."""
    w, z = GATE_WIDTH / 2 - .02, GATE[1]
    x = lambda u: GATE[0] + s * (GATE_WIDTH / 2 - u)                      # u = Abstand von der Angel
    wood, rail = mat("wood_gate", "C98F55"), mat("wood_gaterail", "A8703F")
    p = [box((w, .05, .09), rail, G(x(w / 2), z, h), .015, seg=1) for h in (.22, .56, .90)] + [box((.09, .06, .92), rail, G(x(u), z, .54), .02, seg=1) for u in (.05, w - .05)]
    p.append(tube([G(x(.08), z, .24), G(x(w - .08), z, .88)], .03, rail, n=6, k=1))
    p += [box((.10, .035, .74), wood, G(x(u), z - .035, .56), .02, seg=1) for u in np.linspace(.2, w - .2, 4)]
    return p + [cut(SHOE * .24, .03, mat("ceramic_shoe", GOLD), G(x(w / 2), z + .05, .62), bevel=.008, k=2)] if s < 0 else p + [cut(HEART * .20, .03, mat("ceramic_shoe", CORAL), G(x(w / 2), z + .05, .62), bevel=.008)]


SHOE = np.array([(np.cos(a) * .5, np.sin(a) * .5) for a in np.radians(np.linspace(-52, 232, 14))] + [(np.cos(a) * .27, np.sin(a) * .27 + .02) for a in np.radians(np.linspace(238, -58, 12))])


def _paddock(rng):
    """Die Weide: runder Holzzaun aus Pfosten und Stangen, Torbogen, Bueschel und Klee."""
    x0, z0, w, d = PADDOCK
    x0, z0, x1, z1 = x0 - .12, z0 - .12, x0 + w + .12, z0 + d + .12
    post, rail, cap = mat("wood_post", "A8764A"), mat("wood_pole", "C99A66"), mat("wood_cap", "E8C795")
    p, low = [], []
    for a, b in (((x0, z1), (x0, z0)), ((x0, z0), (x1, z0)), ((x1, z0), (x1, z1))):
        a, b = np.array(a), np.array(b)
        n = int(round(np.linalg.norm(b - a) / 1.95))
        q = [a + (b - a) * i / n for i in range(n + 1)]
        for i, at in enumerate(q):
            p += [lathe([(.10, 0), (.085, .5), (.085, 1.12), (1e-4, 1.18)], post, G(*at), n=9, k=1), lathe([(.105, 0), (.10, .05), (1e-4, .09)], cap, G(*at, 1.13), n=9, k=1)]
            if i < n:
                for h in (.36, .72, 1.02):
                    p.append(tube([G(*at, h + .02 * np.sin(i * 2 + h * 9)), G(*(at + q[i + 1]) / 2, h - .012), G(*q[i + 1], h + .02 * np.sin(i * 2 + 2 + h * 9))], .046, rail, n=7, k=1))
    for s in (-1, 1):                                                   # Torpfosten mit Bogen und Schild
        x = GATE[0] + s * (GATE_WIDTH / 2 + .13)
        p += [lathe([(.13, 0), (.105, .3), (.10, 2.2), (1e-4, 2.24)], post, G(x, GATE[1]), n=11, k=1), ball(.24, mat("ceramic_knob", GOLD), G(x, GATE[1], 2.30), n=(10, 7))]
    arch = [tube([G(GATE[0] - 1.16, GATE[1], 2.02), G(GATE[0], GATE[1], 2.20), G(GATE[0] + 1.16, GATE[1], 2.02)], .07, rail, n=9, k=4)]                                      # eigenes Stueck: wird blass, wenn es das Pony verdeckt
    arch += [box((.92, .06, .34), cap, G(GATE[0], GATE[1] + .06, 1.90), .05, seg=2)] + [cut(SHOE * .27, .03, mat("ceramic_shoe", GOLD), G(GATE[0] + dx, GATE[1] + .10, 1.90), bevel=.008, k=2) for dx in (-.26, 0, .26)]
    arch += [tube([G(GATE[0] + dx, GATE[1] + .03, 2.04), G(GATE[0] + dx, GATE[1] + .03, 2.17)], .012, mat("fabric_rope", CREAM), n=5, k=1) for dx in (-.36, .36)]
    for i in range(8):                                                  # Trittsteine durch das Tor
        x, z = GATE[0] + .10 * np.sin(i * 2.3), GATE[1] + 1.9 - i * .55
        low.append(pillow((.70 + .08 * np.sin(i * 2.1), .44, .06), mat("plain_step" + str(i % 3), ("DDD3C4", "CFC5B6", "E6DDCF")[i % 3]), G(x, z, .010), (0, 0, i * 23), (.5, .7), (14, 6)))
    for i in range(120):                                                # Hohes Gras, Klee und Loewenzahn
        x, z = rng.uniform(x0 + .5, x1 - .5), rng.uniform(z0 + .4, z1 - .4)
        if abs(x - GATE[0]) < 1.1 and z > z1 - 2.2:
            continue
        if i % 4:
            low += _tuft(G(x, z), rng.uniform(.14, .27), i)
        else:
            low += [q for k in range(3) for q in _flower(G(x + rng.uniform(-.4, .4), z + rng.uniform(-.4, .4)), rng.uniform(.10, .18), ("F6C945", "F3A9BE", "FBF3E6")[i // 4 % 3], 0, "F2BC4B")]
    for x, z, r, seed in ((-12.9, -18.6, 1.15, 31), (12.9, -18.7, 1.05, 32), (-13.2, -13.4, .9, 33), (13.2, -12.4, .95, 34), (4.6, -18.9, .9, 35), (-5.4, -18.9, .95, 36)):
        p += _crown(G(x, z, r * .5), r * .8, seed=seed, count=5, n=(12, 8))      # Buesche aussen am Zaun
    return p, low, arch


def garden_scene():
    rng = np.random.default_rng(11)
    p, low = _fence(), _pond()                                           # low: Flaches und Blumen, wirft keinen Schatten
    meadow = _paddock(np.random.default_rng(29))
    for i, (c, w, d) in enumerate(BEDS):
        low += _bed(c, w, d, i + 1)
    for i, ((x, z), r) in enumerate(BUSHES):
        p += _crown(G(x, z, r * .5), r * .8, seed=i, count=5, n=(12, 8))
        if i % 2 == 0:                                                  # Bluehende Buesche
            for k in range(9):
                a, v = k * 2.4 + i, rng.uniform(.0, .95)
                p.append(ball(.13, mat("plush_bloom" + str(i % 3), (PINK, CREAM, LILAC)[i % 3]), np.array(G(x, z, r * .5)) + _on_crown(r * .8, i, 5, (np.cos(a) * np.cos(v), np.sin(a) * np.cos(v), np.sin(v))) * .99, n=(7, 5)))
    for i, ((x, z), r) in enumerate(STONES):
        p += [_stone(G(x, z, rise(x, z)), r, i), _stone(G(x + r * 1.1, z + r * .5, rise(x, z)), r * .5, i + 20, "D8D0C4")]
    for i, (x, z) in enumerate(PATH):                                   # Trittsteine
        low.append(pillow((.78 + .1 * np.sin(i * 2.1), .60 + .07 * np.cos(i * 1.7), .07), mat("plain_step" + str(i % 3), ("DDD3C4", "CFC5B6", "E6DDCF")[i % 3]), G(x + .06 * np.sin(i * 3), z, rise(x, z) + .012), (0, 0, i * 37), (.5, .7), (14, 6)))
    # Terrasse vor der Tuer
    for i in range(4):
        for k in range(2):
            low.append(box((.92, .62, .06), mat("plain_tile" + str((i + k) % 2), ("E3D3BE", "D6C3AB")[(i + k) % 2]), G(DOOR_X - 1.44 + i * .96, 8.62 - k * .66 + .1, .015), .03, seg=2))
    taken = [(x, z, .5) for x, z in PATH] + [(*POND[0], 2.6)] + [(DOOR_X, 8.4, 2.2)]
    free = lambda x, z: all(np.hypot(x - a, z - b) > r for a, b, r in taken)
    for i in range(150):                                                # Gras und Gaensebluemchen auf der Wiese
        x, z = rng.uniform(-11.4, 11.4), rng.uniform(-8.6, 8.2)
        if not free(x, z):
            continue
        if i % 3:
            low += _tuft(G(x, z, rise(x, z)), rng.uniform(.12, .22), i)
        else:
            low += [q for k in range(3) for q in _flower(G(x + rng.uniform(-.35, .35), z + rng.uniform(-.35, .35), rise(x, z)), rng.uniform(.10, .18), ("FBF3E6", "F6D58A", "F3A9BE")[i // 3 % 3], 0, "F2BC4B")]
    return {"garden_scene": p, "low": low, "wing_left_gate": _wing(-1), "wing_right_gate": _wing(1), "paddock": meadow[0], "paddock_low": meadow[1], "paddock_arch": meadow[2], **{n: _tree(G(*at, rise(*at)), s, i * 3 + 1, "E2574C" if i == 0 else None) for i, (n, (at, s)) in enumerate(TREES.items())}, "far": _far()}


def _far():
    """Weit draussen: Huegel, runde Baeume und Wolken. Wirft keinen Schatten."""
    rng = np.random.default_rng(3)
    p = []
    for i in range(15):
        a = i * 2 * np.pi / 15 + .1
        r = 38 + 5 * np.sin(i * 2.1)
        p.append(ball((22, 22, 9 + 3.5 * np.sin(i * 1.7)), mat("plain_hill" + str(i % 3), ("A9CF92", "9BC588", "B7D8A0")[i % 3]), (np.cos(a) * r, np.sin(a) * r, -.6), n=(20, 9)))
    for i in range(46):
        a, r = i * 2.39996, 15.5 + 5.5 * ((i * .618) % 1)
        x, y = np.cos(a) * r * 1.12, np.sin(a) * r
        if y < -7.5 and abs(x) < 13:                                    # dort steht das Haus
            continue
        if abs(x) < 15 and 7 < y < 20.5:                                # und dort die Weide
            y = 20.5 + (y - 7) * .25
        s = rng.uniform(1.3, 2.3)
        p += [tube([(x, y, 0), (x, y, s * .8)], .13 * s, mat("wood_bark", "9C6B46"), n=6, k=1), ball((s * 1.5, s * 1.5, s * (1.6 if i % 3 else 2.3)), mat("plush_far" + str(i % 4), GREENS[i % 4]), (x, y, s * (1.35 if i % 3 else 1.6)), n=(12, 9))]
    for i in range(9):
        a = i * 2 * np.pi / 9 + .3
        at = np.array([np.cos(a) * 52, np.sin(a) * 52, 17 + 4 * np.sin(i * 2.7)])
        side = np.array([-np.sin(a), np.cos(a), 0])
        p += [ball((s, s, s * .6), mat("glow_cloud", "FFFDF8"), at + side * o + [0, 0, h], n=(12, 7)) for s, o, h in ((7, 0, 0), (5, -4, -.6), (5.4, 4, -.5), (3.4, 6.8, -1), (3.2, -6.6, -1))]
    return p


def garden_house():
    """Die Rueckseite des Hauses mit der Gartentuer; steht vor der Rueckwand des Wohnzimmers. Tuerfluegel setzt das Spiel ein."""
    w, h, dw, dh, x0 = 15.4, 4.15, 2.02, 2.68, DOOR_X
    wall, trim, wood = mat("plain_plaster", "FBEBD2"), mat("plain_trim", "FFFAF0"), mat("wood_leg", DARK)
    left, right = -w / 2, w / 2
    a, b = x0 - dw / 2, x0 + dw / 2
    y = -.15
    seg = lambda x1, x2, z1, z2: box((x2 - x1, .3, z2 - z1), wall, ((x1 + x2) / 2, y, (z1 + z2) / 2), .01, seg=1)
    p = [seg(left, a, 0, h), seg(b, right, 0, h), seg(a, b, dh, h), box((a - left + .05, .36, .42), mat("plain_base", "CBB9A2"), ((left + a) / 2 - .02, y, .2), .04, seg=2), box((right - b + .05, .36, .42), mat("plain_base", "CBB9A2"), ((right + b) / 2 + .02, y, .2), .04, seg=2)]
    # Blick hinein: ein warmer Flur
    p += [box((dw + .3, .06, dh + .2), mat("plain_inside", "EBC9A4"), (x0, -1.35, dh / 2), .01, seg=1), box((dw + .3, 1.2, .04), mat("wood_floor", "C98F5C"), (x0, -.75, .0), .01, seg=1)]
    p += [box((.06, 1.2, dh + .1), mat("plain_inside2", "E0B991"), (x0 + s * (dw / 2 + .08), -.75, dh / 2), .01, seg=1) for s in (-1, 1)]
    for cx, ww in ((-3., 2.3), (-6.2, 1.1), (5.9, 1.5)):                   # Fenster mit Laeden und Blumenkasten
        cz, wh = 2.2, 1.6
        p += [box((ww + .2, .1, wh + .2), trim, (cx, .02, cz), .03, seg=2), box((ww - .06, .06, wh - .06), mat("ceramic_pane", "9CC9DD"), (cx, .055, cz), .02, seg=2)]
        p += [box((.07, .08, wh), trim, (cx, .08, cz), .02, seg=1), box((ww, .08, .07), trim, (cx, .08, cz + .12), .02, seg=1)]
        for s in (-1, 1):
            p += [box((.5, .07, wh + .16), mat("wood_shutter", TEAL), (cx + s * (ww / 2 + .38), .06, cz), .03, seg=2)] + [box((.36, .05, .08), mat("wood_slat", "7DBDBB"), (cx + s * (ww / 2 + .38), .10, cz - wh / 2 + .22 + i * .24), .02, seg=1) for i in range(6)]
        p += [box((ww + .1, .32, .26), mat("wood_flowerbox", WOOD), (cx, .22, cz - wh / 2 - .22), .04, seg=2)]
        for i in range(int(ww / .2)):
            fx = cx - ww / 2 + .12 + i * .2
            p += [ball((.24, .24, .2), mat("plush_leaf", GREENS[i % 4]), (fx, .24, cz - wh / 2 - .04), n=(8, 6)), ball(.15, mat("plush_bloom" + str(i % 3), (PINK, CORAL, CREAM)[i % 3]), (fx, .30, cz - wh / 2 + .08), n=(7, 5))]
    for s in (-1, 1):                                                   # Tuerrahmen und Lampe
        p.append(box((.18, .12, dh + .1), trim, (x0 + s * (dw / 2 + .08), .04, dh / 2 + .02), .03, seg=2))
    p += [box((dw + .5, .14, .2), trim, (x0, .05, dh + .12), .04, seg=2), box((dw + .3, .5, .1), mat("plain_base", "CBB9A2"), (x0, .2, .03), .03, seg=2)]
    p += [tube([(x0 + 1.5, .02, 2.5), (x0 + 1.5, .22, 2.6), (x0 + 1.5, .26, 2.45)], .025, wood, n=8), ball((.2, .2, .26), mat("glow_lamp", "FFE9B0"), (x0 + 1.5, .26, 2.3), n=(12, 8))]
    # Dach mit runden Ziegelreihen, vorn ein Giebel ueber der Tuer
    slope, rows = np.radians(38), 9
    for i in range(rows):
        t = i / rows
        yy, zz = .55 - t * 4.2 * np.cos(slope), h - .16 + t * 4.2 * np.sin(slope)
        p.append(box((w + .9, .62, .13), mat("wood_tile" + str(i % 2), ("D9826A", "CF7460")[i % 2]), (0, yy, zz), .06, (-38, 0, 0), 2))
        for k in range(int((w + .9) / .55)):
            p.append(ball((.50, .30, .10), mat("wood_tile" + str((i + 1) % 2), ("D9826A", "CF7460")[(i + 1) % 2]), (-w / 2 - .2 + k * .55 + (i % 2) * .27, yy + .24, zz - .13), (-38, 0, 0), n=(8, 5)))
    p += [box((w + .9, .14, .2), trim, (0, .60, h - .28), .04, seg=2)]
    for s in (-1, 1):
        p.append(cut(np.array([(-.2, 0), (2.7, 0), (2.7, 2.1)]), .2, wall, (s * (w / 2 - .1), 0, h), (0, 0, -90), .01, 1))
    p += [box((.7, .7, 1.5), mat("plain_chimney", "D8A58C"), (-4.6, -1.9, 6.2), .05, seg=2), box((.86, .86, .16), trim, (-4.6, -1.9, 6.95), .05, seg=2)]
    return p + [cut(HEART * .42, .06, mat("wood_shutter", CORAL), (x0, .10, dh + .62), bevel=.015)]


def butterfly():
    """Ein Fluegel, waagerecht, Koerper bei x = 0; den zweiten spiegelt das Spiel. Weiss, die Farbe kommt im Spiel dazu."""
    up = cut(np.array([(0, .01), (.05, .10), (.13, .13), (.15, .06), (.08, 0)]), .006, mat("glow_wing", "FFFFFF"), (0, 0, 0), (-90, 0, 0), .002, 3)
    low = cut(np.array([(0, 0), (.08, 0), (.115, -.05), (.07, -.10), (.02, -.05)]), .006, mat("glow_wing", "F4ECFF"), (0, 0, 0), (-90, 0, 0), .002, 3)
    return [up, low, ball((.016, .13, .016), mat("glow_body", "5A4038"), (0, 0, .004), n=(6, 5))]


# --- Schlafen und Liegen ----------------------------------------------------------------------------------------------------

def garden_doghouse():
    """Hundehuette, gross genug fuer den Fuchs; Eingang vorn, Knochen am Giebel. Der Boden liegt auf 0,07."""
    w, d, h = 1.55, 1.75, 1.0
    wall, plank, trim = mat("wood_wall", "E3B77F"), mat("wood_line", "D3A36B"), mat("wood_trim", CREAM)
    p = [box((w, d, .07), mat("wood_floor", WOOD), (0, 0, .035), .02), pillow((w - .2, d - .2, .10), mat("plush_mat", "F0C9A8"), (0, .02, .07), e=(.3, .3))]
    for s in (-1, 1):
        p += [box((.07, d, h), wall, (s * (w / 2 - .035), 0, h / 2), .02)] + [box((.02, d - .02, .025), plank, (s * w / 2, 0, z), .008, seg=1) for z in (.25, .5, .75)]
    p += [box((w, .07, h), wall, (0, d / 2 - .035, h / 2), .02)]
    top = .92
    gable = lambda y, hole: cut(np.array([(-w / 2, 0), (-.46, 0), (-.46, .52), (-.40, .74), (-.24, .88), (0, top), (.24, .88), (.40, .74), (.46, .52), (.46, 0), (w / 2, 0), (w / 2, h), (0, h + .62), (-w / 2, h)] if hole else [(-w / 2, h - .05), (w / 2, h - .05), (0, h + .62)]), .07, wall, (0, y, 0), bevel=.01, k=1)
    p += [gable(-d / 2 + .035, True), gable(d / 2 - .035, False)]
    p.append(tube([(-.47, -d / 2 - .01, .03), (-.47, -d / 2 - .01, .52), (-.41, -d / 2 - .01, .75), (-.25, -d / 2 - .01, .89), (0, -d / 2 - .01, .935), (.25, -d / 2 - .01, .89), (.41, -d / 2 - .01, .75), (.47, -d / 2 - .01, .52), (.47, -d / 2 - .01, .03)], .035, trim, n=8, k=3))
    a = np.degrees(np.arctan2(.62, w / 2))
    ln = np.hypot(.62, w / 2) + .22
    for s in (-1, 1):
        mid = (s * (w / 4 + .04), 0, h + .34)
        p.append(box((ln, d + .28, .08), mat("wood_roof", CORAL), mid, .035, (0, s * a, 0)))
        for i in range(3):
            t = (i - 1) * .3
            p.append(box((.05, d + .30, .03), mat("wood_roof2", "D97560"), (mid[0] + t * np.cos(np.radians(a)), 0, mid[2] - s * t * np.sin(np.radians(a)) + .045), .012, (0, s * a, 0), 1))
    p.append(tube([(0, -d / 2 - .15, h + .68), (0, d / 2 + .15, h + .68)], .06, trim, n=10, k=1))
    return p + [cut(BONE * .36, .05, trim, (0, -d / 2 - .02, h + .24), bevel=.015)]


def garden_dogbed():
    """Wetterfestes Kissen auf einem Holzpodest."""
    p = [box((1.78, 1.5, .09), mat("wood_body", WOOD), (0, 0, .055), .03)] + [box((1.70, .22, .03), mat("wood_plank", LIGHT), (0, -.6 + i * .24, .105), .01, seg=1) for i in range(6)]
    p += [box((.12, .12, .06), mat("wood_leg", DARK), (s * .78, t * .64, .03), .02, seg=1) for s in (-1, 1) for t in (-1, 1)]
    p += [pillow((1.52, 1.26, .20), mat("plush_outdoor", "7FB3B0"), (0, 0, .15), e=(.3, .35), n=(36, 12)), pillow((1.30, .30, .22), mat("plush_roll", "F2B661"), (0, .52, .27), e=(.6, .4), n=(28, 12))]
    return p + [paw(.40, mat("plush_bedpaw", "A9D2CF"), (0, -.08, .248), (-90, 0, 0), .014)]


def garden_cat_lounger():
    """Haengematte im Holzrahmen; Liegeflaeche auf 0,42."""
    wood, light = mat("wood_body", WOOD), mat("wood_light", LIGHT)
    p = []
    for s in (-1, 1):
        p += [tube([(s * .62, -.40, 0), (s * .56, -.22, .52)], .035, wood, n=10, k=1), tube([(s * .62, .40, 0), (s * .56, .22, .52)], .035, wood, n=10, k=1), tube([(s * .56, -.30, .52), (s * .56, .30, .52)], .035, light, n=10, k=1), ball(.09, mat("ceramic_knob", CORAL), (s * .56, -.31, .52), n=(10, 8)), ball(.09, mat("ceramic_knob", CORAL), (s * .56, .31, .52), n=(10, 8))]
    p += [tube([(-.62, y, .06), (.62, y, .06)], .026, wood, n=8, k=1) for y in (-.36, .36)]
    bm = bmesh.new()
    xs, ys = np.linspace(-.55, .55, 13), np.linspace(-.30, .30, 7)
    grid = [[bm.verts.new((x, y, .52 - .11 * (1 - (x / .55) ** 2) + .03 * (y / .30) ** 2)) for y in ys] for x in xs]
    for i in range(12):
        for k in range(6):
            bm.faces.new((grid[i][k], grid[i + 1][k], grid[i + 1][k + 1], grid[i][k + 1]))
    from .kit import _finish_sheet
    p.append(_finish_sheet(bm, .03, mat("fabric_hammock", "F6B95A")))
    return p + [box((.13, .60, .012), mat("fabric_stripe", CREAM), (x, 0, .425 + .11 * (x / .55) ** 2 + .012), .005, (0, -np.degrees(np.arctan(.4 * x)), 0), 1) for x in (-.3, 0, .3)]


def garden_cat_deck():
    """Sonnendeck mit zwei Stufen: 0,34 und 0,72."""
    wood, light = mat("wood_body", WOOD), mat("wood_light", LIGHT)
    p = []
    for x, z, w, c in ((-.34, .34, .62, "A9D2C4"), (.34, .72, .66, "F3B7A0")):
        p += [box((.07, .07, z - .05), wood, (x + a * (w / 2 - .06), b * .27, (z - .05) / 2), .02, seg=2) for a in (-1, 1) for b in (-1, 1)]
        p += [box((w, .66, .06), light, (x, 0, z - .05), .025), pillow((w - .06, .60, .07), mat("plush_deck" + c, c), (x, 0, z - .015), e=(.35, .4))]
    p += [tube([(.62, .28, .7), (.62, .28, 1.42)], .022, wood, n=8, k=1), lathe([(.52, 1.33), (.50, 1.35), (.28, 1.47), (1e-4, 1.52)], mat("fabric_shade", "F6D58A"), (.5, .22, 0), n=8, k=1)]
    return p + [ball(.08, mat("ceramic_knob", CORAL), (.5, .22, 1.53), n=(10, 8))]


# --- Klettern und Kratzen -----------------------------------------------------------------------------------------------------

def garden_stump():
    """Baumstumpf; oben auf 0,36."""
    r = .36
    p = [lathe([(r * 1.35, 0), (r * 1.12, .06), (r, .16), (r * .98, .33), (r * .93, .355), (1e-4, .355)], mat("wood_bark", "9C6B46"), n=26, k=3, wave=lambda a, t: .05 * np.sin(a * 7) * (1 - t * .6))]
    p += [lathe([(r * q, .352 + i * .003), (r * (q - .06), .362 + i * .003), (1e-4, .362 + i * .003)], mat("wood_ring" + str(i % 2), ("EBCB9B", "D9B27C")[i % 2]), n=26, k=1) for i, q in enumerate((.90, .68, .46, .24))]
    p += [tube([(np.cos(a) * r, np.sin(a) * r, .10), (np.cos(a) * r * 1.6, np.sin(a) * r * 1.6, .01)], [.10, .03], mat("wood_bark", "9C6B46"), n=8, k=1) for a in (.6, 2.5, 4.4)]
    return p + [lathe([(.012, 0), (.022, .06), (.02, .08)], mat("plain_stalk", CREAM), (-.42, -.18, .02), n=8, k=1), ball((.15, .15, .10), mat("ceramic_cap", CORAL), (-.42, -.18, .13), n=(12, 8))] + [ball((.03, .03, .02), mat("ceramic_dot", CREAM), (-.42 + np.cos(a) * .045, -.18 + np.sin(a) * .045, .168), n=(6, 4)) for a in (0, 2.1, 4.2)]


def garden_climb_tower():
    """Klettergeruest aus Baumstaemmen, drei Stufen: 0,42, 0,86 und 1,30."""
    bark, light = mat("wood_bark", "A9784F"), mat("wood_light", LIGHT)
    p = [lathe([(.95, 0), (.93, .05), (1e-4, .055)], mat("plush_moss", "86B56B"), n=30, k=1, scale=(1.05, .72, 1))]
    for x, y, z, r, c in ((-.58, -.12, .42, .30, "A9D2C4"), (.06, .16, .86, .30, "F6D58A"), (.64, -.10, 1.30, .32, "F3B7A0")):
        p += [tube([(x, y, 0), (x + .015, y, z * .5), (x, y, z - .05)], [.13, .115, .125], bark, n=14, k=2), lathe([(r, z - .06), (r * 1.03, z - .03), (r * .96, z), (1e-4, z)], light, (x, y, 0), n=26, k=1), lathe([(r * .82, z), (r * .78, z + .025), (1e-4, z + .025)], mat("plush_top" + c, c), (x, y, 0), n=24, k=1)]
    p += [tube([(-.58, -.12, .28), (.06, .16, .60)], .03, light, n=8, k=1), tube([(.06, .16, .62), (.64, -.10, .95)], .03, light, n=8, k=1)]
    p += _rope((.64, -.10), .12, .78, .125)
    return p + [tube([(.64, -.40, 1.28), (.64, -.42, .98)], .012, mat("fabric_string", CREAM), n=5, k=1), ball(.12, mat("plush_pompon", TEAL), (.64, -.42, .92), n=(12, 8))]


def garden_scratch_log():
    """Kratzstamm mit Sisal, oben ein Blatt; halb so gross wie die Kratzsaeule in der Katzenecke, weil hier die Meter des Zimmers gelten."""
    p = [lathe([(.24, 0), (.26, .02), (.23, .06), (1e-4, .065)], mat("wood_light", LIGHT), n=24, k=2)]
    p += [tube([(0, .02, .05), (0, .02, .92)], .085, mat("wood_bark", "9C6B46"), n=14, k=1), tube([(.05, .04, .7), (.17, .04, .86)], [.04, .025], mat("wood_bark", "9C6B46"), n=8, k=1)]
    a = np.linspace(0, 2 * np.pi * 15, 15 * 9 + 1)
    p.append(tube([(np.cos(q) * .088, .02 + np.sin(q) * .088, .14 + .52 * i / (len(a) - 1)) for i, q in enumerate(a)], .019, mat("fabric_rope", "D8BE94"), k=1, n=5))
    return p + [ball((.20, .20, .06), mat("plush_top", "EBCB9B"), (0, .02, .93), n=(14, 8)), ball((.15, .07, .03), mat("plush_leaf", GREENS[1]), (.22, .04, .89), (0, -30, 0), n=(8, 5)), ball((.12, .06, .03), mat("plush_leaf", GREENS[0]), (.20, .04, .82), (0, 20, 20), n=(8, 5))]


def garden_tunnel():
    """Spieltunnel aus Stoff mit Holzreifen, gross genug fuer den Fuchs."""
    r, ln = .62, 2.2
    p = []
    n = 8
    for i in range(n):                                                  # Stoffbahnen als offene Boegen
        x0, x1 = -ln / 2 + ln * i / n, -ln / 2 + ln * (i + 1) / n
        bm = bmesh.new()
        ang = np.linspace(-.25, np.pi + .25, 22)
        rows = [[bm.verts.new((x, np.cos(q) * r * k, max(np.sin(q) * r * k + .42, 0))) for q in ang] for x, k in ((x0, 1.), ((x0 + x1) / 2, .97), (x1, 1.))]
        for a, b in zip(rows, rows[1:]):
            for k in range(len(ang) - 1):
                bm.faces.new((a[k], a[k + 1], b[k + 1], b[k]))
        from .kit import _finish_sheet
        c = ("7FBF9E", "F6D58A", "EC8C78", "8FC1D6")[i % 4]
        p.append(_finish_sheet(bm, .02, mat("fabric_tunnel" + c, c)))
    for x in (-ln / 2, 0, ln / 2):
        p.append(tube([(x, np.cos(q) * (r + .02), max(np.sin(q) * (r + .02) + .42, .02)) for q in np.linspace(-.72, np.pi + .72, 18)], .035, mat("wood_light", LIGHT), n=8, k=1))
    return p


# --- Moebel ---------------------------------------------------------------------------------------------------------------

def garden_bench():
    """Gartenbank; Sitz auf 0,46."""
    wood, leg = mat("wood_plank", LIGHT), mat("wood_leg", DARK)
    p = [box((1.8, .13, .05), wood, (0, y, .435), .02, seg=2) for y in (-.24, -.09, .06)] + [box((1.8, .05, .13), wood, (0, .20 + i * .02, .62 + i * .17), .02, (-10, 0, 0), 2) for i in range(3)]
    for s in (-1, 1):
        p += [box((.08, .08, .44), leg, (s * .78, -.24, .22), .02, seg=2), box((.08, .09, 1.08), leg, (s * .78, .24, .54), .02, (-7, 0, 0), 2), box((.08, .56, .06), leg, (s * .78, -.01, .39), .02, seg=2), tube([(s * .78, .20, .70), (s * .78, -.05, .72), (s * .78, -.24, .66), (s * .78, -.24, .44)], .032, leg, n=8, k=3)]
    return p + [pillow((.42, .16, .40), mat("plush_cushion", CORAL), (-.52, .10, .66), (-16, 0, 8), (.6, .5), (20, 12)), cut(HEART * .24, .04, mat("wood_heart", CORAL), (0, .185, .81), (-10, 0, 0), .012)]


def garden_table():
    """Runder Tisch mit Sonnenschirm, Saft und Keksen."""
    wood, leg = mat("wood_plank", LIGHT), mat("wood_leg", DARK)
    p = [lathe([(.58, .60), (.60, .625), (.58, .65), (1e-4, .652)], wood, n=36, k=1)] + [tube([(np.cos(a) * .42, np.sin(a) * .42, 0), (np.cos(a) * .10, np.sin(a) * .10, .60)], .035, leg, n=8, k=1) for a in np.arange(4) * np.pi / 2 + .78]
    p.append(tube([(0, 0, .3), (0, 0, 2.25)], .03, mat("wood_pole", CREAM), n=10, k=1))
    n = 16
    for i in range(n):                                                  # Schirm in Streifen
        a, b = i * 2 * np.pi / n, (i + 1) * 2 * np.pi / n
        bm = bmesh.new()
        rows = [[bm.verts.new((np.cos(q) * r, np.sin(q) * r, z)) for r, z in ((1.12, 1.86), (.80, 2.05), (.42, 2.18), (.02, 2.25))] for q in (a, b)]
        for k in range(3):
            bm.faces.new((rows[0][k], rows[1][k], rows[1][k + 1], rows[0][k + 1]))
        from .kit import _finish_sheet
        p.append(_finish_sheet(bm, .02, mat("fabric_shade" + str(i % 2), (CORAL, CREAM)[i % 2])))
        p.append(ball((.20, .20, .13), mat("fabric_shade" + str(i % 2), (CORAL, CREAM)[i % 2]), (np.cos((a + b) / 2) * 1.09, np.sin((a + b) / 2) * 1.09, 1.84), n=(8, 5)))
    p += [ball(.10, mat("ceramic_knob", GOLD), (0, 0, 2.29), n=(10, 8)), lathe([(.065, .65), (.075, .84), (.066, .84), (.058, .67), (1e-4, .67)], mat("ceramic_cup", TEAL), (.28, -.18, 0), n=16, k=1), lathe([(.17, .655), (.19, .675), (1e-4, .672)], mat("ceramic_plate", CREAM), (-.24, -.20, 0), n=20, k=1)]
    return p + [ball((.10, .10, .045), mat("plush_cookie", "C98F5C"), (-.24 + np.cos(a) * .07, -.20 + np.sin(a) * .07, .70), n=(10, 6)) for a in (0, 2.1, 4.2)]


def garden_deckchair():
    """Liegestuhl; Liegeflaeche auf 0,34."""
    wood = mat("wood_body", WOOD)
    p = [box((.62, 1.16, .05), wood, (0, -.10, .27), .02, seg=2), pillow((.60, 1.14, .10), mat("fabric_pad", "8FC1D6"), (0, -.10, .32), e=(.35, .3)), box((.62, .78, .05), wood, (0, .66, .58), .02, (52, 0, 0), 2), pillow((.60, .78, .10), mat("fabric_pad", "8FC1D6"), (0, .62, .62), (52, 0, 0), (.35, .3)), pillow((.44, .22, .12), mat("fabric_head", CREAM), (0, .78, .88), (52, 0, 0), (.6, .5), (20, 10))]
    p += [box((.07, .07, .27), mat("wood_leg", DARK), (s * .25, y, .135), .02, seg=2) for s in (-1, 1) for y in (-.6, .36)]
    return p + [box((.60, .05, .012), mat("fabric_line", CREAM), (0, y, .372), .004, seg=1) for y in (-.5, -.2, .1)]


def garden_lantern():
    """Gartenlaterne."""
    leg = mat("wood_leg", DARK)
    p = [lathe([(.17, 0), (.18, .03), (.08, .08), (.05, .12)], leg, n=20, k=2), tube([(0, 0, .1), (0, 0, 1.20)], .035, leg, n=10, k=1), lathe([(.14, 1.2), (.15, 1.22), (.13, 1.25), (1e-4, 1.25)], leg, n=6, k=1)]
    p += [lathe([(.11, 1.25), (.14, 1.52), (1e-4, 1.525)], mat("glow_lamp", "FFE9B0"), n=6, k=1), lathe([(.21, 1.51), (.20, 1.55), (.06, 1.70), (1e-4, 1.72)], leg, n=6, k=1), ball(.07, mat("metal_gold", GOLD), (0, 0, 1.75), n=(10, 8))]
    return p + [tube([(np.cos(a) * .115, np.sin(a) * .115, 1.24), (np.cos(a) * .145, np.sin(a) * .145, 1.53)], .012, leg, n=5, k=1) for a in np.arange(6) * np.pi / 3]


# --- Futter und Wasser ----------------------------------------------------------------------------------------------------------

def garden_station():
    """Futterstelle: Steinteller mit Napf unter einem kleinen Dach. Der Napf ist so gross wie die im Zimmer."""
    p = [lathe([(.46, 0), (.47, .03), (.43, .05), (1e-4, .05)], mat("plain_stoneplate", "D8CDBE"), n=28, k=1), lathe([(.18, .05), (.20, .055), (.235, .12), (.22, .135), (.20, .12), (.17, .08), (1e-4, .075)], mat("ceramic_bowl", CORAL), n=32, k=2)]
    p += [box((.06, .06, .95), mat("wood_body", WOOD), (s * .40, .30, .47), .02, seg=2) for s in (-1, 1)]
    for s in (-1, 1):
        p.append(box((.62, .62, .05), mat("wood_roof", TEAL), (s * .26, .16, 1.02), .02, (0, s * 26, 0), 2))
    return p + [box((.86, .05, .16), mat("wood_light", LIGHT), (0, .30, .80), .02, seg=2), cut(BONE * .22, .03, mat("wood_trim", CREAM), (0, .262, .80), bevel=.008), tube([(0, -.16, 1.16), (0, .48, 1.16)], .04, mat("wood_trim", CREAM), n=8, k=1)]


def garden_trough():
    """Traenke aus Feldsteinen mit kleiner Pumpe; das Wasser steht auf 0,12."""
    p = [lathe([(.30, 0), (.31, .06), (.29, .11), (.22, .12), (.21, .07), (1e-4, .065)], mat("plain_basin", "C9C2B8"), n=30, k=1)]
    p += [ball((.17, .13, .13), mat("plain_rim" + str(i % 3), ("C9C2B8", "D8D0C4", "B9B2AA")[i % 3]), (np.cos(a) * .285, np.sin(a) * .285, .075), (0, 0, np.degrees(a) + 90), n=(9, 6)) for i, a in enumerate(np.arange(12) * np.pi / 6)]
    green = mat("ceramic_pump", TEAL)
    return p + [tube([(0, .40, 0), (0, .40, .62)], .05, green, n=12, k=1), ball(.13, green, (0, .40, .66), n=(12, 8)), tube([(0, .40, .50), (0, .24, .52), (0, .20, .44)], .028, green, n=8, k=3), tube([(.03, .40, .60), (.18, .44, .66), (.24, .46, .44)], .018, mat("metal_gold", GOLD), n=6, k=3)]


# --- Pflanzen ------------------------------------------------------------------------------------------------------------------

def garden_roses():
    """Rosenbusch."""
    p = _crown((0, 0, .36), .42, seed=2, count=6, n=(12, 8))
    for i in range(15):
        a, v = i * 2.4, .05 + .9 * ((i * .618) % 1)
        on = _on_crown(.42, 2, 6, (np.cos(a) * np.cos(v), np.sin(a) * np.cos(v), np.sin(v)))
        at = np.array([0, 0, .36]) + on
        c = ("F0708A", "F3A9BE", "FBF3E6")[i % 3]
        p += [ball(.15, mat("plush_rose" + c, c), at, n=(9, 7)), ball(.09, mat("plush_rosein" + c, {"F0708A": "D9566F", "F3A9BE": "E78BA6", "FBF3E6": "F3DDBE"}[c]), at + on * .09, n=(7, 5))]
    return p


def garden_sunflowers():
    """Drei Sonnenblumen im Topf."""
    p = [lathe([(.17, 0), (.19, .01), (.25, .27), (.265, .29), (.26, .32), (.22, .32), (1e-4, .29)], mat("ceramic_pot", TEAL), n=26, k=1)]
    for x, y, h, t in ((-.11, .03, 1.02, 10), (.12, .06, 1.24, -8), (.02, -.09, .78, 0)):
        p += [tube([(x * .4, y * .4, .28), (x * .7, y, h * .6), (x, y, h)], .018, mat("leaf_stem", "6FA052"), n=6, k=3)]
        for k in range(12):
            a = k * np.pi / 6
            p.append(ball((.055, .02, .13), mat("leaf_sun", "F6C445"), (x + np.sin(a) * .13, y - .035, h + np.cos(a) * .13), (0, np.degrees(a), 0), n=(6, 5)))
        p += [ball((.17, .06, .17), mat("leaf_seed", "8A5A38"), (x, y - .04, h), n=(12, 7))] + [ball((.20, .10, .03), mat("leaf_leaf", GREENS[1]), (x * .7 + s * .11, y, h * (.5 + .1 * s)), (0, -s * 28, 0), n=(8, 5)) for s in (-1, 1)]
    return p


def garden_lavender():
    """Lavendel im Tontopf."""
    p = [lathe([(.15, 0), (.17, .01), (.22, .22), (.235, .24), (.23, .27), (.19, .27), (1e-4, .245)], mat("ceramic_clay", "D98C66"), n=26, k=1)]
    for i in range(26):
        a, r = i * 2.4, .035 * np.sqrt(i) + .01
        at = np.array([np.cos(a) * r * .8, np.sin(a) * r * .8, .25])
        end = at + [np.cos(a) * r * .9, np.sin(a) * r * .9, .34 + .06 * np.sin(i * 1.9)]
        p += [tube([at, end], .010, mat("leaf_stem", "8DAE72"), n=4, k=1), ball((.05, .05, .15), mat("leaf_lav" + str(i % 2), ("A58FD6", "BFAEE6")[i % 2]), end, n=(6, 5))]
    return p


def garden_flowerbox():
    """Langer Blumenkasten."""
    p = [box((1.30, .40, .32), mat("wood_body", WOOD), (0, 0, .17), .04), box((1.36, .46, .05), mat("wood_light", LIGHT), (0, 0, .33), .02, seg=2), box((1.22, .32, .04), mat("plush_soil", "9A6E4C"), (0, 0, .35), .01, seg=1)] + [cut(HEART * .16, .03, mat("wood_heart", CREAM), (x, -.205, .17), bevel=.008) for x in (-.36, 0, .36)]
    for i in range(24):
        x, y = -.56 + i * .049, .10 * np.sin(i * 2.3)
        c, k = FLOWER_COLORS[i % len(FLOWER_COLORS)]
        p += _flower((x, y, .36), .18 + .10 * abs(np.sin(i * 1.7)), c, k)
    return p + [q for i in range(12) for q in _tuft((-.55 + i * .1, .05 * (-1) ** i, .36), .17, i)]


def garden_sapling():
    """Junges Apfelbaeumchen mit Holzrand."""
    p = [lathe([(.40, 0), (.42, .04), (.38, .12), (.34, .12), (1e-4, .10)], mat("wood_light", LIGHT), n=14, k=1), lathe([(.34, .10), (1e-4, .125)], mat("plush_soil", "9A6E4C"), n=20, k=1), tube([(0, 0, .1), (.03, 0, .6), (0, 0, 1.15)], [.07, .05, .04], mat("wood_bark", "9C6B46"), n=10, k=3)]
    p += _crown((0, 0, 1.45), .45, seed=7, count=6, n=(13, 9))
    return p + [ball(.12, mat("ceramic_fruit", "E2574C"), np.array([0, 0, 1.45]) + _on_crown(.45, 7, 6, (np.cos(a), np.sin(a), .5 * np.sin(a * 2.2))) * .98, n=(9, 7)) for a in np.arange(7) * .9]


# --- Spielzeug -----------------------------------------------------------------------------------------------------------------

def garden_ball():
    """Grosser, leichter Gartenball; Mittelpunkt im Ursprung."""
    r, m = .17, [mat("plain_gb" + c, c) for c in ("F2BC4B", "5FA8A8", "EC8C78", "FBF3E6", "8FA8DC", "F3A9BE")]
    p = []
    for i in range(6):
        a0 = i * np.pi / 3
        bm = bmesh.new()
        us, vs = np.linspace(a0, a0 + np.pi / 3, 7), np.linspace(-np.pi / 2 + .02, np.pi / 2 - .02, 17)
        g = [[bm.verts.new((np.cos(v) * np.cos(u) * r, np.cos(v) * np.sin(u) * r, np.sin(v) * r)) for v in vs] for u in us]
        for a in range(6):
            for b in range(16):
                bm.faces.new((g[a][b], g[a + 1][b], g[a + 1][b + 1], g[a][b + 1]))
        from .kit import _object
        p.append(_object(bm, m[i]))
    return p + [ball((.09, .09, .02), m[3], (0, 0, s * r * .985), n=(12, 6)) for s in (-1, 1)]


def garden_bone():
    """Seilknochen zum Zerren; liegt laengs Z."""
    p = []
    for i, c in enumerate((CORAL, CREAM, TEAL)):                          # drei geflochtene Straenge
        q = np.linspace(-1, 1, 41)
        p.append(tube([(np.cos(t * 9 + i * 2.094) * .028, t * .15, .06 + np.sin(t * 9 + i * 2.094) * .028) for t in q], .030, mat("fabric_strand" + c, c), n=8, k=1))
    for s in (-1, 1):
        p += [ball((.13, .12, .12), mat("fabric_knot", GOLD), (0, s * .16, .062), n=(14, 9))] + [tube([(np.cos(a) * .02, s * .20, .062 + np.sin(a) * .02), (np.cos(a) * .055, s * .28, .055 + np.sin(a) * .045)], [.018, .010], mat("fabric_fringe" + str(k % 3), (CORAL, CREAM, TEAL)[k % 3]), n=5, k=1) for k, a in enumerate(np.arange(7) * .9)]
    return p


# --- Zeichen fuer die Knoepfe -------------------------------------------------------------------------------------------------------

def place_garden():
    p = _tree((0, .1, 0), .5, 1, "E2574C") + [lathe([(.95, -.10), (.9, .0), (1e-4, .06)], mat("plush_lawn", "9BCB74"), n=30, k=1)]
    return p + [q for x, y, c, k in ((-.5, -.45, PINK, 0), (.5, -.4, GOLD, 0), (.2, -.62, CORAL, 1), (-.25, -.62, CREAM, 0)) for q in _big_flower(x, y, c)]


def _big_flower(x, y, c):
    return [tube([(x, y, .0), (x, y, .26)], .025, mat("leaf_stem", "6FA052"), n=6, k=1)] + [ball((.13, .07, .13), mat("plain_p" + c, c), (x + np.cos(a) * .10, y, .30 + np.sin(a) * .10), n=(8, 6)) for a in np.arange(5) * 1.2566] + [ball(.11, mat("plain_heart", "F6D58A"), (x, y - .03, .30), n=(8, 6))]


def place_house():
    p = [box((1.2, .9, .85), mat("plain_wall", "F8E6CC"), (0, 0, .43), .05), box((.34, .08, .56), mat("wood_door", TEAL), (.0, -.46, .30), .04), ball(.06, mat("metal_gold", GOLD), (.10, -.52, .30), n=(8, 6)), cut(np.array([(-.6, 0), (.6, 0), (0, .55)]), .86, mat("plain_wall", "F8E6CC"), (0, 0, .84), bevel=.01, k=1)]
    p += [box((1.02, 1.12, .10), mat("wood_roof", CORAL), (s * .36, 0, 1.13), .045, (0, s * 42.5, 0)) for s in (-1, 1)]
    p += [box((.24, .06, .24), mat("ceramic_pane", "9CC9DD"), (s * .38, -.46, .48), .03) for s in (-1, 1)]
    return p + [cut(HEART * .24, .05, mat("wood_roof", CORAL), (0, -.46, 1.03), bevel=.012), box((.2, .2, .4), mat("plain_chimney", "D8A58C"), (.36, .1, 1.45), .03)]


def layout():
    """Was die Regeln vom Garten wissen muessen."""
    v = lambda a: "Vector2(%.2f, %.2f)" % tuple(a)
    blocks = [[(c[0], c[1]), (w, d), .6] for c, w, d in BEDS] + [[c, (r * 1.7, r * 1.7), r * 1.4] for c, r in BUSHES] + [[c, (r * 2.2, r * 1.9), r] for c, r in STONES] + [[c, (.6 * s, .6 * s), 3.] for c, s in TREES.values()]
    (cx, cz), (rx, rz) = POND
    # Die Wiese am Teich ist rund: drei Kloetze naehern ihn an
    blocks += [[POND[0], (rx * 2.05, rz * 1.25), .16], [POND[0], (rx * 1.3, rz * 2.1), .16]]
    smell = [(-8.4, 7.1), (-6.2, 7.1), (-4.0, 7.1), (7.6, 7.1), (9.3, 7.1), (-10.1, -.2)]
    to = [(-8.4, 7.9), (-6.2, 7.9), (-4.0, 7.9), (7.6, 7.9), (9.3, 7.9), (-10.9, -.2)]
    shore = [(np.cos(a), np.sin(a)) for a in (-.25, .25, .75)]
    lines = ["class_name GardenLayout", "## Von blender_src/props/propkit/garden.py geschrieben, nicht von Hand aendern. Alles von der Gartenmitte aus (x, z).", "",
             "const SIZE := %s" % v(SIZE), "const HILL := %s" % v(HILL[0]), "const HILL_RADIUS := %.2f" % HILL[1], "const HILL_HEIGHT := %.2f" % HILL[2], "",
             "## Feste Hindernisse: [Mitte, Groesse, Hoehe].", "const BLOCKS := ["] + ["\t[%s, %s, %.2f]," % (v(c), v(s), h) for c, s, h in blocks] + ["]",
             "## Blumen zum Schnuppern: [wo man steht, wo die Blume ist].", "const FLOWERS := ["] + ["\t[%s, %s]," % (v(a), v(b)) for a, b in zip(smell, to)] + ["]",
             "## Hier laesst sich aus dem Teich trinken: Uferkante und Richtung aufs Wasser.", "const SHORE := ["] + ["\t[%s, %s]," % (v((cx + x * rx * 1.02, cz + z * rz * 1.04)), v((-x, -z))) for x, z in shore] + ["]",
             "## Schattige Plaetze unter den Baeumen und sonnige auf der Wiese.", "const SHADE := [%s]" % ", ".join(v(q) for q in ((-7.5, 3.2), (-9.9, 3.4), (8.5, 4.1))),
             "## Die Ponyweide, das Tor dorthin und der Rundweg, auf dem man das Pony durch den Garten fuehrt.", "const PADDOCK := Rect2(%.2f, %.2f, %.2f, %.2f)" % PADDOCK, "## Stuecke des Zauns (von x bis x), an denen kein Busch zwischen Kamera und Tieren steht; geschaut wird von der Mitte her.", "const FENCE_VIEWS: Array[Vector2] = [Vector2(-8.0, -6.0), Vector2(6.5, 9.0)]", "const GATE := %s" % v(GATE), "const GATE_WIDTH := %.2f" % GATE_WIDTH, "const LEAD: PackedVector2Array = [%s]" % ", ".join(v(q) for q in LEAD),
             "const SUN := [%s]" % ", ".join(v(q) for q in ((-1.8, -2.6), (1.6, -1.2), (.2, .6), (4.6, -1.0), (-4.2, 4.6), (7.0, -3.4))), ""]
    return "\n".join(lines)


def write_layout(path):
    with open(path, "w", encoding="utf-8") as f:
        f.write(layout())


SCENERY = [garden_scene, garden_house, butterfly]
GARDEN = SCENERY + [garden_doghouse, garden_dogbed, garden_cat_lounger, garden_cat_deck, garden_stump, garden_climb_tower, garden_scratch_log, garden_tunnel, garden_bench, garden_table, garden_deckchair, garden_lantern,
                    garden_station, garden_trough, garden_roses, garden_sunflowers, garden_lavender, garden_flowerbox, garden_sapling]
TOYS = [garden_ball, garden_bone]
SYMBOLS = [place_garden, place_house]
