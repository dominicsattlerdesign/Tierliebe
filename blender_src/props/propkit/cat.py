"""Die Katzenecke und alles, was hineinpasst.

Das Podest selbst ist in Metern des Wohnzimmers gebaut, sein Inhalt in Katzen-Metern: Die Katze ist dort knapp 0,95
hoch, 0,6 breit und gut 1 lang; das Spiel verkleinert Tier und Einrichtung gemeinsam auf die Haelfte.
Die Hoehen der Liegeplaetze stehen auch in game/data/items/cat_*.tres (perches).
"""
import numpy as np
from .kit import *
from .hamster import _arch, _dish, _dome, _pile, _sack

GOLD, TEAL, CORAL, CREAM, LILAC, MINT = "F2BC4B", "5FA8A8", "EC8C78", "FBF3E6", "B9A5DB", "A9D2C4"
WOOD, DARK, LIGHT, ROPE = "D9A066", "A8703F", "E8BE8A", "D8BE94"
# Begehbare Flaeche in Metern des Zimmers und Hoehe des Teppichs; passend zu game/room/cat_corner.tscn
INSIDE, FLOOR_AT = (3.2, 2.8), .10


def cat_corner():
    """Offenes Podest mit Teppich, Holzrand und Katzenohren an den hinteren Ecken."""
    w, d = INSIDE
    wood, light = mat("wood_body", WOOD), mat("wood_light", LIGHT)
    p = [box((w + .10, d + .10, .075), wood, (0, 0, .0375), .03), box((w, d, .03), mat("plush_floor", "8DB8B0"), (0, 0, FLOOR_AT - .015), .012)]
    for s in (-1, 1):
        p += [box((w + .10, .05, .05), light, (0, s * (d / 2 + .025), .095), .022), box((.05, d + .10, .05), light, (s * (w / 2 + .025), 0, .095), .022)]
    # Eingewebte Pfotenspur quer ueber den Teppich
    for i, (x, y) in enumerate(((-1.25, -.95), (-.85, -.70), (-.42, -.78), (.0, -.52), (.42, -.62), (.85, -.38), (1.25, -.50))):
        p += paw(.20, mat("plush_print", "C9E0D8"), (x, y, FLOOR_AT + .002), (-90, 0, 14 * (-1) ** i - 60), .006)
    for s in (-1, 1):                                                   # Eckpfosten mit Ohren
        at = (s * (w / 2 + .01), d / 2 + .01)
        p += [tube([(at[0], at[1], 0), (at[0], at[1], .34)], .038, light, k=1), ball((.15, .13, .13), mat("ceramic_knob", CORAL), (at[0], at[1], .38), n=(16, 10))]
        p += [lathe([(.036, 0), (.022, .035), (1e-4, .065)], mat("ceramic_knob", CORAL), (at[0] + e * .042, at[1], .42), (0, e * 14, 0), n=14, k=2) for e in (-1, 1)]
    return p


# --- Bausteine --------------------------------------------------------------------------------------------------------------

def _rope(at, z0, z1, r=.13, color=ROPE):
    """Mit Sisal umwickelter Pfosten."""
    x, y = at
    turns = max(int((z1 - z0) / .055), 2)
    a = np.linspace(0, 2 * np.pi * turns, turns * 10 + 1)
    pts = [(x + np.cos(q) * r, y + np.sin(q) * r, z0 + .03 + (z1 - z0 - .06) * i / (len(a) - 1)) for i, q in enumerate(a)]
    return [tube([(x, y, z0), (x, y, z1)], r, mat("fabric_ropecore", "C2A273"), n=16, k=1), tube(pts, .030, mat("fabric_rope", color), k=1, n=6)]


def _deck(at, r, z, color, rim=CREAM):
    """Gepolsterte runde Liegeflaeche; z = Oberkante, auf der die Katze liegt."""
    x, y = at
    return [lathe([(1e-4, -.13), (r * .96, -.13), (r, -.10), (r, -.05), (r * .95, -.035), (1e-4, -.03)], mat("wood_light", LIGHT), (x, y, z), n=40, k=1),
            lathe([(r * .90, -.05), (r * .93, .0), (r * .80, .012), (1e-4, .0)], mat("plush_deck" + color, color), (x, y, z), n=40, k=2),
            tube([(x + np.cos(a) * r * .97, y + np.sin(a) * r * .97, z + .005) for a in np.linspace(0, 2 * np.pi, 28, False)], .055, mat("plush_rim" + rim, rim), closed=True, k=1, n=10)]


def _base(w, d, color="E9DCC6"):
    return [box((w, d, .10), mat("wood_light", LIGHT), (0, 0, .05), .04), box((w - .08, d - .08, .04), mat("plush_base", color), (0, 0, .105), .02)]


# --- Klettern -----------------------------------------------------------------------------------------------------------------

def cat_tree_small():
    """Kleiner Kratzbaum mit zwei Liegeflaechen."""
    p = _base(1.75, 1.35) + _rope((-.42, -.05), .11, .58) + _rope((.42, .15), .11, 1.23)
    p += _deck((-.40, -.12), .50, .70, "8DBFB6") + _deck((.40, .12), .50, 1.35, "F3B7A0")
    p += [tube([(.80, -.10, 1.24), (.82, -.12, .98)], .012, mat("fabric_string", CREAM), n=5, k=1), ball(.15, mat("plush_pompon", CORAL), (.82, -.12, .92), n=(14, 10))]
    return p


def cat_tree_big():
    """Grosser Kratzbaum: drei Stufen, oben ein Korb mit Ohren."""
    p = _base(2.05, 1.65) + _rope((-.55, -.35), .11, .58) + _rope((.55, -.10), .11, 1.25) + _rope((-.20, .45), .11, 1.92, .15)
    p += _deck((-.52, -.32), .50, .70, "B9A5DB") + _deck((.52, -.10), .50, 1.37, "8DBFB6") + _deck((-.20, .32), .54, 2.04, "F3B7A0")
    cream, coral = mat("plush_rim" + CREAM, CREAM), mat("plush_ear", "F0A3AE")
    # Korbrand hinten herum mit zwei Ohren
    back = [(-.20 + np.cos(a) * .53, .32 + np.sin(a) * .53, 2.12 + .10 * np.sin(np.pi * k)) for k, a in ((k, np.radians(-20 + 220 * k)) for k in np.linspace(0, 1, 15))]
    p.append(tube(back, .085, cream, k=2, n=12))
    for s in (-1, 1):
        x = -.20 + s * .30
        p += [cut(np.array([(-.15, 0), (.15, 0), (.0, .30)]), .10, cream, (x, .80, 2.18), (0, s * 10, 0), .03, 1), cut(np.array([(-.08, .03), (.08, .03), (0, .20)]), .04, coral, (x, .74, 2.19), (0, s * 10, 0), .012, 1)]
    # Haengende Maus unter der mittleren Stufe
    p += [tube([(.90, -.38, 1.26), (.92, -.40, .96)], .012, mat("fabric_string", CREAM), n=5, k=1), ball((.13, .13, .20), mat("plush_mousey", "9AA3AE"), (.92, -.40, .88), n=(14, 10))]
    p += [ball((.09, .03, .09), coral, (.92 + s * .07, -.43, .93), n=(10, 8)) for s in (-1, 1)]
    return p


def cat_tree_trunk():
    """Naturstamm: Hier wird richtig geklettert. Der Stamm steht vorn, damit der Weg nach oben frei ist."""
    bark = mat("wood_trunk", "A97B50")
    at = (0, -.41)
    p = [lathe([(.62, 0), (.66, .04), (.60, .11), (1e-4, .12)], mat("wood_light", LIGHT), (0, .07, 0), n=36, k=2), pillow((1.10, 1.10, .10), mat("fabric_moss", "93B76B"), (0, .07, .12), e=(.9, .9))]
    p.append(lathe([(.26, .10), (.21, .22), (.19, .55), (.18, 1.1), (.19, 1.55), (.22, 1.72), (1e-4, 1.74)], bark, (*at, 0), n=26, k=3, wave=lambda a, i: .05 * np.sin(5 * a + i * .7)))
    a = np.linspace(0, 2 * np.pi * 11, 111)                              # Sisal in Pfotenhoehe
    p.append(tube([(at[0] + np.cos(q) * .205, at[1] + np.sin(q) * .205, .40 + .72 * i / 110) for i, q in enumerate(a)], .034, mat("fabric_rope", ROPE), k=1, n=6))
    p.append(tube([(0, .36, .1), (.02, .34, .9), (0, .30, 1.74)], [.13, .11, .13], bark, n=14, k=3))
    p += _deck((0, .10), .60, 1.85, "9CC46B", "7DA955")
    rng = np.random.default_rng(4)
    for i in range(34):
        q = np.radians(-25 + 230 * i / 33)
        r, z = .60 + rng.uniform(-.03, .06), 1.85 + rng.uniform(-.06, .10)
        p.append(ball((.24, .13, .05), mat("fabric_leaf" + str(i % 3), ("7DB35A", "9CC46B", "6FA04A")[i % 3]), (np.cos(q) * r, .10 + np.sin(q) * r, z), (rng.uniform(-40, 40), rng.uniform(-45, 20), np.degrees(q)), (10, 6)))
    return p + [tube([(.17, -.38, 1.15), (.36, -.34, 1.32), (.44, -.32, 1.46)], [.05, .04, .02], bark, n=8, k=3), ball((.18, .10, .04), mat("fabric_leaf0", "7DB35A"), (.48, -.32, 1.50), (20, -30, 30), (10, 6))]


def cat_window_seat():
    """Fensterliege: Stufe und hohe, breite Liegeflaeche mit Kissen, passend zur Fensterbank."""
    wood, light, cushion = mat("wood_body", WOOD), mat("wood_light", LIGHT), mat("plush_seat", "8FC1D6")
    p = [box((1.90, .95, .12), light, (0, .34, 1.56), .04), pillow((1.80, .88, .16), cushion, (0, .34, 1.66), e=(.35, .5))]
    p += [tube([(x, y, 1.52), (x * 1.04, y * 1.04 - .01, 0)], [.060, .045], wood, k=1) for x in (-.82, .82) for y in (-.02, .70)]
    p += [box((1.70, .05, .07), wood, (0, .70, z), .02) for z in (.45, 1.0)]
    p += [box((.90, .70, .10), light, (-.40, -.60, .78), .04), pillow((.84, .64, .10), mat("plush_seat2", "F6D9A8"), (-.40, -.60, .84), e=(.35, .5))]
    p += [tube([(x, y, .74), (x, y, 0)], .045, wood, k=1) for x in (-.76, -.04) for y in (-.87, -.35)]
    p += [tube([(-.90 + 1.80 * t, .74, 1.74 + .05 * np.sin(np.pi * t)) for t in np.linspace(0, 1, 9)], .10, mat("plush_cream", CREAM), k=2, n=12)]
    return p + [cut(FISH * .30, .04, mat("ceramic_fishmark", CORAL), (x, -.155, 1.56), bevel=.010) for x in (-.5, .5)]


def cat_climb_steps():
    """Kletterwand: frei stehende Bretterwand mit drei versetzten Stufen."""
    wood, light = mat("wood_body", WOOD), mat("wood_light", LIGHT)
    p = [box((2.5, .10, .14), wood, (0, .42, .10), .04), box((2.5, 1.10, .08), light, (0, 0, .04), .03)]
    p += [box((.23, .06, 2.0 + .16 * np.sin(i * 1.3)), mat("wood_plank" + str(i % 3), ("DDB07A", "E8C797", "D2A06A")[i % 3]), (-1.13 + i * .2515, .42, 1.08 + .08 * np.sin(i * 1.3)), .02) for i in range(10)]
    for x, z, c in ((-.76, .72, "F3B7A0"), (.04, 1.36, "B9A5DB"), (.80, 1.98, "8DBFB6")):
        p += [box((.80, .84, .09), light, (x, -.02, z - .06), .04), pillow((.76, .80, .08), mat("plush_deck" + c, c), (x, -.02, z - .015), e=(.35, .5))]
        p += [tube([(x + s * .28, .38, z - .42), (x + s * .28, -.18, z - .10)], .030, wood, k=1) for s in (-1, 1)]
    return p + [cut(STAR * .26, .03, mat("ceramic_star", GOLD), (.55, .37, .75), bevel=.010), cut(HEART * .22, .03, mat("ceramic_loveheart", "F0708A"), (-.70, .37, 1.62), bevel=.010)]


# --- Kratzen ---------------------------------------------------------------------------------------------------------------------

def cat_scratch_post():
    """Kratzsaeule mit Katzenkopf."""
    p = [lathe([(.41, 0), (.44, .03), (.41, .10), (1e-4, .11)], mat("wood_light", LIGHT), (0, .02, 0), n=36, k=2), lathe([(.38, .10), (.36, .125), (1e-4, .125)], mat("plush_base", "E9DCC6"), (0, .02, 0), n=36, k=2)] + _rope((0, -.20), .11, 1.36, .14)
    face = mat("plush_catface", "F6D9A8")
    p += [ball((.52, .46, .40), face, (0, -.20, 1.52), n=(24, 14))] + [lathe([(.12, 0), (.08, .12), (1e-4, .22)], face, (s * .17, -.20, 1.62), (0, s * 16, 0), n=16, k=2) for s in (-1, 1)]
    p += [ball((.055, .03, .07), mat("ceramic_eye", "4A3B36"), (s * .10, -0.415, 1.54), n=(10, 8)) for s in (-1, 1)] + [ball((.05, .03, .035), mat("ceramic_nose", "F0708A"), (0, -0.432, 1.485), n=(10, 8))]
    return p + [tube([(s * .012, -0.432, 1.465), (s * .05, -0.425, 1.44), (s * .085, -0.412, 1.455)], .008, mat("ceramic_eye", "4A3B36"), n=5, k=3) for s in (-1, 1)]


def cat_scratch_board():
    """Geschwungenes Kratzbrett aus Wellpappe in einem Holzrahmen."""
    xs = np.linspace(-.62, .62, 26)
    top = lambda x: .115 + .075 * (x / .62) ** 2
    p = [cut(np.array([(x, 0) for x in xs] + [(x, top(x) + .02) for x in xs[::-1]]), .05, mat("wood_body", WOOD), (0, s * .37, 0), bevel=.012, k=1) for s in (-1, 1)]
    for i, y in enumerate(np.linspace(-.32, .32, 17)):
        p.append(tube([(x, y, top(x) - .03 + .004 * (i % 2)) for x in xs[1:-1]], .026, mat("fabric_card" + str(i % 2), ("D9B98A", "C9A270")[i % 2]), n=6, k=1))
    return p + [cut(FISH * .24, .03, mat("ceramic_fishmark", CORAL), (0, -.40, .07), bevel=.008)]


# --- Schlafen ----------------------------------------------------------------------------------------------------------------------

def cat_bed_donut():
    """Flauschiges Kuschelnest."""
    soft = mat("plush_nest", "E59C90")
    p = [lathe([(1e-4, .05), (.42, .055), (.50, .09)], mat("plush_nestin", "FBF3E6"), n=40, k=2)]
    p.append(lathe([(.45, .02), (.68, .0), (.78, .10), (.74, .24), (.62, .29), (.50, .22), (.44, .08)], soft, n=48, k=3, ring=True, wave=lambda a, i: .022 * np.sin(12 * a)))
    return p


def cat_bed_basket():
    """Weidenkorb mit Kissen."""
    p = [lathe([(.60, 0), (.72, .04), (.76, .20), (.70, .21), (.62, .07), (1e-4, .05)], mat("wood_basket", "C99A62"), n=44, k=2)]
    for i in range(5):
        r, z = .705 + .018 * i, .035 + .042 * i
        p.append(tube([(np.cos(a) * r * (1 + .012 * np.sin(18 * a + np.pi * i)), np.sin(a) * r * (1 + .012 * np.sin(18 * a + np.pi * i)), z) for a in np.linspace(0, 2 * np.pi, 72, False)], .030, mat("wood_rod" + str(i % 2), ("D9AE78", "B98753")[i % 2]), closed=True, k=1, n=6))
    p.append(lathe([(1e-4, .04), (.55, .04), (.64, .10), (.52, .15), (1e-4, .10)], mat("plush_seat", "8FC1D6"), n=36, k=3))
    return p + [cut(HEART * .24, .03, mat("ceramic_loveheart", "F0708A"), (0, -.80, .12), bevel=.010)]


def cat_cave():
    """Filzhoehle mit Ohren, vorn der Eingang."""
    felt = mat("plush_cave", "9FB6BE")
    shell, edge = _dome(.98, .92, 1.42, .08, (.50, .98), felt, .62)
    p = [shell, tube(edge, .075, mat("plush_cream", CREAM), k=2, n=10), pillow((1.45, 1.35, .10), mat("plush_nestin", "FBF3E6"), (0, .03, .04), e=(.6, .8))]
    for s in (-1, 1):
        p += [lathe([(.26, 0), (.17, .18), (1e-4, .36)], felt, (s * .52, .05, 1.16), (0, s * 26, 0), n=22, k=2), ball((.20, .05, .22), mat("plush_ear", "F0A3AE"), (s * .56, -.13, 1.27), (0, s * 26, 0), (14, 10))]
    p += [tube([(s * .10, -.62, 1.20), (s * .17, -.60, 1.235), (s * .24, -.57, 1.20)], .014, mat("ceramic_eye", "4A3B36"), n=6, k=4) for s in (-1, 1)]
    return p


# --- Tunnel ----------------------------------------------------------------------------------------------------------------------------

def _tunnel(colors, length, waves):
    p = []
    n = len(colors)
    part = length / n
    for i, c in enumerate(colors):
        seg = _arch(part + .01, .60, .42, .055, mat("fabric_tunnel" + c, c), lambda x, k: .030 * np.cos(x / part * np.pi * 2 * waves), cols=13)
        seg.location.x += -length / 2 + part * (i + .5)
        p.append(seg)
    for x in np.linspace(-length / 2, length / 2, n + 1):
        p.append(tube([(x, .635, .0), (x, .635, .42)] + [(x, np.cos(a) * .635, .42 + np.sin(a) * .635) for a in np.linspace(.25, np.pi - .25, 9)] + [(x, -.635, .42), (x, -.635, 0)], .042, mat("fabric_hoop", CREAM), k=3, n=8))
    return p


def cat_tunnel_play():
    """Bunter Spieltunnel mit Bommel."""
    return _tunnel(("5FA8A8", "F6B95A", "EC8C78"), 2.1, 1) + [tube([(1.06, -.42, .98), (1.12, -.46, .70)], .012, mat("fabric_string", CREAM), n=5, k=1), ball(.16, mat("plush_pompon", CORAL), (1.12, -.46, .63), n=(14, 10))]


def cat_tunnel_fish():
    """Tunnel als langer Fisch."""
    p = _tunnel(("8FC1D6", "A9D2C4"), 1.9, 2)
    coral = mat("fabric_fin", CORAL)
    p += [cut(np.array([(-.30, 0), (.30, 0), (.12, .34), (-.22, .24)]), .06, coral, (0, 0, 1.05), bevel=.02, k=2)]
    p += [ball((.17, .05, .17), mat("ceramic_white", "FFFDF6"), (-.62, -.625, .66), (-18, 0, 0), (14, 10)), ball((.09, .05, .09), mat("ceramic_eye", "4A3B36"), (-.63, -.645, .67), (-18, 0, 0), (12, 8))]
    return p + [cut(np.array([(-.12, 0), (.16, .12), (.16, -.12)]), .04, coral, (.10, -.665, .46), bevel=.012)]


# --- Naepfe und Futter --------------------------------------------------------------------------------------------------------------------

def cat_bowl_fish():
    return _dish(mat("ceramic_catdish", "8FB9D6"), mat("ceramic_in", "F7F1E6"), .30, .15) + [cut(FISH * .20, .03, mat("ceramic_white", "FFFDF6"), (0, -.302, .078), bevel=.008)]


def cat_bowl_ears():
    """Napf mit Oehrchen und Goldrand."""
    gold, dish = mat("metal_gold", GOLD), mat("ceramic_pearl", "FFF7EC")
    p = _dish(dish, mat("ceramic_in2", "FCE7DC"), .31, .17) + [lathe([(.285, .165), (.325, .165), (.325, .185), (.285, .185)], gold, n=36, k=1, ring=True)]
    return p + [lathe([(.075, 0), (.045, .06), (1e-4, .11)], dish, (s * .20, .22, .165), (-8, s * 14, 0), n=14, k=2) for s in (-1, 1)] + paw(.13, gold, (0, -.315, .085), depth=.02)


def cat_bowl_water():
    return _dish(mat("ceramic_waterbowl", "7FB3D0"), mat("ceramic_in3", "DDF0F6"), .32, .16) + [ball((.06, .03, .08), mat("ceramic_dropmark", "EAF7FC"), (0, -.325, .08), n=(10, 8))]


def cat_water():
    """Wasserstand im Napf."""
    return [lathe([(.16, 0), (.22, .030), (.255, .062), (1e-4, .065)], mat("glass_water", "6FC3E0", .62), n=30, k=2)]


def cat_fill_dry():
    return _pile([((.07, .07, .035), mat("plain_kib", "B9824E")), ((.075, .05, .035), mat("plain_kib2", "D29A5C")), ((.06, .06, .04), mat("plain_kib3", "9C6A40"))], 40, 5, .21, .07)


def cat_fill_wet():
    m = mat("ceramic_pate", "C98B74")
    p = [ball((.42, .42, .10), m, (0, 0, .085), n=(20, 8))]
    rng = np.random.default_rng(2)
    p += [ball((.10, .08, .06), mat("ceramic_chunk" + str(i % 2), ("B9745E", "D9A08A")[i % 2]), (np.cos(i * 2.4) * .16 * np.sqrt((i + .5) / 14), np.sin(i * 2.4) * .16 * np.sqrt((i + .5) / 14), .135), (0, 0, rng.uniform(0, 180)), (10, 6)) for i in range(14)]
    return p + [ball((.08, .04, .015), mat("fabric_leaf", "7DB35A"), (.02, -.02, .168), (0, 10, 30), (8, 6))]


def cat_fill_fish():
    p = _pile([((.06, .06, .035), mat("plain_kib2", "D29A5C"))], 20, 7, .20, .065)
    return p + [cut(FISH * .17, .03, mat("plain_fishy" + str(i % 2), ("F2A889", "E8906E")[i % 2]), (x, y, z), (-90 + 12, 0, r), .008) for i, (x, y, z, r) in enumerate(((-.06, .05, .135, 20), (.07, .02, .140, 130), (-.02, -.08, .145, -40), (.03, .09, .15, 75)))]


def cat_food_dry():
    return _sack("BFD9E4", TEAL, [ball((.24, .03, .20), mat("fabric_badge2", CREAM), (0, -.152, .27), n=(16, 10)), cut(FISH * .17, .03, mat("fabric_fishy", CORAL), (0, -.17, .27), bevel=.008)])


def cat_food_wet():
    """Drei Doeschen mit Fischbild."""
    metal, p = mat("metal_tin", "E6E2DA"), []
    for x, y, z, c in ((-.15, .02, 0, "F3B7A0"), (.15, .02, 0, "A9D2C4"), (0, .0, .17, "B9A5DB")):
        p += [lathe([(1e-4, 0), (.13, 0), (.14, .012), (.14, .15), (.13, .162), (1e-4, .155)], metal, (x, y, z), n=30, k=1), lathe([(.142, .025), (.146, .03), (.146, .13), (.142, .135)], mat("plain_label" + c, c), (x, y, z), n=30, k=1, ring=True), cut(FISH * .11, .02, mat("plain_labelfish", CREAM), (x, y - .148, z + .08), bevel=.005)]
    return p


def cat_food_treats():
    """Glas voller Fischkekse."""
    p = [lathe([(1e-4, 0), (.17, 0), (.20, .03), (.20, .30), (.15, .37), (.15, .40)], mat("glass_jar", "DCEFF2", .30), n=30, k=2), lathe([(.165, .39), (.175, .40), (.175, .46), (.15, .48), (1e-4, .485)], mat("fabric_lid", CORAL), n=30, k=2)]
    rng = np.random.default_rng(3)
    p += [cut(FISH * .14, .03, mat("plain_fishy" + str(i % 2), ("F2A889", "E0B070")[i % 2]), (rng.uniform(-.08, .08), rng.uniform(-.09, .06), .05 + .017 * i), (rng.uniform(-60, 0), rng.uniform(-40, 40), rng.uniform(0, 180)), .008) for i in range(15)]
    return p + [cut(HEART * .13, .02, mat("ceramic_loveheart", "F0708A"), (0, -.205, .20), bevel=.006)]


# --- Spielzeug und Deko ----------------------------------------------------------------------------------------------------------------------

def cat_toy_mouse():
    fur, ear = mat("plush_mouse", "A7AFBA"), mat("plush_ear", "F0A3AE")
    p = [ball((.23, .36, .20), fur, (0, .0, .10), n=(22, 14)), ball((.15, .17, .14), fur, (0, -.15, .10), n=(18, 12)), ball(.035, mat("ceramic_nose", "F0708A"), (0, -.24, .10), n=(10, 8))]
    for s in (-1, 1):
        p += [ball((.11, .035, .11), fur, (s * .075, -.10, .205), (0, s * 20, 0), (14, 8)), ball((.075, .02, .075), ear, (s * .077, -.120, .205), (0, s * 20, 0), (12, 8)), ball(.026, mat("ceramic_eye", "4A3B36"), (s * .045, -.215, .135), n=(8, 6))]
    return p + [tube([(0, .17, .08), (.06, .30, .04), (-.03, .42, .035), (.05, .54, .045)], [.018, .015, .013, .010], ear, n=7, k=4)]


def cat_toy_ball():
    """Gitterball mit Gloeckchen."""
    p, r, c = [], .17, np.array([0, 0, .175])
    for i, u in enumerate(((1, 0, 0), (0, 1, 0), (0, 0, 1), (1, 1, 1), (-1, 1, 1), (1, -1, 1), (1, 1, -1))):
        u = np.array(u, float) / np.linalg.norm(u)
        a = np.cross(u, [.3, .5, .8])
        a /= np.linalg.norm(a)
        b = np.cross(u, a)
        p.append(tube([tuple(c + (a * np.cos(t) + b * np.sin(t)) * r) for t in np.linspace(0, 2 * np.pi, 18, False)], .017, mat("ceramic_ring" + str(i % 3), (CORAL, GOLD, TEAL)[i % 3]), closed=True, k=1, n=6))
    return p + [ball(.12, mat("metal_gold", GOLD), tuple(c), n=(14, 10))]


def cat_toy_yarn():
    p, r, c = [ball(.33, mat("fabric_yarn", "E58BA0"), (0, 0, .175), n=(20, 14))], .172, np.array([0, 0, .178])
    rng = np.random.default_rng(6)
    for i in range(22):
        u = rng.normal(size=3)
        u /= np.linalg.norm(u)
        a = np.cross(u, [.3, .5, .8])
        a /= np.linalg.norm(a)
        b = np.cross(u, a)
        off = u * rng.uniform(-.07, .07)
        q = np.sqrt(max(r ** 2 - off @ off, 0))
        p.append(tube([tuple(c + off + (a * np.cos(t) + b * np.sin(t)) * q) for t in np.linspace(0, 2 * np.pi, 16, False)], .013, mat("fabric_yarn" + str(i % 2), ("F0A3B4", "D9788E")[i % 2]), closed=True, k=1, n=5))
    return p + [tube([(.12, -.08, .05), (.26, -.16, .016), (.22, -.32, .016), (.40, -.36, .016), (.46, -.24, .016)], .013, mat("fabric_yarn0", "F0A3B4"), n=6, k=5)]


def cat_toy_feather():
    """Federspiel: biegsamer Stab auf einem Fuss, vorn haengen bunte Federn."""
    p = [lathe([(.24, 0), (.26, .02), (.23, .07), (.06, .10), (1e-4, .10)], mat("wood_light", LIGHT), (0, .10, 0), n=32, k=2)]
    rod = [(0, .10, .08), (0, .13, .45), (0, .06, .78), (0, -.10, .92)]
    p += [tube(rod, [.022, .018, .014, .010], mat("wood_leg", DARK), n=8, k=5), tube([(0, -.10, .92), (0, -.13, .72), (0, -.13, .58)], .008, mat("fabric_string", CREAM), n=5, k=2), ball(.055, mat("metal_gold", GOLD), (0, -.13, .57), n=(12, 8))]
    for i, (a, c) in enumerate(((-38, "5FA8A8"), (-14, "F6B95A"), (12, "EC8C78"), (36, "B9A5DB"))):
        q = np.radians(a)
        p.append(ball((.075, .02, .26), mat("fabric_feather" + c, c), (np.sin(q) * .14, -.13 - .02 * (i % 2), .56 - np.cos(q) * .14), (0, a, 0), (12, 10)))
    return p


def cat_deco_grass():
    """Katzengras im Topf."""
    rng = np.random.default_rng(8)
    p = [lathe([(.17, 0), (.21, .02), (.25, .22), (.27, .23), (.27, .27), (.23, .28), (1e-4, .24)], mat("ceramic_pot", "E39B7B"), n=30, k=2)] + paw(.15, mat("ceramic_white", "FFFDF6"), (0, -.245, .13), depth=.015)
    for i in range(80):
        a, q = i * 2.4, .20 * np.sqrt((i + .5) / 80)
        x, y, l = np.cos(a) * q, np.sin(a) * q, rng.uniform(.30, .52)
        p.append(tube([(x, y, .23), (x * 1.3, y * 1.3, .23 + l * .6), (x * 2.1, y * 2.1, .23 + l)], [.014, .011, .003], mat("fabric_grass" + str(i % 2), ("7DA955", "9CC46B")[i % 2]), n=5, k=2))
    return p


def cat_deco_rug():
    """Kleiner Teppich in Fischform."""
    return [cut(FISH * np.array([2.1, 2.3]), .03, mat("plush_rug", "F3B7A0"), (0, 0, .015), (-90, 0, 0), .010, 6), cut(FISH * np.array([1.75, 1.85]), .03, mat("plush_rugin", "FBE3D6"), (0, 0, .024), (-90, 0, 0), .008, 6), ball((.10, .10, .02), mat("plush_rugeye", "7C6A8A"), (-.62, .06, .040), n=(14, 6))]


ROOM = [cat_corner]
CORNER = [cat_tree_small, cat_tree_big, cat_tree_trunk, cat_window_seat, cat_climb_steps, cat_scratch_post, cat_scratch_board, cat_bed_donut, cat_bed_basket, cat_cave,
          cat_tunnel_play, cat_tunnel_fish, cat_bowl_fish, cat_bowl_ears, cat_bowl_water, cat_water, cat_fill_dry, cat_fill_wet, cat_fill_fish,
          cat_food_dry, cat_food_wet, cat_food_treats, cat_toy_mouse, cat_toy_ball, cat_toy_yarn, cat_toy_feather, cat_deco_grass, cat_deco_rug]
