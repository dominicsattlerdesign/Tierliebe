"""Die Volieren und alles, was hineinpasst.

Die Volieren sind in Metern des Wohnzimmers gebaut. Ihr Inhalt steht in Papageien-Metern: Der Papagei ist dort knapp
1 hoch und mit offenen Fluegeln gut 1,2 breit. Haengendes ist fuer den Boden gebaut, ueber dem es haengt; das Seil vom
Haken bis zur Decke macht das Spiel, weil die Volieren verschieden hoch sind. Sitzstangen laufen immer laengs X.
"""
import numpy as np
from .kit import *

GOLD, TEAL, CORAL, CREAM, SAND = "F2BC4B", "5FA8A8", "EC8C78", "FBF3E6", "F6EBDA"
WOOD, DARK, LIGHT, BARK = "D9A066", "A8703F", "E8BE8A", "9A7250"
RED, YELLOW, BLUE, GREEN, PINK = "E8604C", "F6C244", "4F9BD8", "7DB35A", "F0A0B4"
ROPE = "E2C79A"
# Innenmass (Breite, Tiefe, Hoehe) in Metern und Hoehe des Innenbodens; passend zu game/data/items/aviary_*.tres
AVIARIES = {"aviary_small": (1.45, 1.0, 1.42), "aviary_large": (1.85, 1.12, 1.62), "aviary_premium": (2.2, 1.24, 1.8)}
FLOOR_AT = .42


def _bars(a, b, z0, z1, material, step=.092, r=.0062):
    """Senkrechte Staebe von a nach b, dazu zwei Querstreben."""
    a, b = np.array(a), np.array(b)
    n = max(int(round(np.linalg.norm(b - a) / step)), 2)
    out = [tube([(*(a + (b - a) * i / n), z0), (*(a + (b - a) * i / n), z1)], r, material, n=6, k=1) for i in range(1, n)]
    for t in (.36, .70):
        z = z0 + (z1 - z0) * t
        out.append(tube([(*a, z), (*b, z)], r * 1.15, material, n=6, k=1))
    return out


def _aviary(size, body, trim, post, bars, knob, leg, tray, crown):
    w, d, h = size
    f, t = FLOOR_AT, .05
    x, y = w / 2 + t / 2, d / 2 + t / 2
    top = f + h
    p = [box((w + 2 * t, d + 2 * t, .27), body, (0, 0, .215), .045), box((w + .16, d + .16, .045), trim, (0, 0, .365), .02)]
    p += [tube([(sx * (w / 2 - .06), sy * (d / 2 - .06), .10), (sx * (w / 2 - .02), sy * (d / 2 - .02), 0)], [.045, .03], leg, k=2) for sx in (-1, 1) for sy in (-1, 1)]
    n = 2 if w < 1.6 else 3
    for i in range(n):                                                  # Schubladen
        cx = (i - (n - 1) / 2) * w / n
        p += [box((w / n - .05, .03, .17), trim, (cx, -d / 2 - t - .006, .215), .014), ball((.05, .035, .05), knob, (cx, -d / 2 - t - .032, .215), n=(14, 8))]
    for s in (-1, 1):                                                   # Wanne mit Sand
        p += [box((w + 2 * t, t, .10), tray, (0, s * y, .425), .016), box((t, d, .10), tray, (s * x, 0, .425), .016)]
    p += [box((w + .02, d + .02, .03), mat("plain_sand", "EBD6AC"), (0, 0, f - .015), .004)]
    rng = np.random.default_rng(3)
    for _ in range(int(w * d * 34)):                                    # ein paar Kiesel und Spaene
        q = rng.uniform(.008, .017)
        p.append(ball((q * 2, q * 1.6, q), mat("plain_grain", str(rng.choice(["D9BE8C", "F6E8C8", "C9A877"]))), (rng.uniform(-.48, .48) * w, rng.uniform(-.48, .48) * d, f + .002), n=(8, 5)))
    out = {"aviary": p}
    z0 = .47
    for name, sx, sy in (("fl", -1, -1), ("fr", 1, -1), ("bl", -1, 1), ("br", 1, 1)):
        out["post_" + name] = [tube([(sx * x, sy * y, z0 - .01), (sx * x, sy * y, top + .01)], .024, post, n=12, k=1)]
    out["side_front"] = _front(x, y, z0, top, bars, trim)
    out["side_front_door"] = _door(y, z0, trim, bars, knob)
    out["side_back"] = _backdrop(w, y, z0, top) + _bars((-x, y - .012), (x, y - .012), z0, top, bars, .185)
    out["side_left"] = _bars((-x, -y), (-x, y), z0, top, bars)
    out["side_right"] = _bars((x, -y), (x, y), z0, top, bars)
    roof = [box((w + .16, t * 1.1, .05), trim, (0, s * y, top + .02), .018) for s in (-1, 1)] + [box((t * 1.1, d + .16, .05), trim, (s * x, 0, top + .02), .018) for s in (-1, 1)]
    m = max(int(round(w / .16)), 2)
    roof += [tube([(-x + 2 * x * i / m, -y, top + .02), (-x + 2 * x * i / m, y, top + .02)], .0062, bars, n=6, k=1) for i in range(1, m)]
    roof += [tube([(-x, 0, top + .02), (x, 0, top + .02)], .014, bars, n=8, k=1)]
    roof += [ball(.062, knob, (sx * x, sy * y, top + .075), n=(16, 10)) for sx in (-1, 1) for sy in (-1, 1)]
    out["side_top"] = roof + crown(w, d, top + .02)
    return out


def _backdrop(w, y, z0, top):
    """Rueckwand mit gemalten Huegeln und Blaettern: ruhig, damit der bunte Papagei davor leuchtet."""
    h = top - z0
    p = [box((w + .02, .014, h), mat("plain_sky", "D6EAE6"), (0, y + .012, z0 + h / 2), .005)]
    for cx, r, k, c, dy in ((-.24, .46, .62, "BFDCC6", .000), (.27, .40, .74, "B1D3B8", -.002), (-.02, .30, .50, "A3C9A8", -.004)):
        a = np.linspace(np.pi, 0, 12)
        pts = np.stack([np.clip(cx + np.cos(a) * r, -.5, .5) * w, np.sin(a) * h * k * .55], 1)
        p.append(cut(np.vstack([pts, [(pts[-1][0], 0), (pts[0][0], 0)]]), .006, mat("plain_hill" + c, c), (0, y + .003 + dy, z0 + .004), bevel=.002, k=1))
    p.append(ball((.20, .008, .20), mat("plain_sun", "FBE7B0"), (.27 * w, y + .002, z0 + h * .80), n=(28, 8)))
    for cx, cz, q in ((-.22, .82, 1.), (.02, .70, .7)):
        p += [ball((.16 * q * f, .008, .10 * q * f), mat("plain_cloud", "F5FAF7"), (cx * w + d * q, y, z0 + h * cz + e * q), n=(20, 8)) for d, e, f in ((-.08, 0, .8), (0, .02, 1.1), (.085, 0, .85))]
    return p


DOOR_WIDE = .21


def _arch(y, b, a=DOOR_WIDE):
    k = a / DOOR_WIDE
    return [(-a, -y - .012, b), (-a, -y - .012, b + .42), (-a * .72, -y - .012, b + .56 * k ** .3), (0, -y - .012, b + .62 * k ** .3), (a * .72, -y - .012, b + .56 * k ** .3), (a, -y - .012, b + .42), (a, -y - .012, b)]


def _arch_height(x, b):
    q = smooth(_arch(0, b)[1:6], 8)
    return float(np.interp(x, q[:, 0], q[:, 2]))


def _front(x, y, z0, z1, bars, trim, step=.092, r=.0062):
    """Vorderseite mit offenem Tuerbogen; das Tuerchen selbst ist ein eigenes Teil."""
    n = max(int(round(2 * x / step)), 2)
    out = []
    for i in range(1, n):
        q = -x + 2 * x * i / n
        out.append(tube([(q, -y, _arch_height(q, z0 + .02) if abs(q) < DOOR_WIDE else z0), (q, -y, z1)], r, bars, n=6, k=1))
    for t in (.36, .70):
        z = z0 + (z1 - z0) * t
        if z < z0 + .64:
            out += [tube([(s * DOOR_WIDE, -y, z), (s * x, -y, z)], r * 1.15, bars, n=6, k=1) for s in (-1, 1)]
        else:
            out.append(tube([(-x, -y, z), (x, -y, z)], r * 1.15, bars, n=6, k=1))
    return out + [tube(_arch(y, z0 + .02), .012, trim, n=8, k=3)]


def _door(y, z0, trim, bars, knob):
    """Tuerchen mit Herzriegel; die Angel ist links."""
    b, a = z0 + .035, DOOR_WIDE - .022
    out = [tube(_arch(y, b, a), .009, trim, n=8, k=3), tube([(-a, -y - .012, b), (a, -y - .012, b)], .009, trim, n=8, k=1), tube([(-a, -y - .012, b + .30), (a, -y - .012, b + .30)], .007, bars, n=6, k=1)]
    out += [tube([(x, -y - .012, b), (x, -y - .012, _arch_height(x, z0 + .02) - .012)], .006, bars, n=6, k=1) for x in (-.115, -.04, .04, .115)]
    return out + [cut(HEART * .075, .024, knob, (a - .005, -y - .024, b + .30), bevel=.007)]


def _hoop(w, d, z, material, tip):
    """Runder Bogen laengs ueber dem Dach."""
    pts = [(np.cos(a) * w * .40, 0, z + np.sin(a) * .20) for a in np.linspace(np.pi, 0, 9)]
    return [tube(pts, .011, material, n=8, k=3), ball(.055, tip, (0, 0, z + .215), n=(16, 10))]


def _gable(w, d, z, material, tip):
    """Kleines Spitzdach aus Leisten."""
    out = []
    for s in (-1, 1):
        out += [tube([(-w * .5, s * d * .42, z), (0, s * d * .16, z + .24), (w * .5, s * d * .42, z)], .012, material, n=8, k=4)]
    out += [tube([(0, -d * .16, z + .24), (0, d * .16, z + .24)], .013, material, n=8, k=1), cut(HEART * .12, .035, tip, (0, -d * .16 - .02, z + .26), bevel=.01)]
    return out


def _dome(w, d, z, material, tip):
    out = []
    for a in np.arange(6) * np.pi / 6:
        c, s = np.cos(a) * w * .30, np.sin(a) * d * .40
        out.append(tube([(-c, -s, z), (-c * .82, -s * .82, z + .17), (0, 0, z + .29), (c * .82, s * .82, z + .17), (c, s, z)], .009, material, n=6, k=4))
    ring = [(np.cos(a) * w * .30, np.sin(a) * d * .40, z) for a in np.arange(16) * np.pi / 8]
    return out + [tube(ring, .013, material, closed=True, n=8, k=2), ball((.07, .07, .055), tip, (0, 0, z + .30), n=(16, 10)), cut(STAR * .13, .03, tip, (0, 0, z + .385), bevel=.009)]


def aviary_small():
    knob = mat("ceramic_knob", CORAL)
    return _aviary(AVIARIES["aviary_small"], mat("wood_body", WOOD), mat("wood_light", LIGHT), mat("wood_post", LIGHT), mat("metal_bar", "F4EFE6"), knob, mat("wood_leg", DARK), mat("wood_tray", WOOD),
                   lambda w, d, z: _hoop(w, d, z, mat("metal_bar", "F4EFE6"), knob))


def aviary_large():
    knob = mat("ceramic_knob", YELLOW)
    return _aviary(AVIARIES["aviary_large"], mat("wood_body", "7FB5B0"), mat("wood_light", "F3EBDD"), mat("wood_post", "F3EBDD"), mat("metal_bar", "FFFFFF"), knob, mat("wood_leg", WOOD), mat("wood_tray", "7FB5B0"),
                   lambda w, d, z: _gable(w, d, z, mat("wood_roof", "F3EBDD"), mat("ceramic_heart", CORAL)))


def aviary_premium():
    gold = mat("metal_gold", GOLD)
    return _aviary(AVIARIES["aviary_premium"], mat("wood_body", "B5566B"), mat("wood_light", "F6F0E4"), gold, mat("metal_bar", "F3D48C"), gold, gold, mat("wood_tray", "F6F0E4"),
                   lambda w, d, z: _dome(w, d, z, gold, gold))


# --- Sitzgelegenheiten -----------------------------------------------------------------------------------------------

def _foot(r, material, h=.10):
    return lathe([(r, 0), (r, h * .5), (r * .9, h), (r * .3, h * 1.15), (0, h * 1.2)], material, n=32)


def _bar(length, z, r, material, cap, x=0., y=.02):
    """Stange, deren Oberkante auf z liegt; y so, dass die Fuesse des Papageis mittig darauf stehen."""
    return [tube([(x - length / 2, y, z - r), (x, y, z - r), (x + length / 2, y, z - r)], r, material, n=14, k=2)] + [ball(r * 2.7, cap, (x + s * length / 2, y, z - r), n=(16, 10)) for s in (-1, 1)]


def perch_wood():
    wood, dark = mat("wood_bar", LIGHT), mat("wood_foot", WOOD)
    return [_foot(.46, dark), tube([(0, .02, .08), (0, .02, 1.30)], [.075, .06], dark, n=16, k=2)] + _bar(1.7, 1.35, .062, wood, mat("ceramic_cap", CORAL)) + [ball((.24, .24, .16), dark, (0, .02, 1.22), n=(18, 10))]


def _bark(points, radius, seed):
    """Knorriger Ast mit Rindenton."""
    ob = tube(points, radius, mat("wood_bark", BARK), n=14, k=6)
    rng = np.random.default_rng(seed)
    k, ph = rng.uniform(4, 9, (3, 3)), rng.uniform(0, 6, 3)
    for v in ob.data.vertices:
        v.co += v.normal * .012 * float(np.sum(np.sin(k @ np.array(v.co) + ph)))
    return ob


def _leaf(at, size, yaw, tilt, color, name="fabric_leaf", k=3):
    """Dickes, freundliches Blatt mit Mittelrippe."""
    out = np.array([(0, -.5), (.2, -.3), (.30, 0), (.2, .32), (0, .5), (-.2, .32), (-.30, 0), (-.2, -.3)]) * size
    ob = cut(out, size * .09, mat(name, color), bevel=size * .035, k=k)
    for v in ob.data.vertices:
        v.co.z += size * .5
        v.co.y -= size * .28 * (v.co.z / size) ** 2 - size * .5 * (v.co.x / size) ** 2
    ob.data.transform(Matrix.Translation(at) @ Matrix.Rotation(np.radians(yaw), 4, "Z") @ Matrix.Rotation(np.radians(tilt), 4, "X"))
    return ob


def perch_branch():
    p = [_foot(.50, mat("wood_foot", "C99A66"), .09), _bark([(0, .05, .05), (.05, .07, .5), (-.03, .05, .95), (0, .02, 1.30)], [.10, .085, .08, .075], 1),
         _bark([(-.92, .02, 1.60), (-.55, .02, 1.42), (-.20, .02, 1.345), (.20, .02, 1.34), (.50, .02, 1.36), (.86, .02, 1.55)], [.035, .055, .07, .07, .055, .035], 2),
         _bark([(.02, .07, .55), (.24, .05, .74), (.42, -.02, .90)], [.06, .045, .03], 3)]
    for at, s, yaw, tilt, c in (((-.90, .02, 1.60), .26, 70, 40, "7DB35A"), ((-.86, .02, 1.58), .22, 130, 65, "93C46C"), ((.84, .02, 1.55), .26, -70, 40, "7DB35A"), ((.82, .02, 1.53), .22, -140, 70, "93C46C"),
                                ((.42, -.02, .89), .24, -40, 40, "93C46C"), ((.41, -.02, .88), .20, 60, 60, "7DB35A"), ((-.62, .06, 1.45), .18, 160, 60, "93C46C")):
        p.append(_leaf(at, s, yaw, tilt, c))
    return p


def perch_climb():
    """Klettermast mit drei Sprossen in verschiedenen Hoehen."""
    wood, dark = mat("wood_bar", LIGHT), mat("wood_mast", WOOD)
    p = [_foot(.56, dark, .12), tube([(0, .16, .08), (0, .16, 2.62)], [.10, .085], dark, n=18, k=2), ball(.24, mat("ceramic_top", YELLOW), (0, .16, 2.68), n=(20, 12))]
    for i in range(26):                                                 # Kletterseil um den Mast
        a = i * .62
        p.append(ball((.075, .075, .06), mat("fabric_rope", ROPE), (np.cos(a) * .105, .16 + np.sin(a) * .105, .28 + i * .035), n=(8, 6)))
    for (x, z), c in zip(((-.42, 1.0), (.42, 1.65), (-.42, 2.3)), (RED, YELLOW, BLUE)):
        p += _bar(1.0, z, .058, wood, mat("ceramic_cap" + c, c), x * .9) + [tube([(0, .16, z - .06), (x * .5, .05, z - .06)], .05, dark, n=10, k=2)]
    return p


def perch_color():
    p = [_foot(.44, mat("ceramic_foot", CREAM), .11), tube([(0, .02, .08), (0, .02, 1.10)], [.07, .058], mat("ceramic_pole", CREAM), n=16, k=2)]
    n, l = 7, 1.5
    for i, c in zip(range(n), (RED, YELLOW, GREEN, TEAL, GREEN, YELLOW, RED)):
        x0 = -l / 2 + l * i / n
        p.append(tube([(x0, .02, 1.088), (x0 + l / n, .02, 1.088)], .062, mat("wood_c" + c, c), n=16, k=1))
    return p + [cut(STAR * .30, .07, mat("ceramic_star", YELLOW), (s * (l / 2 + .07), .02, 1.09), (0, 0, 90), bevel=.02) for s in (-1, 1)]


# --- Haengendes: gebaut ueber dem Boden, das Seil darueber macht das Spiel -------------------------------------------

def _hook(z, material=None):
    m = material or mat("metal_hook", GOLD)
    return [tube([(np.cos(a) * .055, 0, z + np.sin(a) * .055) for a in np.arange(12) * np.pi / 6], .014, m, closed=True, n=8, k=1)]


def _string(a, b, r=.022):
    return tube([a, b], r, mat("fabric_rope", ROPE), n=8, k=1)


def swing_bird():
    """Schaukel; Sitz auf 2,0."""
    p = _bar(1.15, 2.0, .06, mat("wood_bar", LIGHT), mat("ceramic_cap", TEAL)) + _hook(3.42)
    for s in (-1, 1):
        p.append(_string((s * .50, .02, 1.95), (0, 0, 3.36)))
        for i, c in enumerate((RED, YELLOW, BLUE)):
            t = .10 + i * .075
            p.append(ball(.125 - i * .012, mat("wood_c" + c, c), (s * .50 * (1 - t), .02, 1.95 + 1.41 * t), n=(16, 10)))
    return p


def toy_bell():
    """Gloeckchen; Klang auf Schnabelhoehe."""
    gold = mat("metal_gold", GOLD)
    p = [lathe([(.235, .54), (.25, .56), (.225, .60), (.17, .70), (.15, .82), (.10, .92), (0, .95)], gold, n=36), lathe([(0, .60), (.13, .60), (.20, .56), (.235, .545)], mat("metal_in", "C98F2E"), n=36), ball(.12, mat("metal_clap", "D9A23A"), (0, 0, .53), n=(16, 10)),
         ball(.13, mat("wood_c" + RED, RED), (0, 0, 1.02), n=(16, 10)), ball(.11, mat("wood_c" + TEAL, TEAL), (0, 0, 1.14), n=(16, 10)), _string((0, 0, .9), (0, 0, 1.38))] + _hook(1.43)
    for s in (-1, 1):                                                   # Schleife
        p.append(pillow((.20, .07, .13), mat("fabric_bow", CORAL), (s * .115, -.05, 1.255), (0, s * 18, 0), (.8, .8), (16, 10)))
    return p + [ball(.075, mat("fabric_bow", CORAL), (0, -.06, 1.255), n=(12, 8))]


def toy_rope():
    """Kletterseil: haengt durch wie eine Haengematte, mit Knoten; Sitzplaetze auf 1,7 bis 1,9."""
    pts = [(-1.02, .02, 2.62), (-.86, .02, 2.10), (-.52, .02, 1.72), (0, .02, 1.62), (.52, .02, 1.72), (.86, .02, 2.10), (1.02, .02, 2.62)]
    q = smooth(pts, 14)
    out = []
    for k in range(3):                                                  # drei gedrehte Straenge
        a = np.linspace(0, 26, len(q)) + k * 2.1
        out.append(tube(q + np.stack([0 * a, np.cos(a) * .034, np.sin(a) * .034], 1), .040, mat("fabric_s%d" % k, ("E9CFA0", "EE9A80", "8CC4C0")[k]), n=8, k=1))
    for i in (12, 28, len(q) - 29, len(q) - 13):
        out.append(ball((.19, .19, .17), mat("fabric_knot", "D9B47C"), q[i], n=(16, 10)))
    for s in (-1, 1):
        out += [ball(.17, mat("wood_c" + BLUE, BLUE), (s * 1.02, .02, 2.68), n=(16, 10))]
    return out + [ob for s in (-1, 1) for ob in _moved(_hook(2.80), (s * 1.02, 0, 0))]


def _moved(parts, by):
    for ob in parts:
        ob.data.transform(Matrix.Translation(by))
    return parts


def toy_hanging():
    """Haengespielzeug aus Kloetzen, Ringen und Fransen."""
    p = [_string((0, 0, .5), (0, 0, 1.62), .02)] + _hook(1.66)
    p += [box((.26, .26, .20), mat("wood_c" + YELLOW, YELLOW), (0, 0, 1.42), .045, (0, 0, 20)), ball(.20, mat("wood_c" + RED, RED), (0, 0, 1.21), n=(18, 12)), box((.34, .20, .15), mat("wood_c" + BLUE, BLUE), (0, 0, 1.03), .04, (0, 0, -25))]
    p += [tube([(np.cos(a) * .17, np.sin(a) * .17, .86) for a in np.arange(12) * np.pi / 6], .045, mat("wood_ring", LIGHT), closed=True, n=10, k=2), cut(STAR * .36, .09, mat("wood_c" + GREEN, GREEN), (0, 0, .70), bevel=.025)]
    for i in range(7):
        a = i * 2 * np.pi / 7
        c = (RED, YELLOW, BLUE, GREEN)[i % 4]
        p.append(tube([(np.cos(a) * .03, np.sin(a) * .03, .58), (np.cos(a) * .09, np.sin(a) * .09, .48), (np.cos(a) * .10, np.sin(a) * .10, .36)], [.022, .028, .034], mat("fabric_f" + c, c), n=8, k=4))
    return p


def toy_nibble():
    """Knabberspielzeug: Zapfen, Mais und Klotz auf einem Staender."""
    p = [_foot(.40, mat("wood_foot", WOOD), .10), tube([(0, 0, .08), (0, 0, .92)], .045, mat("wood_pole", LIGHT), n=12, k=1), ball(.12, mat("ceramic_cap", CORAL), (0, 0, .94), n=(16, 10))]
    for j in range(6):                                                  # Zapfen
        r = .20 * np.sin(np.pi * (j + 1.1) / 7.4)
        for i in range(9):
            a = 2 * np.pi * (i + j % 2 / 2) / 9
            p.append(ball((.10, .075, .05), mat("wood_cone", ("B07A4A", "C48D5A")[j % 2]), (np.cos(a) * r, np.sin(a) * r, .22 + j * .055), (0, -25, np.degrees(a)), (10, 6)))
    p += [box((.42, .15, .13), mat("wood_block", "F0D2A0"), (0, 0, .62), .035, (0, 0, 15)), box((.15, .38, .13), mat("wood_c" + TEAL, TEAL), (0, 0, .75), .035, (0, 0, 15))]
    for s in (-1, 1):
        p.append(tube([(s * .20, 0, .62), (s * .30, 0, .60)], .05, mat("wood_c" + YELLOW, YELLOW), n=12, k=1))
    return p


# --- Schlafplatz, Naepfe, Futter -------------------------------------------------------------------------------------

def nest_cozy():
    """Weiches Nest auf einem Baumstumpf; Liegehoehe .62."""
    rng = np.random.default_rng(5)
    p = [lathe([(.50, 0), (.42, .08), (.37, .25), (.39, .42), (.43, .47), (0, .47)], mat("wood_bark", BARK), n=30, wave=lambda a, t: .035 * np.sin(a * 7) * (1 - t))]
    p += [lathe([(.30, .44), (.52, .50), (.63, .64), (.62, .78), (.54, .82), (.46, .74), (.40, .64), (0, .60)], mat("fabric_nest", "C9A06A"), n=44, wave=lambda a, t: .02 * np.sin(a * 11 + t * 9))]
    p += [pillow((.92, .92, .20), mat("plush_pad", "F7D9CF"), (0, 0, .62), e=(.8, 1))]
    for i in range(44):                                                 # Zweige
        a, z = rng.uniform(0, 6.28), rng.uniform(.56, .80)
        r, b = .57 + rng.uniform(-.02, .05), rng.uniform(.25, .5) * rng.choice([-1, 1])
        p.append(tube([(np.cos(a + b * t) * (r + .02 * np.sin(t * 9)), np.sin(a + b * t) * r, z + .07 * t * rng.uniform(-1, 1)) for t in (-.6, 0, .6)], .016, mat("wood_twig", str(rng.choice(["A97B4B", "D9B27C", "8F683F"]))), n=6, k=3))
    for a, c in ((-2.0, "7DB35A"), (-1.75, "93C46C"), (-.9, "7DB35A")):
        p.append(_leaf((np.cos(a) * .60, np.sin(a) * .60, .74), .24, np.degrees(a) + 90, 50, c))
    return p


def _cup(r, h, outer, inner, foot=None):
    return [lathe([(r * .72, 0), (r * .86, .02), (r, h * .55), (r * 1.02, h), (r * .95, h * 1.05), (r * .87, h * .92), (r * .74, h * .42), (0, h * .36)], outer, n=40)] + ([] if inner is None else [lathe([(r * .80, h * .60), (r * .74, h * .44), (0, h * .385)], inner, n=36)])


def bird_bowl():
    p = _cup(.34, .20, mat("ceramic_bowl", RED), mat("ceramic_in", CREAM))
    return p + [ball((.085, .03, .085), mat("ceramic_dot", YELLOW), (np.cos(a) * .335, np.sin(a) * .335, .125), (0, 0, np.degrees(a) + 90), (12, 8)) for a in np.arange(8) * np.pi / 4]


def bird_bowl_water():
    p = _cup(.36, .20, mat("ceramic_bowl", BLUE), mat("ceramic_in", CREAM))
    return p + [cut(np.array([(0, .6), (.3, .05), (.32, -.2), (0, -.45), (-.32, -.2), (-.3, .05)]) * .13, .03, mat("ceramic_drop", "DDF0FA"), (np.sin(a) * .352, -np.cos(a) * .352, .115), (0, 0, np.degrees(a)), bevel=.009) for a in np.arange(5) * np.pi * .4]


def bird_water():
    """Wasserspiegel im Napf; Ursprung am Napfboden."""
    return [lathe([(.26, 0), (.305, .075), (.30, .085), (0, .088)], mat("glass_water", "8FD0EE", .72), n=36)]


def _heap(n, r, h, make, seed=1):
    rng = np.random.default_rng(seed)
    out = []
    for i in range(n):
        q = np.sqrt((i + .5) / n)
        a = i * 2.4
        out.append(make(rng, (np.cos(a) * q * r, np.sin(a) * q * r, h * (1 - q ** 2) + rng.uniform(-.004, .006)), i))
    return out


def _seed(rng, at, i, k=1.):
    c = ("E9C46A", "F4E3B5", "8A6B4A", "D98C4A", "C9D27A", "E8604C")[i % 6]
    return ball(np.array((.066, .044, .032)) * k, mat("plain_seed", c), at, (rng.uniform(-25, 25), rng.uniform(-25, 25), rng.uniform(0, 180)), (8, 6))


def _fruit(rng, at, i):
    kind = i % 4
    at = np.array(at) + (0, 0, .015)
    if kind == 0:
        return ball(.085, mat("ceramic_grape", "9A6BB0"), at, n=(12, 8))
    if kind == 1:
        return cut(np.array([(-.5, 0), (-.3, -.3), (0, -.42), (.3, -.3), (.5, 0)]) * .19, .045, mat("ceramic_apple", "F4D9A0"), at, (rng.uniform(40, 80), 0, rng.uniform(0, 360)), bevel=.012, k=3)
    if kind == 2:
        return ball((.10, .10, .07), mat("ceramic_berry", RED), at, n=(12, 8))
    return lathe([(.055, 0), (.060, .02), (.055, .04), (0, .042)], mat("ceramic_banana", "FBE38E"), at, (rng.uniform(-30, 30), rng.uniform(-30, 30), 0), n=14)


def _veg(rng, at, i):
    kind = i % 3
    at = np.array(at) + (0, 0, .015)
    if kind == 0:
        return lathe([(.055, 0), (.060, .02), (.054, .04), (0, .042)], mat("ceramic_carrot", "F09040"), at, (rng.uniform(-35, 35), rng.uniform(-35, 35), 0), n=14)
    if kind == 1:
        return ball(.068, mat("ceramic_pea", "8CC45A"), at, n=(12, 8))
    return tube([(-.05, 0, 0), (0, .02, .01), (.05, 0, 0)], .024, mat("ceramic_pepper", "E8604C"), n=8, k=3, loc=at, rot=(rng.uniform(-30, 30), rng.uniform(-30, 30), rng.uniform(0, 180)))


def _treat(rng, at, i, k=1.):
    at = np.array(at) + (0, 0, .02)
    c = (YELLOW, PINK, "B9DB8A")[i % 3]
    return cut((HEART if i % 2 else STAR) * .13 * k, .045 * k, mat("plain_t" + c, c), at, (rng.uniform(55, 100), 0, rng.uniform(0, 360)), bevel=.014 * k, k=2)


def _into_bowl(parts):
    return _moved(parts, (0, 0, .085))


def bird_fill_seeds():
    return _into_bowl([lathe([(.26, -.01), (.245, .02), (.15, .055), (0, .07)], mat("plain_base", "DDBB7C"), n=24)] + _heap(80, .25, .075, _seed))


def bird_fill_fruit():
    return _into_bowl(_heap(24, .22, .07, _fruit, 2))


def bird_fill_veg():
    return _into_bowl(_heap(30, .23, .065, _veg, 3))


def bird_fill_treat():
    return _into_bowl(_heap(13, .19, .05, _treat, 4))


def bird_food_seeds():
    """Papiertuete mit Sichtfenster."""
    p = [pillow((.62, .36, .82), mat("fabric_bag", "F0D9AE"), (0, 0, .41), e=(.35, .5)), box((.56, .10, .13), mat("fabric_fold", CORAL), (0, 0, .83), .035), ball((.36, .05, .36), mat("plain_win", "DDBB7C"), (0, -.175, .40), n=(28, 12)),
         tube([(np.cos(a) * .19, -.195, .40 + np.sin(a) * .19) for a in np.arange(16) * np.pi / 8], .02, mat("ceramic_ring", CORAL), closed=True, n=8, k=1)]
    rng = np.random.default_rng(1)
    return p + [_seed(rng, (np.cos(i * 2.4) * .15 * np.sqrt(i / 22), -.205, .40 + np.sin(i * 2.4) * .15 * np.sqrt(i / 22)), i) for i in range(22)]


def _basket(color):
    out = [lathe([(.26, 0), (.30, .04), (.36, .20), (.38, .26), (.34, .26), (.30, .10), (0, .08)], mat("wood_basket", color), n=36, wave=lambda a, t: .02 * np.sin(a * 16))]
    return out + [tube([(np.cos(a) * .37, np.sin(a) * .37, .26) for a in np.arange(24) * np.pi / 12], .028, mat("wood_rim", LIGHT), closed=True, n=8, k=1)]


def bird_food_fruit():
    p = _basket(WOOD) + [ball((.27, .27, .25), mat("ceramic_red", RED), (-.14, -.06, .33), n=(20, 14)), tube([(-.14, -.06, .44), (-.12, -.06, .52)], .012, mat("wood_stem", DARK), n=6, k=1), _leaf((-.13, -.06, .47), .11, 40, 60, GREEN)]
    p += [tube([(.02, .13, .30), (.12, .10, .44), (.26, .04, .52), (.36, -.02, .50)], [.045, .062, .055, .02], mat("ceramic_ban", YELLOW), n=12, k=4)]
    return p + [ball(.105, mat("ceramic_grape", "9A6BB0"), at, n=(14, 9)) for at in ((.10, -.17, .31), (.19, -.14, .32), (.14, -.13, .39), (.23, -.05, .33), (.05, -.10, .37), (.16, -.20, .24))]


def bird_food_veg():
    p = _basket("C9B07A")
    for s, y in ((-1, -.05), (0, -.14)):                                # Moehren
        p += [tube([(s * .16 - .02, y, .24), (s * .16 - .05, y - .03, .42), (s * .16 - .07, y - .05, .54)], [.02, .06, .07], mat("ceramic_carrot", "F09040"), n=12, k=4), _leaf((s * .16 - .07, y - .05, .55), .17, 30, 12, GREEN), _leaf((s * .16 - .07, y - .05, .55), .15, -50, 16, "93C46C")]
    p += [ball((.17, .17, .22), mat("ceramic_pepper", "F2C230"), (.17, -.08, .36), n=(18, 12)), tube([(.17, -.08, .46), (.18, -.08, .52)], .02, mat("ceramic_stem", GREEN), n=8, k=1)]
    rng = np.random.default_rng(2)
    return p + [ball(.11 + rng.uniform(0, .03), mat("ceramic_broc", str(rng.choice(["6FA04A", "7DB35A"]))), (.05 + np.cos(a) * .11, .13 + np.sin(a) * .08, .36 + .06 * np.sin(a * 2)), n=(12, 8)) for a in np.arange(8) * np.pi / 4]


def bird_food_treat():
    """Glas voller bunter Kekse mit Herzdeckel."""
    rng = np.random.default_rng(6)
    p = [_treat(rng, (np.cos(i * 2.4) * .15 * np.sqrt((i % 6) / 6), np.sin(i * 2.4) * .15 * np.sqrt((i % 6) / 6), .06 + i // 6 * .085), i, 1.05) for i in range(30)]
    p += [lathe([(.20, 0), (.25, .03), (.26, .20), (.26, .42), (.22, .50), (.20, .54)], mat("glass_jar", "E6F5F6", .16), n=36), lathe([(.235, .52), (.24, .56), (.235, .61), (0, .64)], mat("wood_lid", LIGHT), n=32), cut(HEART * .17, .05, mat("ceramic_heart", CORAL), (0, 0, .74), bevel=.015)]
    return p


# --- Dekoration und Pflege -------------------------------------------------------------------------------------------

def _pot(r, h, color, band):
    return [lathe([(r * .70, 0), (r * .78, .02), (r, h * .86), (r * 1.08, h * .90), (r * 1.08, h), (r * .95, h), (r * .92, h * .88), (0, h * .86)], mat("ceramic_pot", color), n=36), lathe([(r * .90, h * .40), (r * .94, h * .50), (r * .955, h * .58), (r * .90, h * .60)], mat("ceramic_band", band), n=36), lathe([(r * .9, h * .84), (0, h * .92)], mat("plain_soil", "7A5A44"), n=24, k=1)]


def plant_palm():
    p = _pot(.32, .42, "F3EBDD", TEAL)
    p += [_bark([(0, 0, .35), (.05, .01, .8), (.02, 0, 1.25)], [.085, .07, .06], 4)]
    for i in range(9):
        a = i * 2 * np.pi / 9 + .2
        r, up = .80 - .08 * (i % 3), .34 + .10 * (i % 3)
        ob = cut(np.array([(0, 0), (.09, .12), (.13, .4), (.10, .75), (0, 1.0), (-.10, .75), (-.13, .4), (-.09, .12)]), .03, mat("fabric_palm", ("6FA85A", "83B968", "5F9A50")[i % 3]), bevel=.012, k=4)
        for v in ob.data.vertices:
            t = v.co.z
            y = v.co.y
            v.co = Vector((v.co.x * (1 + .15 * np.sin(t * 40)), -r * t + y * .3, 1.24 + up * np.sin(np.clip(t, 0, 1.05) * 2.5) - .30 * t * t + .35 * abs(v.co.x) + y))
        ob.data.transform(Matrix.Rotation(a, 4, "Z"))
        p.append(ob)
    return p + [ball(.13, mat("wood_nut", "A8703F"), (np.cos(a) * .10, np.sin(a) * .10, 1.17), n=(14, 10)) for a in (0, 2.1, 4.2)]


def plant_flowers():
    p = _pot(.34, .34, CORAL, CREAM)
    rng = np.random.default_rng(8)
    for i in range(11):
        a, r = i * 2.4, .28 * np.sqrt((i + .4) / 11)
        p.append(_leaf((np.cos(a) * r, np.sin(a) * r, .29), .36 + rng.uniform(0, .08), np.degrees(a) + 90, 28 + 40 * r / .28, ("7DB35A", "93C46C", "6FA04A")[i % 3]))
    for i, (x, y, z, c) in enumerate(((-.17, -.12, .72, PINK), (.16, -.14, .66, YELLOW), (.02, .10, .84, RED), (.24, .10, .72, PINK), (-.24, .10, .64, YELLOW))):
        p.append(tube([(x * .5, y * .5, .3), (x * .9, y * .9, z * .75), (x, y, z)], .016, mat("fabric_stem", "6FA04A"), n=6, k=3))
        for k in range(6):
            b = k * np.pi / 3
            p.append(ball((.105, .05, .085), mat("fabric_b" + c, c), (x + np.cos(b) * .07, y - .02, z + np.sin(b) * .07), (0, -np.degrees(b), 0), (10, 6)))
        p.append(ball((.075, .06, .075), mat("fabric_mid", "FBE9B0" if c != YELLOW else "D98C4A"), (x, y - .045, z), n=(12, 8)))
    return p


def deco_mirror():
    """Standspiegel mit Herz; der Papagei schaut hinein."""
    gold = mat("metal_gold", GOLD)
    p = [_foot(.36, mat("wood_foot", LIGHT), .09), tube([(0, 0, .08), (0, 0, .36)], .045, mat("wood_pole", LIGHT), n=12, k=1), lathe([(0, 0), (.34, 0), (.36, .02), (.34, .05), (0, .05)], mat("wood_back", LIGHT), (0, .025, .74), (90, 0, 0), n=40),
         lathe([(0, 0), (.285, 0), (.29, .008), (0, .012)], mat("metal_glass", "DCEFF5"), (0, -.024, .74), (90, 0, 0), n=40), tube([(np.cos(a) * .315, -.02, .74 + np.sin(a) * .315) for a in np.arange(24) * np.pi / 12], .034, gold, closed=True, n=10, k=1)]
    for a in np.arange(8) * np.pi / 4:
        p.append(ball(.075, mat("ceramic_pearl", PINK), (np.cos(a) * .335, -.045, .74 + np.sin(a) * .335), n=(12, 8)))
    return p + [cut(HEART * .19, .06, mat("ceramic_heart", CORAL), (0, -.02, 1.13), bevel=.018)]


def deco_garland():
    """Bunte Wimpelkette unter der Decke."""
    pts = [(-1.15, 0, 3.30), (-.6, 0, 3.02), (0, 0, 2.92), (.6, 0, 3.02), (1.15, 0, 3.30)]
    q = smooth(pts, 10)
    p = [tube(q, .018, mat("fabric_rope", ROPE), n=8, k=1)]
    for i, k in enumerate(np.linspace(4, len(q) - 5, 7).astype(int)):
        c = (RED, YELLOW, TEAL, PINK, GREEN, BLUE, CORAL)[i]
        p.append(cut(np.array([(-.5, .02), (.5, .02), (.27, -.5), (0, -1.0), (-.27, -.5)]) * .27, .035, mat("fabric_f" + c, c), tuple(q[k]), (0, 0, 0), bevel=.012, k=1))
        p.append(ball(.05, mat("wood_bead", LIGHT), (*q[k][:2], q[k][2] + .01), n=(10, 6)))
    return p + [ob for s in (-1, 1) for ob in _moved(_hook(3.34), (s * 1.15, 0, 0))]


def bird_mister():
    """Dusch-Sprueher. In der Hand zeigt die Duese (-Z) zum Gefieder."""
    body, white = mat("ceramic_bottle", "8FD0EE"), mat("plain_white", CREAM)
    p = [lathe([(.06, 0), (.085, .02), (.09, .12), (.075, .19), (.035, .23), (.032, .27), (0, .27)], body, n=28), lathe([(.040, .255), (.042, .30), (0, .305)], mat("plain_cap", CORAL), n=20), box((.055, .13, .05), white, (0, -.02, .325), .018), box((.032, .03, .032), mat("plain_cap", CORAL), (0, -.10, .325), .01),
         tube([(0, -.045, .30), (0, -.075, .27), (0, -.07, .235)], [.013, .012, .010], white, n=8, k=3), cut(np.array([(0, .6), (.3, .05), (.32, -.2), (0, -.45), (-.32, -.2), (-.3, .05)]) * .10, .016, white, (0, -.087, .10), bevel=.005)]
    for ob in p:                                                        # Duese nach unten, Flasche nach hinten
        ob.data.transform(Matrix.Translation((0, 0, .13)) @ Matrix.Rotation(np.radians(90), 4, "X") @ Matrix.Translation((0, 0, -.325)))
    return p


ROOM = [aviary_small, aviary_large, aviary_premium]
def _jingle(z=0., r=.075):
    return [ball((2 * r, 2 * r, 1.8 * r), mat("metal_bell", GOLD), (0, 0, z), n=(18, 12)), tube([(np.cos(a) * r * 1.02, np.sin(a) * r * 1.02, z) for a in np.linspace(0, 2 * np.pi, 16, False)], .010, mat("metal_bellrim", "D99F35"), True)]


def _ribbons(base, spread, length, lying=False):
    parts = []
    for k, c in enumerate((RED, YELLOW, BLUE, GREEN, PINK)):
        q = np.radians(k * 72 if not lying else 150 + k * 15)
        d = np.array([np.cos(q), np.sin(q), 0])
        n = 7
        pts = [np.array(base) + (d * length * u + np.array([-d[1], d[0], 0]) * .035 * np.sin(u * 7 + k) + np.array([0, 0, .015 + .012 * np.sin(u * 9 + k)]) if lying else d * spread * u ** 1.4 + np.array([-d[1], d[0], 0]) * .03 * np.sin(u * 7 + k) + np.array([0, 0, -length * u * (1 - .06 * k)])) for u in np.linspace(0, 1, n)]
        parts.append(tube([tuple(p) for p in pts], [.030, .042, .046, .046, .046, .042, .026], mat("fabric_band%d" % k, c), flat=.25, n=10))
    return parts


def toy_ribbon():
    """Baenderangel mit Gloeckchen; liegt auf dem Boden."""
    return [tube([(-.62, .16, .035), (0, .14, .038), (.58, .12, .03)], [.028, .024, .016], mat("wood_stick", "C08A54")), ball(.075, mat("plain_knob", CORAL), (-.63, .16, .035), n=(14, 10)),
            tube([(.58, .12, .03), (.66, -.04, .012), (.46, -.18, .012), (.30, -.16, .03)], .008, mat("fabric_string", SAND))] + [_shift(p, (.24, -.16, .068)) for p in _jingle()] + _ribbons((.18, -.16, .02), 0, .62, True)


def _shift(part, by):
    from mathutils import Matrix
    part.data.transform(Matrix.Translation(by))
    return part


def toy_ribbon_held():
    """Die Baenderangel in der Hand, aufgebaut wie toy_feather_held."""
    lure = _jingle(-.08, .10) + _ribbons((0, 0, -.14), .30, .66)
    rod = [tube([(0, 0, 0), (0, .02, .9), (0, .03, 1.9), (0, .03, 2.9)], [.010, .016, .022, .028], mat("wood_stick", "C08A54"), n=10),
           tube([(0, .03, 2.4), (0, .03, 2.9)], .040, mat("fabric_grip", TEAL), n=12, k=1), ball(.09, mat("plain_knob", CORAL), (0, .03, 2.94), n=(14, 10)), ball(.04, mat("metal_gold", GOLD), (0, 0, 0), n=(10, 8))]
    return {"lure": lure, "rod": rod}


def toy_rattle():
    """Klapperkugel aus Ringen mit einem Gloeckchen darin; Mittelpunkt im Ursprung."""
    r = .2
    parts = [ball(.18, mat("metal_bell", GOLD), n=(18, 12))]
    for k, (turn, c) in enumerate((((0, 0), RED), ((90, 0), BLUE), ((90, 90), YELLOW), ((55, 45), GREEN), ((55, 135), PINK))):
        a, b = np.radians(turn)
        pts = []
        for t in np.linspace(0, 2 * np.pi, 28, False):
            x, y, z = np.cos(t) * r, np.sin(t) * r, 0
            y, z = y * np.cos(a) - z * np.sin(a), y * np.sin(a) + z * np.cos(a)
            x, y = x * np.cos(b) - y * np.sin(b), x * np.sin(b) + y * np.cos(b)
            pts.append((x, y, z))
        parts.append(tube(pts, .021, mat("plain_ring%d" % k, c), True, n=10))
    return parts


INSIDE = [perch_wood, perch_branch, perch_climb, perch_color, swing_bird, toy_bell, toy_rope, toy_hanging, toy_nibble, toy_ribbon, toy_ribbon_held, toy_rattle, nest_cozy, bird_bowl, bird_bowl_water, bird_water,
          bird_fill_seeds, bird_fill_fruit, bird_fill_veg, bird_fill_treat, bird_food_seeds, bird_food_fruit, bird_food_veg, bird_food_treat,
          plant_palm, plant_flowers, deco_mirror, deco_garland, bird_mister]
