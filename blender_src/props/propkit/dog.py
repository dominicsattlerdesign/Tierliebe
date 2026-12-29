"""Alles fuer den Australian Shepherd: sein Platz im Garten, der Agility-Parcours, Futter und Spielzeug.

Alles in Metern des Wohnzimmers. Hoehen, Stangenabstand und Durchgaenge stehen auch in game/data/items/dog_*.tres. Farben
des Parcours: Blau und Gelb, die sehen Hunde am besten.
"""
import numpy as np
from .kit import *
from .cat import _rope
from .items import _heap

BLUE, YELLOW, CORAL, CREAM, MINT = "5B9BD5", "F6C445", "EC8C78", "FBF3E6", "A9D2C4"
WOOD, DARK, LIGHT, NAVY = "D9A066", "A8703F", "E8BE8A", "3F6FA3"
POLE_GAP = .85


# --- sein Platz ---------------------------------------------------------------------------------------------------------------

def dog_house():
    """Blockhuette mit Vordach und Veranda; der Boden liegt auf 0,08."""
    w, d, h = 1.66, 1.62, 1.02
    log, log2, trim = mat("wood_log", "E3B77F"), mat("wood_log2", "D3A36B"), mat("wood_trim", CREAM)
    p = [box((w + .1, d + .56, .08), mat("wood_floor", WOOD), (0, -.18, .04), .02)]
    p += [box((.012, .54, .01), mat("wood_gap", DARK), (-.7 + i * .2, -d / 2 - .20, .082), .003, seg=1) for i in range(8)]
    p.append(pillow((w - .22, d - .22, .11), mat("plush_mat", "F3D9B8"), (0, .02, .08), e=(.3, .3)))
    for i in range(6):                                                  # Balken
        z, c = .165 + i * .168, (log, log2)[i % 2]
        for s in (-1, 1):
            p.append(tube([(s * (w / 2 - .05), -d / 2 - .06, z), (s * (w / 2 - .05), d / 2 + .06, z)], .085, c, n=10, k=1))
        p.append(tube([(-w / 2 - .06, d / 2 - .05, z), (w / 2 + .06, d / 2 - .05, z)], .085, c, n=10, k=1))
    door = lambda top: [(-w / 2, 0), (-.46, 0), (-.46, .56), (-.38, .78), (-.20, .90), (0, .93), (.20, .90), (.38, .78), (.46, .56), (.46, 0), (w / 2, 0), (w / 2, h), (0, h + top), (-w / 2, h)]
    p.append(cut(np.array(door(.56)), .08, log, (0, -d / 2 + .06, .04), bevel=.01, k=1))
    p.append(cut(np.array([(-w / 2, h - .04), (w / 2, h - .04), (0, h + .56)]), .08, log, (0, d / 2 - .06, .04), bevel=.01, k=1))
    p.append(tube([(-.47, -d / 2 + .01, .08), (-.47, -d / 2 + .01, .60), (-.39, -d / 2 + .01, .83), (-.21, -d / 2 + .01, .95), (0, -d / 2 + .01, .98), (.21, -d / 2 + .01, .95), (.39, -d / 2 + .01, .83), (.47, -d / 2 + .01, .60), (.47, -d / 2 + .01, .08)], .036, trim, n=8, k=3))
    a = np.degrees(np.arctan2(.56, w / 2))
    ln = np.hypot(.56, w / 2) + .20
    for s in (-1, 1):
        for i in range(4):                                              # Schindeln in vier Reihen, unten zuerst
            t = (i - 1.5) * ln / 4.25
            mid = (s * (w / 4 + .03 - t * np.cos(np.radians(a))), -.14, h + .335 + t * np.sin(np.radians(a)) + .012 * i)
            p.append(box((ln / 3.6, d + .56, .055), mat("wood_shingle" + str(i % 2), (BLUE, "6FAADF")[i % 2]), mid, .025, (0, s * (a - 4), 0), 2))
    p.append(tube([(0, -d / 2 - .44, h + .64), (0, d / 2 + .16, h + .64)], .062, trim, n=10, k=1))
    for s in (-1, 1):                                                  # Pfosten der Veranda
        p += [tube([(s * (w / 2 - .06), -d / 2 - .36, .08), (s * (w / 2 - .06), -d / 2 - .36, h + .02)], .045, trim, n=10, k=1), lathe([(.12, 0), (.14, .02), (.13, .16), (.10, .16), (1e-4, .14)], mat("ceramic_pot", CORAL), (s * (w / 2 + .06), -d / 2 - .20, .08), n=16, k=1)]
        p += [ball((.13, .13, .11), mat("leaf_f" + str(i), c), (s * (w / 2 + .06) + np.cos(q) * .07, -d / 2 - .20 + np.sin(q) * .07, .29 + i * .01), n=(8, 6)) for i, (q, c) in enumerate(((.3, "86C06B"), (2.4, "F3A9BE"), (4.5, YELLOW)))]
    return p + [cut(BONE * .46, .05, trim, (0, -d / 2 - .01, h + .24), bevel=.015)] + paw(.17, mat("plain_paw", CORAL), (0, -d / 2 - .045, h + .245), depth=.02)


def dog_bed():
    """Grosses Kuschelbett mit dickem Rand; vorn niedriger. Liegeflaeche auf 0,14."""
    n = 30
    ring = [(np.cos(a) * .66, np.sin(a) * .54, .155 + .05 * np.sin(a)) for a in np.linspace(0, 2 * np.pi, n, False)]
    thick = [.155 + .03 * np.sin(a) for a in np.linspace(0, 2 * np.pi, n, False)]
    p = [lathe([(.76, .0), (.80, .04), (.74, .09), (1e-4, .09)], mat("plush_base", NAVY), n=34, k=2, scale=(1, .84, 1)), tube(ring, thick, mat("plush_rim", BLUE), closed=True, n=14, k=2)]
    p.append(pillow((1.16, .92, .16), mat("plush_inner", CREAM), (0, 0, .12), e=(.35, .8), n=(34, 12)))
    p += [q for x, y, r in ((-.24, -.10, -12), (.22, .10, 16)) for q in paw(.22, mat("plush_print", "BFDCF2"), (x, y, .196), (-90, 0, r), .014)]
    return p + [cut(BONE * .30, .07, mat("plush_bone", YELLOW), (.02, .44, .33), (14, 0, 0), .025)]


def _stand(w, d, h, color):
    leg = mat("wood_leg", DARK)
    return [box((w, d, .05), mat("wood_top", color), (0, 0, h), .02, seg=2)] + [box((.06, .06, h), leg, (a * (w / 2 - .06), b * (d / 2 - .06), h / 2), .02, seg=2) for a in (-1, 1) for b in (-1, 1)]


def dog_bowl():
    """Futternapf mit Pfote auf einer Holzplatte; der Napf ist so gross wie der in der Futterstelle."""
    p = [lathe([(.40, 0), (.41, .025), (.38, .05), (1e-4, .05)], mat("wood_plate", LIGHT), n=30, k=1), lathe([(.21, .05), (.235, .058), (.245, .125), (.225, .138), (.20, .12), (.17, .08), (1e-4, .075)], mat("ceramic_bowl", BLUE), n=34, k=2)]
    p += [ball((.06, .06, .03), mat("ceramic_dot", CREAM), (np.cos(a) * .238, np.sin(a) * .238, .095), (0, 80, np.degrees(a)), n=(8, 5)) for a in np.arange(10) * np.pi / 5]
    return p + [cut(BONE * .20, .03, mat("wood_bone", CREAM), (0, -.33, .062), (-90, 0, 0), .008)]


def dog_water():
    """Grosser Wassernapf; das Wasser steht auf 0,12."""
    p = [lathe([(.27, 0), (.30, .02), (.30, .10), (.275, .135), (.235, .13), (.21, .07), (1e-4, .065)], mat("ceramic_water", NAVY), n=34, k=2), lathe([(.303, .055), (.308, .07), (.303, .085)], mat("ceramic_band", YELLOW), n=34, k=1, ring=True)]
    return p + [cut(DROP * .13, .02, mat("ceramic_drop", CREAM), (np.sin(a) * .300, -np.cos(a) * .300, .06), (0, 0, np.degrees(a)), .006) for a in (0, 2.1, 4.2)]


DROP = np.array([(0, .6), (.22, .2), (.36, -.12), (.25, -.42), (0, -.52), (-.25, -.42), (-.36, -.12), (-.22, .2)])


def dog_basket():
    """Spielzeugkorb, bis oben voll."""
    weave = [mat("wood_weave" + str(i), c) for i, c in enumerate(("D9A066", "C98F55"))]
    p = [box((.70, .48, .05), weave[1], (0, 0, .03), .02, seg=2)]
    for i in range(5):
        z, g = .07 + i * .062, 1 + i * .035
        ring = [(np.sign(np.cos(a)) * abs(np.cos(a)) ** .5 * .35 * g, np.sign(np.sin(a)) * abs(np.sin(a)) ** .5 * .24 * g, z) for a in np.linspace(0, 2 * np.pi, 28, False)]
        p.append(tube(ring, .036, weave[i % 2], closed=True, n=8, k=1))
    p += [tube([(s * .39, -.10, .32), (s * .44, -.06, .42), (s * .44, .06, .42), (s * .39, .10, .32)], .022, mat("fabric_rope", CREAM), n=8, k=3) for s in (-1, 1)]
    p += [ball(.20, mat("fabric_tennis", "D3E25A"), (-.18, -.06, .36), n=(16, 10)), ball(.18, mat("plain_ball", CORAL), (.02, .10, .37), n=(16, 10)), ball(.17, mat("plain_ball2", BLUE), (.20, .08, .35), n=(16, 10))]
    p += [cut(BONE * .34, .09, mat("plush_bone", CREAM), (.16, -.10, .40), (-55, 0, 20), .03), lathe([(.13, 0), (.14, .012), (.13, .03), (1e-4, .035)], mat("plain_disc", YELLOW), (-.05, -.13, .36), (62, 0, 14), n=22, k=1)]
    return p + paw(.17, mat("wood_paw", CREAM), (0, -.272, .19), depth=.03)


# --- Parcours -------------------------------------------------------------------------------------------------------------------

def _striped(a, b, r, n=7, colors=(BLUE, CREAM)):
    """Stange aus bunten Ringen."""
    a, b = np.array(a, float), np.array(b, float)
    return [tube([a + (b - a) * i / n, a + (b - a) * (i + 1) / n], r, mat("plain_stripe" + colors[i % 2], colors[i % 2]), n=12, k=1) for i in range(n)]


def dog_hurdle():
    """Sprunghuerde; die Stange liegt auf 0,30."""
    p = []
    for s in (-1, 1):
        p += [box((.10, .46, .06), mat("wood_foot", NAVY), (s * .66, 0, .03), .02, seg=2), box((.07, .07, .74), mat("wood_post", YELLOW), (s * .66, 0, .39), .02, seg=2), ball(.12, mat("plain_knob", CORAL), (s * .66, 0, .79), n=(12, 8)), box((.05, .10, .03), mat("wood_hook", NAVY), (s * .61, 0, .265), .01, seg=1)]
        p += [box((.045, .03, .50), mat("wood_slat", (BLUE, "6FAADF")[i % 2]), (s * (.72 + i * .055), 0, .30 - i * .04), .01, seg=1) for i in range(2)]
    return p + _striped((-.62, 0, .30), (.62, 0, .30), .032) + _striped((-.62, 0, .13), (.62, 0, .13), .024, colors=(CREAM, YELLOW))


def dog_slalom():
    """Fuenf Slalomstangen laengs X, Abstand POLE_GAP."""
    p = [box((POLE_GAP * 4 + .24, .09, .035), mat("wood_rail", NAVY), (0, 0, .018), .012, seg=1)]
    for i in range(5):
        x = (i - 2) * POLE_GAP
        c = (BLUE, YELLOW)[i % 2]
        p += [lathe([(.13, 0), (.135, .02), (.05, .05), (.04, .07)], mat("plain_foot", CORAL), (x, 0, .01), n=18, k=1)] + _striped((x, 0, .04), (x, 0, .98), .028, 6, (c, CREAM)) + [ball(.085, mat("plain_top" + c, CORAL), (x, 0, 1.0), n=(12, 8))]
    return p


def dog_hoop():
    """Sprungreifen; die Oeffnung reicht von 0,28 bis 1,24."""
    n = 32
    p = [tube([(np.cos(q) * .55, 0, .76 + np.sin(q) * .55) for q in np.linspace(i * 2 * np.pi / 8, (i + 1) * 2 * np.pi / 8, 5)], .075, mat("plush_hoop" + str(i % 2), (YELLOW, BLUE)[i % 2]), n=12, k=2) for i in range(8)]
    for s in (-1, 1):
        p += [box((.08, .52, .06), mat("wood_foot", NAVY), (s * .74, 0, .03), .02, seg=2), box((.07, .07, 1.34), mat("wood_post", LIGHT), (s * .74, 0, .69), .02, seg=2), ball(.11, mat("plain_knob", CORAL), (s * .74, 0, 1.39), n=(12, 8)), tube([(s * .72, 0, .76), (s * .60, 0, .76)], .03, mat("wood_hook", NAVY), n=8, k=1)]
    return p + [tube([(-.74, 0, 1.36), (0, 0, 1.44), (.74, 0, 1.36)], .035, mat("wood_post", LIGHT), n=10, k=3), cut(BONE * .30, .05, mat("wood_bone", CREAM), (0, -.03, 1.46), bevel=.015)]


def dog_tunnel():
    """Agility-Tunnel aus Ringen, Blau und Gelb."""
    r, ln, n = .56, 2.6, 10
    from .kit import _finish_sheet
    p = []
    for i in range(n):
        x0, x1 = -ln / 2 + ln * i / n, -ln / 2 + ln * (i + 1) / n
        bm = bmesh.new()
        ang = np.linspace(-.35, np.pi + .35, 22)
        rows = [[bm.verts.new((x, np.cos(q) * r * k, max(np.sin(q) * r * k + .36, 0))) for q in ang] for x, k in ((x0, 1.), ((x0 + x1) / 2, .93), (x1, 1.))]
        for a, b in zip(rows, rows[1:]):
            for k in range(len(ang) - 1):
                bm.faces.new((a[k], a[k + 1], b[k + 1], b[k]))
        c = (BLUE, YELLOW)[i % 2]
        p.append(_finish_sheet(bm, .02, mat("fabric_tunnel" + c, c)))
    p += [tube([(x, np.cos(q) * (r + .02), max(np.sin(q) * (r + .02) + .36, .02)) for q in np.linspace(-.66, np.pi + .66, 18)], .034 if abs(x) > 1 else .022, mat("plain_ring", CORAL if abs(x) > 1 else CREAM), n=8, k=1) for x in np.linspace(-ln / 2, ln / 2, 6)]
    # Sandsaecke halten ihn fest
    return p + [pillow((.34, .20, .16), mat("fabric_sand", NAVY), (x, s * .64, .08), e=(.6, .5), n=(16, 8)) for x in (-.7, .7) for s in (-1, 1)]


def dog_podium():
    """Niedriges Podest; oben auf 0,14."""
    p = [box((1.10, .96, .10), mat("wood_box", BLUE), (0, 0, .05), .03), box((1.02, .88, .05), mat("plush_top", YELLOW), (0, 0, .115), .02)] + [box((1.12, .98, .03), mat("wood_edge", CREAM), (0, 0, .03), .012, seg=1)]
    return p + paw(.52, mat("plush_paw", CREAM), (0, .0, .142), (-90, 0, 0), .014)


# --- Futter ----------------------------------------------------------------------------------------------------------------------

def dog_food_dry():
    """Futtersack mit Hundeknochen."""
    p = [pillow((.62, .34, .86), mat("fabric_sack", BLUE), (0, 0, .43), e=(.35, .45), n=(28, 18)), box((.60, .10, .07), mat("fabric_fold", NAVY), (0, 0, .86), .03), pillow((.44, .10, .44), mat("fabric_label", CREAM), (0, -.14, .42), e=(.5, .6), n=(24, 12))]
    return p + [cut(BONE * .30, .05, mat("plain_bone", CORAL), (0, -.205, .44), bevel=.015)] + [ball((.10, .10, .07), mat("plush_bit" + str(i % 2), ("B97A45", "C98F5C")[i % 2]), (-.32 + i * .13, -.30 + .05 * np.sin(i * 2.4), .035), n=(10, 6)) for i in range(6)]


def dog_food_meat():
    """Napfschale mit Fleischbaellchen und Moehren."""
    p = [lathe([(.24, 0), (.28, .02), (.34, .16), (.33, .19), (.29, .17), (1e-4, .13)], mat("ceramic_dish", CREAM), n=30, k=2)]
    p += [ball(.17, mat("plush_meat" + str(i % 2), ("B5684A", "C67A56")[i % 2]), (np.cos(a) * r, np.sin(a) * r, z), n=(14, 9)) for i, (a, r, z) in enumerate([(q, .16, .20) for q in np.arange(6) * np.pi / 3] + [(.5, .04, .29)])]
    return p + [lathe([(.045, 0), (.045, .02), (1e-4, .025)], mat("ceramic_carrot", "F29A4A"), (np.cos(a) * .10, np.sin(a) * .10, .28), (30 * np.cos(a), 25, 0), n=14, k=1) for a in (1.6, 3.4, 5.4)] + [ball((.09, .05, .02), mat("leaf_herb", "6FAE5C"), (-.03, -.05, .385), (0, 0, 40), n=(8, 5))]


def dog_treat():
    """Leckerli-Knochen."""
    m = [mat("plush_treat" + str(i), c) for i, c in enumerate(("D9A066", "C98F55", "E8BE8A"))]
    return [cut(BONE * .55, .11, m[0], (0, 0, .28), (-14, 8, 0), .035), cut(BONE * .45, .10, m[1], (-.12, -.16, .13), (-70, 0, 24), .03), cut(BONE * .42, .10, m[2], (.20, -.10, .10), (-78, 0, -30), .03)] + [ball(.028, mat("plush_dots", DARK), (x, -.062 + z * .1, .28 + z), n=(6, 4)) for x, z in ((-.08, .02), (0, -.02), (.09, .015))]


# --- Spielzeug ---------------------------------------------------------------------------------------------------------------------

def dog_ball():
    """Tennisball; Mittelpunkt im Ursprung."""
    r = .095
    q = np.linspace(0, 2 * np.pi, 48, False)                             # die geschwungene Naht
    a, b = .44, .16
    seam = np.array([(a * np.cos(t) + b * np.cos(3 * t), a * np.sin(t) - b * np.sin(3 * t), 2 * np.sqrt(a * b) * np.sin(2 * t)) for t in q])
    seam = seam / np.linalg.norm(seam, axis=1)[:, None] * r * .995
    return [ball(r * 2, mat("plush_tennis", "D3E25A"), n=(28, 18)), tube(seam, .007, mat("fabric_seam", CREAM), closed=True, n=6, k=1)]


def dog_frisbee():
    """Weiche Wurfscheibe; liegt flach auf dem Boden."""
    p = [lathe([(.150, .0), (.172, .008), (.176, .028), (.160, .046), (.10, .052), (1e-4, .054)], mat("plain_disc", CORAL), n=36, k=3), lathe([(.112, .050), (.118, .057), (.106, .058)], mat("plain_ring", CREAM), n=36, k=1, ring=True)]
    return p + paw(.12, mat("plain_paw", CREAM), (0, .0, .056), (-90, 0, 0), .008)


DOG = [dog_house, dog_bed, dog_bowl, dog_water, dog_basket, dog_hurdle, dog_slalom, dog_hoop, dog_tunnel, dog_podium]
ITEMS = [dog_food_dry, dog_food_meat, dog_treat, dog_ball, dog_frisbee]
