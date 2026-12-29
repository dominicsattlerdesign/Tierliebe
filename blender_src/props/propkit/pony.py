"""Alles fuer das Pony: Stall und Unterstand, Futter, Traenke, Heuraufe, Spiel und Pflege auf der Weide.

Alles in Metern des Wohnzimmers; das Pony ist etwa 1,2 hoch. Es frisst bei 0,32 und trinkt bei 0,25 ueber dem Boden, am Heu
zupft es zwischen 0,45 und 0,65. Diese Hoehen stehen auch in game/data/items/pony_*.tres (filling, use_from).
"""
import numpy as np
from .kit import *
from .garden import SHOE, _tuft
from .guinea import _hay
from .items import _brush

RED, GOLD, CREAM, TEAL, SKY, PINK, GREEN = "C95F4E", "F2BC4B", "FBF3E6", "5FA8A8", "8FBCE0", "F3A9BE", "86C06B"
WOOD, DARK, LIGHT, STRAW = "C99560", "8E5F38", "E8C795", "EBCB74"


def _straw(size, seed, count, z=.05):
    """Weiches Stroh: flaches Kissen mit losen Halmen obenauf."""
    rng = np.random.default_rng(seed)
    w, d = size
    p = [pillow((w, d, z * 2), mat("plush_straw", STRAW), (0, 0, z * .35), e=(.4, .35), n=(28, 10))]
    for i in range(count):
        x, y, a, ln = rng.uniform(-.44, .44) * w, rng.uniform(-.44, .44) * d, rng.uniform(0, np.pi), rng.uniform(.10, .19)
        c, s = np.cos(a) * ln, np.sin(a) * ln
        p.append(tube([(x - c, y - s, z * 1.15), (x, y, z * 1.55 + rng.uniform(0, .02)), (x + c, y + s, z * 1.12)], .011, mat("plain_halm" + str(i % 3), ("F3DC93", "DDB65A", "E9C66C")[i % 3]), n=4, k=1))
    return p


def _shoe(size, loc, color=GOLD, rot=(0, 0, 0), depth=.04):
    return cut(SHOE * size, depth, mat("ceramic_shoe", color), loc, rot, .01, 2)


def _roof(w, d, h, rise, colors, over=.24):
    """Satteldach aus Schindelreihen, First laengs Y."""
    p, a, ln = [], np.degrees(np.arctan2(rise, w / 2)), np.hypot(rise, w / 2) + over
    for s in (-1, 1):
        for i in range(5):
            t = (i - 2) * ln / 5.2
            mid = (s * (w / 4 + over / 3 - t * np.cos(np.radians(a))), 0, h + rise / 2 - .03 + t * np.sin(np.radians(a)) + .012 * i)
            p.append(box((ln / 4.4, d + .34, .06), mat("wood_shingle" + str(i % 2), colors[i % 2]), mid, .025, (0, s * (a - 4), 0), 2))
    return p + [tube([(0, -d / 2 - .22, h + rise + .05), (0, d / 2 + .22, h + rise + .05)], .07, mat("wood_ridge", CREAM), n=10, k=1)]


def pony_stable():
    """Ponybox: roter Stall mit offener Tuer, Stroh und Laterne. Der Boden liegt auf 0,05."""
    w, d, h = 2.5, 2.2, 1.72
    wall, plank, trim = mat("wood_wall", RED), mat("wood_line", "B5503F"), mat("wood_trim", CREAM)
    p = [box((w, d, .06), mat("wood_floor", "B98A5E"), (0, 0, .02), .015, seg=1)] + _straw((w - .3, d - .3), 3, 60)
    for s in (-1, 1):
        p += [box((.08, d, h), wall, (s * (w / 2 - .04), 0, h / 2), .015, seg=1)] + [box((.02, .03, h - .06), plank, (s * w / 2, y, h / 2), .008, seg=1) for y in np.linspace(-d / 2 + .25, d / 2 - .25, 6)]
        p += [box((.05, .62, .56), trim, (s * w / 2, .05, 1.08), .02, seg=1), box((.06, .50, .44), mat("ceramic_pane", "9CC9DD"), (s * w / 2, .05, 1.08), .02, seg=1), box((.075, .05, .5), trim, (s * w / 2, .05, 1.08), .01, seg=1)]
    dw, dh = .66, 1.36                                                  # halbe Tuerbreite, Hoehe
    front = [(-w / 2, 0), (-dw, 0), (-dw, dh - .14), (-dw + .14, dh), (dw - .14, dh), (dw, dh - .14), (dw, 0), (w / 2, 0), (w / 2, h), (0, h + .72), (-w / 2, h)]
    p += [cut(np.array(front), .08, wall, (0, -d / 2 + .04, 0), bevel=.01, k=1), box((w, .08, h), wall, (0, d / 2 - .04, h / 2), .015, seg=1), cut(np.array([(-w / 2, h - .04), (w / 2, h - .04), (0, h + .72)]), .08, wall, (0, d / 2 - .04, 0), bevel=.01, k=1)]
    p.append(tube([(-dw, -d / 2 - .01, .0), (-dw, -d / 2 - .01, dh - .12), (-dw + .14, -d / 2 - .01, dh + .01), (dw - .14, -d / 2 - .01, dh + .01), (dw, -d / 2 - .01, dh - .12), (dw, -d / 2 - .01, .0)], .05, trim, n=8, k=1))
    for s in (-1, 1):                                                   # die beiden Fluegel stehen weit offen an der Wand
        x = s * (dw + .30)
        p += [box((.50, .05, 1.20), mat("wood_door", LIGHT), (x, -d / 2 - .05, .66), .02, seg=1)] + [box((.46, .03, .07), trim, (x, -d / 2 - .085, z), .012, seg=1) for z in (.14, .66, 1.18)] + [tube([(x - s * .2, -d / 2 - .09, .18), (x + s * .2, -d / 2 - .09, .62)], .024, trim, n=6, k=1), tube([(x - s * .2, -d / 2 - .09, .70), (x + s * .2, -d / 2 - .09, 1.14)], .024, trim, n=6, k=1)]
    p += _roof(w, d, h, .72, ("6E5647", "7E6554"))
    p += [_shoe(.40, (0, -d / 2 - .02, h + .24)), box((.04, .26, .04), mat("wood_hook", DARK), (dw + .08, -d / 2 - .12, 1.52), .01, seg=1), lathe([(.07, 0), (.08, .02), (.075, .15), (.04, .2), (1e-4, .21)], mat("glow_lamp", "FFE0A0"), (dw + .08, -d / 2 - .23, 1.27), n=12, k=1)]
    return p


def pony_shelter():
    """Unterstand: Pultdach auf vier Pfosten, hinten Bretter, darunter Stroh. Der Boden liegt auf 0,05."""
    w, d = 2.5, 1.9
    post, board, trim = mat("wood_post", DARK), mat("wood_board", WOOD), mat("wood_beam", "AC7A4B")
    p = _straw((w - .35, d - .35), 7, 56)
    for s in (-1, 1):
        p += [lathe([(.10, 0), (.085, .1), (.08, 1.86), (1e-4, 1.87)], post, (s * (w / 2 - .12), -d / 2 + .12, 0), n=10, k=1), lathe([(.10, 0), (.085, .1), (.08, 1.42), (1e-4, 1.43)], post, (s * (w / 2 - .12), d / 2 - .12, 0), n=10, k=1)]
        p += [box((.05, d - .24, .17), board, (s * (w / 2 - .12), 0, z), .015, seg=1) for z in (.30, .56)]
        p.append(tube([(s * (w / 2 - .12), -d / 2 - .06, 1.86), (s * (w / 2 - .12), d / 2 + .06, 1.42)], .06, trim, n=8, k=1))
    p += [box((w - .2, .05, .19), mat("wood_board" + str(i % 2), (WOOD, "BC8752")[i % 2]), (0, d / 2 - .12, .15 + i * .215), .015, seg=1) for i in range(6)]
    slope = np.degrees(np.arctan2(.44, d + .12))
    for i in range(6):
        y = -d / 2 - .12 + (i + .5) * (d + .30) / 6
        p.append(box((w + .30, (d + .3) / 5.2, .06), mat("wood_tile" + str(i % 2), ("7FA86A", "91B87A")[i % 2]), (0, y, 1.93 - (y + d / 2 + .06) * .44 / (d + .12)), .025, (-slope - 3, 0, 0), 2))
    p += [box((w + .1, .06, .16), mat("wood_trim", CREAM), (0, -d / 2 - .10, 1.80), .02, seg=2)] + [_shoe(.17, (x, -d / 2 - .14, 1.80), GOLD, depth=.03) for x in (-.7, 0, .7)]
    return p


def pony_strawbed():
    """Strohbett im Holzrahmen, zum Ausruhen in der Sonne; liegt auf 0,06."""
    w, d = 1.9, 1.56
    p = _straw((w - .10, d - .10), 11, 60, .06)
    for s in (-1, 1):
        p += [tube([(-w / 2, s * d / 2, .07), (w / 2, s * d / 2, .07)], .075, mat("wood_log", WOOD), n=9, k=1), tube([(s * w / 2, -d / 2, .07), (s * w / 2, d / 2, .07)], .07, mat("wood_log2", "BC8752"), n=9, k=1)]
        p += [ball(.19, mat("wood_end", LIGHT), (s * w / 2, t * d / 2, .08), n=(10, 7)) for t in (-1, 1)]
    return p + [pillow((1.0, .30, .20), mat("fabric_blanket", TEAL), (0, d / 2 - .22, .17), e=(.6, .4), n=(22, 10))] + [box((.09, .29, .185), mat("fabric_stripe", CREAM), (x, d / 2 - .22, .178), .03, seg=1) for x in (-.28, .28)]


def _tub(r, h, wood, band, n=12):
    """Halbes Fass aus Dauben; innen hohl bis 0,1 unter dem Rand."""
    p = [lathe([(r * .90, 0), (r, h * .5), (r * 1.02, h - .02), (r * .98, h), (r * .88, h - .02), (r * .86, h - .1), (1e-4, h - .1)], mat("wood_tub", wood), n=n * 2, k=1)]
    p += [box((.012, .014, h - .04), mat("wood_gap", DARK), (np.cos(a) * r * .965, np.sin(a) * r * .965, h / 2), .004, (0, 0, np.degrees(a)), 1) for a in np.arange(n) * 2 * np.pi / n]
    return p + [lathe([(r * k + .006, z), (r * k + .014, z + .02), (r * k + .008, z + .04)], mat("metal_band", band), n=n * 2, k=1, ring=True) for z, k in ((.05, .935), (h - .09, 1.01))]


def pony_trough():
    """Futtertrog auf einem Holzkreuz; das Futter liegt auf 0,29."""
    p = [box((.80, .12, .10), mat("wood_foot", DARK), (0, 0, .05), .02, (0, 0, a), 2) for a in (45, -45)]
    p += [lathe([(.17, .09), (.24, .12), (.33, .34), (.34, .37), (.31, .38), (.27, .29), (1e-4, .28)], mat("wood_bowl", WOOD), n=30, k=2), lathe([(.325, .33), (.345, .35), (.335, .375)], mat("wood_rim", LIGHT), n=30, k=1, ring=True)]
    return p + [_shoe(.17, (0, -.315, .22), GOLD, (17, 0, 0), .02)]


def pony_feeder():
    """Roter Futtereimer im Gestell; das Futter liegt auf 0,29."""
    p = [lathe([(.24, .08), (.27, .10), (.33, .33), (.35, .36), (.32, .375), (.28, .29), (1e-4, .28)], mat("ceramic_bucket", RED), n=32, k=2), lathe([(.293, .20), (.302, .22), (.305, .25)], mat("ceramic_line", CREAM), n=32, k=1, ring=True)]
    for a in (45, 135, 225, 315):
        c, s = np.cos(np.radians(a)), np.sin(np.radians(a))
        p += [tube([(c * .38, s * .38, 0), (c * .345, s * .345, .30)], .03, mat("metal_leg", "6E7B86"), n=8, k=1), ball(.075, mat("plain_foot", GOLD), (c * .38, s * .38, .03), n=(8, 6))]
    return p + [lathe([(.352, .27), (.37, .285), (.352, .30)], mat("metal_leg", "6E7B86"), n=32, k=1, ring=True)] + [cut(HEART * .13, .025, mat("ceramic_heart", GOLD), (0, -.285, .145), (14, 0, 0), .008)]


def pony_water():
    """Traenke aus einem halben Fass; das Wasser steht auf 0,25."""
    p = _tub(.40, .32, "B98452", "8C99A3")
    return p + [tube([(.36, .12, .30), (.40, .16, .42), (.36, .14, .50), (.27, .10, .47)], .024, mat("metal_tap", "C9D2D8"), n=8, k=3), ball((.14, .11, .035), mat("leaf_pad", "6FAE5C"), (-.17, .17, .252), n=(10, 5)), ball((.08, .08, .06), mat("leaf_lily", PINK), (-.17, .17, .28), n=(8, 6))]


def pony_fountain():
    """Steintraenke mit Schwengelpumpe; das Wasser steht auf 0,25."""
    p = [lathe([(.40, 0), (.43, .03), (.42, .28), (.40, .315), (.34, .30), (.33, .20), (1e-4, .19)], mat("plain_trough", "CFC6BA"), n=30, k=2)]
    p += [ball((.13, .07, .10), mat("plain_brick" + str(i % 3), ("BDB3A6", "D8D0C4", "C9BDAE")[i % 3]), (np.cos(a) * .425, np.sin(a) * .425, z), (0, 0, np.degrees(a) + 90), n=(8, 5)) for i, (a, z) in enumerate([(q * np.pi / 6 + j * .26, .08 + j * .12) for j in range(2) for q in range(12)])]
    pump = mat("metal_pump", "4F8F7A")
    p += [lathe([(.10, 0), (.075, .05), (.06, .55), (.085, .62), (.085, .72), (.05, .80), (1e-4, .84)], pump, (0, .47, 0), n=16, k=2), tube([(0, .42, .58), (0, .28, .60), (0, .24, .52)], .035, pump, n=8, k=3), tube([(0, .50, .74), (.14, .56, .80), (.30, .60, .62)], .022, mat("metal_handle", GOLD), n=8, k=3), ball(.07, mat("ceramic_knob", RED), (.30, .60, .61), n=(8, 6))]
    return p


def pony_hayrack():
    """Heuraufe mit Dach: Das Heu haengt zwischen 0,3 und 0,8, gefressen wird von vorn."""
    leg, bar = mat("wood_post", DARK), mat("wood_bar", WOOD)
    p = []
    for x in (-.62, .62):
        p += [tube([(x, -.34, 0), (x, .0, .95)], .045, leg, n=8, k=1), tube([(x, .34, 0), (x, 0, .95)], .045, leg, n=8, k=1), tube([(x, 0, .90), (x, 0, 1.18)], .045, leg, n=8, k=1)]
    p += [tube([(-.66, 0, .30), (.66, 0, .30)], .04, bar, n=8, k=1)] + [tube([(-.66, s * .30, .80), (.66, s * .30, .80)], .035, bar, n=8, k=1) for s in (-1, 1)]
    p += [tube([(x, 0, .30), (x, s * .30, .80)], .020, bar, n=6, k=1) for x in np.linspace(-.5, .5, 7) for s in (-1, 1)]
    p += _hay((0, 0, .60), (1.10, .40, .46), 90, 5, .34) + [pillow((1.10, .36, .42), mat("plush_haycore", "D9C06A"), (0, 0, .60), e=(.6, .5), n=(24, 10))]
    for s in (-1, 1):
        p += [box((1.62, .34, .05), mat("wood_shingle" + str(i), (RED, "D9826A")[i]), (0, s * (.15 + i * .24), 1.26 - i * .12), .02, (-s * 27, 0, 0), 1) for i in range(2)]
    return p + [tube([(-.84, 0, 1.33), (.84, 0, 1.33)], .05, mat("wood_ridge", CREAM), n=9, k=1)]


def pony_jump():
    """Kleiner Sprung; die Stange liegt auf 0,30."""
    p = []
    for s in (-1, 1):
        p += [box((.12, .52, .07), mat("wood_foot", DARK), (s * .92, 0, .035), .02, seg=2), box((.09, .09, .86), mat("wood_post", CREAM), (s * .92, 0, .45), .02, seg=2), box((.05, .10, .03), mat("wood_hook", DARK), (s * .86, 0, .262), .01, seg=1), _shoe(.24, (s * .92, -.07, .74), GOLD)]
        p += [box((.05, .035, .62 - i * .12), mat("wood_slat", (TEAL, PINK, GOLD)[i]), (s * (1.0 + i * .075), 0, .36 - i * .05), .015, seg=1) for i in range(3)]
    for z, r, c in ((.30, .042, (RED, CREAM)), (.14, .036, (TEAL, CREAM))):
        p += [tube([(-.88 + i * .22, 0, z), (-.88 + (i + 1) * .22, 0, z)], r, mat("plain_stripe" + c[i % 2], c[i % 2]), n=12, k=1) for i in range(8)]
    return p


def pony_flowerjump():
    """Sprung mit Blumenkaesten; die Stange liegt auf 0,30."""
    p = []
    for s in (-1, 1):
        p += [lathe([(.15, 0), (.18, .04), (.16, .30), (.13, .30), (1e-4, .26)], mat("ceramic_pot", (PINK, SKY)[s > 0]), (s * .98, 0, 0), n=18, k=1), box((.07, .07, .52), mat("wood_post", LIGHT), (s * .88, 0, .27), .02, seg=2)]
        p += [ball((.16, .16, .14), mat("leaf_top" + str(i), c), (s * .98 + np.cos(a) * .08, np.sin(a) * .08, .36 + i * .02), n=(8, 6)) for i, (a, c) in enumerate(((.2, "86C06B"), (2.3, PINK), (4.4, GOLD)))]
    p += [tube([(-.88 + i * .22, 0, .30), (-.88 + (i + 1) * .22, 0, .30)], .042, mat("plain_stripe" + str(i % 2), (CREAM, "86C06B")[i % 2]), n=12, k=1) for i in range(8)]
    p.append(box((1.6, .22, .13), mat("wood_box", WOOD), (0, 0, .07), .02, seg=2))
    for i in range(9):
        x = -.68 + i * .17
        p += [ball((.13, .13, .10), mat("leaf_bush", "7DB566"), (x, 0, .15), n=(7, 5)), ball((.075, .075, .06), mat("leaf_bloom" + str(i % 3), (RED, CREAM, GOLD)[i % 3]), (x + .02, -.05, .185), n=(6, 5))]
    return p


def pony_scratchpost():
    """Buerstenpfosten zum Schubbern."""
    p = [lathe([(.26, 0), (.28, .03), (.26, .07), (1e-4, .08)], mat("wood_foot", DARK), n=22, k=1), lathe([(.10, .05), (.10, 1.12), (1e-4, 1.14)], mat("wood_post", WOOD), n=14, k=1), ball(.27, mat("ceramic_knob", RED), (0, 0, 1.20), n=(14, 9))]
    for z in np.arange(.30, 1.02, .085):
        off = z * 9
        p += [tube([(np.cos(a) * .09, np.sin(a) * .09, z), (np.cos(a) * .215, np.sin(a) * .215, z + .012)], [.024, .013], mat("plush_bristle" + str(int(i) % 2), (GOLD, "E8A93A")[int(i) % 2]), n=5, k=1) for i, a in enumerate(np.arange(14) * 2 * np.pi / 14 + off)]
    return p


def pony_bales():
    """Drei Strohballen mit Decke."""
    p = []
    for k, (x, y, z, r) in enumerate(((-.40, 0, .22, 4), (.42, .04, .22, -6), (.0, .02, .64, 9))):
        p.append(pillow((.80, .56, .43), mat("plush_bale" + str(k), ("E8C66A", "DDB95C", "EFD07C")[k]), (x, y, z), (0, 0, r), e=(.18, .18), n=(28, 12)))
        c, s = np.cos(np.radians(r)), np.sin(np.radians(r))
        p += [box((.018, .575, .445), mat("fabric_twine", RED), (x + c * u, y + s * u, z), .006, (0, 0, r), 1) for u in (-.2, .2)]
        rng = np.random.default_rng(k)
        for i in range(12):
            u, h = rng.uniform(-.36, .36), rng.uniform(-.16, .18)
            p.append(tube([(x + c * u + s * .28, y + s * u - c * .28, z + h), (x + c * u + s * .33, y + s * u - c * .33, z + h + .04)], .008, mat("plain_halm", "F3DC93"), n=4, k=1))
    return p + [box((.50, .62, .03), mat("fabric_rug", TEAL), (.0, .02, .865), .014, (0, 0, 9), 1), _shoe(.24, (.0, -.02, .885), CREAM, (-90, 0, 9), .012)]


def pony_sign():
    """Wegweiser mit Hufeisen, Moehre und Herz."""
    p = [lathe([(.075, 0), (.06, .1), (.055, 1.42), (1e-4, 1.45)], mat("wood_post", DARK), n=11, k=1), ball(.17, mat("ceramic_knob", GOLD), (0, 0, 1.48), n=(11, 8))]
    board = np.array([(-.42, -.12), (.30, -.12), (.46, 0), (.30, .12), (-.42, .12)])
    for z, s, c in ((1.20, 1, LIGHT), (.88, -1, "F0D2A6")):
        p.append(cut(board * [s, 1], .05, mat("wood_board" + str(s), c), (s * .08, -.07, z), bevel=.012, k=1))
    p += [_shoe(.19, (.0, -.105, 1.20), RED, depth=.02), cut(HEART * .16, .02, mat("ceramic_heart", RED), (-.12, -.105, .88), bevel=.006)]
    return p + [q for i in range(5) for q in _tuft((np.cos(i * 1.3) * .13, np.sin(i * 1.3) * .13, 0), .22, i)]


# --- Futter ------------------------------------------------------------------------------------------------------------------

CARROT, LEAF, APPLE = "F0893A", "6FAE5C", "D9483F"


def _carrot(at, ln, r, rot):
    from mathutils import Euler
    m = np.array(Euler(np.radians(rot)).to_matrix())
    p = [lathe([(1e-4, -ln / 2), (r * .5, -ln * .3), (r * .9, ln * .25), (r, ln * .42), (r * .6, ln * .5), (1e-4, ln * .5)], mat("ceramic_carrot", CARROT), at, rot, n=12, k=2)]
    return p + [tube([np.array(at) + m @ np.array([0, 0, ln * .48]), np.array(at) + m @ np.array([dx * ln * .4, dy * ln * .4, ln * .82])], [r * .30, r * .12], mat("leaf_green", LEAF), n=5, k=1) for dx, dy in ((-.4, 0), (.1, .4), (.4, -.1))]


def _apple(at, r, color=APPLE):
    x, y, z = at
    return [lathe([(r * .35, -r * .82), (r * .85, -r * .5), (r, .05 * r), (r * .8, r * .7), (r * .35, r * .86), (1e-4, r * .68)], mat("ceramic_apple" + color, color), at, n=18, k=2), tube([(x, y, z + r * .65), (x + r * .12, y, z + r * 1.15)], r * .08, mat("wood_stem", DARK), n=5, k=1), ball((r * .7, r * .36, r * .10), mat("leaf_green", LEAF), (x + r * .42, y, z + r * 1.05), (0, -20, 10), n=(8, 5))]


def pony_food_oats():
    """Sack mit Haferflocken."""
    p = [pillow((.64, .36, .84), mat("fabric_sack", "E9D3A6"), (0, 0, .42), e=(.35, .45), n=(28, 18)), box((.60, .11, .07), mat("fabric_fold", "D9BC84"), (0, 0, .84), .03), pillow((.46, .10, .46), mat("fabric_label", TEAL), (0, -.15, .42), e=(.5, .6), n=(24, 12)), _shoe(.26, (0, -.215, .43), CREAM)]
    return p + [ball((.09, .06, .04), mat("plush_oat" + str(i % 2), ("E3BC72", "D3A557")[i % 2]), (-.34 + i * .115, -.30 + .05 * np.sin(i * 2.4), .025), (0, 0, i * 50), n=(8, 5)) for i in range(7)]


def pony_food_carrots():
    """Bund Moehren."""
    p = [q for x, y, z, r in ((-.16, 0, .32, 14), (.0, -.05, .33, 0), (.16, .01, .32, -13), (-.07, .08, .31, 6), (.09, .09, .31, -6)) for q in _carrot((x, y, z), .56, .075, (0, r, 0))]
    return p + [lathe([(.17, .50), (.185, .52), (.17, .545)], mat("fabric_band", SKY), n=20, k=1, ring=True, scale=(1, .72, 1))]


def pony_food_apples():
    """Korb voller Aepfel."""
    p = [lathe([(.24, 0), (.27, .02), (.33, .24), (.31, .26), (.28, .2), (1e-4, .18)], mat("wood_basket", WOOD), n=28, k=1)] + [lathe([(.265 + i * .018, .05 + i * .06), (.285 + i * .018, .075 + i * .06), (.27 + i * .018, .10 + i * .06)], mat("wood_weave" + str(i % 2), (LIGHT, DARK)[i % 2]), n=28, k=1, ring=True) for i in range(3)]
    p.append(tube([(-.31, 0, .24), (-.24, 0, .50), (0, 0, .62), (.24, 0, .50), (.31, 0, .24)], .024, mat("wood_handle", DARK), n=8, k=4))
    return p + [q for i, (x, y, z) in enumerate(((-.15, -.10, .28), (.10, -.14, .28), (.17, .07, .28), (-.05, .13, .28), (.02, -.01, .38))) for q in _apple((x, y, z), .115, (APPLE, "E8604F", "F0B84A")[i % 3])]


def pony_treat():
    """Leckerli: kleine Hufeisen und Herzen."""
    return [_shoe(.42, (-.10, 0, .24), "D9A066", (-10, 0, -8), .10), _shoe(.36, (.20, -.12, .18), "C98F55", (-30, 0, 22), .09), cut(HEART * .30, .09, mat("plush_treat", "E8787A"), (.02, -.20, .13), (-46, 0, 0), .03), cut(HEART * .24, .08, mat("plush_treat2", GOLD), (-.26, -.16, .10), (-56, 0, 20), .025)]


def _heap_of(make, spots):
    return [q for i, s in enumerate(spots) for q in make(i, s)]


def pony_fill_oats():
    rng = np.random.default_rng(4)
    p = [lathe([(.255, 0), (.24, .02), (.15, .055), (1e-4, .07)], mat("plush_oats", "DDB367"), n=26, k=2)]
    for i in range(70):
        a, r = i * 2.4, .235 * np.sqrt((i + .5) / 70)
        p.append(ball((.05, .032, .02), mat("plush_oat" + str(i % 3), ("EBCB86", "D3A557", "E3BC72")[i % 3]), (np.cos(a) * r, np.sin(a) * r, .072 * (1 - (r / .29) ** 2) + .006), (rng.uniform(-20, 20), rng.uniform(-20, 20), i * 47), n=(6, 4)))
    return p


def pony_fill_carrots():
    return [lathe([(.25, 0), (.20, .02), (1e-4, .03)], mat("plush_oats", "DDB367"), n=24, k=1)] + _heap_of(lambda i, s: _carrot((s[0], s[1], .05 + .02 * (i % 3)), .30, .042, (90, 0, s[2])), [(-.10, .02, 20), (.03, -.06, 65), (.11, .05, -30), (-.02, .10, 100), (.02, .0, -10)])


def pony_fill_apples():
    return [lathe([(.25, 0), (.20, .02), (1e-4, .03)], mat("plush_oats", "DDB367"), n=24, k=1)] + _heap_of(lambda i, s: _apple((s[0], s[1], .075), .075, (APPLE, "E8604F", "F0B84A")[i % 3]), [(-.13, -.02), (.02, -.13), (.13, .03), (-.02, .12), (.0, -.005)])


def pony_fill_treats():
    return [lathe([(.25, 0), (.20, .02), (1e-4, .03)], mat("plush_oats", "DDB367"), n=24, k=1)] + _heap_of(lambda i, s: [_shoe(.13, (s[0], s[1], .05 + .015 * (i % 2)), ("D9A066", "C98F55", "E8787A")[i % 3], (-80, 0, i * 53), .035)], [(-.12, .04), (.02, -.12), (.12, .06), (-.03, .11), (.02, 0), (-.13, -.08), (.13, -.06)])


# --- Spiel und Pflege --------------------------------------------------------------------------------------------------------

def pony_ball():
    """Grosser Ponyball; Mittelpunkt im Ursprung."""
    r, n = .23, 32
    from .kit import _object
    p = []
    for k, c in enumerate((RED, CREAM, SKY, GOLD, "86C06B", CREAM)):      # sechs Bahnen von Pol zu Pol
        bm = bmesh.new()
        rows = [[bm.verts.new((r * np.sin(t) * np.cos(a), r * np.sin(t) * np.sin(a), r * np.cos(t))) for a in np.linspace(k * np.pi / 3, (k + 1) * np.pi / 3, 6)] for t in np.linspace(.12, np.pi - .12, 18)]
        for a, b in zip(rows, rows[1:]):
            for i in range(5):
                bm.faces.new((a[i], b[i], b[i + 1], a[i + 1]))
        p.append(_object(bm, mat("ceramic_ball" + str(k), c)))
    return p + [ball((.09, .09, .02), mat("ceramic_pole", CREAM), (0, 0, s * r * .985), n=(12, 6)) for s in (-1, 1)]


def pony_brush():
    """Striegel mit Naturborsten."""
    return _brush(mat("wood_brush", WOOD), mat("fabric_strap", TEAL), mat("plush_bristle", "F3E2BE"), [_shoe(.055, (0, .0, .040), GOLD, (-90, 0, 0), .008)])


def pony_shampoo():
    """Ponyshampoo mit Apfelduft."""
    p = [lathe([(.060, 0), (.066, .01), (.066, .13), (.045, .16), (.026, .17), (.026, .185), (1e-4, .186)], mat("ceramic_bottle", "A9D88F"), n=24, k=2), lathe([(.030, .18), (.032, .185), (.030, .215), (1e-4, .217)], mat("plain_cap", RED), n=18, k=1), pillow((.085, .02, .085), mat("ceramic_label", CREAM), (0, -.060, .07), e=(.5, .6), n=(18, 8))]
    return p + [q for q in _apple((0, -.072, .068), .022)]


def pony_lead():
    """Fuehrstrick, aufgerollt, mit Karabiner: Bild fuer den Knopf."""
    p = [tube([(np.cos(a) * (.24 + .012 * np.sin(a * 5)), .03 * np.sin(a * 3 + i), .34 + np.sin(a) * (.24 + .02 * i)) for a in np.linspace(0, 2 * np.pi, 22, False)], .034, mat("fabric_rope" + str(i % 2), (RED, CREAM)[i % 2]), closed=True, n=9, k=2, loc=(0, -.045 * i, 0)) for i in range(4)]
    p += [tube([(-.05, -.18, .12), (-.02, -.20, .02), (.10, -.21, -.04), (.22, -.20, -.02)], .034, mat("fabric_rope0", RED), n=9, k=3), lathe([(.05, 0), (.055, .03), (.05, .09), (1e-4, .09)], mat("metal_clip", GOLD), (.20, -.20, -.02), (0, 70, 0), n=12, k=1)]
    return p + [tube([(.30 + np.cos(a) * .05, -.20, .02 + np.sin(a) * .07) for a in np.linspace(0, 2 * np.pi, 12, False)], .016, mat("metal_clip", GOLD), closed=True, n=7, k=2), lathe([(.30, .0), (.33, .05), (.30, .10)], mat("fabric_tie", TEAL), (0, -.07, .29), (90, 0, 0), n=20, k=1, ring=True, scale=(.16, .55, 1))]


def pony_hoofprint():
    """Leuchtende Hufspur auf dem Weg."""
    return [cut(SHOE * .26, .02, mat("glow_print", "FFD978"), (0, 0, .012), (-90, 0, 180), .006, 2)]


def pony_handle():
    """Schlaufe am Ende des Stricks, die das Kind haelt."""
    return [tube([(np.cos(a) * .065, 0, np.sin(a) * .085) for a in np.linspace(0, 2 * np.pi, 18, False)], .017, mat("fabric_rope0", RED), closed=True, n=8, k=2), lathe([(.024, -.02), (.028, 0), (.024, .03)], mat("metal_clip", GOLD), (0, 0, .095), n=12, k=1, ring=True)]


PONY = [pony_stable, pony_shelter, pony_strawbed, pony_trough, pony_feeder, pony_water, pony_fountain, pony_hayrack, pony_jump, pony_flowerjump, pony_scratchpost, pony_bales, pony_sign]
ITEMS = [pony_food_oats, pony_food_carrots, pony_food_apples, pony_treat, pony_fill_oats, pony_fill_carrots, pony_fill_apples, pony_fill_treats, pony_ball, pony_brush, pony_shampoo, pony_lead, pony_hoofprint, pony_handle]
