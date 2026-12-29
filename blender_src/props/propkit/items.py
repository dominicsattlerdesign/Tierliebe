"""Gegenstaende aus dem Shop: Naepfe, Futter, Halsbaender, Spielzeug, Pflege. Jede Funktion liefert ihre Teile."""
import numpy as np

from .kit import BONE, FISH, HEART, STAR, ball, box, cut, lathe, mat, paw, pillow, tube

CREAM, HONEY, WALNUT, TEAL, CORAL, GOLD = "F6EBDA", "D9A066", "8A5A3A", "6FAAAE", "EC8C78", "F2BC4B"
R = .21                                                               # Napfradius aussen


def _bowl(material, foot=None, r=R, h=.085, wave=None):
    """Flacher Napf mit dickem, rundem Rand; der Boden innen liegt bei 2,5 cm."""
    prof = [(r * .80, 0), (r * .93, .006), (r, h * .45), (r * .99, h * .86), (r * .93, h), (r * .85, h * .9), (r * .76, h * .5), (r * .5, .026), (1e-4, .024)]
    return [lathe(prof, material, n=48, wave=wave)] + ([lathe([(r * .86, 0), (r * .97, .004), (r * .985, .014), (r * .9, .02)], foot, n=48)] if foot else [])


def bowl_ceramic():
    m = mat("ceramic_bowl", "F3E4D0")
    return _bowl(m) + [paw(.075, mat("ceramic_paw", CORAL), (0, -R * .985, .045), depth=.012)]


def bowl_wood():
    return _bowl(mat("wood_bowl", "C08A54"), h=.09) + [tube([(np.cos(a) * R * .995, np.sin(a) * R * .995, .05) for a in np.linspace(0, 2 * np.pi, 16, False)], .006, mat("wood_ring", "8F5E37"), True)]


def bowl_premium():
    m, t = mat("ceramic_premium", "7FB9C4"), mat("metal_rim", "E9D3A0")
    ring = [(np.cos(a) * R * .93, np.sin(a) * R * .93, .088) for a in np.linspace(0, 2 * np.pi, 20, False)]
    hearts = [cut(HEART * .05, .012, mat("ceramic_heart", CREAM), (np.sin(a) * R * .985, -np.cos(a) * R * .985, .045), (0, 0, np.degrees(a))) for a in np.arange(8) * np.pi / 4]
    return _bowl(m, wave=lambda a, u: .012 * np.cos(16 * a) * (u < .45)) + [tube(ring, .009, t, True)] + hearts


def bowl_gold():
    g = mat("metal_gold", GOLD)
    gems = [ball((.034, .02, .034), mat("glass_gem", c), (np.sin(a) * R * .99, -np.cos(a) * R * .99, .045), (0, 0, np.degrees(a)), (12, 8))
            for a, c in zip(np.arange(10) * np.pi / 5, ["E8607A", "5FB4DE"] * 5)]
    return _bowl(g, mat("metal_gold2", "D99A2E")) + gems


def bowl_water():
    m = mat("ceramic_water", "A9D3E3")
    drops = [ball((.026, .014, .036), mat("ceramic_drop", "FFFFFF"), (np.sin(a) * R * .985, -np.cos(a) * R * .985, .045), (0, 0, np.degrees(a)), (12, 8)) for a in np.arange(9) * 2 * np.pi / 9]
    return _bowl(m) + drops


def fountain():
    """Becken vorn, dahinter ein Turm mit Blume, aus der das Wasser kommt."""
    w, t = mat("ceramic_fountain", "F4F1EA"), mat("ceramic_fountain2", TEAL)
    parts = _bowl(w, t, r=.25, h=.09)
    parts += [lathe([(.10, 0), (.115, .02), (.10, .16), (.075, .30), (.06, .36), (1e-4, .375)], w, (0, .30, 0), scale=(1.25, .8, 1))]
    parts += [tube([(0, .28, .30), (0, .20, .335), (0, .13, .30), (0, .11, .27)], [.022, .02, .018, .02], t)]
    parts += [ball((.075, .06, .05), mat("ceramic_petal", CORAL), (.055 * np.cos(a), .30 + .055 * np.sin(a), .385), (0, 0, np.degrees(a)), (12, 8)) for a in np.arange(5) * 2 * np.pi / 5]
    parts += [ball(.05, mat("ceramic_center", GOLD), (0, .30, .40), n=(12, 8))]
    return parts


def water_fill():
    return [lathe([(.166, .055), (.166, .0595), (1e-4, .060)], mat("glass_water", "5DB9E6", .8), n=40, k=1)]


def water_stream():
    return [tube([(0, .11, .27), (0, .10, .2), (0, .097, .06)], [.014, .011, .016], mat("glass_water", "5DB9E6", .8))]


def _heap(shape, n, h=.052, r=.145, seed=3):
    """Haeufchen im Napf: Teile auf einer flachen Kuppel verteilt."""
    rng, out = np.random.default_rng(seed), []
    for i in range(n):
        q = r * np.sqrt((i + .5) / n)
        a = i * 2.39996
        z = h + .024 * (1 - (q / r) ** 2) + rng.uniform(-.004, .004)
        out.append(shape(i, (q * np.cos(a), q * np.sin(a), z), (rng.uniform(-35, 35), rng.uniform(-35, 35), rng.uniform(0, 360))))
    return out


def _bed(color):
    return [lathe([(.155, .03), (.158, .045), (.10, .062), (1e-4, .066)], mat("plain_bed", color), n=28)]


def fill_dry():
    c = ["B9763F", "CC8B4E", "A5632F"]
    return _bed("9C6033") + _heap(lambda i, p, r: ball((.036, .036, .024), mat("plain_kibble", c[i % 3]), p, r, (10, 6)), 46)


def fill_wet():
    return _bed("A4583F") + _heap(lambda i, p, r: pillow((.05, .042, .032), mat("ceramic_wet", ["B5654A", "C67A58"][i % 2]), p, r, (.6, .6), (12, 8)), 26) \
        + _heap(lambda i, p, r: ball(.017, mat("ceramic_pea", ["8DBB62", "F0A24E"][i % 2]), p, r, (8, 6)), 9, h=.07, r=.10)


def fill_fish():
    return _bed("D9A26B") + _heap(lambda i, p, r: cut(FISH * .062, .014, mat("plain_fishy", ["F0A877", "E8936A"][i % 2]), p, (r[0] + 90, r[1] * .6, r[2]), .004, 2), 17)


def fill_biscuit():
    return _bed("D4995A") + _heap(lambda i, p, r: cut(BONE * .066, .016, mat("plain_biscuit", ["E3B06E", "D79C58"][i % 2]), p, (r[0] + 90, r[1] * .6, r[2]), .005, 2), 16)


def fill_premium():
    return _bed("C77F8C") + _heap(lambda i, p, r: cut((HEART if i % 2 else STAR) * .052, .018, mat("ceramic_treat", ["F08CA0", "F5C860", "9CCFE0"][i % 3]), p, (r[0] + 90, r[1] * .6, r[2]), .005, 2), 20)


# --- Packungen -----------------------------------------------------------------------------------------------

def food_dry():
    """Praller Futtersack mit umgeschlagenem Rand, Schild und Pfote."""
    m, d = mat("fabric_sack", "E2B071"), mat("fabric_sack2", "C98F50")
    return [pillow((.30, .20, .38), m, (0, 0, .19), e=(.42, .5)), pillow((.28, .15, .07), d, (0, 0, .375), e=(.5, .5)),
            pillow((.21, .03, .20), mat("plain_label", CREAM), (0, -.092, .19), e=(.4, .4)), paw(.13, mat("plain_labelpaw", WALNUT), (0, -.108, .19))] \
        + [ball((.036, .036, .024), mat("plain_kibble", c), p, n=(10, 6)) for c, p in (("B9763F", (.17, -.10, .012)), ("CC8B4E", (.13, -.14, .012)), ("A5632F", (.18, -.15, .012)))]


def food_wet():
    can = lathe([(.115, 0), (.125, .008), (.12, .02), (.12, .135), (.125, .147), (.115, .155), (.105, .148), (1e-4, .148)], mat("metal_can", "D9DEE2"), n=40, k=2)
    band = lathe([(.121, .026), (.1235, .032), (.1235, .123), (.121, .129)], mat("plain_canlabel", TEAL), n=40, k=1)
    return [can, band, pillow((.13, .02, .085), mat("plain_label", CREAM), (0, -.119, .078), e=(.8, .8)), cut(FISH * .085, .012, mat("plain_fishlabel", CORAL), (0, -.131, .078)),
            tube([(0, -.02, .152), (.028, -.045, .16), (0, -.075, .163), (-.028, -.045, .16)], .005, mat("metal_can", "D9DEE2"), True)]


def treat_fish():
    m = mat("fabric_pouch", "7DB7D6")
    return [pillow((.23, .11, .27), m, (0, 0, .135), e=(.35, .5)), box((.22, .022, .045), mat("fabric_pouch2", "5996B8"), (0, 0, .272), .01),
            pillow((.17, .025, .13), mat("plain_label", CREAM), (0, -.05, .135), e=(.7, .7)), cut(FISH * .12, .014, mat("plain_fishy", "F0A877"), (0, -.066, .135)),
            cut(FISH * .11, .024, mat("plain_fishy", "E8936A"), (.13, -.10, .014), (90, 0, 25), .008)]


def biscuits():
    """Keksglas mit Holzdeckel."""
    g = lathe([(.10, 0), (.12, .01), (.128, .05), (.128, .16), (.112, .2), (.108, .215)], mat("glass_jar", "DDEFF2", .32), n=36)
    lid = lathe([(.118, .212), (.122, .218), (.122, .24), (.112, .25), (.04, .252), (.035, .262), (.04, .285), (1e-4, .295)], mat("wood_lid", "C08A54"), n=36)
    rng = np.random.default_rng(5)
    inner = [cut(BONE * .085, .02, mat("plain_biscuit", ["E3B06E", "D79C58"][i % 2]), (rng.uniform(-.05, .05), rng.uniform(-.045, .045), .025 + .0135 * i), (rng.uniform(60, 120), 0, rng.uniform(0, 360)), .006, 2) for i in range(12)]
    return [g, lid] + inner + [cut(BONE * .13, .026, mat("plain_biscuit", "E3B06E"), (.14, -.13, .015), (90, 0, 30), .008), cut(HEART * .07, .012, mat("plain_heart", CORAL), (0, -.131, .10))]


def treat_premium():
    b, g = mat("plain_box", "C76B86"), mat("metal_ribbon", GOLD)
    parts = [box((.26, .20, .15), b, (0, 0, .075), .025), box((.28, .22, .055), mat("plain_lid", "DD8AA1"), (0, 0, .165), .022),
             box((.036, .226, .06), g, (0, 0, .166), .012), box((.036, .206, .14), g, (0, 0, .078), .012)]
    for s in (-1, 1):
        parts.append(tube([(0, 0, .195), (s * .05, 0, .24), (s * .095, 0, .235), (s * .08, 0, .2), (0, 0, .195)], [.012, .02, .02, .018, .012], g, flat=.45))
    return parts + [ball((.036, .03, .03), g, (0, 0, .203), n=(12, 8)), cut(STAR * .085, .014, mat("ceramic_treat", "F5C860"), (.075, -.105, .08), bevel=.004, k=1),
                    cut(HEART * .06, .024, mat("ceramic_treat", "F08CA0"), (.19, -.08, .014), (90, 0, 15), .007)]


# --- Halsbaender: Ring um den Ursprung, Oeffnung nach oben (Z), vorn = -Y -------------------------------------

NECK = (.200, .200)


def _ring(material, width=.022, thick=.010, off=0.):
    prof = [(NECK[0] + off - thick, -width * .8), (NECK[0] + off, -width), (NECK[0] + off + thick, -width * .7), (NECK[0] + off + thick * 1.3, 0), (NECK[0] + off + thick, width * .7), (NECK[0] + off, width), (NECK[0] + off - thick, width * .8)]
    return lathe(prof, material, n=56, k=3, ring=True)


def _stitches(color):
    a = np.arange(28) * 2 * np.pi / 28
    return [ball((.016, .005, .005), mat("plain_stitch", color), (np.sin(q) * (NECK[0] + .013), -np.cos(q) * (NECK[1] + .013), z), (0, 0, np.degrees(q)), (8, 6)) for q in a for z in (-.012, .012)]


FRONT = -(NECK[1] + .012)


def _bell(color, y=FRONT - .016, z=-.045, s=1.):
    m = mat("metal_bell", color)
    return [ball(.056 * s, m, (0, y, z), n=(20, 14)), tube([(np.cos(a) * .0285 * s, y + np.sin(a) * .0285 * s, z) for a in np.linspace(0, 2 * np.pi, 14, False)], .003 * s, m, True, 8, 2),
            ball((.012, .008, .012), mat("plain_dark", "4A3A32"), (0, y - .026 * s, z - .012 * s), n=(10, 6)), tube([(np.cos(a) * .012, y, -.016 + np.sin(a) * .012) for a in np.linspace(0, 2 * np.pi, 10, False)], .003, m, True, 8, 2)]


def collar_blue():
    return [_ring(mat("fabric_blue", "4F8FD0"))] + _stitches("DCEBFA") + _bell("E8C467")


def collar_red():
    return [_ring(mat("fabric_red", "D9534F"))] + _stitches("FBE3DF") + _bell("E8C467")


def collar_bow():
    m, d = mat("fabric_bow", "F093A8"), mat("fabric_bow2", "DC7390")
    parts = [_ring(m)]
    for s in (-1, 1):
        parts.append(pillow((.115, .05, .085), m, (s * .064, FRONT - .012, -.022), (0, s * -12, s * 12), (.7, .6)))
        parts.append(pillow((.045, .018, .10), d, (s * .034, FRONT - .008, -.082), (0, s * -22, 0), (.6, .5)))
    return parts + [pillow((.04, .05, .046), d, (0, FRONT - .02, -.02), e=(.7, .7))]


def collar_tag():
    g = mat("metal_tag", "E8C467")
    return [_ring(mat("fabric_green", "6BAF92"))] + _stitches("E4F4EC") + [
        tube([(np.cos(a) * .013, FRONT - .012, -.02 + np.sin(a) * .013) for a in np.linspace(0, 2 * np.pi, 10, False)], .0035, g, True, 8, 2),
        cut(BONE * .115, .014, g, (0, FRONT - .016, -.055), bevel=.005), cut(HEART * .028, .012, mat("ceramic_tagheart", CORAL), (0, FRONT - .024, -.055), bevel=.003)]


def collar_gold():
    g = mat("metal_gold", GOLD)
    a = np.linspace(0, 2 * np.pi, 26, False)
    links = [tube([(np.sin(q) * NECK[0] + np.cos(q) * .026 * np.cos(t), -np.cos(q) * NECK[1] + np.sin(q) * .026 * np.cos(t), .018 * np.sin(t)) for t in np.linspace(0, 2 * np.pi, 10, False)], .0065, g, True, 8, 2) for q in a]
    return [_ring(mat("fabric_navy", "3E4E7A"), .016, .006, -.006)] + links + [cut(STAR * .11, .02, g, (0, FRONT - .012, -.052), bevel=.006, k=1), ball((.03, .02, .03), mat("glass_gem", "5FB4DE"), (0, FRONT - .024, -.052), n=(14, 8))]


def collar_gem():
    a = np.arange(14) * 2 * np.pi / 14
    c = ["E8607A", "5FB4DE", "F2BC4B", "8CCB8A"]
    gems = [ball((.034, .018, .028), mat("glass_gem", c[i % 4]), (np.sin(q) * (NECK[0] + .013), -np.cos(q) * (NECK[1] + .013), 0), (0, 0, np.degrees(q)), (12, 8)) for i, q in enumerate(a) if i]
    big = [cut(HEART * .085, .024, mat("glass_gem", "E8607A"), (0, FRONT - .012, -.04), bevel=.01), tube([(x * .05, FRONT - .012, -.04 + z * .05) for x, z in HEART * 1.9], .005, mat("metal_gold", GOLD), True, 8, 3)]
    return [_ring(mat("plush_violet", "7C62B0"), .026)] + gems + big


# --- Spielzeug -----------------------------------------------------------------------------------------------

def toy_ball():
    """Ball mit Streifen; Mittelpunkt im Ursprung."""
    r = .115
    m = [mat("plain_ball", CORAL), mat("plain_ball2", CREAM), mat("plain_ball3", TEAL)]
    parts = [ball(2 * r, m[1], n=(32, 20))]
    for k, (z0, z1) in enumerate(((.25, .62), (-.62, -.25))):
        v = np.linspace(np.arcsin(z0), np.arcsin(z1), 7)
        parts.append(lathe([(np.cos(q) * r * 1.018, np.sin(q) * r * 1.018) for q in v], m[0 if k == 0 else 2], n=40, k=1))
    return parts + [cut(STAR * .1, .02, mat("plain_ball4", GOLD), (0, -r * .985, 0), bevel=.004, k=1), cut(STAR * .1, .02, mat("plain_ball4", GOLD), (0, r * .985, 0), bevel=.004, k=1)]


def _eyes(y, z, dx, r=.016):
    d, w = mat("ceramic_eye", "2C2320"), mat("ceramic_shine", "FFFFFF")
    return [q for s in (-1, 1) for q in (ball(2 * r, d, (s * dx, y, z), n=(12, 8)), ball(.7 * r, w, (s * dx - .3 * r, y - .85 * r, z + .4 * r), n=(8, 6)))]


def toy_plush():
    """Sitzender Hase mit Schlappohren."""
    m, l, p = mat("plush_bunny", "D9BFA3"), mat("plush_belly", "F7EBDC"), mat("plush_pink", "EFA9A6")
    parts = [ball((.22, .19, .22), m, (0, 0, .11)), ball((.15, .06, .15), l, (0, -.075, .105)), ball((.21, .19, .18), m, (0, -.01, .285)), ball((.10, .07, .07), l, (0, -.09, .26)),
             ball((.022, .018, .016), mat("ceramic_nose", "D9727A"), (0, -.126, .272), n=(10, 6)), ball(.07, l, (0, .10, .07))]
    for s in (-1, 1):
        parts += [tube([(s * .05, .0, .36), (s * .10, .0, .40), (s * .155, -.01, .34), (s * .165, -.02, .23)], [.02, .034, .042, .024], m, flat=.55),
                  ball((.09, .13, .07), m, (s * .08, -.10, .035), (0, 0, s * -18)), ball((.05, .03, .05), p, (s * .092, -.162, .037), (0, 0, s * -18), (12, 8)),
                  tube([(s * .085, -.03, .175), (s * .12, -.07, .13), (s * .10, -.10, .09)], [.026, .03, .026], m)]
    return parts + _eyes(-.098, .305, .05) + [tube([(np.cos(a) * .078, np.sin(a) * .07 - .005, .205) for a in np.linspace(0, 2 * np.pi, 12, False)], .013, mat("fabric_scarf", TEAL), True)]


def toy_feather():
    """Federangel: Holzstab, Schnur und drei Federn; liegt auf dem Boden."""
    parts = [tube([(-.30, .06, .02), (0, .05, .022), (.28, .04, .02)], [.014, .012, .008], mat("wood_stick", "C08A54")), ball(.035, mat("plain_knob", CORAL), (-.305, .06, .02), n=(14, 10)),
             tube([(.28, .04, .02), (.33, -.03, .008), (.24, -.10, .008), (.14, -.10, .012)], .0035, mat("fabric_string", "F6EBDA")), ball(.03, mat("plain_bead", GOLD), (.13, -.10, .02), n=(12, 8))]
    for ang, c in ((158, CORAL), (180, TEAL), (202, GOLD)):
        q = np.radians(ang)
        d = np.array([np.cos(q), np.sin(q), .1])
        parts += [pillow((.17, .055, .012), mat("plush_feather", c), np.array([.13, -.10, .018]) + d * .10, (0, 0, ang), (.9, .85), (18, 8)),
                  tube([np.array([.13, -.10, .024]) + d * u for u in (.0, .09, .18)], [.004, .003, .002], mat("plain_quill", CREAM), n=8)]
    return parts


def toy_feather_held():
    """Die Federangel in der Hand: "lure" haengt am Wirbel im Ursprung nach unten, "rod" reicht von der Spitze im
    Ursprung nach oben (Godot +Y) zum Griff."""
    lure = [ball(.036, mat("plain_bead", GOLD), (0, 0, -.004), n=(14, 10)), ball(.026, mat("plain_knob", CORAL), (0, 0, -.034), n=(12, 8))]
    for ang, tip, c in ((0, 26, CORAL), (120, 30, TEAL), (240, 22, GOLD), (60, 9, "B9A5DB")):
        q, w = np.radians(ang), np.radians(tip)
        d = np.array([np.cos(q) * np.sin(w), np.sin(q) * np.sin(w), -np.cos(w)])
        turn = (0, 90 + tip, ang)
        lure += [pillow((.23, .070, .012), mat("plush_feather", c), np.array([0, 0, -.03]) + d * .135, (turn[0], turn[1], turn[2]), (.9, .85), (20, 8)),
                 tube([np.array([0, 0, -.03]) + d * u for u in (.0, .13, .25)], [.005, .0035, .002], mat("plain_quill", CREAM), n=8)]
    rod = [tube([(0, 0, 0), (0, .012, .35), (0, .02, .72), (0, .02, 1.02)], [.006, .009, .013, .016], mat("wood_stick", "C08A54"), n=10),
           tube([(0, .02, .80), (0, .02, 1.02)], .021, mat("fabric_grip", TEAL), n=12, k=1), ball(.05, mat("plain_knob", CORAL), (0, .02, 1.04), n=(14, 10)), ball(.02, mat("metal_gold", GOLD), (0, 0, 0), n=(10, 8))]
    return {"lure": lure, "rod": rod}


def toy_mouse():
    """Spielzeugmaus fuers ganze Zimmer: die aus der Katzenecke in der passenden Groesse, Nase nach vorn."""
    import bpy
    from mathutils import Matrix

    from .cat import cat_toy_mouse
    parts = cat_toy_mouse()
    for part in parts:
        part.data.transform(Matrix.Scale(.62, 4))
    return parts


def toy_fish():
    m, f = mat("plush_fish", "7DB7D6"), mat("plush_fin", "F3B65F")
    parts = [ball((.34, .13, .19), m, (0, 0, .095)), ball((.20, .134, .10), mat("plush_fishbelly", CREAM), (-.02, 0, .055)), pillow((.13, .035, .17), f, (.20, 0, .10), (0, 90, 0), (.7, .8)),
             pillow((.13, .03, .08), f, (.0, 0, .195), (0, 12, 0), (.8, .8))]
    for s in (-1, 1):
        parts += [pillow((.085, .022, .06), f, (.02, s * .065, .085), (s * 20, 30, 0), (.8, .8)), ball((.036, .014, .036), mat("ceramic_shine", "FFFFFF"), (-.10, s * .052, .115), n=(12, 8)), ball((.022, .012, .024), mat("ceramic_eye", "2C2320"), (-.104, s * .058, .115), n=(10, 8))]
        parts += [tube([(.04 + .05 * k, s * (.064 - .008 * k), .13), (.056 + .05 * k, s * (.068 - .009 * k), .10), (.04 + .05 * k, s * (.062 - .008 * k), .07)], .0035, mat("fabric_stitch", "5996B8"), n=8) for k in range(2)]
    return parts


# --- Pflege --------------------------------------------------------------------------------------------------

def _brush(back, handle, bristle, extra=()):
    """Buerste, Borsten nach unten (-Z), Griff nach hinten."""
    parts = [pillow((.17, .23, .05), back, (0, 0, .055), e=(.6, .75)), tube([(0, .09, .056), (0, .18, .066), (0, .27, .064), (0, .33, .058)], [.026, .021, .026, .022], handle), pillow((.14, .20, .022), mat("plush_pad", "F6EBDA"), (0, 0, .03), e=(.6, .75))]
    for i, x in enumerate(np.linspace(-.05, .05, 5)):
        for y in np.linspace(-.075, .075, 7):
            if (x / .068) ** 2 + (y / .095) ** 2 < 1.05:
                parts.append(tube([(x, y, .03), (x * 1.04, y * 1.03, .0)], [.0075, .005], bristle, n=8, k=1))
    return parts + list(extra)


def brush():
    return _brush(mat("wood_brush", "C98F5A"), mat("wood_brush", "C98F5A"), mat("plain_bristle", "8A6A50")) + [paw(.075, mat("plain_brushpaw", CREAM), (0, 0, .081), (-90, 0, 0), .008)]


def brush_premium():
    g = mat("metal_gold", GOLD)
    ring = [(.082 * np.cos(a), .112 * np.sin(a), .055) for a in np.linspace(0, 2 * np.pi, 20, False)]
    return _brush(mat("ceramic_brush", "8E79C4"), mat("ceramic_brush", "8E79C4"), mat("plain_bristle2", "F3D9E4")) + [tube(ring, .008, g, True), cut(HEART * .075, .012, g, (0, 0, .082), (-90, 0, 0), .004), ball(.05, g, (0, .335, .058), n=(16, 10))]


def shampoo():
    b, c = mat("ceramic_bottle", "9FD6C4"), mat("plain_pump", CREAM)
    parts = [lathe([(.08, 0), (.092, .01), (.095, .08), (.09, .17), (.06, .215), (.034, .23), (.032, .25)], b, n=36), lathe([(.04, .245), (.042, .25), (.042, .272), (.03, .28), (.012, .283), (.012, .31), (1e-4, .312)], c, n=24, k=2),
             tube([(0, .01, .315), (0, -.03, .318), (0, -.065, .305)], [.017, .015, .010], c), pillow((.12, .03, .10), mat("plain_label", CREAM), (0, -.082, .10), e=(.6, .6)), paw(.075, mat("plain_labelpaw2", TEAL), (0, -.098, .10))]
    return parts + [ball(s, mat("glass_bubble", "DDF3FA", .5), p, n=(14, 10)) for s, p in ((.05, (.12, -.05, .03)), (.032, (.15, -.02, .075)), (.026, (.105, -.08, .085)))]


def foam():
    """Schaumtupfer fuer das Baden."""
    m = mat("plush_foam", "FFFFFF")
    return [ball(s, m, p, n=(14, 10)) for s, p in ((.09, (0, 0, 0)), (.07, (.05, .01, .01)), (.065, (-.045, .02, .005)), (.055, (.01, -.045, .02)), (.05, (.0, .05, .025)))]


def heart():
    return [cut(HEART * .16, .05, mat("ceramic_loveheart", "F0708A"), bevel=.022)]


def friends():
    """Zwei Herzen, die sich aneinander lehnen."""
    return [cut(HEART * .15, .05, mat("ceramic_loveheart", "F0708A"), (-.065, -.02, .01), (0, 14, 0), bevel=.022),
            cut(HEART * .12, .05, mat("ceramic_friendheart", "5F9EA2"), (.095, .03, -.03), (0, -16, 0), bevel=.018)]


def star():
    return [cut(STAR * .16, .05, mat("ceramic_star", "F7CB5C"), bevel=.018, k=1)]


# --- Nur fuer Symbole der Oberflaeche -------------------------------------------------------------------------

def drop():
    return [lathe([(.0, 0), (.05, .008), (.082, .05), (.07, .11), (.03, .175), (1e-4, .215)], mat("ceramic_dropicon", "62B8E8"), n=36), ball((.02, .012, .045), mat("ceramic_shine", "FFFFFF"), (-.035, -.066, .07), (0, 14, 0), (12, 8))]


def moon():
    a, b = np.radians(np.linspace(62, 298, 14)), np.radians(np.linspace(282, 78, 11))
    p = np.vstack([np.c_[np.cos(a), np.sin(a)] * .5, np.c_[np.cos(b) * .40 + .20, np.sin(b) * .40]])
    return [cut(p * .24, .06, mat("ceramic_moon", "F7D774"), (0, 0, .12), (0, 20, 0), .013), cut(STAR * .075, .03, mat("ceramic_star", "FFFFFF"), (.06, 0, .15), bevel=.008, k=1)]


def coin():
    g, d = mat("metal_coin", "F7C548"), mat("metal_coin2", "DE9F2C")
    c = [lathe([(.095, -.014), (.10, -.008), (.10, .008), (.095, .014), (.082, .014), (.078, .009), (1e-4, .009)], g, (0, 0, .1), (90, 0, 0), n=44, k=1)]
    return c + paw(.105, d, (0, -.012, .098), depth=.012)


def bag():
    """Einkaufskorb mit Herz."""
    m, d = mat("fabric_bag", "EC8C78"), mat("fabric_bag2", "F6EBDA")
    return [pillow((.24, .13, .20), m, (0, 0, .10), e=(.3, .4)), tube([(-.06, -.02, .18), (-.055, -.02, .26), (0, -.02, .285), (.055, -.02, .26), (.06, -.02, .18)], .012, d), cut(HEART * .10, .02, d, (0, -.066, .10), bevel=.007)]


def tasks():
    """Klemmbrett mit drei Haekchen fuer die Tagesaufgaben."""
    p = [box((.21, .022, .27), mat("wood_board", "C08A54"), (0, 0, .135), .012), box((.175, .012, .215), mat("plain_paper", "FFFDF6"), (0, -.014, .122), .006), box((.085, .03, .035), mat("metal_gold", GOLD), (0, -.012, .262), .010)]
    for i, c in enumerate((TEAL, CORAL, GOLD)):
        z = .185 - i * .062
        p += [tube([(-.066, -.024, z + .002), (-.050, -.024, z - .014), (-.022, -.024, z + .020)], .0075, mat("plain_check" + str(i), c), n=8, k=2), tube([(.0, -.023, z), (.066, -.023, z)], .006, mat("plain_line", "CDB9A2"), n=8, k=1)]
    return p


def chest():
    w, g = mat("wood_chest", "C08A54"), mat("metal_gold", GOLD)
    return [box((.26, .17, .12), w, (0, 0, .06), .02), pillow((.28, .19, .13), mat("wood_chest2", "D9A066"), (0, 0, .135), e=(.5, .3)), box((.055, .03, .06), g, (0, -.092, .115), .01)] + [box((.026, .196, .19), g, (s * .085, 0, .105), .01) for s in (-1, 1)]


def hand():
    m = mat("plain_hand", "FFD9BC")
    f = [tube([(x, 0, .10), (x * 1.25, -.008, .10 + ln)], [.022, .019], m, k=3) for x, ln in ((-.045, .095), (-.015, .115), (.016, .108), (.045, .085))]
    return [pillow((.13, .05, .13), m, (0, 0, .07), e=(.6, .6)), tube([(-.045, 0, .04), (-.095, -.01, .08), (-.105, -.015, .115)], [.024, .022, .019], m)] + f + [lathe([(.052, -.03), (.056, -.02), (.054, .012), (.046, .016)], mat("fabric_cuff", TEAL), n=24, k=2, scale=(1, .6, 1)), cut(HEART * .055, .012, mat("ceramic_loveheart", "F0708A"), (.0, -.028, .07), bevel=.004)]


def note():
    m = mat("ceramic_note", TEAL)
    return [ball((.09, .06, .07), m, (s, 0, z), (0, -20, 0)) for s, z in ((-.07, .035), (.075, .06))] + [tube([(-.032, 0, .04), (-.032, 0, .20)], .012, m, k=1), tube([(.113, 0, .065), (.113, 0, .23)], .012, m, k=1),
            tube([(-.035, 0, .195), (.04, 0, .205), (.115, 0, .225)], .022, m)]


ITEMS = [bowl_ceramic, bowl_wood, bowl_premium, bowl_gold, bowl_water, fountain, water_fill, water_stream, fill_dry, fill_wet, fill_fish, fill_biscuit, fill_premium,
         food_dry, food_wet, treat_fish, biscuits, treat_premium, collar_blue, collar_red, collar_bow, collar_tag, collar_gold, collar_gem,
         toy_ball, toy_plush, toy_feather, toy_feather_held, toy_mouse, toy_fish, brush, brush_premium, shampoo, foam, heart, friends, star, drop, moon, coin, bag, chest, tasks, hand, note]
