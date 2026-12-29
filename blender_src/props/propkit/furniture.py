"""Moebel und Raumteile. Ursprung = Bodenmitte, Rueckseite nach +Y (in Godot -Z)."""
import numpy as np

from .kit import HEART, ball, box, cut, lathe, mat, paw, pillow, tube

WOOD, DARK, CREAM = "C99260", "9A6840", "F6EBDA"


def _legs(w, d, h, color=DARK, r=.05, inset=.12):
    return [lathe([(r * .7, 0), (r * .8, .01), (r, h * .8), (r * 1.05, h)], mat("wood_leg", color), (sx * (w / 2 - inset), sy * (d / 2 - inset), 0), n=20, k=2) for sx in (-1, 1) for sy in (-1, 1)]


def _couch(w, seats, c1, c2, cushions):
    m, s = mat("fabric_sofa", c1), mat("fabric_seat", c2)
    parts = _legs(w, 1.35, .16) + [box((w - .1, 1.3, .30), m, (0, 0, .30), .11), pillow((w - .16, .46, 1.12), m, (0, .47, .88), (-7, 0, 0), (.32, .22))]
    for sx in (-1, 1):
        parts += [pillow((.42, 1.34, .74), m, (sx * (w / 2 - .2), -.01, .60), e=(.42, .3)), ball((.10, .05, .10), mat("fabric_button", c2), (sx * (w / 2 - .2), -.665, .72), n=(14, 8))]
    sw = (w - .84) / seats
    for i in range(seats):
        x = (i - (seats - 1) / 2) * sw
        parts += [pillow((sw * .99, 1.02, .30), s, (x, -.12, .57), e=(.42, .28)), pillow((sw * .96, .30, .66), s, (x, .27, .98), (-10, 0, 0), (.5, .4))]
    for x, y, z, rot, c, k in cushions:
        parts.append(pillow((k, .20, k), mat("plush_cushion", c), (x, y, z), rot, (.75, .45)))
    return parts


def sofa():
    w = 3.7
    parts = _couch(w, 3, "6FA3A6", "82B5B6", [(-1.18, -.02, .93, (-16, 8, -14), "F2B661", .52), (1.16, -.04, .93, (-16, -10, 14), "EC8C78", .52), (.80, -.12, .87, (-20, 14, 4), "F6EBDA", .42)])
    # Decke ueber der Armlehne
    m = mat("plush_blanket", "F6E3C8")
    return parts + [tube([(w / 2 - .43, -.25, .62), (w / 2 - .40, -.25, .92), (w / 2 - .2, -.25, 1.005), (w / 2 + .02, -.25, .92), (w / 2 + .045, -.25, .5)], .035, m, flat=8.0, n=20)]


def armchair():
    return _couch(1.75, 1, "E39A7E", "EDB195", [(.12, -.06, .90, (-16, 8, 6), "F6EBDA", .46)])


def _rug(r, colors, fringe=None, sx=1., sy=1.):
    parts, z = [], .0
    for i, (k, c) in enumerate(colors):
        parts.append(lathe([(r * k * .99, 0), (r * k, .012 + .004 * i), (r * k * .985, .026 + .004 * i), (r * k * .93, .031 + .004 * i), (1e-4, .032 + .004 * i)], mat("plush_rug", c), n=72, k=2, scale=(sx, sy, 1)))
    return parts


def rug_round():
    p = _rug(1.45, [(1, "EFC9A8"), (.86, "F8EEDD"), (.62, "F2B9A0"), (.50, "F8EEDD")])
    m = mat("plush_rugpaw", "E79A80")
    q = [ball((.38, .30, .02), m, (0, -.07, .046), n=(20, 8))] + [ball((.15, .19, .02), m, (x, y, .046), n=(16, 8)) for x, y in ((-.25, .12), (-.09, .24), (.09, .24), (.25, .12))]
    dots = [ball((.09, .09, .018), mat("plush_rugdot", "8FBDBD"), (1.07 * np.cos(a), 1.07 * np.sin(a), .040), n=(12, 6)) for a in np.arange(18) * np.pi / 9]
    return p + q + dots


def rug_long():
    parts = [box((2.8, 1.7, .03), mat("plush_rug", "8FB9BA"), (0, 0, .015), .014), box((2.5, 1.4, .03), mat("plush_rug", "F8EEDD"), (0, 0, .019), .014)]
    for i, x in enumerate(np.linspace(-1.0, 1.0, 5)):
        parts.append(cut(HEART * .26, .014, mat("plush_rugheart", ["EC8C78", "F2B661"][i % 2]), (x, .0, .036), (-90, 0, 0), .006))
    return parts + [tube([(s * 1.4, y, .015), (s * 1.5, y + .01, .008)], [.016, .012], mat("fabric_fringe", "F8EEDD"), n=8, k=2) for s in (-1, 1) for y in np.linspace(-.78, .78, 21)]


def dresser():
    """Kommode mit drei Reihen Schubladen."""
    w, d, h = 1.9, .78, 1.25
    m, f, k = mat("wood_body", WOOD), mat("wood_front", "E8C79C"), mat("ceramic_knob", "EC8C78")
    parts = _legs(w, d, .17) + [box((w, d, h - .2), m, (0, 0, .17 + (h - .2) / 2), .07), box((w + .1, d + .08, .08), m, (0, -.01, h), .035)]
    for r in range(3):
        for c in range(2):
            x, z = (c - .5) * .88, .36 + r * .315
            parts += [box((.82, .06, .27), f, (x, -d / 2 - .005, z), .028), ball((.075, .065, .075), k, (x, -d / 2 - .06, z), n=(16, 10))]
    return parts


def shelf():
    """Offenes Regal mit Buechern und Krimskrams."""
    w, d, h = 1.5, .5, 2.1
    m = mat("wood_body", WOOD)
    parts = [box((.09, d, h), m, (s * (w / 2 - .045), 0, h / 2), .035) for s in (-1, 1)] + [box((w - .06, d - .03, .07), m, (0, 0, z), .025) for z in (.10, .74, 1.38, 2.04)] + [box((w - .08, .04, h - .15), mat("wood_back", "E8C79C"), (0, d / 2 - .04, h / 2), .01)]
    rng, cols, z = np.random.default_rng(2), ["EC8C78", "6FA3A6", "F2B661", "8E79C4", "8DBB8A", CREAM], .775
    for shelf_z, x0, x1 in ((.775, -.62, .22), (1.415, -.1, .62), (.135, -.62, .62)):
        x = x0
        while x < x1:
            b, hh = rng.uniform(.06, .11), rng.uniform(.34, .47)
            parts.append(box((b, .30, hh), mat("fabric_book", cols[rng.integers(6)]), (x + b / 2, -.02, shelf_z + hh / 2), .016, (0, 0, 0), 2))
            x += b + .006
    return parts + _pot(.13, .17, "EC8C78", (.45, -.02, .775), 7, .16) + [ball((.20, .16, .20), mat("ceramic_vase", "8FB9BA"), (-.42, -.02, 1.51)), lathe([(.05, 0), (.045, .06), (.06, .1)], mat("ceramic_vase", "8FB9BA"), (-.42, -.02, 1.58), n=20)]


def _pot(r, h, color, loc, leaves, size):
    loc = np.array(loc, float)
    parts = [lathe([(r * .68, 0), (r * .76, .01), (r, h * .85), (r * 1.06, h * .92), (r * 1.04, h), (r * .92, h), (r * .88, h * .9), (1e-4, h * .88)], mat("ceramic_pot", color), loc, n=32)]
    for i in range(leaves):
        a = i * 2.39996
        lean = 18 + 42 * (i / max(leaves - 1, 1))
        d = np.array([np.cos(a) * np.sin(np.radians(lean)), np.sin(a) * np.sin(np.radians(lean)), np.cos(np.radians(lean))])
        base = loc + [0, 0, h * .85]
        ln = size * (1 + .25 * np.sin(i * 1.7))
        parts += [tube([base, base + d * ln * .55 + [0, 0, .04 * ln], base + d * ln], [.012, .010, .006], mat("plain_stem", "7FA86B"), n=8, k=3),
                  pillow((ln * .5, ln * .95, ln * .09), mat("fabric_leaf", ["7DB07A", "93C188", "6A9F70"][i % 3]), base + d * ln * 1.25, (90 - lean, 0, np.degrees(a) - 90), (.8, .9), (18, 8))]
    return parts


def plant():
    return _pot(.27, .40, "F1D9BC", (0, 0, 0), 11, .62)


def lamp():
    s = lathe([(.20, 0), (.215, .012), (.19, .035), (.03, .05)], mat("wood_leg", DARK), n=32)
    shade = lathe([(.36, 1.55), (.375, 1.56), (.25, 2.05), (.235, 2.06), (.24, 2.04), (.355, 1.57)], mat("fabric_shade", "FBE7C2"), n=40, k=2)
    return [s, tube([(0, 0, .04), (0, 0, .8), (0, 0, 1.7)], .022, mat("wood_leg", DARK)), shade, ball(.17, mat("plain_bulb", "FFF3D0"), (0, 0, 1.74), n=(16, 12)), tube([(.1, 0, 1.55), (.1, 0, 1.38)], .004, mat("plain_cord", CREAM), n=6, k=2), ball(.035, mat("plain_cordball", "EC8C78"), (.1, 0, 1.37), n=(10, 8))]


def table():
    return _legs(1.3, .9, .44, inset=.2, r=.055) + [pillow((1.4, .95, .10), mat("wood_body", WOOD), (0, 0, .47), e=(.35, .7), n=(48, 12))] + _pot(.09, .12, "8FB9BA", (.32, .1, .515), 6, .12) + [box((.34, .25, .045), mat("fabric_book", "EC8C78"), (-.22, .02, .54), .015, (0, 0, 14)), box((.30, .22, .04), mat("fabric_book", CREAM), (-.21, .03, .583), .014, (0, 0, 2))]


def _petbed(outer, inner, r=.86, h=.30):
    """Rundes Koerbchen; vorn niedrig, damit der Fuchs bequem hineinkommt."""
    parts = [lathe([(r * .92, 0), (r * .98, .02), (r * .93, .07), (1e-4, .075)], mat("plush_bedbase", inner), n=48)]
    a = np.linspace(0, 2 * np.pi, 24, False)
    dip = .5 + .5 * np.cos(a + np.pi / 2)                              # 1 vorn (-Y)
    parts.append(tube(np.c_[np.cos(a) * r * .88, np.sin(a) * r * .88, .08 + .11 * (1 - dip ** 2)], np.append(.085 + .05 * (1 - dip ** 2), .085 + .05 * (1 - dip[0] ** 2)), mat("plush_bedrim", outer), True, n=16, k=4))
    return parts


def bed_basic():
    p = _petbed("E8B48E", "FBF2E4")
    return p + [paw(.42, mat("plush_bedpaw", "F0CDB4"), (0, 0, .078), (-90, 0, 0), .012)]


def bed_premium():
    p = _petbed("8E79C4", "F6E9F4", .92)
    p += [pillow((.62, .36, .17), mat("plush_cushion", "F2B661"), (0, .50, .20), (-18, 0, 0), (.6, .45))]
    return p + [cut(HEART * .2, .03, mat("metal_gold", "F2BC4B"), (0, -.905, .10), bevel=.008)] + [ball(.045, mat("metal_gold", "F2BC4B"), (np.sin(q) * .945, -np.cos(q) * .945, .15 + .05 * (1 - np.cos(q)) / 2), n=(10, 8)) for q in np.radians([-60, -30, 30, 60])]


def food_mat():
    m = mat("fabric_mat", "8FB9BA")
    return [box((1.35, .78, .022), m, (0, 0, .011), .010), box((1.22, .65, .02), mat("fabric_mat2", "BBD8D6"), (0, 0, .0165), .008)] + paw(.13, mat("fabric_matpaw", CREAM), (0, -.2, .028), (-90, 0, 0), .006)


# --- Feste Raumteile -----------------------------------------------------------------------------------------

def window():
    """Fenster mit Rahmen, Sprossen, Fensterbank und Vorhaengen; Mitte der Oeffnung im Ursprung, Wand bei Y = 0."""
    w, h, m = 2.3, 1.75, mat("wood_window", "FBF3E6")
    p = [box((w + .28, .16, .14), m, (0, -.04, h / 2 + .07), .04), box((w + .40, .34, .10), m, (0, -.12, -h / 2 - .05), .04)] + [box((.14, .16, h + .1), m, (s * (w / 2 + .07), -.04, 0), .04) for s in (-1, 1)]
    p += [box((.07, .09, h), m, (0, -.02, 0), .02), box((w, .09, .07), m, (0, -.02, .1), .02)]
    c = mat("fabric_curtain", "F3B79B")
    p += [tube([(-w / 2 - .55, -.2, h / 2 + .3), (w / 2 + .55, -.2, h / 2 + .3)], .028, mat("wood_leg", DARK), k=2)] + [ball(.09, mat("wood_leg", DARK), (s * (w / 2 + .58), -.2, h / 2 + .3), n=(14, 10)) for s in (-1, 1)]
    for s in (-1, 1):
        for i in range(6):
            x = s * (w / 2 + .50 - i * .085)
            tie = s * (w / 2 + .42 - i * .03)
            p.append(tube([(x, -.2, h / 2 + .30), (x, -.21, h / 2 - .1), (tie, -.21, -.15), (x + s * .02, -.21, -h / 2 - .1), (x + s * .03, -.21, -h / 2 - .55)], [.055, .06, .042, .06, .07], c, n=10, k=4))
        p.append(tube([(s * (w / 2 + .5), -.23, -.17), (s * (w / 2 + .35), -.29, -.15), (s * (w / 2 + .22), -.23, -.17)], .022, mat("fabric_tie", "F2B661")))
    return p + _pot(.13, .17, "8FB9BA", (.62, -.14, -h / 2), 7, .17) + _pot(.10, .13, "EC8C78", (-.7, -.14, -h / 2), 6, .13)


def picture():
    """Gerahmtes Pfotenbild."""
    return [box((.86, .06, .86), mat("wood_body", WOOD), (0, -.03, 0), .03), box((.70, .03, .70), mat("plain_canvas", "FBF3E6"), (0, -.055, 0), .012), paw(.42, mat("plain_paint", "8FB9BA"), (0, -.072, 0), depth=.012)]


def picture_heart():
    return [box((.62, .06, .74), mat("wood_leg", DARK), (0, -.03, 0), .03), box((.48, .03, .60), mat("plain_canvas", "FBF3E6"), (0, -.055, 0), .012), cut(HEART * .32, .014, mat("plain_paint", "EC8C78"), (0, -.074, 0))]


def garden_door():
    """Zweifluegelige Glastuer in den Garten; Mitte der Oeffnung im Ursprung, Wand bei Y = 0.
    Die Fluegel sind eigene Teile, die das Spiel um ihre Angeln dreht (SwingDoor)."""
    w, h, m, c = 1.9, 2.6, mat("wood_window", "FBF3E6"), mat("fabric_curtain", "F3B79B")
    p = [box((w + .28, .16, .14), m, (0, -.04, h / 2 + .07), .04), box((w + .2, .26, .05), mat("wood_leg", DARK), (0, -.05, -h / 2 + .02), .02)]
    p += [box((.14, .16, h + .1), m, (s * (w / 2 + .07), -.04, 0), .04) for s in (-1, 1)]
    wings = {}
    for s in (-1, 1):                                                  # je Fluegel: Rahmen, Sprossen, Holzfuellung, Klinke
        x, q = s * w / 4, w / 2 - .01
        wing = [box((.11, .09, h - .02), m, (x + t * (q / 2 - .055), -.02, 0), .03) for t in (-1, 1)]
        wing += [box((q, .09, .12), m, (x, -.02, z), .03) for z in (h / 2 - .07, -h / 2 + .10)] + [box((q - .1, .07, .06), m, (x, -.02, z), .02) for z in (.62, .02)]
        wing += [box((q - .1, .05, .56), m, (x, -.01, -h / 2 + .40), .02), box((q - .34, .07, .34), mat("wood_front", "E8C79C"), (x, -.02, -h / 2 + .40), .03), box((q - .1, .09, .09), m, (x, -.02, -h / 2 + .70), .03)]
        wing += [tube([(s * .055, -.07, -.16), (s * .055, -.13, -.16), (s * .17, -.13, -.16)], .018, mat("metal_gold", "F2BC4B"))]
        wings["wing_left" if s < 0 else "wing_right"] = wing
        for i in range(5):                                             # Vorhang, mit Band zur Seite gerafft
            a, tie = s * (w / 2 + .46 - i * .085), s * (w / 2 + .40 - i * .03)
            p.append(tube([(a, -.2, h / 2 + .30), (a, -.21, h / 2 - .2), (tie, -.21, -.10), (a + s * .02, -.21, -h / 2 + .5), (a + s * .03, -.21, -h / 2 + .06)], [.055, .06, .042, .06, .07], c, n=10, k=4))
        p.append(tube([(s * (w / 2 + .46), -.23, -.12), (s * (w / 2 + .32), -.29, -.10), (s * (w / 2 + .2), -.23, -.12)], .022, mat("fabric_tie", "F2B661")))
        p.append(ball(.09, mat("wood_leg", DARK), (s * (w / 2 + .56), -.2, h / 2 + .3), n=(14, 10)))
    p.append(tube([(-w / 2 - .53, -.2, h / 2 + .3), (w / 2 + .53, -.2, h / 2 + .3)], .028, mat("wood_leg", DARK), k=2))
    return {"garden_door": p, **wings}


def wall_clock():
    """Runde Wanduhr mit Pfoten statt Ziffern."""
    face = lathe([(.40, 0), (.42, .02), (.41, .07), (.36, .085), (.345, .06), (1e-4, .055)], mat("wood_leg", DARK), n=48, k=2)
    face.rotation_euler, dial = (np.pi / 2, 0, 0), cut(np.c_[np.cos(np.arange(40) * np.pi / 20), np.sin(np.arange(40) * np.pi / 20)] * .34, .012, mat("plain_canvas", "FBF3E6"), (0, -.066, 0))
    dots = [ball((.045, .02, .045) if i % 3 else (.075, .025, .075), mat("plain_paint", "8FB9BA" if i % 3 else "EC8C78"), (.27 * np.sin(i * np.pi / 6), -.078, .27 * np.cos(i * np.pi / 6)), n=(12, 8)) for i in range(12)]
    hands = [tube([(0, -.086, 0), (.07, -.086, .12)], .013, mat("wood_leg", DARK), n=8, k=2), tube([(0, -.09, 0), (-.13, -.09, .19)], .010, mat("wood_leg", DARK), n=8, k=2), ball(.028, mat("metal_gold", "F2BC4B"), (0, -.09, 0), n=(12, 8))]
    return [face, dial] + dots + hands


def rug_meadow():
    """Grosser runder Wiesenteppich mit Blumen fuer die Mitte des Zimmers."""
    p = _rug(2.1, [(1, "B9D3B4"), (.93, "F8EEDD"), (.87, "CFE0C6")])
    for i in range(11):
        a, r = i * 2.39996, .42 + .125 * i
        x, y, c = r * np.cos(a), r * np.sin(a), ["F8EEDD", "F2B9A0", "F6D58A"][i % 3]
        p += [ball((.13, .13, .018), mat("plush_petal", c), (x + .105 * np.cos(t), y + .105 * np.sin(t), .045), n=(14, 6)) for t in np.arange(5) * 2 * np.pi / 5 + i]
        p.append(ball((.11, .11, .022), mat("plush_flowereye", "E8A95B"), (x, y, .050), n=(12, 6)))
    return p


FURNITURE = [rug_meadow, garden_door, wall_clock, sofa, armchair, rug_round, rug_long, dresser, shelf, plant, lamp, table, bed_basic, bed_premium, food_mat, window, picture, picture_heart]
