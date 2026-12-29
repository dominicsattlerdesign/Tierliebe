"""Aquarien und alles, was hineingehoert.

Die Becken sind in Metern des Wohnzimmers gebaut. Ihr Inhalt steht in Fisch-Metern: Der Goldfisch ist dort knapp 1,3
lang und 0,6 hoch; das Spiel verkleinert Tier und Einrichtung gemeinsam (Aquarium.scale_in_room).
Material "leaf" wiegt sich im Wasser: Je hoeher ein Punkt liegt, desto weiter (game/props/leaf.gdshader).
"""
import bmesh
import numpy as np
from .hamster import _arch, _dome
from .kit import *
from .kit import _finish_sheet, _object

GOLD, TEAL, CORAL, CREAM, SAND = "F2BC4B", "5FA8A8", "EC8C78", "FBF3E6", "F6EBDA"
WOOD, DARK, LIGHT = "D9A066", "A8703F", "E8BE8A"
STONE, STONE2, STONE3 = "A9B0B5", "8F989F", "C6C4BC"
# Innenmass (Breite, Tiefe, Hoehe) in Metern des Wohnzimmers und Hoehe der Bodenplatte; passend zu game/data/items/tank_*.tres
TANKS = {"tank_small": (1.00, .62, .60), "tank_medium": (1.30, .74, .70), "tank_large": (1.60, .84, .80), "tank_premium": (1.95, .96, .92),
         "tank_betta": (.86, .56, .60)}
GLASS_AT = .50


def _tank(size, body, top, trim, knob, feet):
    """Schraenkchen mit rahmenlosem Glasbecken und schmaler Lampe. Das Teil "water" zeigt nur im Symbol Wasser,
    im Spiel tritt dafuer WaterBody ein."""
    w, d, h = size
    p = [box((w + .14, d + .12, GLASS_AT - .16), body, (0, 0, .09 + (GLASS_AT - .16) / 2), .035), box((w + .20, d + .18, .05), top, (0, 0, GLASS_AT - .045), .022)]
    p += [tube([(sx * (w / 2 - .03), sy * (d / 2 - .05), .11), (sx * (w / 2), sy * (d / 2 - .02), 0)], [.042, .030], feet, k=2) for sx in (-1, 1) for sy in (-1, 1)]
    doors = 2 if w < 1.5 else 3
    each = (w + .04) / doors
    for i in range(doors):
        x = (i - (doors - 1) / 2) * each
        p += [box((each - .035, .03, GLASS_AT - .24), top, (x, -d / 2 - .062, .09 + (GLASS_AT - .16) / 2), .016),
              cut(FISH * .13, .03, knob, (x, -d / 2 - .086, .09 + (GLASS_AT - .16) / 2), bevel=.008)]
    z0, z1, t = GLASS_AT - .02, GLASS_AT + h, .012
    for z, thick, high in ((z0 + .018, .034, .036), (z1 + .004, .026, .024)):                 # schmale Rahmen unten und oben
        p += [box((w + 2 * thick, thick, high), trim, (0, s * (d / 2 + thick / 2), z), .008) for s in (-1, 1)]
        p += [box((thick, d, high), trim, (s * (w / 2 + thick / 2), 0, z), .008) for s in (-1, 1)]
    glass = mat("pane_clear", "D3EEF2", .06)
    p += [box((w + 2 * t, t, h), glass, (0, s * (d / 2 + t / 2), GLASS_AT + h / 2), .002) for s in (-1, 1)]
    p += [box((t, d, h), glass, (s * (w / 2 + t / 2), 0, GLASS_AT + h / 2), .002) for s in (-1, 1)]
    # Lampe: Leiste auf zwei Buegeln, weit genug hinten, dass man von oben hineinsieht
    y = d * .20
    p += [box((w * .72, .085, .030), trim, (0, y, z1 + .105), .013), box((w * .68, .060, .010), mat("glow_lamp", "FFF7E0"), (0, y, z1 + .087), .004)]
    for s in (-1, 1):
        p.append(tube([(s * w * .30, d / 2 + .012, z1 - .02), (s * w * .30, d / 2 + .015, z1 + .06), (s * w * .30, y + .10, z1 + .118), (s * w * .30, y, z1 + .118)], .009, trim, n=8, k=4))
    return p, {"water": [box((w - .004, d - .004, h * .90), mat("pane_water", "7CCBDD", .42), (0, 0, GLASS_AT + h * .45), .004),
                         box((w - .01, d - .01, .05), mat("plain_ground", "F1E6D2"), (0, 0, GLASS_AT + .028), .01)]}


def tank_small():
    p, more = _tank(TANKS["tank_small"], mat("wood_body", WOOD), mat("wood_light", LIGHT), mat("plain_rim", "F4EFE6"), mat("ceramic_knob", CORAL), mat("wood_leg", DARK))
    return {"tank": p, **more}


def tank_medium():
    p, more = _tank(TANKS["tank_medium"], mat("wood_body", "7FB5B0"), mat("wood_light", "F3EBDD"), mat("plain_rim", "F4EFE6"), mat("ceramic_knob", GOLD), mat("wood_leg", WOOD))
    return {"tank": p, **more}


def tank_large():
    p, more = _tank(TANKS["tank_large"], mat("wood_body", "F3EBDD"), mat("wood_light", "E9A08C"), mat("plain_rim", "7A5A48"), mat("ceramic_knob", CREAM), mat("wood_leg", DARK))
    return {"tank": p, **more}


def tank_betta():
    """Das eigene Becken des Kampffischs."""
    p, more = _tank(TANKS["tank_betta"], mat("wood_body", "6E6AA8"), mat("wood_light", "F3EBDD"), mat("plain_rim", "F4EFE6"), mat("ceramic_knob", "E58BB0"), mat("wood_leg", WOOD))
    return {"tank": p, **more}


def tank_premium():
    w, d, h = TANKS["tank_premium"]
    gold = mat("metal_gold", GOLD)
    p, more = _tank((w, d, h), mat("wood_body", "5C7FA8"), mat("wood_light", "F6F0E4"), gold, gold, gold)
    for s in (-1, 1):
        p += [ball(.075, gold, (s * (w / 2 + .013), sy * (d / 2 + .013), GLASS_AT + h + .035)) for sy in (-1, 1)]
    p += [cut(np.array(HEART) * .13, .03, mat("ceramic_loveheart", CORAL), (0, -d / 2 - .020, GLASS_AT + h + .03), bevel=.009)]
    return {"tank": p, **more}


# --- Steine und Hoehlen ----------------------------------------------------------------------------------------------

def _scaled(parts, k):
    for ob in parts:
        ob.data.transform(Matrix.Scale(k, 4))
    return parts


def _rock(size, material, loc, seed, rough=.10, n=(20, 13)):
    """Rund geschliffener Stein."""
    ob = ball((1, 1, 1), material, n=n)
    rng = np.random.default_rng(seed)
    k, ph = rng.uniform(2, 5, (4, 3)) * rng.choice([-1, 1], (4, 3)), rng.uniform(0, 6.3, 4)
    for v in ob.data.vertices:
        c = np.array(v.co)
        v.co = c * (1 + rough * np.sum(np.sin(k @ (c * 2) + ph)) / 2) * np.array(size) + np.array(loc)
    return ob


def deco_stones():
    g = [mat("plain_a", STONE), mat("plain_b", STONE2), mat("plain_c", STONE3), mat("plain_d", "D8A98F")]
    return [_rock((.95, .75, .62), g[0], (-.12, .08, .22), 1), _rock((.62, .55, .42), g[2], (.42, -.10, .14), 2), _rock((.45, .42, .30), g[1], (-.48, -.26, .10), 3),
            _rock((.30, .28, .20), g[3], (.08, -.40, .07), 4), _rock((.48, .42, .34), g[1], (.05, .10, .60), 5)]


def _cobble(size, out, loc, material, seed):
    """Runder Pflasterstein, flach auf eine Flaeche mit der Normalen out gelegt."""
    ob = _rock(size, material, (0, 0, 0), seed, .03, (14, 10))
    ob.data.transform(Matrix.Translation(loc) @ Vector(out).to_track_quat("Z", "Y").to_matrix().to_4x4())
    return ob


def deco_cave():
    """Steinhoehle: rund gemauerte Kuppel aus weichen Pflastersteinen, um die Oeffnung ein Kranz aus dickeren."""
    wide, deep, high = .98, .92, 1.36
    dome, rim = _dome(wide, deep, high, .16, (.66, 1.12), mat("plain_wall", "7F878B"), .75, .05)
    p = [dome]
    rng = np.random.default_rng(4)
    tones = [mat("plain_a", STONE), mat("plain_b", STONE2), mat("plain_c", STONE3), mat("plain_e", "B7A793")]
    # Kranz: gleichmaessig am Rand der Oeffnung entlang, bis auf den Boden
    rim = np.array(rim, float)
    way = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(rim, axis=0), axis=1))])
    count = int(way[-1] / .235)
    for i in range(count + 1):
        q = np.array([np.interp(way[-1] * i / count, way, rim[:, k]) for k in range(3)])
        p.append(_rock((.33, .36, .33), tones[(i * 3) % 4], q + np.array([0, .02, .02]), 20 + i, .03, (16, 11)))
    # Reihen von unten nach oben, jede versetzt wie Mauerwerk
    at = lambda a, e: np.array([wide * np.cos(e) ** .75 * np.sin(a), -deep * np.cos(e) ** .75 * np.cos(a), high * np.sin(e)])
    for row, e in enumerate((.09, .31, .53, .76, 1.01, 1.28)):
        c = np.cos(e) ** .75
        n = max(int(2 * np.pi * c * .95 / .39), 5)
        for i in range(n):
            a = 2 * np.pi * (i + .5 * (row % 2)) / n + rng.uniform(-.04, .04)
            q = at(a, e)
            if q[1] < -.05 and abs(q[0]) < .80 and q[2] < 1.24 and min(np.linalg.norm(rim - q, axis=1)) < .20 or q[1] < 0 and abs(q[0]) < .64 and q[2] < 1.1:
                continue
            out = np.cross(at(a + .01, e) - at(a - .01, e), at(a, e + .01) - at(a, e - .01))
            s = rng.uniform(.94, 1.10)
            p.append(_cobble((.43 * s, .37 * s, .22), out / np.linalg.norm(out), q, tones[rng.integers(4)], 40 + row * 30 + i))
    p.append(_cobble((.46, .44, .22), (0, 0, 1), (0, 0, high + .01), tones[1], 9))
    moss = mat("plush_moss", "8DB36A")
    p += [_cobble((.52, .42, .16), (.15, .1, 1), (.25, .15, 1.43), moss, 7), _cobble((.34, .30, .13), (-.6, 0, .8), (-.70, .02, 1.05), moss, 8)]
    return p


def _tower(x, y, r, h, wall, roof, light, flag=None):
    """Runder Turm mit Zinnenkranz oder Kegeldach."""
    p = [lathe([(r * 1.10, 0), (r * 1.04, .12), (r, .25), (r * .95, h - .20), (r * 1.14, h - .06), (r * 1.14, h), (.01, h + .01)], wall, (x, y, 0), n=28, k=1)]
    if roof:
        p.append(lathe([(r * 1.30, h - .02), (r * 1.26, h + .05), (r * .72, h + r * 1.15), (.015, h + r * 2.5)], roof, (x, y, 0), n=28, k=4))
        p.append(ball(r * .30, mat("metal_gold", GOLD), (x, y, h + r * 2.55), n=(12, 8)))
    else:
        for a in np.linspace(0, 2 * np.pi, 7, False):
            p.append(box((r * .52, r * .34, .15), wall, (x + r * .98 * np.sin(a), y - r * .98 * np.cos(a), h + .05), .035, (0, 0, np.degrees(a))))
    for z in (h * .62,):
        p.append(ball((r * .52, .08, r * .80), light, (x, y - r * .97, z), n=(14, 9)))
    return p


def deco_castle():
    """Unterwasserschloss: Torbogen zum Durchschwimmen zwischen zwei Tuermen."""
    wall, pink, roof, blue = mat("plain_wall", "F1DDC4"), mat("plain_pink", "E9B7A4"), mat("ceramic_roof", "E07F73"), mat("ceramic_roof2", "5E9FB5")
    dark = mat("plain_window", "5B7F96")
    p = _tower(-.98, 0, .38, 1.75, wall, roof, dark) + _tower(.98, 0, .38, 1.45, wall, blue, dark) + _tower(.42, .52, .27, 2.15, pink, roof, dark)
    arch = [(-.70, 0), (-.70, .62)] + [(np.cos(a) * .70, .62 + np.sin(a) * .56) for a in np.linspace(np.pi, 0, 15)[1:-1]] + [(.70, .62), (.70, 0)]
    front = [(-.92, 0)] + arch + [(.92, 0), (.92, 1.42), (-.92, 1.42)]
    p += [cut(np.array(front), .30, wall, (0, y, 0), bevel=.03, k=1) for y in (-.30, .42)]
    p += [box((1.84, .95, .10), wall, (0, .06, 1.44), .03)]
    p += [box((.22, .20, .17), wall, (x, -.38, 1.55), .035) for x in np.linspace(-.52, .52, 4)]
    trim = np.array([(np.cos(a) * .74, -.47, .62 + np.sin(a) * .60) for a in np.linspace(np.pi, 0, 13)])
    p += [_rock((.17, .13, .17), pink, q, 60 + i, .05) for i, q in enumerate(trim)]
    p += [cut(np.array(HEART) * .30, .06, mat("ceramic_heart", CORAL), (0, -.47, 1.36), bevel=.015)]
    pole = mat("metal_gold", GOLD)
    p += [tube([(.42, .52, 2.80), (.42, .52, 3.12)], .014, pole, n=6, k=1), cut(np.array([(0, .12), (.30, .02), (0, -.09)]), .02, mat("fabric_flag", GOLD), (.43, .52, 3.02), bevel=.006, k=2)]
    return _scaled(p, .84)


def deco_chest():
    """Offene Schatztruhe mit Muenzen, Perlen und Edelsteinen."""
    wood, gold, dark = mat("wood_body", "B97A48"), mat("metal_gold", GOLD), mat("wood_dark", "8A5836")
    p = [box((1.05, .07, .46), wood, (0, s * .31, .25), .03) for s in (-1, 1)] + [box((.07, .66, .46), wood, (s * .50, 0, .25), .03) for s in (-1, 1)] + [box((1.0, .62, .10), dark, (0, 0, .07), .03)]
    lid = _arch(1.10, .30, .02, .06, wood, n=16, cols=5)
    lid.data.transform(Matrix.Translation((0, .34, .50)) @ Matrix.Rotation(np.radians(-62), 4, "X") @ Matrix.Translation((0, -.34, 0)))
    p.append(lid)
    for x in (-.36, .36):
        p += [box((.09, .70, .50), gold, (x, 0, .25), .02)]
        band = _arch(.09, .335, .02, .045, gold, n=16, cols=2)
        band.data.transform(Matrix.Translation((x, .34, .50)) @ Matrix.Rotation(np.radians(-62), 4, "X") @ Matrix.Translation((0, -.34, 0)))
        p.append(band)
    p += [box((.20, .06, .22), gold, (0, -.355, .36), .03), ball((.06, .04, .08), dark, (0, -.385, .37))]
    p.append(_rock((.92, .58, .34), gold, (0, 0, .42), 3, .05))
    rng = np.random.default_rng(2)
    for i in range(26):
        x, y = rng.uniform(-.38, .38), rng.uniform(-.22, .20)
        z = .59 - .55 * (x * x + y * y)
        p.append(lathe([(.001, 0), (.072, .0), (.080, .012), (.072, .024), (.001, .024)], gold, (x, y, z), (rng.uniform(-35, 35), rng.uniform(-35, 35), 0), n=14, k=1))
    p += [lathe([(.001, 0), (.055, 0), (.068, .012), (.055, .024), (.001, .024)], gold, (x, y, .01), (0, 0, 0), n=14, k=1) for x, y in ((-.30, -.52), (.22, -.60), (.48, -.46))]
    for (x, y), c in zip([(-.22, -.08), (.12, -.14), (.28, .05), (-.05, .08)], ("E8607A", "5FB0D8", "7BC48A", "F6F0E8")):
        p.append(ball(.15, mat("ceramic_gem" + c, c), (x, y, .62), n=(10, 7)))
    return p


def _branch(points, r, material):
    return tube(points, [r, r * .85, r * .75, r * .9], material, n=10, k=4)


def deco_coral():
    """Zwei weiche Korallen und ein Faecher."""
    red, yellow, violet, stone = mat("plush_red", "EC7F72"), mat("plush_yellow", "F4C063"), mat("plush_violet", "B08BC9"), mat("plain_a", STONE)
    p = [_rock((1.05, .72, .28), stone, (0, 0, .09), 11)]
    rng = np.random.default_rng(6)
    def grow(at, way, length, r, depth, material):
        end = at + way * length
        side = rng.normal(size=3) * .10
        p.append(_branch([at, at + way * length * .4 + side * .4, at + way * length * .75 + side * .5, end], r, material))
        p.append(ball(r * 2.25, material, end, n=(10, 7)))
        if depth:
            for s in (-1, 1):
                w = way + np.array([s * rng.uniform(.45, .8), rng.uniform(-.4, .4), .25])
                grow(at + way * length * rng.uniform(.55, .85), w / np.linalg.norm(w), length * .68, r * .78, depth - 1, material)
    grow(np.array([-.22, .05, .12]), np.array([-.10, 0, 1.]), .62, .078, 2, red)
    grow(np.array([.33, .10, .10]), np.array([.14, .05, 1.]), .42, .064, 2, yellow)
    for a in np.linspace(-.9, .9, 9):                                                          # Roehrenkoralle vorn
        h = .30 + .10 * np.cos(a * 3)
        p.append(lathe([(.030, 0), (.038, h * .6), (.062, h), (.045, h + .01), (.026, h - .10), (.001, h - .12)], violet, (.05 + a * .20, -.22 + .05 * np.cos(a * 5), .10), (0, a * 22, 0), n=12, k=2))
    return p


def _scallop(size, material, loc, rot):
    """Jakobsmuschel mit Rippen."""
    bm = bmesh.new()
    rows, na, nr = [], 45, 9
    for j in range(nr + 1):
        t = j / nr
        row = []
        for i in range(na + 1):
            a = np.radians(-68 + 136 * i / na)
            rib = .5 + .5 * np.cos(i / na * 2 * np.pi * 9)
            r = t * (1 + .045 * rib * t)
            row.append(bm.verts.new((r * np.sin(a), -.30 * np.sin(np.pi * min(t, 1) * .62 + .08) * (1 - .45 * abs(np.sin(a))) - .035 * rib * t, r * np.cos(a))))
        rows.append(row)
    for a, b in zip(rows, rows[1:]):
        for i in range(na):
            bm.faces.new((a[i], a[i + 1], b[i + 1], b[i]))
    return _finish_sheet(bm, .035, material, loc, rot, (size,) * 3)


def deco_shells():
    p = [_scallop(.46, mat("ceramic_shell", "F3B9A6"), (-.25, .06, .03), (-32, 0, 12)), _scallop(.32, mat("ceramic_shell2", "F6E3CE"), (.18, -.14, .02), (-68, 0, -24))]
    spiral = []
    for t in np.linspace(0, 1, 40):                                                            # Schneckenhaus
        a, r = t * 2 * np.pi * 3.2, .15 * (1 - t) ** .9
        spiral.append((r * np.cos(a), r * np.sin(a), .36 * t))
    snail = tube(spiral, np.linspace(.105, .012, 40), mat("ceramic_snail", "E6C295"), n=12, k=1, loc=(.38, .16, .10), rot=(62, 0, 40))
    p.append(snail)
    star = STAR * .46
    ob = cut(star, .10, mat("plush_star", "F0A05A"), (0, 0, 0), bevel=.045)
    ob.data.transform(Matrix.Translation((-.10, -.40, .055)) @ Matrix.Rotation(np.radians(90), 4, "X") @ Matrix.Rotation(.3, 4, "Y"))
    return p + [ob]


# --- Pflanzen --------------------------------------------------------------------------------------------------------

def _leaf(points, width, material, side, fold=.18, n=5):
    """Blatt entlang der Punkte; side = Querrichtung, width(t) = halbe Breite."""
    pts = smooth(points, 5)
    bm = bmesh.new()
    side = np.array(side, float) / np.linalg.norm(side)
    rows = []
    for i, c in enumerate(pts):
        t = i / (len(pts) - 1)
        d = pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]
        up = np.cross(side, d / np.linalg.norm(d))
        w = max(width(t), 1e-3)
        rows.append([bm.verts.new(c + side * w * x + up * fold * w * abs(x)) for x in np.linspace(-1, 1, n)])
    for a, b in zip(rows, rows[1:]):
        for i in range(n - 1):
            bm.faces.new((a[i], a[i + 1], b[i + 1], b[i]))
    return _object(bm, material)


def _fan(count, seed, make):
    rng = np.random.default_rng(seed)
    return [make(a + rng.uniform(-.25, .25), rng) for a in np.linspace(0, 2 * np.pi, count, False)]


def plant_elodea():
    """Wasserpest: fuenf Stengel mit dichten Blattquirlen."""
    stem, a, b = mat("leaf_stem", "6FA052"), mat("leaf_a", "78B85A"), mat("leaf_b", "96CB6B")
    p, rng = [], np.random.default_rng(3)
    for k in range(5):
        x, y = rng.uniform(-.24, .24), rng.uniform(-.16, .16)
        h, lean = rng.uniform(1.5, 2.5), rng.uniform(-.16, .16, 2)
        at = lambda t: np.array([x + lean[0] * t * 2 + .05 * np.sin(t * 5 + k), y + lean[1] * t * 2, h * t])
        p.append(tube([at(t) for t in np.linspace(0, 1, 6)], [.020, .012], stem, n=6, k=2))
        whorls = int(h / .125)
        for i in range(1, whorls + 1):
            t, size = i / whorls, .155 * (1 - .45 * (i / whorls) ** 3)
            for q in range(5):
                w = q * 2 * np.pi / 5 + i * .63
                out = np.array([np.cos(w), np.sin(w), 0])
                p.append(_leaf([at(t), at(t) + out * size * .6 + [0, 0, .05], at(t) + out * size + [0, 0, .015]], lambda u: .034 * np.sin(np.pi * min(u * .86 + .12, 1)), a if (i + q) % 3 else b, np.cross(out, [0, 0, 1]), n=3))
    return p


def plant_small():
    """Kleine Bodenpflanze mit runden Blaettern."""
    tones = [mat("leaf_a", "6DB06A"), mat("leaf_b", "8FCB7B"), mat("leaf_c", "5C9C68")]
    def make(a, rng):
        out, h, r = np.array([np.cos(a), np.sin(a), 0]), rng.uniform(.30, .66), rng.uniform(.22, .44)
        return _leaf([(0, 0, 0), out * r * .35 + [0, 0, h * .6], out * r * .8 + [0, 0, h], out * r * 1.25 + [0, 0, h * .92]],
                     lambda t: .012 + .125 * np.sin(np.pi * np.clip((t - .32) / .68, 0, 1)) ** .75, tones[rng.integers(3)], np.cross(out, [0, 0, 1]))
    return _fan(9, 5, make) + _fan(6, 8, make)


def plant_large():
    """Vallisnerie: lange, schmale Blaetter, die sich im Wasser wiegen."""
    tones = [mat("leaf_a", "5FA563"), mat("leaf_b", "7DBE6C"), mat("leaf_c", "A4D07C")]
    def make(a, rng):
        out, h = np.array([np.cos(a), np.sin(a), 0]), rng.uniform(1.9, 3.05)
        r = rng.uniform(.10, .42)
        return _leaf([out * .06, out * (.06 + r * .25) + [0, 0, h * .35], out * (.06 + r * .7) + [0, 0, h * .72], out * (.10 + r * 1.35) + [0, 0, h]],
                     lambda t: .070 * (1 - .15 * t) * np.sqrt(np.clip((1.02 - t) * 6, 0, 1)), tones[rng.integers(3)], np.cross(out, [0, 0, 1]))
    return _scaled(_fan(9, 5, make) + _fan(5, 9, make), .86)


def plant_floating():
    """Schwimmpflanze: Seerosenblaetter mit Bluete, darunter feine Wurzeln. Hoehe 0 ist die Wasseroberflaeche."""
    a, b, root = mat("plain_pad", "7DBB6A"), mat("plain_pad2", "99CE7C"), mat("plain_root", "8FA878")
    p = []
    for x, y, r, m, turn in ((-.28, .05, .40, a, 20), (.34, .16, .33, b, 150), (.12, -.33, .27, a, 260)):
        bm = bmesh.new()
        c = bm.verts.new((0, 0, 0))
        ring = [[bm.verts.new((r * k * np.cos(t), r * k * np.sin(t), .012 + .035 * k ** 4 + .008 * np.sin(3 * t) * k)) for t in np.linspace(.16, 2 * np.pi - .16, 30)] for k in (.45, .85, 1.)]
        for i in range(29):
            bm.faces.new((c, ring[0][i], ring[0][i + 1]))
            for q, w in zip(ring, ring[1:]):
                bm.faces.new((q[i], w[i], w[i + 1], q[i + 1]))
        p.append(_finish_sheet(bm, .016, m, (x, y, 0), (0, 0, turn), (1, 1, 1)))
        for i in range(5):
            q = np.array([x + .06 * np.cos(i * 1.3), y + .06 * np.sin(i * 1.3), 0])
            p.append(tube([q, q + [.03 * np.sin(i), .02, -.20], q + [.05 * np.sin(i * 2), .03 * np.cos(i), -.34 - .05 * i]], [.012, .004], root, n=5, k=3))
    petal, heart = mat("ceramic_petal", "F7B9C4"), mat("plush_heart", GOLD)
    for n, r, lift in ((8, .19, 25), (6, .13, 52)):
        for i in range(n):
            p.append(ball((r * .55, r * 1.25, .035), petal, (.03 + np.sin(i * 2 * np.pi / n) * r * .5, .0 - np.cos(i * 2 * np.pi / n) * r * .5, .055 + r * .5 * np.sin(np.radians(lift))), (-lift, 0, np.degrees(i * 2 * np.pi / n)), (10, 7)))
    return p + [ball((.09, .09, .07), heart, (.03, 0, .10))]


# --- Technik ---------------------------------------------------------------------------------------------------------
# Filter stehen hinten links in der Ecke; Ursprung unten an der Rueckwand, Auslauf nach vorn.

def filter_simple():
    """Innenfilter: Gehaeuse mit Schwamm und Auslauf."""
    body, sponge, light = mat("ceramic_body", "5E8FA0"), mat("plush_sponge", "7FA6C9"), mat("ceramic_top", "E9EEF0")
    p = [box((.52, .40, .62), sponge, (0, 0, .75), .10), box((.56, .44, .70), body, (0, 0, 1.38), .10), box((.50, .38, .10), light, (0, 0, 1.77), .05)]
    p += [box((.42, .02, .025), light, (0, -.23, 1.20 + i * .10), .008) for i in range(4)]
    return p + [tube([(0, -.10, 1.60), (0, -.28, 1.62), (0, -.40, 1.58)], [.09, .075], light, n=14, k=4)]


def filter_premium():
    """Leiser Premiumfilter: hoher, runder Turm mit goldenen Ringen und breitem Auslauf."""
    body, gold, glow, light = mat("ceramic_body", "F2EEE6"), mat("metal_gold", GOLD), mat("glow_blue", "8FE0F2"), mat("ceramic_top", "4F86A8")
    p = [lathe([(.001, .42), (.24, .42), (.29, .50), (.29, 2.02), (.24, 2.12), (.001, 2.14)], body, n=30, k=1), lathe([(.30, .44), (.31, .47), (.31, .98), (.30, 1.01)], mat("plush_sponge", "6FB0B8"), n=30, k=1)]
    p += [lathe([(.285, z), (.315, z + .015), (.315, z + .045), (.285, z + .06)], gold, n=30, k=1) for z in (.40, 1.02, 1.92)]
    p += [box((.05, .02, .42), glow, (0, -.292, 1.45), .009)]
    return p + [box((.70, .18, .10), light, (0, -.30, 1.84), .045)] + [ball(.05, gold, (x, -.40, 1.84), n=(10, 7)) for x in (-.25, 0, .25)]


def light_simple():
    trim = mat("plain_rim", "F4EFE6")
    return [box((1.0, .20, .07), trim, (0, 0, .30), .03), box((.94, .15, .025), mat("glow_lamp", "FFF0C0"), (0, 0, .262), .01)] + [tube([(s * .4, .05, .32), (s * .4, .20, .28), (s * .4, .22, 0)], .02, trim, n=8, k=4) for s in (-1, 1)]


def light_color():
    p = [box((1.0, .20, .07), mat("metal_gold", GOLD), (0, 0, .30), .03)] + [tube([(s * .4, .05, .32), (s * .4, .20, .28), (s * .4, .22, 0)], .02, mat("metal_gold", GOLD), n=8, k=4) for s in (-1, 1)]
    for i, c in enumerate(("F2807A", "F5B65C", "F4E27A", "86D08C", "6FC3E8", "B493E0")):
        p.append(ball((.135, .14, .075), mat("glow_" + c, c), (-.39 + i * .156, 0, .262), n=(14, 9)))
    return p


def bubbler():
    """Luftsprudler: Sprudelstein in einer offenen Muschel."""
    p = [_scallop(.50, mat("ceramic_shell", "8FC4D8"), (0, .16, .05), (-14, 0, 0)), _scallop(.48, mat("ceramic_shell2", "B9DEE8"), (0, .18, .06), (-104, 0, 0))]
    return p + [ball((.30, .24, .20), mat("plain_air", "E6EEF2"), (0, -.10, .14)), tube([(0, .2, .06), (.35, .40, .03), (.62, .42, .03)], .022, mat("plain_hose", "DDE8EA"), n=8, k=4)]


def sponge():
    p = [box((.30, .13, .17), mat("plush_sponge", "F4CF62"), (0, .0, 0), .045), box((.30, .045, .17), mat("plush_scrub", "6DB48F"), (0, .078, 0), .02)]
    return _scaled(p + [ball((.05, .02, .045), mat("plush_hole", "DDB044"), (x, -.062, z), n=(10, 6)) for x, z in ((-.08, .03), (.05, -.03), (.09, .045), (-.03, -.05))], 2.6)


def glass_magnet():
    blue, gold = mat("ceramic_body", "4F9DB8"), mat("metal_gold", GOLD)
    return _scaled([box((.34, .10, .22), blue, (0, -.02, 0), .045), box((.32, .03, .20), mat("plush_felt", "F3EDE2"), (0, .045, 0), .012), tube([(-.10, -.06, 0), (-.08, -.14, 0), (.08, -.14, 0), (.10, -.06, 0)], .024, gold, n=10, k=5),
            cut(np.array(FISH) * .10, .02, mat("ceramic_fish", CORAL), (0, -.072, .062), bevel=.006)], 2.4)


# --- Kies: Schale fuer Shop und Inventar; im Becken legt GravelBed Tausende Koerner aus "pebble" --------------------------

def pebble():
    ob = ball((1, .82, .60), mat("plain_stone", "FFFFFF"), n=(10, 7))
    return [ob]


def _dish(tones, seed, sand=False):
    p = [lathe([(.10, 0), (.20, .02), (.30, .12), (.33, .20), (.31, .205), (.27, .13), (.001, .09)], mat("ceramic_dish", "F4EFE6"), n=36, k=4)]
    rng = np.random.default_rng(seed)
    mats = [mat("plain_" + t, t) for t in tones]
    p.append(ball((.58, .58, .16), mats[0], (0, 0, .175), n=(30, 12)))
    if sand:
        return p + [_scallop(.12, mat("ceramic_shell", "F3B9A6"), (.02, -.05, .245), (-60, 0, 20)), cut(STAR * .14, .035, mat("plush_star", "F0A05A"), (-.14, .03, .26), (-60, 0, 10), bevel=.015)]
    for _ in range(150):
        r, a = .27 * np.sqrt(rng.uniform()), rng.uniform(0, 6.283)
        s = rng.uniform(.045, .070)
        p.append(ball((s, s * .85, s * .7), mats[rng.integers(len(mats))], (r * np.cos(a), r * np.sin(a), .175 + .080 * np.sqrt(max(1 - (r / .29) ** 2, 0))), tuple(rng.uniform(-30, 30, 3)), (7, 5)))
    return p


def gravel_white():
    return _dish(["F6F1E8", "E8E2D8", "FFFDF8", "DAD6CF"], 1)


def gravel_color():
    return _dish(["F08A7C", "F5C261", "7CC7C0", "8FB4E3", "C79ADB", "F7EFE4"], 2)


def gravel_dark():
    return _dish(["5E6670", "78808A", "4B525B", "9098A0"], 3)


def gravel_sand():
    return _dish(["EBD3A4"], 4, True)


# --- Futter ----------------------------------------------------------------------------------------------------------

def _can(body, lid, label, picture):
    p = [lathe([(.001, 0), (.125, 0), (.135, .012), (.135, .30), (.125, .312), (.001, .312)], body, n=32, k=1), lathe([(.142, .285), (.146, .30), (.146, .355), (.135, .368), (.001, .372)], lid, n=32, k=1)]
    p.append(lathe([(.1365, .06), (.1375, .065), (.1375, .245), (.1365, .25)], label, n=32, k=1))
    return p + [cut(np.array(FISH) * .15, .03, picture, (0, -.132, .155), bevel=.010)]


def fish_food_simple():
    return _can(mat("ceramic_can", "6FB3B8"), mat("plain_lid", "F4EFE6"), mat("plain_label", "FBF3E6"), mat("ceramic_fish", "F08C3C"))


def fish_food_flakes():
    p = _can(mat("ceramic_can", "F0A04C"), mat("plain_lid", "C9583F"), mat("plain_label", "FFF3DC"), mat("ceramic_fish", "E0573A"))
    for i, (x, y) in enumerate(((-.22, -.10), (.24, -.08), (.17, -.20), (-.14, -.22))):
        p.append(ball((.07, .05, .010), mat("plain_flake" + str(i % 2), ("E0573A", "F5C261")[i % 2]), (x, y, .006), n=(9, 5)))
    return p


def fish_food_premium():
    return _can(mat("ceramic_can", "3F6E96"), mat("metal_gold", GOLD), mat("plain_label", "F8EBCB"), mat("metal_fish", GOLD)) + [cut(np.array(HEART) * .06, .02, mat("ceramic_heart", CORAL), (0, -.142, .075), bevel=.006)]


def fish_food_treat():
    """Spezial-Leckerlis: offenes Glas voller Sternchen."""
    p = [lathe([(.001, .004), (.13, .004), (.150, .03), (.150, .22), (.125, .255), (.125, .28), (.120, .28), (.120, .25), (.143, .215), (.143, .035), (.001, .012)], mat("glass_jar", "DCEFF3", .28), n=32, k=1)]
    rng = np.random.default_rng(5)
    tones = ("F0708A", "F5C261", "8FD0B0", "8FB4E3")
    for i in range(34):
        r, a = .105 * np.sqrt(rng.uniform()), rng.uniform(0, 6.3)
        p.append(cut(STAR * .075, .025, mat("plush_" + tones[i % 4], tones[i % 4]), (r * np.cos(a), r * np.sin(a), .035 + .21 * i / 34), tuple(rng.uniform(-80, 80, 3)), bevel=.008, k=1))
    return p + [tube([(.128 * np.cos(a), .128 * np.sin(a), .262) for a in np.linspace(0, 2 * np.pi, 16, False)], .009, mat("fabric_ribbon", CORAL), closed=True, n=6, k=1), cut(np.array(HEART) * .07, .02, mat("fabric_ribbon", CORAL), (0, -.142, .255), bevel=.006)]


# Einzelne Koerner, wie sie ins Wasser fallen (Fisch-Meter)
def bit_simple():
    return [ball((.105, .105, .10), mat("plain_bit", "B9683A"), n=(10, 7))]


def bit_flakes():
    return [_rock((.19, .14, .022), mat("plain_bit", "E5623F"), (0, 0, 0), 3, .12)]


def bit_premium():
    return [ball((.12, .12, .11), mat("plain_bit", "D98A3A"), n=(10, 7)), ball((.06, .06, .04), mat("metal_gold", GOLD), (0, 0, .045), n=(8, 5))]


def bit_treat():
    return [cut(STAR * .19, .06, mat("plush_bit", "F0708A"), bevel=.018, k=2)]


def _hoop(turn, center, r=.66):
    """Bunter Schwimmring mit Streifen und Herz. turn dreht (x, y, 0) in die gewuenschte Ebene."""
    parts = []
    for k in range(8):
        a = np.linspace(k * np.pi / 4, (k + 1) * np.pi / 4, 7)
        parts.append(tube([turn(np.cos(q) * r, np.sin(q) * r, 0) + center for q in a], .070, mat("plain_hoop%d" % (k % 2), (CORAL, CREAM)[k % 2]), n=14, k=2))
    for k in range(8):
        q = k * np.pi / 4
        parts.append(ball(.165, mat("plain_hoopknob", GOLD), turn(np.cos(q) * r, np.sin(q) * r, 0) + center, n=(14, 10)))
    return parts


def _grip(at, along):
    along = np.array(along, float)
    at = np.array(at, float)
    return [tube([at, at + along * .42], .052, mat("fabric_grip", TEAL), n=12, k=1), ball(.15, mat("plain_knob", GOLD), at + along * .46, n=(14, 10))]


def toy_hoop():
    """Schwimmring am Stab, flach auf dem Boden liegend."""
    flat = lambda x, y, z: np.array([x, y, z])
    return _hoop(flat, np.array([-.25, 0, .085])) + [tube([(.41, 0, .085), (.95, 0, .06)], .036, mat("wood_stick", "C08A54"), n=10, k=1)] + _grip((.88, 0, .06), (1, 0, 0))


def toy_hoop_held():
    """In der Hand: "lure" ist der Ring um den Ursprung (Oeffnung nach vorn), "rod" der Stab nach oben aus dem Wasser."""
    up = lambda x, y, z: np.array([x, z, y])
    return {"lure": _hoop(up, np.zeros(3)), "rod": [tube([(0, 0, .68), (0, 0, 2.7)], .036, mat("wood_stick", "C08A54"), n=10, k=1)] + _grip((0, 0, 2.6), (0, 0, 1))}


def _blower(turn, center):
    """Kleiner Doppelring mit Perlen, aus dem die Blasen kommen."""
    r = .20
    parts = [tube([turn(np.cos(q) * r, np.sin(q) * r, 0) + center for q in np.linspace(0, 2 * np.pi, 24, False)], .042, mat("plain_blower", TEAL), True, n=12)]
    for k, c in enumerate((GOLD, CORAL, CREAM, GOLD, CORAL)):
        q = np.pi / 2 + (k + 1) * np.pi / 3
        parts.append(ball(.105, mat("plain_bead%d" % (k % 3), c), turn(np.cos(q) * (r + .055), np.sin(q) * (r + .055), 0) + center, n=(12, 8)))
    return parts


def toy_bubbles():
    """Blasenstab, flach auf dem Boden liegend, mit zwei Blasen."""
    flat = lambda x, y, z: np.array([x, y, z])
    clear = mat("glass_blob", "BFEAF2", .45)
    return _blower(flat, np.array([-.42, 0, .06])) + [tube([(-.20, 0, .06), (.50, 0, .06)], .034, mat("wood_stick", "C08A54"), n=10, k=1)] + _grip((.40, 0, .06), (1, 0, 0)) + [ball(.17, clear, (-.62, .16, .27), n=(16, 12)), ball(.11, clear, (-.36, .02, .36), n=(14, 10))]


def toy_bubbles_held():
    up = lambda x, y, z: np.array([x, z, y])
    return {"lure": _blower(up, np.zeros(3)), "rod": [tube([(0, 0, .22), (0, 0, 2.9)], .034, mat("wood_stick", "C08A54"), n=10, k=1)] + _grip((0, 0, 2.8), (0, 0, 1))}


ROOM = [tank_small, tank_medium, tank_large, tank_premium, tank_betta]
INSIDE = [deco_stones, deco_cave, deco_castle, deco_chest, deco_coral, deco_shells, plant_elodea, plant_small, plant_large, plant_floating,
          filter_simple, filter_premium, light_simple, light_color, bubbler, sponge, glass_magnet, pebble, toy_hoop, toy_hoop_held, toy_bubbles, toy_bubbles_held,
          gravel_white, gravel_color, gravel_dark, gravel_sand, fish_food_simple, fish_food_flakes, fish_food_premium, fish_food_treat,
          bit_simple, bit_flakes, bit_premium, bit_treat]
