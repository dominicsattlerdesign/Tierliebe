"""Sitz- und Kletterplaetze fuer den Papagei draussen im Zimmer, in Metern des Wohnzimmers.

Dort ist er .32 hoch und mit offenen Fluegeln .38 breit. Stangen laufen laengs X. Die Sitzplaetze (Oberkante) stehen als
perches in game/data/items; zwischen zweien uebereinander muss mindestens .45 Luft sein. An der Wand Haengendes hat seine
Rueckseite bei +Y, Haengendes ist fuer den Boden darunter gebaut.
"""
import numpy as np
from .aviary import BARK, BLUE, CORAL, CREAM, DARK, GOLD, GREEN, LIGHT, PINK, RED, ROPE, TEAL, WOOD, YELLOW, _leaf
from .kit import *

LEAVES = ("7DB35A", "93C46C", "6FA04A")
R = .021                                                                # halbe Dicke einer Sitzstange


def _bar(x, y, z, length, material, cap, r=R):
    """Stange laengs X, Oberkante auf z."""
    a, b = (x - length / 2, y, z - r), (x + length / 2, y, z - r)
    return [tube([a, (x, y, z - r), b], r, material, n=14, k=2)] + [ball(r * 2.8, cap, q, n=(16, 10)) for q in (a, b)]


def _twig(points, radius, seed, color=BARK, k=7):
    """Knorriger Ast; die Knubbel wachsen mit der Dicke."""
    ob = tube(points, radius, mat("wood_bark", color), n=14, k=k)
    rng = np.random.default_rng(seed)
    w, ph = rng.uniform(16, 34, (3, 3)), rng.uniform(0, 6, 3)
    size = float(np.mean(radius)) * .10
    for v in ob.data.vertices:
        v.co += v.normal * size * float(np.sum(np.sin(w @ np.array(v.co) + ph)))
    return ob


def _bunch(at, size, seed, n=5, k=2):
    """Ein Buschel Blaetter an einer Astspitze."""
    rng = np.random.default_rng(seed)
    return [_leaf(at, size * rng.uniform(.8, 1.1), i * 360 / n + rng.uniform(-20, 20), rng.uniform(35, 75), LEAVES[i % 3], k=k) for i in range(n)]


def _foot(r, h, material, y=0.):
    return lathe([(r, 0), (r * 1.02, h * .4), (r * .92, h * .9), (r * .3, h), (0, h)], material, (0, y, 0), n=40)


def bird_tree():
    """Vogelbaum im Kuebel: fuenf Sitzaeste auf .75, 1.02, 1.32, 1.58 und 1.90."""
    p = [lathe([(.25, 0), (.27, .02), (.33, .24), (.355, .26), (.355, .31), (.31, .31), (.30, .27), (0, .27)], mat("ceramic_pot", "F3EBDD"), n=44),
         lathe([(.295, .10), (.309, .13), (.322, .17), (.318, .185)], mat("ceramic_band", TEAL), n=44, k=2), lathe([(.30, .27), (.2, .29), (0, .30)], mat("plain_soil", "8A6B4E"), n=30)]
    y = .15
    p.append(_twig([(0, .04, .25), (.03, .09, .55), (-.03, y, .95), (.03, y, 1.35), (0, y * .7, 1.68), (0, .02, 1.86)], [.072, .060, .052, .046, .036, .026], 1))
    for i, (s, z, out) in enumerate(((-1, .75, .62), (1, 1.02, .64), (-1, 1.32, .60), (1, 1.58, .56))):
        q = z - R
        p.append(_twig([(0, .10, z - .16), (s * .12, .05, z - .06), (s * .24, .006, q), (s * .42, .006, q), (s * .54, .01, z + .01), (s * out, .02, z + .08)], [.036, .030, R, R, .018, .011], 3 + i))
        p += _bunch((s * out, .02, z + .07), .19, i, 6) + _bunch((s * (out - .05), .05, z + .05), .15, 60 + i, 4, 1) + _bunch((s * .14, .12, z - .04), .17, 20 + i, 5, 1)
    p.append(_twig([(-.27, .02, 1.96), (-.16, .006, 1.90 - R), (0, .006, 1.90 - R), (.16, .006, 1.90 - R), (.28, .02, 1.95)], [.012, R, R, R, .012], 9))
    p += _bunch((-.27, .02, 1.95), .19, 31, 6) + _bunch((.28, .02, 1.94), .19, 32, 6) + _bunch((0, .10, 1.72), .22, 33, 7, 1) + _bunch((-.10, .15, 1.45), .18, 34, 5, 1) + _bunch((.08, .17, 1.18), .18, 35, 5, 1)
    for a in np.arange(9) * 2 * np.pi / 9:                              # Moos und Steinchen
        p.append(ball((.10, .10, .05), mat("plush_moss", LEAVES[int(a * 3) % 3]), (np.cos(a) * .22, np.sin(a) * .22, .285), n=(12, 7)))
    p += [_string((.40, .006, 1.0), (.40, .006, .90)), ball(.05, mat("wood_c" + RED, RED), (.40, .006, .885), n=(14, 9)), cut(HEART * .09, .022, mat("ceramic_h", CORAL), (.40, .006, .81), bevel=.007)]
    return p


def _string(a, b, r=.008):
    return tube([a, b], r, mat("fabric_rope", ROPE), n=8, k=1)


def branch_small():
    """Kleiner Sitzast auf .62."""
    p = [_foot(.21, .05, mat("wood_foot", "C99A66")), _twig([(0, .02, .03), (.02, .03, .25), (-.02, .02, .45), (0, .006, .61)], [.044, .036, .032, .026], 1), _twig([(-.30, .02, .73), (-.19, .006, .63 - R), (0, .006, .62 - R), (.18, .006, .62 - R), (.29, .01, .70)], [.012, R, R, R, .012], 2)]
    return p + _bunch((-.30, .02, .72), .13, 1, 4) + _bunch((.29, .01, .69), .12, 2, 3)


def branch_medium():
    """Sitzast auf 1.05 mit Beerenzweig."""
    p = [_foot(.25, .055, mat("wood_foot", "B98A5C")), _twig([(0, .03, .03), (-.05, .05, .35), (.04, .04, .70), (0, .006, 1.03)], [.052, .042, .036, .027], 4), _twig([(-.40, .03, 1.20), (-.26, .006, 1.06 - R), (0, .006, 1.05 - R), (.25, .006, 1.05 - R), (.40, .02, 1.13)], [.012, R, R + .003, R, .012], 5),
         _twig([(-.03, .05, .45), (-.16, .03, .56), (-.24, 0, .68)], [.024, .018, .010], 6)]
    p += _bunch((-.40, .03, 1.18), .16, 3) + _bunch((.40, .02, 1.12), .15, 4, 4) + _bunch((-.24, 0, .67), .13, 5, 4)
    return p + [ball(.04, mat("ceramic_berry", RED), (-.24 + dx, -.03 + dy, .64 + dz), n=(12, 8)) for dx, dy, dz in ((0, -.02, 0), (.035, .0, -.02), (-.03, .01, -.025))]


def branch_large():
    """Grosser Sitzast: .95 links, 1.52 rechts oben."""
    p = [_foot(.30, .06, mat("wood_foot", "A97B4E")), _twig([(0, .04, .03), (.05, .10, .40), (-.04, .13, .85), (.05, .10, 1.25), (.10, .03, 1.50)], [.064, .052, .046, .036, .026], 7),
         _twig([(-.02, .11, .74), (-.14, .05, .86), (-.28, .006, .95 - R), (-.46, .006, .95 - R), (-.62, .02, 1.05)], [.034, .028, R, R, .012], 8), _twig([(-.10, .02, 1.62), (.0, .006, 1.53 - R), (.18, .006, 1.52 - R), (.38, .006, 1.52 - R), (.54, .02, 1.62)], [.012, R, R + .002, R, .012], 9)]
    return p + _bunch((-.62, .02, 1.04), .17, 6) + _bunch((.54, .02, 1.60), .17, 7) + _bunch((-.10, .02, 1.61), .14, 8, 4) + _bunch((.03, .11, .42), .13, 9, 3)


# --- An der Wand (Rueckseite +Y) -------------------------------------------------------------------------------------

def wall_perch():
    """Sitzstange auf 1.75, .24 vor der Wand."""
    d, z = mat("wood_plate", WOOD), 1.75
    p = [box((.62, .035, .17), d, (0, .215, z - .02), .016), cut(HEART * .13, .03, mat("ceramic_heart", CORAL), (0, .19, z - .01), bevel=.009)] + _bar(0, 0, z, .62, mat("wood_bar", LIGHT), mat("ceramic_cap", TEAL))
    for s in (-1, 1):                                                   # gebogene Halter
        p.append(tube([(s * .24, .21, z - .08), (s * .24, .12, z - .10), (s * .24, .03, z - .06), (s * .24, 0, z - .03)], .013, d, n=10, k=4))
    return p


def wall_branch():
    """Wandast mit zwei Sitzplaetzen auf 1.60 und 1.92."""
    p = [box((.30, .035, .20), mat("wood_plate", "C99A66"), (0, .235, 1.64), .016)]
    p.append(_twig([(0, .23, 1.62), (-.06, .14, 1.58), (-.18, .02, 1.60 - R), (-.42, .006, 1.60 - R), (-.62, .03, 1.70)], [.040, .034, R + .003, R, .012], 11))
    p.append(_twig([(.02, .23, 1.66), (.08, .13, 1.76), (.18, .02, 1.91 - R), (.42, .006, 1.92 - R), (.62, .03, 2.02)], [.036, .030, R + .002, R, .012], 12))
    return p + _bunch((-.62, .03, 1.69), .16, 11) + _bunch((.62, .03, 2.0), .16, 12) + _bunch((0, .16, 1.60), .13, 13, 4)


def wall_step():
    """Kleine Plattform an der Wand, Oberseite auf 1.45."""
    t, z = mat("wood_board", LIGHT), 1.45
    p = [box((.60, .40, .035), t, (0, .02, z - .0175), .015), box((.48, .28, .012), mat("plush_mat", "BFDCC6"), (0, .01, z + .001), .005), box((.52, .03, .15), mat("wood_plate", WOOD), (0, .205, z - .09), .013)]
    for s in (-1, 1):
        p.append(tube([(s * .19, .20, z - .15), (s * .19, .06, z - .11), (s * .19, -.08, z - .03)], .014, mat("wood_plate", WOOD), n=10, k=4))
        p.append(ball(.05, mat("ceramic_cap", CORAL if s < 0 else YELLOW), (s * .275, -.155, z + .012), n=(14, 9)))
    return p


# --- An der Decke ----------------------------------------------------------------------------------------------------

def _hook(x, z):
    return [tube([(x + np.cos(a) * .022, 0, z + np.sin(a) * .022) for a in np.arange(12) * np.pi / 6], .006, mat("metal_hook", GOLD), closed=True, n=8, k=1)]


def hang_perch():
    """Haengende Sitzstange auf 2.00."""
    p = _bar(0, .006, 2.0, .80, mat("wood_bar", LIGHT), mat("ceramic_cap", YELLOW))
    for s in (-1, 1):
        p += [_string((s * .34, .006, 1.985), (s * .34, 0, 2.60))] + _hook(s * .34, 2.625)
        p += [ball(.062 - .008 * i, mat("wood_c" + c, c), (s * .34, .005, 2.055 + i * .055), n=(14, 9)) for i, c in enumerate((TEAL, CORAL, YELLOW))]
    return p


def room_swing():
    """Ringschaukel; Sitz auf 1.72."""
    r, z = .30, 1.72 - R + .27
    pts = [(np.cos(a) * r, .006, z + np.sin(a) * r) for a in np.arange(24) * np.pi / 12]
    p = [tube(pts, .017, mat("wood_ring", WOOD), closed=True, n=12, k=2)] + _bar(0, .006, 1.72, .40, mat("wood_bar", LIGHT), mat("ceramic_cap", CORAL))
    for i, a in enumerate(np.radians((40, 65, 115, 140))):              # bunte Perlen auf dem Ring
        c = (BLUE, YELLOW, GREEN, RED)[i]
        p.append(ball(.066, mat("wood_c" + c, c), (np.cos(a) * r, .006, z + np.sin(a) * r), n=(14, 9)))
    for s in (-1, 1):
        p += _bunch((s * .21, .006, z + .215), .11, 40 + s, 3)
    return p + [_string((0, .006, z + r), (0, 0, z + r + .16))] + _hook(0, z + r + .185)


def room_rope():
    """Langes Kletterseil mit Knoten; Sitzplaetze auf 2.02, 1.96 und 2.02."""
    q = smooth([(-.95, .006, 2.62), (-.80, .006, 2.24), (-.50, .006, 2.0), (0, .006, 1.935), (.50, .006, 2.0), (.80, .006, 2.24), (.95, .006, 2.62)], 16)
    out = []
    for k in range(3):
        a = np.linspace(0, 44, len(q)) + k * 2.1
        out.append(tube(q + np.stack([0 * a, np.cos(a) * .013, np.sin(a) * .013], 1), .0155, mat("fabric_s%d" % k, ("E9CFA0", "EE9A80", "8CC4C0")[k]), n=8, k=1))
    out += [ball((.075, .075, .068), mat("fabric_knot", "D9B47C"), q[i], n=(16, 10)) for i in (14, 40, len(q) - 41, len(q) - 15)]
    for s in (-1, 1):
        out += [ball(.075, mat("wood_c" + BLUE, BLUE), (s * .95, .006, 2.645), n=(16, 10))] + _hook(s * .95, 2.70)
    return out


# --- Zum Stehen und Spielen ------------------------------------------------------------------------------------------

def bird_platform():
    """Zwei runde Plattformen auf .62 (links) und 1.15 (rechts), dazu eine Leiter."""
    d, t = mat("wood_mast", WOOD), mat("wood_board", LIGHT)
    p = [_foot(.30, .055, d, .08), tube([(0, .13, .04), (0, .13, 1.30)], [.034, .030], d, n=16, k=2), ball(.09, mat("ceramic_top", YELLOW), (0, .13, 1.33), n=(18, 12))]
    for x, z, c in ((-.22, .62, "F7D9CF"), (.22, 1.15, "BFDCC6")):
        p += [lathe([(.215, -.035), (.23, -.02), (.23, .006), (.215, .012), (.20, 0), (0, 0)], t, (x, 0, z), n=40, k=2), lathe([(.18, 0), (.17, .008), (0, .010)], mat("plush_mat", c), (x, 0, z - .004), n=36, k=2)]
        p.append(tube([(0, .13, z - .12), (x * .5, .08, z - .07), (x, .02, z - .035)], .018, d, n=10, k=4))
    a, b = np.array((-.10, -.10, .63)), np.array((.10, -.14, 1.13))     # Leiter von unten nach oben
    for s in (-1, 1):
        p.append(tube([a + (0, s * .055, 0), b + (0, s * .055, 0)], .010, t, n=8, k=1))
    for i in range(6):
        q, c = a + (b - a) * (i + .7) / 6.4, (RED, YELLOW, BLUE, GREEN, CORAL, TEAL)[i]
        p.append(tube([q + (0, -.06, 0), q + (0, .06, 0)], .009, mat("wood_c" + c, c), n=8, k=1))
    return p


def bird_playground():
    """Spieltisch mit Reling, Bogen, Leiter, Ringen und Gloeckchen. Sitze: 1.00, 1.32, 1.00 und die Tischplatte .56."""
    d, t = mat("wood_mast", WOOD), mat("wood_board", LIGHT)
    p = [box((1.30, .74, .05), t, (0, 0, .525), .022), box((1.18, .62, .012), mat("plain_sand", "EBD6AC"), (0, 0, .553), .005)]
    for s in (-1, 1):
        p += [box((1.30, .035, .07), mat("wood_rail", TEAL), (0, s * .36, .565), .014), box((.035, .74, .07), mat("wood_rail", TEAL), (s * .64, 0, .565), .014)]
        p += [tube([(s * .55, q * .28, .51), (s * .60, q * .31, 0)], [.036, .028], d, n=14, k=2) for q in (-1, 1)]
        p.append(tube([(s * .50, .20, .54), (s * .50, .20, 1.04)], .022, d, n=12, k=1))
        p += _bar(s * .42, .006, 1.0, .36, t, mat("ceramic_cap", CORAL if s < 0 else YELLOW)) + [tube([(s * .50, .20, 1.0 - R), (s * .50, .01, 1.0 - R)], .015, d, n=10, k=1)]
    p += [tube([(-.17, .20, .54), (-.17, .20, 1.24), (-.13, .20, 1.31), (.13, .20, 1.31), (.17, .20, 1.24), (.17, .20, .54)], .020, mat("wood_c" + CORAL, CORAL), n=12, k=4)]
    p += _bar(0, .006, 1.32, .44, t, mat("ceramic_cap", TEAL)) + [tube([(0, .20, 1.32 - R), (0, .01, 1.32 - R)], .015, d, n=10, k=1)]
    p += [_string((0, .20, 1.30), (0, .20, 1.10)), lathe([(.052, 0), (.055, .005), (.046, .03), (.034, .055), (0, .068)], mat("metal_gold", GOLD), (0, .20, 1.03), n=28), ball(.026, mat("metal_clap", "D9A23A"), (0, .20, 1.028), n=(10, 7))]
    for i, c in enumerate((RED, YELLOW, BLUE)):                         # Ringe an der Stange links
        p.append(tube([(-.42 + (i - 1) * .055 + np.sin(a) * .004, .006 + np.cos(a) * .035, .935 + np.sin(a) * .035) for a in np.arange(12) * np.pi / 6], .007, mat("ceramic_r" + c, c), closed=True, n=8, k=1))
    a, b = np.array((.62, -.12, .58)), np.array((.62, -.02, .98))       # Leiterchen rechts
    for s in (-1, 1):
        p.append(tube([a + (s * .05, 0, 0), b + (s * .05, 0, 0)], .009, t, n=8, k=1))
    p += [tube([a + (b - a) * k / 5 + (-.05, 0, 0), a + (b - a) * k / 5 + (.05, 0, 0)], .008, mat("wood_c" + c, c), n=8, k=1) for k, c in ((1, RED), (2, YELLOW), (3, GREEN), (4, BLUE))]
    p += [ball(.085, mat("ceramic_b" + RED, RED), (-.36, .20, .60), n=(18, 12)), ball(.07, mat("ceramic_b" + BLUE, BLUE), (-.27, .24, .592), n=(16, 10)), cut(STAR * .13, .035, mat("ceramic_star", YELLOW), (.34, .24, .60), (-18, 0, 12), bevel=.011)]
    return p + _bunch((-.55, .27, .56), .13, 50, 4)


def free_flight():
    """Symbol: ein Papageienfluegel im Schwung."""
    p = []
    for i, (l, a, c) in enumerate(((.205, 66, BLUE), (.215, 51, BLUE), (.21, 37, TEAL), (.195, 23, GREEN), (.17, 9, YELLOW), (.14, -6, YELLOW))):
        r = np.radians(a)
        f = np.array([(0, -.5), (.22, -.25), (.30, .1), (.20, .4), (0, .5), (-.20, .4), (-.30, .1), (-.22, -.25)]) * (l * .46, l)
        p.append(cut(f, .024, mat("ceramic_f" + c, c), (-.06 + np.cos(r) * l * .5, .006 * i, .06 + np.sin(r) * l * .5), (0, 90 - a, 0), bevel=.009))
    for i, (l, a) in enumerate(((.13, 62), (.13, 34), (.115, 6))):      # kurze Deckfedern
        r = np.radians(a)
        p.append(ball((l, .035, .075), mat("ceramic_wing", RED), (-.06 + np.cos(r) * l * .45, -.022, .06 + np.sin(r) * l * .45), (0, -a, 0), (20, 12)))
    return p + [ball((.10, .05, .10), mat("ceramic_wing", RED), (-.06, -.022, .06), n=(20, 12))]


ROOM = [bird_tree, branch_small, branch_medium, branch_large, wall_perch, wall_branch, wall_step, hang_perch, room_swing, room_rope, bird_platform, bird_playground]
SYMBOLS = [free_flight]
