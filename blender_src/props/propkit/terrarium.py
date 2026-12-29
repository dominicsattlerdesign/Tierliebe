"""Das Terrarium der Schlange und alles, was hineinpasst.

Das Terrarium selbst ist in Metern des Wohnzimmers gebaut, sein Inhalt in Schlangen-Metern: Dort ist sie gut 3 lang,
0,28 dick und eingekringelt 1,2 breit; das Spiel verkleinert Tier und Einrichtung gemeinsam.
"""
import numpy as np
from .kit import *
from . import hamster
from .aquarium import _leaf, _rock
from .hamster import _dish, _dome, _litter_bag, _shell

GOLD, TEAL, CORAL, CREAM = "F2BC4B", "5FA8A8", "EC8C78", "FBF3E6"
WOOD, DARK, LIGHT, BARK = "D9A066", "A8703F", "E8BE8A", "9A7250"
STONES = ("C9B79C", "B7A58C", "D8C8AE", "A99A86")
# Innenmass in Metern (Breite, Tiefe, Hoehe) und Hoehe des Bodens; passend zu game/terrarium/terrarium.tscn
INSIDE, FLOOR_AT = (2.4, 1.3, .92), .34


def _stone(i):
    return mat("plain_stone" + str(i % 4), STONES[i % 4])


def terrarium():
    """Geschlossenes Terrarium auf einem niedrigen Schrank: Scheiben ringsum, oben ein Lueftungsgitter."""
    w, d, h = INSIDE
    wood, dark, light = mat("wood_body", WOOD), mat("wood_leg", DARK), mat("wood_light", LIGHT)
    glass, metal = mat("pane_clear", "DFF1F2", .03), mat("metal_mesh", "C9C2B4")
    z1, top = FLOOR_AT + .09, FLOOR_AT + h
    p = [box((w + .14, d + .14, FLOOR_AT - .10), wood, (0, 0, .07 + (FLOOR_AT - .10) / 2), .035), box((w + .18, d + .18, .05), light, (0, 0, FLOOR_AT - .047), .02)]
    p += [ball((.13, .13, .12), dark, (sx * (w / 2 - .12), sy * (d / 2 - .12), .05), n=(14, 8)) for sx in (-1, 1) for sy in (-1, 1)]
    # Drei Schrankfronten mit Knoepfen, darauf eine Blaetterranke
    for i in range(3):
        x = (i - 1) * .80
        p += [box((.74, .03, .17), light, (x, -d / 2 - .075, .20), .02), ball(.05, mat("ceramic_knob", CORAL), (x, -d / 2 - .105, .20), n=(14, 9))]
        for k in range(-3, 4):
            if k:
                p.append(ball((.065, .014, .034), mat("fabric_leaf", "7DB35A"), (x + k * .085, -d / 2 - .094, .20 + .024 * np.sin(k * 2.1)), (0, 28 * (-1) ** k, 0), (10, 6)))
    # Leisten rund um den Boden, das Glas steht darin
    for s in (-1, 1):
        p += [box((w + .12, .06, z1 - FLOOR_AT + .03), wood, (0, s * (d / 2 + .03), (z1 + FLOOR_AT - .03) / 2), .018), box((.06, d + .12, z1 - FLOOR_AT + .03), wood, (s * (w / 2 + .03), 0, (z1 + FLOOR_AT - .03) / 2), .018)]
        p += [box((w, .006, top - z1), glass, (0, s * (d / 2 + .02), (top + z1) / 2), .001), box((.006, d, top - z1), glass, (s * (w / 2 + .02), 0, (top + z1) / 2), .001)]
    out = {"terrarium": p}
    for sx in (-1, 1):
        for sy in (-1, 1):
            out[f"post_{len(out)}"] = [tube([(sx * (w / 2 + .025), sy * (d / 2 + .025), z1 - .01), (sx * (w / 2 + .025), sy * (d / 2 + .025), top + .01)], .028, wood, k=1)]
    for s in (-1, 1):
        out[f"post_{len(out)}"] = [box((w + .10, .055, .06), wood, (0, s * (d / 2 + .025), top + .01), .02)]
        out[f"post_{len(out)}"] = [box((.055, d + .10, .06), wood, (s * (w / 2 + .025), 0, top + .01), .02)]
    # Deckel: feines Gitter mit Griff; er wird durchsichtig, sobald man von oben schaut
    n, m = 30, 17
    lid = [tube([(-w / 2, -d / 2 + d * i / m, top + .02), (w / 2, -d / 2 + d * i / m, top + .02)], .0045, metal, n=5, k=1) for i in range(1, m)]
    lid += [tube([(-w / 2 + w * i / n, -d / 2, top + .02), (-w / 2 + w * i / n, d / 2, top + .02)], .0045, metal, n=5, k=1) for i in range(1, n)]
    lid += [box((.07, d, .04), wood, (0, 0, top + .025), .015), tube([(0, -.12, top + .04), (0, -.09, top + .09), (0, .09, top + .09), (0, .12, top + .04)], .016, mat("ceramic_knob", CORAL), k=4, n=10)]
    out["side_top"] = lid
    return out


# --- Verstecke -------------------------------------------------------------------------------------------------------

def _moss(size, loc, seed):
    return _rock(size, mat("plush_moss" + str(seed % 2), ("8DB36A", "A3C47C")[seed % 2]), loc, seed, .05, (14, 9))


def ter_cave_rock():
    """Felsenhoehle aus grossen, runden Steinen, vorn weit offen."""
    wide, deep, high, door = 1.14, 1.04, 1.24, (.80, 1.04)
    dome, rim = _dome(wide, deep, high, .14, door, mat("plain_wall", "8F8371"), .62, .03)
    p, rng = [dome], np.random.default_rng(4)
    rim = np.array(rim, float)
    way = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(rim, axis=0), axis=1))])
    count = int(way[-1] / .30)
    for i in range(count + 1):
        q = np.array([np.interp(way[-1] * i / count, way, rim[:, k]) for k in range(3)])
        p.append(_rock((.36, .36, .34), _stone(i * 3), q + np.array([0, .03, .03]), 20 + i, .05, (14, 10)))
    at = lambda a, e: np.array([wide * np.cos(e) ** .62 * np.sin(a), -deep * np.cos(e) ** .62 * np.cos(a), high * np.sin(e)])
    for row, e in enumerate((.12, .46, .85, 1.25)):
        c = np.cos(e) ** .62
        n = max(int(2 * np.pi * c / .50), 5)
        for i in range(n):
            q = at(2 * np.pi * (i + .5 * (row % 2)) / n, e)
            if q[1] < -.05 and min(np.linalg.norm(rim - q, axis=1)) < .26 or q[1] < 0 and abs(q[0]) < .72 and q[2] < 1.02:
                continue
            n0 = q * [1 / wide ** 2, 1 / deep ** 2, 1 / high ** 2]
            ob = _rock((.62, .56, .24), _stone(rng.integers(4)), (0, 0, 0), 50 + row * 20 + i, .06, (14, 9))
            ob.data.transform(Matrix.Translation(q) @ Vector(n0).to_track_quat("Z", "Y").to_matrix().to_4x4())
            p.append(ob)
    return p + [_moss((.75, .55, .16), (.25, .15, high + .06), 7), _moss((.45, .38, .14), (-.62, -.05, 1.02), 8), pillow((1.75, 1.55, .06), mat("plush_floor", "E6D3AE"), (0, 0, .015), e=(.6, .85))]


def ter_cave_log():
    """Hohler Baumstamm, liegt quer, vorn offen."""
    r, wall, long = .92, .10, 1.95
    a = np.linspace(-.18, np.pi + .18, 26)
    ys = np.linspace(-long / 2, long / 2, 17)
    knot = lambda q, y: 1 + .025 * np.sin(q * 9 + y * 2) + .02 * np.sin(y * 7 + q * 3)
    grid = lambda q0, rough: [[(np.cos(q) * q0 * (knot(q, y) if rough else 1), y, .24 + np.sin(q) * q0 * (knot(q, y) if rough else 1)) for q in a] for y in ys]
    p = [_shell(grid(r + wall, True), grid(r, False), mat("wood_bark", BARK))]
    # Rueckwand und helle Jahresringe vorn
    p.append(lathe([(1e-4, -.04), (r + .02, -.04), (r + .02, .04), (1e-4, .04)], mat("wood_leg", DARK), (0, long / 2 - .05, .24), (90, 0, 0), n=36, k=1))
    p.append(tube([(np.cos(q) * (r + wall / 2) * 1.0, -long / 2, .24 + np.sin(q) * (r + wall / 2)) for q in a], .068, mat("wood_light", LIGHT), k=2, n=9))
    rng = np.random.default_rng(3)
    for i in range(16):
        q, y = rng.uniform(.1, np.pi - .1), rng.uniform(-.8, .5)
        at = lambda dy: (np.cos(q) * (r + wall + .015), y + dy, .24 + np.sin(q) * (r + wall + .015))
        p.append(tube([at(0), at(.18), at(rng.uniform(.3, .5))], [.02, .032, .014], mat("wood_leg", DARK), n=6, k=2))
    p += [_moss((.9, .7, .16), (-.22, .2, 1.27), 5), _moss((.5, .6, .14), (.62, -.35, 1.02), 6)]
    for x, y, z, k in ((-.35, -.1, 1.33, 1.), (-.12, .25, 1.33, .75), (.62, -.45, 1.07, .8)):
        p += [tube([(x, y, z), (x + .02, y, z + .16 * k)], .035 * k, mat("fabric_stalk", CREAM), n=8, k=1), lathe([(1e-4, .13 * k), (.12 * k, .13 * k), (.13 * k, .17 * k), (.07 * k, .25 * k), (1e-4, .27 * k)], mat("ceramic_cap", CORAL), (x + .02, y, z), n=18, k=2)]
    return p + [pillow((1.6, 1.6, .06), mat("plush_floor", "CFE0AE"), (0, 0, .015), e=(.5, .7))]


def ter_cave_temple():
    """Kleiner Sandstein-Tempel mit Kuppel und zwei Saeulen."""
    sand, trim, gold = mat("ceramic_sand", "EAD6AE"), mat("ceramic_trim", "D9B98A"), mat("metal_gold", GOLD)
    w, d, h, r = 2.05, 1.80, 1.22, .74
    arc = [(np.cos(a) * r, .52 + np.sin(a) * .52) for a in np.linspace(0, np.pi, 15)]
    front = [(-w / 2, 0), (-r, 0)] + arc[::-1] + [(r, 0), (w / 2, 0), (w / 2, h), (-w / 2, h)]
    p = [cut(np.array(front), .10, sand, (0, -d / 2, 0), bevel=.018, k=1), box((w, .10, h), sand, (0, d / 2, h / 2), .03)] + [box((.10, d, h), sand, (s * (w / 2 - .05), 0, h / 2), .03) for s in (-1, 1)]
    p += [box((w + .22, d + .30, .12), trim, (0, -.02, h + .03), .04), lathe([(.72, 0), (.70, .10), (.52, .34), (.25, .48), (1e-4, .52)], mat("ceramic_dome", "7FB3B0"), (0, .05, h + .08), n=36), ball(.15, gold, (0, .05, h + .63), n=(14, 9))]
    for s in (-1, 1):
        p += [lathe([(.17, 0), (.17, .08), (.12, .12), (.105, .60), (.12, 1.06), (.17, 1.11), (.17, h - .02)], trim, (s * .90, -d / 2 - .13, 0), n=22, k=1), cut(STAR * .20, .03, gold, (s * .70, -d / 2 - .19, h + .03), bevel=.008)]
    # Eine Schlangenlinie als Zierde ueber der Tuer
    p.append(tube([(x, -d / 2 - .175, h + .03 + .025 * np.sin(x * 16)) for x in np.linspace(-.46, .46, 26)], .017, gold, n=7, k=1))
    return p + [pillow((1.75, 1.5, .06), mat("plush_floor", "F3D9C0"), (0, 0, .015), e=(.5, .7))]


# --- Waerme ------------------------------------------------------------------------------------------------------------

def _sun_stone():
    """Flache, warme Steinplatte zum Sonnen."""
    p = [_rock((1.62, 1.50, .15), mat("plain_slab", "D3AF86"), (0, 0, .02), 3, .035, (30, 12))]
    return p + [_rock((s, s * .85, s * .6), _stone(i), (x, y, .04), 30 + i, .08, (12, 8)) for i, (x, y, s) in enumerate(((-.78, .42, .30), (-.62, .66, .22), (.80, .40, .26), (.66, -.62, .20)))]


def _shade(color, inner, at, r=.40):
    """Lampenschirm, nach unten offen, mit leuchtender Birne."""
    return [lathe([(.10, .34), (.16, .32), (r * .72, .20), (r, 0), (r * .93, 0), (r * .64, .17), (.08, .27), (1e-4, .28)], mat("ceramic_shade", color), at, n=36, k=2), lathe([(r * .92, .012), (r * .62, .165), (1e-4, .262)], mat("ceramic_inner", inner), at, n=30, k=2),
            ball((.30, .30, .28), mat("glow_bulb", "FFE2A0"), (at[0], at[1], at[2] + .08), n=(18, 12))]


def ter_lamp_simple():
    """Waermelampe an einem gebogenen Arm ueber einer Sonnenplatte."""
    arm = mat("metal_arm", "8A938F")
    p = _sun_stone() + [lathe([(.26, 0), (.26, .05), (.10, .10), (1e-4, .11)], mat("wood_leg", DARK), (0, .92, 0), n=26, k=1)]
    p += [tube([(0, .92, .05), (0, .95, .9), (0, .86, 1.75), (0, .45, 2.05), (0, .06, 1.98)], .045, arm, n=10, k=6)]
    return p + _shade(CORAL, "FFF1D0", (0, 0, 1.62))


def ter_lamp_premium():
    """Sonnenbogen: zwei Saeulen, dazwischen eine Lampe, die wie eine Sonne aussieht."""
    gold, wood = mat("metal_gold", GOLD), mat("wood_light", LIGHT)
    p = _sun_stone()
    p.append(tube([(-.96, .55, 0), (-.96, .55, 1.0), (-.78, .45, 1.7), (0, .30, 2.12), (.78, .45, 1.7), (.96, .55, 1.0), (.96, .55, 0)], .065, wood, n=12, k=6))
    p += [ball((.24, .24, .14), mat("ceramic_foot", TEAL), (s * .96, .55, .05), n=(16, 9)) for s in (-1, 1)]
    p.append(tube([(0, .30, 2.10), (0, .05, 2.04), (0, 0, 1.92)], .035, gold, n=8, k=4))
    p += _shade(GOLD, "FFF1D0", (0, 0, 1.62), .42)
    # Strahlen rund um den Schirm
    return p + [ball((.055, .20, .05), gold, (np.sin(a) * .52, -np.cos(a) * .52, 1.63), (0, 0, np.degrees(a)), (8, 7)) for a in np.linspace(0, 2 * np.pi, 12, False)]


# --- Naepfe und Futter -------------------------------------------------------------------------------------------------

def _pebble_ring(r, z, count, size, seed):
    rng = np.random.default_rng(seed)
    return [_rock(tuple(size * k * rng.uniform(.85, 1.15) for k in (1.15, .85, .62)), _stone(i * 5), (np.cos(a) * r, np.sin(a) * r, z), 60 + seed + i, .06, (11, 8)) for i, a in enumerate(np.linspace(0, 2 * np.pi, count, False))]


def ter_bowl_water():
    """Wasserschale, in Stein gefasst."""
    return _dish(mat("plain_basin", "A99A86"), mat("ceramic_in3", "CFE8F0"), .40, .18) + _pebble_ring(.42, .05, 13, .21, 1)


def ter_bowl_spring():
    """Quellstein: Wasserschale mit kleinem Wasserfall."""
    p = _dish(mat("plain_basin", "A99A86"), mat("ceramic_in3", "CFE8F0"), .40, .18) + _pebble_ring(.42, .05, 13, .20, 2)
    p += [_rock((.62, .40, .52), _stone(0), (0, .56, .20), 71, .07), _rock((.44, .34, .40), _stone(1), (-.12, .60, .54), 72, .07), _rock((.36, .30, .30), _stone(2), (.24, .56, .42), 73, .07), _moss((.36, .30, .12), (-.12, .60, .74), 3)]
    return p + [tube([(-.02, .46, .60), (-.02, .36, .54), (-.01, .26, .32), (0, .20, .10)], [.05, .06, .065, .08], mat("glass_water", "9ED9EC", .72), n=10, k=4, flat=1.)]


def ter_water():
    """Wasserstand in der Schale."""
    return [lathe([(.20, 0), (.27, .030), (.315, .066), (1e-4, .069)], mat("glass_water", "6FC3E0", .62), n=30, k=2)]


def ter_bowl_stone():
    """Flache Futterschale aus Schiefer."""
    return _dish(mat("plain_slate", "8E9A97"), mat("plain_slate2", "B9C2BD"), .38, .13, wave=lambda a, i: .035 * np.sin(3 * a + 1) + .02 * np.sin(7 * a))


def ter_bowl_shell():
    """Futterschale wie eine Muschel."""
    return _dish(mat("ceramic_shell", "F3B9A6"), mat("ceramic_shellin", "FFF1E6"), .40, .16, wave=lambda a, i: .05 * i * np.cos(11 * a)) + [ball(.11, mat("ceramic_pearl", "FFF7EC"), (0, -.42, .05), n=(14, 10))]


def _egg(loc, rot, k=1.):
    """Wachtelei mit Sprenkeln."""
    p = [ball((.13 * k, .13 * k, .17 * k), mat("ceramic_egg", "F3E7D2"), loc, rot, (14, 10))]
    from mathutils import Euler
    m, rng = np.array(Euler(np.radians(rot)).to_matrix()), np.random.default_rng(int(abs(loc[0]) * 1000) + 3)
    for _ in range(9):
        u = rng.normal(size=3)
        u /= np.linalg.norm(u)
        q = m @ (u * np.array([.064, .064, .084]) * k) + np.array(loc)
        p.append(ball((.030 * k, .030 * k, .014), mat("ceramic_fleck", "A5835F"), q, tuple(np.degrees(np.array(Vector(m @ u).to_track_quat("Z", "Y").to_euler()))), (7, 5)))
    return p


def ter_fill_eggs():
    p = [ball((.46, .46, .06), mat("fabric_nest", "D9C28C"), (0, 0, .055), n=(16, 7))]
    return p + [_egg((np.cos(a) * r, np.sin(a) * r, .12 + z), (80, 0, np.degrees(a) + 40), 1.05) for a, r, z in ((0.3, .13, 0), (1.6, .12, 0), (2.9, .13, 0), (4.2, .12, 0), (5.3, .14, 0), (0, .01, .085))]


def ter_fill_rolls():
    tones = ("D98E63", "C97A54", "E3A47A")
    return [ball((.46, .46, .05), mat("fabric_salad", "9CC46B"), (0, 0, .055), n=(16, 7))] + [tube([(-.11, 0, 0), (.11, 0, 0)], .052, mat("plain_roll" + str(i % 3), tones[i % 3]), n=12, k=1, loc=(np.cos(a) * r, np.sin(a) * r, .11 + z), rot=(0, 0, np.degrees(a) * 1.7)) for i, (a, r, z) in enumerate(((0, .14, 0), (1.3, .13, 0), (2.6, .14, 0), (3.9, .13, 0), (5.1, .14, 0), (.7, .03, .075), (3.6, .05, .08)))]


def ter_fill_treat():
    return [cut(STAR * .20, .05, mat("plain_star" + str(i % 2), ("F2C06B", "E9A24F")[i % 2]), (np.cos(a) * r, np.sin(a) * r, .09 + z), (-90, 0, 25 * i), .014) for i, (a, r, z) in enumerate(((0, .15, 0), (1.3, .14, 0), (2.5, .15, 0), (3.8, .14, 0), (5, .15, 0), (0, .01, .05)))]


def ter_food_eggs():
    """Eierschachtel mit sechs Wachteleiern."""
    p = [box((.62, .42, .13), mat("fabric_carton", "B9C7B0"), (0, 0, .075), .03), box((.62, .04, .34), mat("fabric_carton", "B9C7B0"), (0, .22, .28), .02, (-14, 0, 0)), cut(HEART * .15, .02, mat("fabric_label", CORAL), (0, -.215, .075), bevel=.006)]
    return p + [_egg((x, y, .19), (0, 0, 40 * i), 1.15) for i, (x, y) in enumerate((x, y) for x in (-.20, 0, .20) for y in (-.09, .09))]


def ter_food_rolls():
    """Glas mit Futterroellchen."""
    p = [lathe([(.22, 0), (.25, .03), (.25, .42), (.20, .48), (.20, .52)], mat("glass_jar", "DCEFF2", .22), n=32, k=2), lathe([(.22, .50), (.23, .52), (.23, .60), (.19, .63), (1e-4, .635)], mat("wood_lid", DARK), n=30, k=1), box((.26, .02, .17), mat("fabric_label", CREAM), (0, -.250, .25), .008)]
    p += [cut(HEART * .11, .015, mat("fabric_mark", "7DB35A"), (0, -.262, .25), bevel=.004)]
    return p + [tube([(-.10, 0, 0), (.10, 0, 0)], .048, mat("plain_roll" + str(i % 3), ("D98E63", "C97A54", "E3A47A")[i % 3]), n=10, k=1, loc=(np.cos(i * 2.4) * .09, np.sin(i * 2.4) * .09, .07 + i * .034), rot=(0, 12, i * 57)) for i in range(11)]


def ter_food_treat():
    """Tuete mit Sternkeksen."""
    p = [pillow((.46, .26, .58), mat("fabric_bag", "F3D28C"), (0, 0, .29), e=(.4, .5)), box((.44, .05, .06), mat("fabric_band", TEAL), (0, 0, .57), .02)]
    return p + [cut(STAR * .25, .03, mat("plain_star1", "E9A24F"), (0, -.135, .30), bevel=.010), cut(STAR * .17, .05, mat("plain_star0", "F2C06B"), (.26, -.16, .035), (-90, 0, 20), .014), cut(STAR * .17, .05, mat("plain_star1", "E9A24F"), (-.24, -.20, .035), (-90, 0, -30), .014)]


# --- Klettern -----------------------------------------------------------------------------------------------------------

# Mittellinien der Aeste (x, y, z); game/data/items/ter_branch*.tres nennt dieselben Punkte als Sitzplaetze.
ARCH = [(-1.75, -.12, .02), (-1.25, -.10, .34), (-.62, .02, .74), (0, .06, .88), (.62, .02, .74), (1.25, -.10, .34), (1.75, -.12, .02)]
RIDGE = [(-2.35, -.40, .02), (-1.75, -.36, .42), (-1.15, -.05, .92), (-.45, .28, 1.22), (.35, .30, 1.26), (1.10, -.02, .96), (1.70, -.34, .44), (2.30, -.40, .02)]


def _twig(a, b, r, tone, leaves, seed):
    a, b = np.array(a, float), np.array(b, float)
    rng = np.random.default_rng(seed)
    p = [tube([a, (a + b) / 2 + rng.uniform(-.04, .04, 3), b], [r, r * .75, r * .4], tone, n=8, k=3)]
    for i in range(leaves):
        t = .35 + .65 * i / max(leaves - 1, 1)
        q = a + (b - a) * t
        way = np.array([np.cos(i * 2.4), np.sin(i * 2.4), .35])
        p.append(_leaf([q, q + way * .12, q + way * .25 - [0, 0, .03]], lambda u: .075 * np.sin(np.pi * min(u * .9 + .08, 1)), mat("foliage_a" + str(i % 2), ("7DB35A", "9CC96E")[i % 2]), np.cross(way, [0, 0, 1])))
    return p


def _climber(line, r, props, twigs, seed):
    bark, dark = mat("wood_bark", "A47C54"), mat("wood_leg", DARK)
    p = [tube(line, [r * .8, r, r * 1.05, r, r * 1.05, r, r * .8], bark, n=14, k=8)]
    pts, rng = smooth(line, 8), np.random.default_rng(seed)
    for i in range(3, len(pts) - 3, 3):                                                         # Astloecher und Rindenfurchen
        a, q = rng.uniform(.2, 2.9), pts[i]
        way = pts[i + 1] - pts[i - 1]
        way /= np.linalg.norm(way)
        side = np.cross(way, [0, 0, 1])
        side /= np.linalg.norm(side)
        out = side * np.cos(a) * r - np.cross(way, side) * -np.sin(a) * r * -1
        p.append(tube([q + out - way * .16, q + out * 1.04, q + out + way * .16], [.010, .020, .010], dark, n=5, k=2))
    for x, y, z, foot in props:                                                                 # Stuetzen in Steinhaufen
        p += [tube([(x, y, z), (x + foot * .3, y + .05, z * .5), (x + foot, y + .10, 0)], [r * .55, r * .5, r * .62], bark, n=10, k=4)]
        p += [_rock((.34, .30, .22), _stone(k + seed), (x + foot + dx, y + .10 + dy, .05), 80 + k + seed, .08, (11, 8)) for k, (dx, dy) in enumerate(((-.14, .06), (.13, .08), (.0, -.14)))]
    for i, (a, b, n) in enumerate(twigs):
        p += _twig(a, b, r * .36, bark, n, seed + i)
    return p


def ter_branch():
    """Kletterast: ein sanfter Bogen, vorn hinauf und hinten hinunter."""
    return _climber(ARCH, .135, [(-.45, .06, .78, -.10), (.50, .06, .78, .12)], [((.72, .08, .66), (1.02, .34, 1.12), 6), ((-.80, .06, .62), (-1.12, .32, .98), 5)], 1)


def ter_branch_big():
    """Grosse Kletterwurzel: hoeher, laenger und geschwungen."""
    p = _climber(RIDGE, .145, [(-.80, .14, 1.04, -.12), (.05, .32, 1.22, .02), (.85, .14, 1.04, .14)], [((-.95, .10, .98), (-1.20, .42, 1.55), 7), ((.62, .26, 1.14), (.92, .55, 1.72), 8), ((1.4, -.15, .70), (1.75, .18, 1.12), 5)], 2)
    # Eine Ranke haengt herab
    p.append(tube([(-.10, .20, 1.30), (-.12, .02, 1.10), (-.05, -.02, .70), (-.12, .0, .42)], .018, mat("wood_green", "7DA955"), n=6, k=4))
    return p + [_leaf([(-.08, .0, z), (-.08 + s * .12, -.06, z - .03), (-.08 + s * .22, -.10, z - .10)], lambda u: .065 * np.sin(np.pi * min(u * .9 + .08, 1)), mat("foliage_a0", "7DB35A"), (0, 1, .3)) for z, s in ((1.0, 1), (.85, -1), (.70, 1), (.55, -1))]


# --- Deko und Pflanzen ----------------------------------------------------------------------------------------------------

def ter_deco_stones():
    """Gestapelte flache Steine."""
    p, z = [], .0
    for i, s in enumerate((.92, .74, .58, .42, .27)):
        p.append(_rock((s, s * .82, .20 - .015 * i), _stone(i), (.03 * (-1) ** i, .02 * i, z + .09), 90 + i, .05, (18, 10)))
        z += .165 - .012 * i
    return p + [_rock((.30, .26, .18), _stone(5), (.52, -.24, .06), 97, .07, (12, 8)), _rock((.20, .18, .13), _stone(6), (-.50, -.26, .04), 98, .07, (12, 8))]


def ter_deco_ruins():
    """Verwunschene kleine Saeulen."""
    sand = mat("ceramic_sand", "E6D5B2")
    p = [box((1.35, .62, .12), sand, (0, 0, .05), .04)]
    for x, h in ((-.46, 1.05), (.0, .62), (.46, .88)):
        p += [lathe([(.17, .10), (.17, .16), (.12, .20), (.105, h * .55), (.12, h), (1e-4, h + .01)], sand, (x, 0, 0), n=22, k=1)]
        p += [tube([(x + np.cos(a) * .118, np.sin(a) * .118, .22), (x + np.cos(a) * .118, np.sin(a) * .118, h - .03)], .013, mat("ceramic_groove", "D2BC92"), n=5, k=1) for a in np.linspace(0, 2 * np.pi, 9, False)]
    p += [box((.36, .36, .08), sand, (-.46, 0, 1.08), .025), _moss((.36, .30, .11), (.0, .0, .64), 3), _moss((.30, .24, .10), (.55, -.2, .12), 4)]
    return p + [tube([(-.60, -.10, .12), (-.40, -.17, .40), (-.55, -.12, .70), (-.42, -.20, 1.0)], .016, mat("wood_green", "7DA955"), n=6, k=4)] + [ball((.10, .04, .07), mat("fabric_leaf", "7DB35A"), (x, -.20, z), (0, a, 20), (9, 6)) for x, z, a in ((-.42, .34, 30), (-.48, .52, -30), (-.56, .72, 40), (-.46, .92, -20))]


def ter_deco_lantern():
    """Mondlaterne: leuchtet abends sanft."""
    gold, base = mat("metal_gold", GOLD), mat("wood_leg", DARK)
    p = [_rock((.62, .56, .22), _stone(1), (0, 0, .06), 33, .06), tube([(0, .04, .1), (.0, .05, .80), (.10, .02, 1.12), (.30, 0, 1.12)], .038, base, n=9, k=5)]
    moon = [(np.cos(a) * .24, np.sin(a) * .24) for a in np.linspace(.9, 2 * np.pi - .9, 15)] + [(np.cos(a) * .19 + .09, np.sin(a) * .19) for a in np.linspace(2 * np.pi - 1.15, 1.15, 13)]
    return p + [tube([(.30, 0, 1.12), (.30, 0, .98)], .010, gold, n=5, k=1), cut(np.array(moon), .07, mat("glow_moon", "FFE9B0"), (.32, 0, .76), bevel=.025, k=2)]


def ter_plant_fern():
    """Farn: Wedel aus vielen Fiederblaettchen."""
    p, rng = [_rock((.42, .38, .20), _stone(2), (0, 0, .03), 12, .06, (12, 8))], np.random.default_rng(5)
    for i in range(9):
        a = i * 2.4
        out, l = np.array([np.cos(a), np.sin(a), 0]), rng.uniform(.62, .85)
        side = np.cross(out, [0, 0, 1])
        line = smooth([(0, 0, .08), out * l * .3 + [0, 0, .52], out * l * .75 + [0, 0, .72], out * l * 1.05 + [0, 0, .50]], 6)
        p.append(tube(line, [.016, .007], mat("wood_green", "6FA04A"), n=5, k=1))
        for k in range(3, len(line), 2):
            t = k / (len(line) - 1)
            w = .22 * np.sin(np.pi * (t * .92 + .05)) ** .8 + .02
            for s in (-1, 1):
                q = line[k]
                p.append(_leaf([q, q + side * s * w * .55 + out * .03 + [0, 0, .015], q + side * s * w + out * .07 - [0, 0, .03]], lambda u: .050 * np.sin(np.pi * min(u * .85 + .14, 1)), mat("foliage_f" + str(i % 2), ("6DAA58", "8CC46E")[i % 2]), out + [0, 0, .001], n=3))
    return p


def ter_plant_aloe():
    """Aloe mit dicken, weichen Blaettern im Tontopf."""
    p = [lathe([(.24, 0), (.29, .03), (.35, .26), (.39, .27), (.39, .35), (.34, .36), (1e-4, .32)], mat("ceramic_pot", "D98A63"), n=32, k=2)]
    for ring, (n, l, lift) in enumerate(((7, .62, .48), (5, .60, .78), (3, .52, 1.05))):
        for i in range(n):
            a = 2 * np.pi * i / n + ring * .5
            out = np.array([np.cos(a), np.sin(a), 0])
            q = [out * .06 + [0, 0, .30], out * (.06 + l * np.cos(lift) * .45) + [0, 0, .30 + l * np.sin(lift) * .55], out * (.06 + l * np.cos(lift)) + [0, 0, .30 + l * np.sin(lift) * 1.15]]
            p.append(tube(q, [.085, .080, .055, .012], mat("fabric_aloe" + str(ring % 2), ("7FB58A", "97C69B")[ring % 2]), n=9, k=5, flat=1.))
    return p


def ter_plant_palm():
    """Kleine Palme."""
    p = [_rock((.50, .46, .22), _stone(3), (0, 0, .04), 15, .06, (14, 9)), tube([(0, 0, .05), (.05, 0, .55), (.02, .02, 1.12), (.10, .02, 1.55)], [.095, .075, .066, .072], mat("wood_bark", "A47C54"), n=12, k=6)]
    p += [tube([(np.cos(a) * .085 + x, np.sin(a) * .085, z) for a in np.linspace(0, 2 * np.pi, 12, False)], .014, mat("wood_leg", DARK), closed=True, n=5, k=1) for x, z in ((.02, .30), (.045, .55), (.04, .80), (.022, 1.05), (.04, 1.28))]
    top = np.array([.10, .02, 1.55])
    for i in range(8):
        a = 2 * np.pi * i / 8
        out = np.array([np.cos(a), np.sin(a), 0])
        p.append(_leaf([top, top + out * .26 + [0, 0, .20], top + out * .58 + [0, 0, .12], top + out * .80 - [0, 0, .20]], lambda t: .02 + .115 * np.sin(np.pi * np.clip(t * .95 + .03, 0, 1)) ** .8, mat("foliage_p" + str(i % 2), ("5FA563", "7FBE70")[i % 2]), np.cross(out, [0, 0, 1]), .35))
    return p + [ball(.10, mat("wood_nut", "9A6A3E"), top + [.06 * np.cos(a), .06 * np.sin(a), -.05], n=(10, 7)) for a in (0, 2.1, 4.2)]


# --- Bodengrund --------------------------------------------------------------------------------------------------------------

def _ground(*what, **how):
    before = hamster.FLOOR
    hamster.FLOOR = (INSIDE[0] / .30, INSIDE[1] / .30)
    try:
        return hamster._bedding(*what, **how)
    finally:
        hamster.FLOOR = before


def ter_ground_sand():
    return _ground("fabric", "E8CE9C", ("F1DDB4", "DBBB82"), 3, .07, .05, 240)


def ter_ground_bark():
    return _ground("fabric", "8F6A48", ("A9805A", "7A5638", "BF9468", "6B4A30"), 4, .20, .085, 620)


def ter_ground_moss():
    return _ground("plush", "7C9A5C", ("93B76B", "A9C97F", "6B8A50", "C9A56E"), 5, .15, .06, 560)


def ter_litter_sand():
    return _litter_bag("F0D9A8", "D9B06A", [ball((.30, .03, .10), mat("fabric_dune", "E3BE7E"), (0, -.19, .34), n=(14, 8)), ball((.10, .03, .10), mat("fabric_sun", "F6B95A"), (.07, -.187, .46), n=(12, 8))])


def ter_litter_bark():
    return _litter_bag("B98B62", "8F6240", [box((.15, .03, .07), mat("wood_chip" + c, c), (x, -.19, z), .012, (0, a, 0)) for x, z, a, c in ((-.08, .46, 25, "8F6240"), (.06, .43, -30, "A9805A"), (-.03, .34, 10, "7A5638"), (.10, .33, 60, "8F6240"))])


def ter_litter_moss():
    return _litter_bag("9DBB82", "6B8A50", [_rock((.26, .05, .16), mat("plush_moss0", "8DB36A"), (0, -.19, .38), 5, .1, (12, 8)), ball((.07, .03, .07), mat("ceramic_cap", CORAL), (.05, -.21, .47), n=(10, 7))])


# --- Fuer die Knoepfe -----------------------------------------------------------------------------------------------------------

def warmth():
    """Thermometer mit Sonne: Beduerfnis und Knopf "Waerme"."""
    red, white = mat("ceramic_red", "EE6A4F"), mat("ceramic_white", "FFF7EC")
    p = [tube([(0, 0, .30), (0, 0, 1.02)], .155, white, n=22, k=1), ball(.31, white, (0, 0, 1.02), n=(22, 12)), ball(.50, white, (0, 0, .22), n=(26, 16)), ball(.37, red, (0, -.10, .22), n=(24, 14)), tube([(0, -.115, .25), (0, -.115, .80)], .066, red, n=14, k=1), ball(.132, red, (0, -.115, .80), n=(14, 10))]
    p += [box((.09, .03, .022), red, (.075, -.15, z), .008) for z in (.58, .74, .90)]
    sun = mat("fabric_sun", "F6B95A")
    p += [ball((.40, .16, .40), sun, (.36, .10, .98), n=(24, 14))]
    return p + [ball((.055, .07, .15), sun, (.36 + np.sin(a) * .31, .10, .98 + np.cos(a) * .31), (0, np.degrees(a), 0), (9, 7)) for a in np.linspace(0, 2 * np.pi, 9, False)]


ROOM = [terrarium]
SYMBOLS = [warmth]
INSIDES = [ter_cave_rock, ter_cave_log, ter_cave_temple, ter_lamp_simple, ter_lamp_premium, ter_bowl_water, ter_bowl_spring, ter_water, ter_bowl_stone, ter_bowl_shell,
           ter_fill_eggs, ter_fill_rolls, ter_fill_treat, ter_food_eggs, ter_food_rolls, ter_food_treat, ter_branch, ter_branch_big, ter_deco_stones, ter_deco_ruins, ter_deco_lantern,
           ter_plant_fern, ter_plant_aloe, ter_plant_palm, ter_ground_sand, ter_ground_bark, ter_ground_moss, ter_litter_sand, ter_litter_bark, ter_litter_moss]
