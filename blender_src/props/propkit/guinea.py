"""Das Meerschweinchen-Gehege und alles, was hineinpasst.

Das Gehege selbst ist in Metern des Wohnzimmers gebaut, sein Inhalt in Meerschweinchen-Metern: Das Tier ist dort gut
0,9 hoch, 0,75 breit und 1,2 lang; das Spiel verkleinert Tier und Einrichtung gemeinsam.
"""
import numpy as np
from .kit import *
from . import hamster
from .hamster import _arch, _dish, _dome, _litter_bag, _pile, _sack

GOLD, TEAL, CORAL, CREAM, SAGE = "F2BC4B", "5FA8A8", "EC8C78", "FBF3E6", "9DBB82"
WOOD, DARK, LIGHT, HAY = "D9A066", "A8703F", "E8BE8A", "DDBB62"
# Innenmass des Geheges in Metern (Breite, Tiefe, Hoehe) und Hoehe der Einstreu ueber dem Zimmerboden; passend zu
# game/room/guinea_pen.tscn
INSIDE, FLOOR_AT = (2.5, 1.4, .46), .30


def pen():
    """Grosses, oben offenes Gehege: Holzwanne auf Fuesschen, darueber niedrige Scheiben zwischen runden Pfosten."""
    w, d, h = INSIDE
    wood, dark, light = mat("wood_body", WOOD), mat("wood_leg", DARK), mat("wood_light", LIGHT)
    glass = mat("pane_clear", "DFF1F2", .03)
    t, z1 = .05, FLOOR_AT + .11
    p = [box((w + .10, d + .10, .06), wood, (0, 0, FLOOR_AT - .06), .02)]
    p += [tube([(sx * x, sy * (d / 2 - .06), .25), (sx * x, sy * (d / 2 - .04), .0)], [.055, .038], dark, k=2) for sx in (-1, 1) for sy in (-1, 1) for x in (.42, w / 2 - .08)]
    for s in (-1, 1):
        p += [box((w + 2 * t, t, z1 - .16), light, (0, s * (d / 2 + t / 2), (.16 + z1) / 2), .018), box((t, d, z1 - .16), light, (s * (w / 2 + t / 2), 0, (.16 + z1) / 2), .018)]
        p += [box((w + .13, .066, .035), wood, (0, s * (d / 2 + .025), z1), .015), box((.066, d + .13, .035), wood, (s * (w / 2 + .025), 0, z1), .015)]
    # Vorn ein gemaltes Moehrenband
    for i in range(5):
        x = (i - 2) * .46
        p += [ball((.105, .02, .05), mat("plain_carrot", "F08A3C"), (x, -d / 2 - t - .004, .285), (0, 18, 0), (12, 8)), ball((.05, .02, .022), mat("fabric_leaf", "7DB35A"), (x - .062, -d / 2 - t - .004, .310), (0, -20, 0), (8, 6)),
              ball((.05, .02, .022), mat("fabric_leaf", "7DB35A"), (x - .066, -d / 2 - t - .004, .292), (0, 40, 0), (8, 6))]
    top = FLOOR_AT + h
    out = {"pen": p}
    for sx in (-1, 1):
        for sy in (-1, 1):
            out[f"post_{len(out)}"] = [tube([(sx * (w / 2 + .02), sy * (d / 2 + .02), z1), (sx * (w / 2 + .02), sy * (d / 2 + .02), top + .01)], .030, wood, k=1), ball(.085, mat("ceramic_knob", CORAL), (sx * (w / 2 + .02), sy * (d / 2 + .02), top + .035), n=(16, 10))]
    for s in (-1, 1):
        # Auch die Leisten sind eigene Objekte: Sie werden durchscheinend, wenn sie vor dem Tier sind
        out[f"post_{len(out)}"] = [box((w, .032, .032), wood, (0, s * (d / 2 + .02), top), .014)]
        out[f"post_{len(out)}"] = [box((.032, d, .032), wood, (s * (w / 2 + .02), 0, top), .014)]
        p += [box((w, .006, top - z1), glass, (0, s * (d / 2 + .02), (top + z1) / 2), .001), box((.006, d, top - z1), glass, (s * (w / 2 + .02), 0, (top + z1) / 2), .001)]
    return out


# --- Heu --------------------------------------------------------------------------------------------------------------

def _hay(center, size, count, seed, length=.42):
    """Lockerer Heuballen: weicher Kern, darueber viele Halme in drei Toenen."""
    rng = np.random.default_rng(seed)
    c, s = np.array(center, float), np.array(size, float)
    p = [ball(tuple(s * .88), mat("fabric_hay", HAY), tuple(c), n=(20, 12))]
    tones = [mat("fabric_hay" + k, k) for k in ("E9CC7C", "CFA94F", "B8B865")]
    for i in range(count):
        u = rng.normal(size=3)
        u /= np.linalg.norm(u)
        u[2] = abs(u[2]) if rng.random() < .75 else u[2]
        a = c + u * s / 2 * rng.uniform(.80, 1.0)
        way = np.cross(u, rng.normal(size=3))
        way = way / np.linalg.norm(way) + u * rng.uniform(-.1, .5)
        l = length * rng.uniform(.6, 1.2)
        p.append(tube([tuple(a - way * l / 2), tuple(a + u * .035), tuple(a + way * l / 2)], [.007, .012, .005], tones[i % 3], n=4, k=2))
    return p


def pig_hay_rack():
    """Heuraufe aus Holz, prall gefuellt."""
    wood, light = mat("wood_body", WOOD), mat("wood_light", LIGHT)
    p = _hay((0, 0, .66), (1.25, .62, .74), 130, 1)
    for s in (-1, 1):
        p += [tube([(s * .72, -.30, .02), (s * .72, 0, .62), (s * .72, .30, .02)], .055, wood, k=1), tube([(s * .72, -.36, 1.02), (s * .72, 0, .42), (s * .72, .36, 1.02)], .048, wood, k=1)]
        p += [box((1.56, .07, .07), wood, (0, s * .36, 1.02), .03)]
        p += [tube([(x, s * .36, 1.02), (x, s * .05, .42)], .026, light, n=8, k=1) for x in np.linspace(-.56, .56, 6)]
    return p + [box((1.56, .10, .08), wood, (0, 0, .40), .03), cut(HEART * .22, .04, mat("ceramic_loveheart", "F0708A"), (0, -.42, 1.02), bevel=.012)]


def pig_hay_wagon():
    """Kleiner Heuwagen mit vier Raedern."""
    paint, rim = mat("ceramic_wagon", "7FB3B0"), mat("ceramic_rim", "FFF7EC")
    p = [box((1.50, .80, .10), paint, (0, 0, .30), .04)] + _hay((0, 0, .72), (1.42, .76, .80), 150, 2)
    for s in (-1, 1):
        p += [box((1.54, .06, .10), paint, (0, s * .40, .62), .03), box((.06, .80, .10), paint, (s * .75, 0, .62), .03)]
        p += [box((.05, .05, .36), paint, (x, s * .40, .46), .02) for x in (-.70, -.35, 0, .35, .70)]
        for x in (-.48, .48):
            p += [lathe([(1e-4, -.05), (.20, -.05), (.24, -.03), (.24, .03), (.20, .05), (1e-4, .05)], rim, (x, s * .48, .24), (90, 0, 0), n=28, k=1), ball((.14, .06, .14), mat("metal_gold", GOLD), (x, s * .54, .24), n=(14, 8))]
    return p + [cut(STAR * .24, .04, mat("metal_gold", GOLD), (0, -.44, .50), bevel=.012)]


# --- Haeuschen und Verstecke ----------------------------------------------------------------------------------------------

def pig_house_wood():
    """Breites Holzhaus mit Flachdach und Dachterrassen-Gras."""
    w, d, h = 1.95, 1.70, 1.22
    wood, light = mat("wood_body", WOOD), mat("wood_light", LIGHT)
    arc = [(np.cos(a) * .60, .60 + np.sin(a) * .48) for a in np.linspace(0, np.pi, 13)]
    front = [(-w / 2, 0), (-.60, 0)] + arc[::-1] + [(.60, 0), (w / 2, 0), (w / 2, h), (-w / 2, h)]
    p = [cut(np.array(front), .08, light, (0, -d / 2, 0), bevel=.014, k=1), box((w, .08, h), light, (0, d / 2, h / 2), .02)]
    p += [box((.08, d, h), wood, (s * (w / 2 - .04), 0, h / 2), .02) for s in (-1, 1)]
    p += [box((w + .24, d + .24, .10), wood, (0, 0, h + .04), .04), pillow((w + .10, d + .10, .16), mat("fabric_moss", "93B76B"), (0, 0, h + .12), e=(.35, .5))]
    rng = np.random.default_rng(3)
    for _ in range(46):
        x, y, a = rng.uniform(-.92, .92), rng.uniform(-.8, .8), rng.uniform(0, 2 * np.pi)
        p.append(tube([(x, y, h + .16), (x + np.cos(a) * .03, y + np.sin(a) * .03, h + .27), (x + np.cos(a) * .10, y + np.sin(a) * .10, h + .35)], [.018, .013, .004], mat("fabric_grass", "7DA955"), n=5, k=2))
    for x, y, c in ((-.6, -.55, "F6B95A"), (.45, -.62, "F0708A"), (.72, .1, "FFF7EC"), (-.2, .2, "F0708A")):
        p += [ball((.09, .035, .05), mat("fabric_petal" + c, c), (x + np.cos(a) * .06, y + np.sin(a) * .06, h + .27), (0, 0, np.degrees(a)), (8, 6)) for a in np.linspace(0, 2 * np.pi, 5, False)] + [ball(.055, mat("fabric_core", GOLD), (x, y, h + .285), n=(8, 6))]
    p.append(tube([(.62, -d / 2 - .04, 0)] + [(np.cos(a) * .62, -d / 2 - .04, .60 + np.sin(a) * .50) for a in np.linspace(0, np.pi, 9)] + [(-.62, -d / 2 - .04, 0)], .042, wood, k=3, n=8))
    return p + paw(.24, mat("wood_leg", DARK), (.0, -d / 2 - .05, 1.06), depth=.03)


def pig_house_willow():
    """Weidenhoehle: geflochtene Kuppel."""
    shell, edge = _dome(1.06, 1.0, 1.34, .08, (.62, 1.06), mat("wood_basket", "C99A62"), .62)
    p = [shell, tube(edge, .075, mat("wood_leg", DARK), k=2, n=10)]
    half = np.arcsin(.62 / 1.06)
    for i in range(1, 9):                                               # umlaufende Weidenruten
        el = i / 9 * np.pi / 2
        z, c = 1.34 * np.sin(el), np.cos(el) ** .8
        a0 = half * max(0., 1 - (z / 1.10) ** 3) ** .4 if z < 1.10 else 0.
        a = np.linspace(a0, 2 * np.pi - a0, 34)
        wob = .022 * np.sin(np.arange(34) * np.pi / 1.0 + i * np.pi)
        p.append(tube([(np.sin(q) * (1.07 * c + k), -np.cos(q) * (1.01 * c + k), z + .02) for q, k in zip(a, wob)], .040, mat("wood_rod" + str(i % 2), ("D9AE78", "B98753")[i % 2]), k=2, n=6))
    return p + [pillow((1.5, 1.35, .10), mat("plush_floor", "F3E6C8"), (0, .04, .04), e=(.6, .8))]


def pig_house_castle():
    """Schloesschen mit zwei Tuermen."""
    wall, roof, trim = mat("ceramic_wall", "F7EBD8"), mat("ceramic_roof", "8C9BD0"), mat("ceramic_trim", "E3B98C")
    w, d, h = 1.95, 1.60, 1.25
    arc = [(np.cos(a) * .60, .58 + np.sin(a) * .48) for a in np.linspace(0, np.pi, 13)]
    front = [(-w / 2, 0), (-.60, 0)] + arc[::-1] + [(.60, 0), (w / 2, 0), (w / 2, h), (-w / 2, h)]
    p = [cut(np.array(front), .09, wall, (0, -d / 2, 0), bevel=.014, k=1), box((w, .09, h), wall, (0, d / 2, h / 2), .02)] + [box((.09, d, h), wall, (s * (w / 2 - .045), 0, h / 2), .02) for s in (-1, 1)]
    p += [box((w + .10, d + .10, .10), trim, (0, 0, h), .03)] + [box((.24, .14, .20), wall, (x, s * (d / 2 - .02), h + .13), .03) for x in (-.42, 0, .42) for s in (-1, 1)]
    for s in (-1, 1):
        at = (s * .86, -.66, 0)
        p += [lathe([(.27, 0), (.25, .1), (.25, 1.58), (.29, 1.64), (1e-4, 1.66)], wall, at, n=28, k=1), lathe([(.36, 1.62), (.30, 1.72), (.12, 2.12), (1e-4, 2.26)], roof, at, n=28, k=3), ball(.10, mat("metal_gold", GOLD), (at[0], at[1], 2.27), n=(12, 8)),
              ball((.15, .05, .22), mat("ceramic_window", "7C6A8A"), (at[0], at[1] - .245, 1.25), n=(12, 8))]
    p.append(tube([(.62, -d / 2 - .05, 0)] + [(np.cos(a) * .62, -d / 2 - .05, .58 + np.sin(a) * .50) for a in np.linspace(0, np.pi, 9)] + [(-.62, -d / 2 - .05, 0)], .045, trim, k=3, n=8))
    return p + [cut(HEART * .22, .05, mat("ceramic_loveheart", "F0708A"), (0, -d / 2 - .05, 1.16), bevel=.012)]


# --- Tunnel ----------------------------------------------------------------------------------------------------------------

def pig_tunnel_plush():
    """Kuscheltunnel aus Pluesch mit dicken Raendern."""
    p = [_arch(2.1, .66, .42, .09, mat("plush_tunnel", "6FB09B"), lambda x, i: .02 * np.sin(x * 12), cols=33)]
    for s in (-1, 1):
        p.append(tube([(s * 1.06, .71, .0), (s * 1.06, .71, .42)] + [(s * 1.06, np.cos(a) * .71, .42 + np.sin(a) * .71) for a in np.linspace(.25, np.pi - .25, 9)] + [(s * 1.06, -.71, .42), (s * 1.06, -.71, 0)], .10, mat("plush_cream", CREAM), k=3, n=10))
    return p + [cut(HEART * .22, .04, mat("fabric_heart" + c, c), (x, -.76, .44), (0, 0, 0), .012) for x, c in ((-.6, "F0708A"), (0, "F6B95A"), (.6, "F0708A"))]


def pig_tunnel_bridge():
    """Biegsame Holzbruecke, als Bogen aufgestellt: untendurch geht es flott."""
    p, dark = [], mat("wood_leg", DARK)
    for i, a in enumerate(np.linspace(0, np.pi, 17)):
        y, z = np.cos(a) * .76, .30 + np.sin(a) * .80
        p.append(tube([(-.95, y, z), (.95, y, z)], .072, mat("wood_log" + str(i % 3), ("C08A54", "D9A066", "B07A48")[i % 3]), n=10, k=1))
        p += [ball((.02, .115, .115), mat("wood_light", LIGHT), (s * .955, y, z), n=(10, 6)) for s in (-1, 1)]
    for y in (-.76, .76):
        p += [tube([(-.95, y, z), (.95, y, z)], .072, mat("wood_log0", "C08A54"), n=10, k=1) for z in (.075, .19)]
    return p + [tube([(x, np.cos(a) * .845, .30 + np.sin(a) * .885) for a in np.linspace(0, np.pi, 13)], .022, dark, k=2, n=6) for x in (-.6, .6)]


def pig_tunnel_hay():
    """Heutunnel: Man kann hindurchlaufen und daran zupfen."""
    p = [_arch(1.9, .66, .42, .15, mat("fabric_hay", HAY), lambda x, i: .03 * np.sin(i * 2.1 + x * 5), cols=21)]
    rng = np.random.default_rng(8)
    tones = [mat("fabric_hay" + k, k) for k in ("E9CC7C", "CFA94F", "B8B865")]
    for i in range(170):
        a, x, l = rng.uniform(.02, np.pi - .02), rng.uniform(-.88, .88), rng.uniform(.25, .5)
        r, t = .82, rng.uniform(-1, 1)
        at = lambda dx, da, up: (x + dx, np.cos(a + da) * (r + up), .42 + np.sin(a + da) * (r + up))
        p.append(tube([at(-l / 2, -t * .3, -.01), at(0, 0, .03), at(l / 2, t * .3, .01)], [.006, .012, .005], tones[i % 3], n=4, k=2))
    return p + [ball((.14, .05, .09), mat("fabric_petal" + c, c), (x, np.cos(a) * .86, .42 + np.sin(a) * .86), (90 - np.degrees(a), 0, 40 * i), (8, 6)) for i, (x, a, c) in enumerate(((-.5, 1.2, "F0708A"), (.3, 1.8, "B9A5DB"), (.6, .9, "FFF7EC"), (-.1, 2.3, "F0708A")))]


# --- Naepfe und Futter -------------------------------------------------------------------------------------------------------

def pig_bowl_ceramic():
    return _dish(mat("ceramic_dish2", "F3B7A0"), mat("ceramic_in", "F7F1E6"), .38, .20) + [ball((.13, .03, .06), mat("plain_carrot", "F08A3C"), (.02, -.385, .10), (0, 20, 0), (10, 8)), ball((.07, .03, .03), mat("fabric_leaf", "7DB35A"), (-.06, -.385, .135), (0, -30, 0), (8, 6))]


def pig_bowl_wood():
    return _dish(mat("wood_leg", DARK), mat("wood_light", LIGHT), .40, .19, wave=lambda a, i: .03 * np.sin(6 * a)) + [cut(HEART * .15, .03, mat("ceramic_loveheart", "F0708A"), (0, -.405, .10), bevel=.008)]


def pig_bowl_gold():
    gold = mat("metal_gold", GOLD)
    return _dish(mat("ceramic_pearl", "FFF7EC"), mat("ceramic_in2", "FCE7DC"), .40, .22) + [lathe([(.37, .215), (.415, .215), (.415, .238), (.37, .238)], gold, n=36, k=1, ring=True), lathe([(.34, 0), (.42, 0), (.41, .04), (.34, .04)], gold, n=36, k=1, ring=True), cut(STAR * .15, .03, gold, (0, -.41, .12), bevel=.007)]


def pig_bowl_water():
    return _dish(mat("ceramic_waterbowl", "7FB3D0"), mat("ceramic_in3", "DDF0F6"), .40, .20) + [ball((.07, .03, .09), mat("ceramic_dropmark", "EAF7FC"), (0, -.405, .10), n=(10, 8))]


def pig_water():
    """Wasserstand im Napf."""
    return [lathe([(.20, 0), (.27, .035), (.315, .075), (1e-4, .078)], mat("glass_water", "6FC3E0", .62), n=30, k=2)]


def pig_fill_pellets():
    return _pile([((.10, .045, .045), mat("plain_pellet", "9A8B52")), ((.09, .045, .045), mat("plain_pellet2", "B7A468")), ((.10, .045, .045), mat("plain_pellet3", "7F8A4B"))], 44, 5, .27, .085)


def pig_fill_veg():
    p = [ball((.52, .52, .10), mat("fabric_salad", "9CC46B"), (0, 0, .095), n=(16, 8))]
    p += [box((.20, .055, .055), mat("plain_carrot", "F08A3C"), (np.cos(a) * .12, np.sin(a) * .12, .16 + .02 * (i % 2)), .018, (0, 10, np.degrees(a) + 60)) for i, a in enumerate(np.linspace(0, 2 * np.pi, 6, False))]
    return p + [box((.13, .10, .05), mat("plain_pepper", "E8604C"), (x, y, .20), .02, (15, 10, r)) for x, y, r in ((.04, .05, 20), (-.09, -.05, 80))] + [ball((.16, .13, .03), mat("fabric_leaf", "7DB35A"), (.10, -.10, .18), (15, -15, 30), (10, 6))]


def pig_fill_herbs():
    rng = np.random.default_rng(6)
    p = [ball((.48, .48, .10), mat("fabric_herb", "7FAE5E"), (0, 0, .09), n=(16, 8))]
    for i in range(26):
        a, q = i * 2.4, .23 * np.sqrt((i + .5) / 26)
        p.append(ball((.16, .07, .02), mat("fabric_herb" + str(i % 3), ("6FA04A", "93C06A", "5E9150")[i % 3]), (np.cos(a) * q, np.sin(a) * q, .15 + .04 * (1 - q / .23)), (rng.uniform(-30, 30), rng.uniform(-45, 10), np.degrees(a)), (8, 5)))
    return p + [ball((.09, .09, .05), mat("fabric_dandelion", "F6C93F"), (x, y, .21), n=(10, 6)) for x, y in ((.06, .02), (-.08, .07), (0, -.11))]


def pig_food_pellets():
    return _sack("CFE0B8", "6FA04A", [ball((.24, .03, .13), mat("fabric_badge2", CREAM), (0, -.152, .26), n=(16, 10)), ball((.13, .03, .06), mat("plain_carrot", "F08A3C"), (.01, -.17, .255), (0, 20, 0), (10, 8)), ball((.06, .03, .03), mat("fabric_leaf", "7DB35A"), (-.07, -.17, .285), (0, -30, 0), (8, 6))])


def pig_food_veg():
    wood = mat("wood_light", LIGHT)
    p = [box((.62, .42, .04), wood, (0, 0, .03), .012)]
    for s in (-1, 1):
        p += [box((.62, .035, .07), wood, (0, s * .20, z), .012) for z in (.08, .18)] + [box((.035, .42, .07), wood, (s * .30, 0, z), .012) for z in (.08, .18)]
    p += [lathe([(1e-4, 0), (.028, .05), (.055, .24), (.05, .29), (1e-4, .31)], mat("plain_carrot", "F08A3C"), (x, y, .12), r, n=14) for x, y, r in ((-.16, -.04, (10, -20, 0)), (-.04, -.08, (16, 6, 0)))]
    p += [ball((.15, .09, .045), mat("fabric_leaf", "7DB35A"), (x, -.03, z), (0, a, 0), (10, 7)) for x, z, a in ((-.30, .45, 60), (-.21, .50, 100), (.0, .46, 80))]
    return p + [ball((.20, .19, .20), mat("plain_pepper", "E8604C"), (.13, -.03, .25), n=(16, 10)), tube([(.13, -.03, .33), (.14, -.03, .40)], .018, mat("fabric_leaf", "7DB35A"), n=6, k=1), ball((.26, .22, .18), mat("fabric_salad", "9CC46B"), (.06, .10, .27), n=(14, 10)), ball((.10, .30, .10), mat("plain_cucumber2", "6FA04A"), (.23, .06, .25), (15, 0, 10), n=(12, 10))]


def pig_food_herbs():
    pot = lathe([(.15, 0), (.20, .02), (.24, .24), (.27, .25), (.27, .31), (.23, .32), (1e-4, .29)], mat("ceramic_pot", "E39B7B"), n=30, k=2)
    p = [pot]
    rng = np.random.default_rng(9)
    for i in range(22):
        a, q = i * 2.4, .17 * np.sqrt((i + .5) / 22)
        x, y = np.cos(a) * q, np.sin(a) * q
        top = (x * 2.0, y * 2.0, .56 + rng.uniform(-.06, .08))
        p += [tube([(x, y, .29), (x * 1.3, y * 1.3, .44), top], .010, mat("fabric_stem", "6FA04A"), n=5, k=2), ball((.13, .09, .035), mat("fabric_herb" + str(i % 3), ("6FA04A", "93C06A", "5E9150")[i % 3]), top, (rng.uniform(-30, 30), rng.uniform(-30, 30), np.degrees(a)), (8, 6))]
    return p + [ball((.10, .10, .06), mat("fabric_dandelion", "F6C93F"), at, n=(10, 7)) for at in ((-.10, -.18, .60), (.18, -.10, .62), (.02, .05, .68))]


# --- Spielzeug --------------------------------------------------------------------------------------------------------------------

def pig_toy_ball():
    """Weidenball mit Gloeckchen und Kraeutern."""
    p, r, c = [], .30, np.array([0, 0, .31])
    for i in range(9):
        q, f = i * .7, i * 1.1
        u = np.array([np.cos(q) * np.cos(f), np.sin(q) * np.cos(f), np.sin(f)])
        a = np.cross(u, [.3, .5, .8])
        a /= np.linalg.norm(a)
        b = np.cross(u, a)
        p.append(tube([tuple(c + (a * np.cos(t) + b * np.sin(t)) * r * (1 + .02 * (i % 3))) for t in np.linspace(0, 2 * np.pi, 16, False)], .024, mat("wood_rod" + str(i % 2), ("D9AE78", "B98753")[i % 2]), closed=True, k=2, n=6))
    return p + [ball(.17, mat("metal_gold", GOLD), tuple(c), n=(14, 10)), ball((.16, .07, .03), mat("fabric_leaf", "7DB35A"), (.10, -.24, .52), (30, 20, 30), (8, 6)), ball((.16, .07, .03), mat("fabric_leaf", "7DB35A"), (-.02, -.22, .56), (30, -20, -30), (8, 6))]


def pig_toy_mat():
    """Schnueffelwiese: Stoffstreifen, zwischen denen Leckerchen stecken."""
    rng = np.random.default_rng(5)
    p = [pillow((1.30, .95, .07), mat("fabric_mat", "7FA98C"), (0, 0, .035), e=(.4, .5))]
    tones = ("9CC46B", "BFDB8E", "7DB35A", "F6B95A", "F0A3AE")
    for i, x in enumerate(np.linspace(-.54, .54, 10)):
        for j, y in enumerate(np.linspace(-.36, .36, 7)):
            a, t = rng.uniform(0, 2 * np.pi), tones[int(rng.choice(5, p=[.3, .25, .25, .1, .1]))]
            x1, y1 = x + rng.uniform(-.03, .03), y + rng.uniform(-.03, .03)
            p.append(tube([(x1, y1, .06), (x1 + np.cos(a) * .03, y1 + np.sin(a) * .03, .16), (x1 + np.cos(a) * .11, y1 + np.sin(a) * .11, .19)], [.034, .032, .018], mat("fabric_strip" + t, t), n=6, k=2, flat=.35))
    return p + [ball((.09, .05, .05), mat("plain_carrot", "F08A3C"), (x, y, .13), (0, 0, a), (8, 6)) for x, y, a in ((-.35, -.2, 30), (.1, .1, 100), (.42, -.12, 60), (-.1, -.3, 10))]


def pig_toy_carrot():
    """Hoelzerne Knabbermoehre."""
    p = [lathe([(1e-4, -.46), (.05, -.42), (.11, -.15), (.165, .22), (.15, .34), (1e-4, .37)], mat("wood_carrot", "EE9350"), (0, 0, .165), (0, 90, 0), n=26)]
    p += [tube([(x, np.cos(a) * r, .165 + np.sin(a) * r) for a in np.linspace(.4, 2.2, 6)], .010, mat("wood_groove", "C9703A"), n=5, k=2) for x, r in ((.22, .167), (.02, .143), (-.18, .112))]
    return p + [tube([(.34, 0, .17), (.50, y * .6, .22 + z * .5), (.68, y, .20 + z)], [.03, .045, .02], mat("wood_green", "7DA955"), n=7, k=3) for y, z in ((-.13, .02), (0, .14), (.13, .02))]


# --- Dekoration ---------------------------------------------------------------------------------------------------------------------

def pig_deco_grass():
    """Grasbueschel mit Gaensebluemchen im Toepfchen."""
    rng = np.random.default_rng(2)
    p = [lathe([(.26, 0), (.32, .03), (.36, .24), (.38, .26), (.34, .28), (1e-4, .24)], mat("ceramic_pot2", "9CC4C0"), n=30, k=2)]
    for i in range(60):
        a, q = i * 2.4, .30 * np.sqrt((i + .5) / 60)
        x, y, l = np.cos(a) * q, np.sin(a) * q, rng.uniform(.45, .72)
        p.append(tube([(x, y, .24), (x * 1.3, y * 1.3, .24 + l * .6), (x * 2.0, y * 2.0, .24 + l)], [.022, .017, .004], mat("fabric_grass" + str(i % 2), ("7DA955", "9CC46B")[i % 2]), n=5, k=2))
    for x, y, z in ((-.25, -.25, .82), (.22, -.30, .92), (.05, .12, 1.0)):
        p += [tube([(x * .4, y * .4, .24), (x, y, z)], .012, mat("fabric_stem", "6FA04A"), n=5, k=1)] + [ball((.10, .035, .05), mat("fabric_daisy", "FFFDF6"), (x + np.cos(a) * .065, y, z + np.sin(a) * .065), (0, -np.degrees(a), 0), (8, 6)) for a in np.linspace(0, 2 * np.pi, 8, False)] + [ball(.075, mat("fabric_core", GOLD), (x, y - .02, z), n=(10, 8))]
    return p


def pig_deco_mushrooms():
    """Drei Holzpilze auf Moos."""
    p = [pillow((1.0, .70, .12), mat("fabric_moss", "93B76B"), (0, 0, .05), e=(.8, .9))]
    for x, y, k, c in ((-.20, .02, 1.0, "E0705C"), (.20, .08, .72, "F6B95A"), (.10, -.20, .50, "E0705C")):
        p += [lathe([(.10 * k, .05), (.085 * k, .30 * k), (.10 * k, .52 * k), (1e-4, .54 * k)], mat("wood_stem", "F3E3CB"), (x, y, 0), n=20), lathe([(.10 * k, .48 * k), (.29 * k, .46 * k), (.31 * k, .54 * k), (.22 * k, .70 * k), (1e-4, .78 * k)], mat("wood_cap" + c, c), (x, y, 0), n=28)]
        p += [ball((.09 * k, .09 * k, .03), mat("wood_dot", "FFF7EC"), (x + np.cos(a) * .19 * k, y + np.sin(a) * .19 * k, .695 * k), (np.sin(a) * -40, np.cos(a) * 40, 0), (8, 6)) for a in (-2.2, -1.0, .3, 1.8)]
    return p


def pig_deco_flags():
    """Wimpelkette zwischen zwei Staeben, steht hinten an der Scheibe."""
    wood = mat("wood_body", WOOD)
    p = []
    for s in (-1, 1):
        p += [tube([(s * 1.15, 0, .0), (s * 1.15, 0, 1.45)], .035, wood, k=1), ball(.12, mat("ceramic_knob", CORAL), (s * 1.15, 0, 1.48), n=(12, 8)), lathe([(.17, 0), (.17, .04), (.05, .09), (1e-4, .09)], wood, (s * 1.15, 0, 0), n=20, k=1)]
    line = lambda t: (-1.15 + 2.3 * t, 0, 1.38 - .28 * 4 * t * (1 - t))
    p.append(tube([line(t) for t in np.linspace(0, 1, 9)], .012, mat("fabric_string", CREAM), n=5, k=2))
    for i, c in enumerate(("EC8C78", "F6B95A", "5FA8A8", "B9A5DB", "9CC46B", "F0708A", "F6B95A")):
        x, _, z = line((i + .8) / 7.6)
        p.append(cut(np.array([(-.12, 0), (.12, 0), (0, -.27)]), .015, mat("fabric_flag" + c, c), (x, 0, z), bevel=.004, k=1))
    return p


# --- Einstreu ---------------------------------------------------------------------------------------------------------------------------

def _bedding(*what, **how):
    """Wie beim Hamster, nur fuer die groessere Flaeche."""
    before = hamster.FLOOR
    hamster.FLOOR = (INSIDE[0] / .30, INSIDE[1] / .30)
    try:
        return hamster._bedding(*what, **how)
    finally:
        hamster.FLOOR = before


def pig_bedding_flakes():
    return _bedding("fabric", "E9D3AC", ("F5E3C1", "DDBF8E", "FBF0DA"), 4, .16, .07, 520)


def pig_bedding_fleece():
    """Fleecedecke mit Pfoten und Herzen."""
    w, d = INSIDE[0] / .30, INSIDE[1] / .30
    parts = _bedding("plush", "8DBFAE", ("A9D2C4",), 5, .05, .04, 160)
    for x in np.linspace(-w / 2 + .8, w / 2 - .8, 6):
        for j, y in enumerate(np.linspace(-d / 2 + .7, d / 2 - .7, 4)):
            off = .55 if j % 2 else -.1
            if abs(x + off) < w / 2 - .3:
                parts.append(cut(HEART * .26, .012, mat("plush_pattern" + str(j % 2), ("FBF3E6", "F3B7A0")[j % 2]), (x + off, y, .045), (-90, 0, 25 * (j - 1)), .004))
    return parts


def pig_bedding_meadow():
    return _bedding("fabric", "D6C58A", ("E9CC7C", "CFA94F", "A9BF6E", "F0DDB6", "F0A3AE"), 6, .30, .028, 620)


def pig_litter_flakes():
    return _litter_bag("E3C48D", "C9A15C", [box((.13, .02, .06), mat("fabric_flake" + c, c), (x, -.19, z), .008, (0, a, 0)) for x, z, a, c in ((-.08, .46, 25, "DDBF8E"), (.05, .44, -20, "C9A15C"), (-.03, .36, 8, "DDBF8E"), (.09, .34, 60, "C9A15C"))])


def pig_litter_fleece():
    """Zusammengerollte Fleecedecke mit Schleife."""
    m = mat("plush_roll", "8DBFAE")
    p = [tube([(-.36, 0, .22), (.36, 0, .22)], .215, m, n=26, k=1)]
    p += [tube([(s * .365, np.cos(a) * (.03 + .024 * a), .22 + np.sin(a) * (.03 + .024 * a)) for a in np.linspace(0, 7, 26)], .014, mat("plush_cream", CREAM), n=6, k=1) for s in (-1, 1)]
    p += [tube([(0, np.cos(a) * .225, .22 + np.sin(a) * .225) for a in np.linspace(0, 2 * np.pi, 18, False)], .032, mat("fabric_band", CORAL), closed=True, k=2, n=8)]
    return p + [ball((.16, .07, .10), mat("fabric_band", CORAL), (s * .08, -.20, .36), (0, s * 25, 0), (10, 8)) for s in (-1, 1)] + [cut(HEART * .15, .02, mat("plush_pattern1", "F3B7A0"), (s * .20, -.215, .22), bevel=.006) for s in (-1, 1)]


def pig_litter_meadow():
    return _litter_bag("9DBB82", GOLD, [ball((.11, .03, .055), mat("fabric_petal", "F0708A"), (np.cos(a) * .07, -.19, .41 + np.sin(a) * .07), (0, -np.degrees(a), 0), (8, 6)) for a in np.linspace(0, 2 * np.pi, 6, False)] + [ball((.07, .04, .07), mat("fabric_core", GOLD), (0, -.20, .41), n=(10, 8))])


ROOM = [pen]
PEN = [pig_hay_rack, pig_hay_wagon, pig_house_wood, pig_house_willow, pig_house_castle, pig_tunnel_plush, pig_tunnel_bridge, pig_tunnel_hay,
       pig_bowl_ceramic, pig_bowl_wood, pig_bowl_gold, pig_bowl_water, pig_water, pig_fill_pellets, pig_fill_veg, pig_fill_herbs, pig_food_pellets, pig_food_veg, pig_food_herbs,
       pig_toy_ball, pig_toy_mat, pig_toy_carrot, pig_deco_grass, pig_deco_mushrooms, pig_deco_flags,
       pig_bedding_flakes, pig_bedding_fleece, pig_bedding_meadow, pig_litter_flakes, pig_litter_fleece, pig_litter_meadow]
