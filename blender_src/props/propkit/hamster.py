"""Der Hamsterkaefig und alles, was hineinpasst.

Der Kaefig selbst ist in Metern des Wohnzimmers gebaut. Sein Inhalt steht in Hamster-Metern: Der Hamster ist dort
knapp 0,9 hoch, 0,6 breit und 0,95 lang; das Spiel verkleinert Tier und Einrichtung gemeinsam.
"""
import bmesh
import numpy as np
from .kit import *
from .kit import _close, _object

GOLD, TEAL, CORAL, CREAM, SAND = "F2BC4B", "5FA8A8", "EC8C78", "FBF3E6", "F6EBDA"
WOOD, DARK, LIGHT = "D9A066", "A8703F", "E8BE8A"
# Innenmass des Kaefigs in Metern (Breite, Tiefe, Hoehe) und Hoehe der Einstreu ueber dem Zimmerboden;
# passend zu game/pet/hamster_cage.tscn
INSIDE, FLOOR_AT = (1.73, 1.15, .84), .56


def cage():
    """Glaskaefig mit Holzrahmen auf einem niedrigen Schraenkchen. Die Eckpfosten sind eigene Objekte, damit das Spiel sie
    einzeln durchscheinend machen kann (Enclosure sucht Namen, die mit "post" beginnen)."""
    w, d, h = INSIDE
    wood, dark, light = mat("wood_body", WOOD), mat("wood_leg", DARK), mat("wood_light", LIGHT)
    glass = mat("pane_clear", "DFF1F2", .03)
    p = [box((w + .16, d + .14, .34), wood, (0, 0, .25), .04), box((w + .22, d + .20, .05), light, (0, 0, .435), .022)]
    p += [tube([(sx * (w / 2 - .02), sy * (d / 2 - .04), .10), (sx * (w / 2 + .01), sy * (d / 2 - .01), .0)], [.045, .032], dark, k=2) for sx in (-1, 1) for sy in (-1, 1)]
    for s in (-1, 1):                                                   # zwei Schubladen
        p += [box((w / 2 - .03, .03, .23), light, (s * (w / 4 + .015), -d / 2 - .072, .25), .014), cut(HEART * .075, .03, mat("ceramic_knob", CORAL), (s * (w / 4 + .015), -d / 2 - .098, .26), bevel=.008)]
    z0, z1 = .46, .46 + .13                                             # Wanne fuer die Einstreu
    t = .035
    for s in (-1, 1):
        p += [box((w + 2 * t, t, z1 - z0), wood, (0, s * (d / 2 + t / 2), (z0 + z1) / 2), .012), box((t, d, z1 - z0), wood, (s * (w / 2 + t / 2), 0, (z0 + z1) / 2), .012)]
    top = FLOOR_AT + h
    out = {"cage": p}
    for sx in (-1, 1):
        for sy in (-1, 1):
            out[f"post_{len(out)}"] = [box((.045, .045, top - z1 + .03), wood, (sx * (w / 2 + .014), sy * (d / 2 + .014), (top + z1) / 2), .014)]
    for s in (-1, 1):
        p += [box((w + .09, .05, .05), wood, (0, s * (d / 2 + .014), top), .018), box((.05, d + .09, .05), wood, (s * (w / 2 + .014), 0, top), .018)]
        p += [box((w, .006, top - z1), glass, (0, s * (d / 2 + .010), (top + z1) / 2), .001), box((.006, d, top - z1), glass, (s * (w / 2 + .010), 0, (top + z1) / 2), .001)]
    # Luftiges Gitter als Dach
    metal = mat("metal_wire", "F1EDE4")
    p += [tube([(x, -d / 2, top + .008), (x, d / 2, top + .008)], .0045, metal, n=6, k=1) for x in np.linspace(-w / 2, w / 2, 25)[1:-1]]
    p += [tube([(-w / 2, y, top + .014), (w / 2, y, top + .014)], .006, metal, n=6, k=1) for y in (-d / 4, 0, d / 4)]
    p.append(cut(HEART * .13, .035, mat("ceramic_loveheart", "F0708A"), (0, -d / 2 - .04, top + .005), bevel=.010))
    return out


# --- Bausteine ---------------------------------------------------------------------------------------------------

def _shell(outer, inner, material, keep=None):
    """Schale aus zwei Punktgittern (Reihen x Spalten x 3); keep(i, j) = False laesst eine Oeffnung. Raender werden geschlossen."""
    bm = bmesh.new()
    a = [[bm.verts.new(v) for v in row] for row in outer]
    b = [[bm.verts.new(v) for v in row] for row in inner]
    n, m = len(a) - 1, len(a[0]) - 1
    on = lambda i, j: 0 <= i < n and 0 <= j < m and (keep is None or keep(i, j))
    for i in range(n):
        for j in range(m):
            if not on(i, j):
                continue
            bm.faces.new((a[i][j], a[i][j + 1], a[i + 1][j + 1], a[i + 1][j]))
            bm.faces.new((b[i][j], b[i + 1][j], b[i + 1][j + 1], b[i][j + 1]))
            for (di, dj), (p, q) in {(-1, 0): ((i, j), (i, j + 1)), (1, 0): ((i + 1, j + 1), (i + 1, j)), (0, -1): ((i + 1, j), (i, j)), (0, 1): ((i, j + 1), (i + 1, j + 1))}.items():
                if not on(i + di, j + dj):
                    bm.faces.new((a[p[0]][p[1]], b[p[0]][p[1]], b[q[0]][q[1]], a[q[0]][q[1]]))
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return _object(bm, material)


def _dome(rx, ry, h, thick, door, material, power=.8, wave=0.):
    """Kuppelhoehle mit runder Tueroeffnung nach vorn; door = (halbe Breite, Hoehe). Dazu die Punkte des Tuerrands."""
    dw, dh = door
    # Spalten: von einem Tuerpfosten einmal hintenherum zum anderen, dann ueber der Tuer zurueck
    def point(az, el, r0):
        c = np.cos(el) ** power
        bump = 1 + wave * np.sin(7 * az) * np.cos(el)
        return np.array([(rx - r0) * c * np.sin(az) * bump, -(ry - r0) * c * np.cos(az) * bump, (h - r0) * np.sin(el)])
    def door_top(az):
        """Hoehenwinkel, bis zu dem die Tuer reicht (Bogen)."""
        half = np.arcsin(min(dw / rx, .99))
        if abs(az) >= half:
            return 0.
        z = dh * (1 - (abs(az) / half) ** 2.6) ** (1 / 2.6)
        return np.arcsin(min(z / h, .98))
    half = np.arcsin(min(dw / rx, .99))
    az = np.concatenate([np.linspace(-half, half, 19), np.linspace(half, 2 * np.pi - half, 41)[1:]])
    rows = 13
    grid = lambda r0: [[point(a, door_top(a if a <= np.pi else a - 2 * np.pi) + (np.pi / 2 - .001 - door_top(a if a <= np.pi else a - 2 * np.pi)) * i / (rows - 1), r0) for a in az] for i in range(rows)]
    rim = [np.array(point(a, door_top(a), thick / 2)) for a in np.linspace(-half * .999, half * .999, 21)]
    return _shell(grid(0), grid(thick), material), rim


def _arch(length, r, wall, thick, material, wave=None, n=22, cols=25):
    """Tunnel laengs X: gerade Waende, oben rund, unten offen."""
    def ring(q):
        out = [(q, 0), (q, wall * .5)]
        out += [(q * np.cos(a), wall + q * np.sin(a)) for a in np.linspace(0, np.pi, n)]
        return out + [(-q, wall * .5), (-q, 0)]
    xs = np.linspace(-length / 2, length / 2, cols)
    def grid(q, w):
        rows = []
        for x in xs:
            rows.append([(x, y * (1 + (w(x, i) if w and z > .02 else 0)), z * (1 + (w(x, i) if w else 0))) for i, (y, z) in enumerate(ring(q))])
        return rows
    return _shell(grid(r + thick, wave), grid(r, None), material)


# --- Schlafplaetze -------------------------------------------------------------------------------------------------

def house_wood():
    """Kleines Holzhaus mit Giebeldach, Rundbogentuer und Herzfenster."""
    w, d, h = 1.62, 1.50, 1.12
    wood, light, roof = mat("wood_body", WOOD), mat("wood_light", LIGHT), mat("wood_roof", "C9745C")
    arc = [(np.cos(a) * .50, .62 + np.sin(a) * .44) for a in np.linspace(0, np.pi, 13)]
    front = [(-w / 2, 0), (-.50, 0)] + arc[::-1] + [(.50, 0), (w / 2, 0), (w / 2, h), (0, h + .55), (-w / 2, h)]
    back = [(-w / 2, 0), (w / 2, 0), (w / 2, h), (0, h + .55), (-w / 2, h)]
    p = [cut(np.array(front), .07, light, (0, -d / 2, 0), bevel=.012, k=1), cut(np.array(back), .07, light, (0, d / 2, 0), bevel=.012, k=1)]
    p += [box((.07, d, h), wood, (s * (w / 2 - .035), 0, h / 2), .02) for s in (-1, 1)]
    slope = np.degrees(np.arctan2(.55, w / 2))
    long = np.hypot(.55, w / 2) + .16
    for s in (-1, 1):
        for i in range(4):                                              # Schindelreihen
            u = (i + .5) / 4 * long - .03
            c, n = np.cos(np.radians(slope)), np.sin(np.radians(slope))
            p.append(box((long / 4 + .06, d + .26, .055), roof, (s * u * c, 0, h + .60 - u * n + .012 * i), .024, (0, s * slope - s * 2.5, 0)))
    p += [tube([(0, -d / 2 - .15, h + .62), (0, d / 2 + .15, h + .62)], .06, mat("wood_leg", DARK), k=1), cut(HEART * .22, .05, mat("ceramic_loveheart", "F0708A"), (0, -d / 2 - .045, h + .20), bevel=.012)]
    p.append(tube([(x * 1.02, -d / 2 - .035, z) for x, z in [(.52, 0)] + [(np.cos(a) * .52, .62 + np.sin(a) * .46) for a in np.linspace(0, np.pi, 9)] + [(-.52, 0)]], .038, wood, k=3, n=8))
    return p


def house_cozy():
    """Kuschelhoehle: weiche Plueschkuppel mit dickem Rand und Bommel."""
    plush, rim = mat("plush_cave", "B9A5DB"), mat("plush_cream", CREAM)
    shell, edge = _dome(.92, .86, 1.36, .10, (.54, 1.08), plush, .62)
    a = np.linspace(np.pi * .5 + .62, np.pi * 2.5 - .62, 30)
    base = [(np.cos(q + np.pi) * .92, np.sin(q + np.pi) * .86, .07) for q in a]
    return [shell, tube(edge, .085, rim, k=2, n=10), tube(base, .09, rim, k=2, n=10), ball(.26, rim, (0, 0, 1.42), n=(16, 12)),
            pillow((1.34, 1.24, .10), mat("plush_floor", "F3DDE8"), (0, .04, .04), e=(.5, .8))] + [cut(HEART * .17, .03, mat("fabric_heart", "F0708A"), (s * .575, -.49, .92), (0, 0, s * 48), .010) for s in (-1, 1)]


def house_ceramic():
    """Keramikhaus als Pilz: helle Kuppel, rotes Dach mit Tupfen."""
    wall, cap, dot = mat("ceramic_wall", "F7EBD8"), mat("ceramic_cap", "E0705C"), mat("ceramic_dot", "FFF7EC")
    shell, edge = _dome(.84, .80, 1.42, .08, (.54, 1.06), wall, .32)
    top = lathe([(.80, .0), (1.02, -.03), (1.08, .06), (.98, .26), (.70, .47), (.34, .59), (1e-4, .62)], cap, (0, 0, 1.12), n=44)
    dots = []
    for az, r, z, q in ((-90, .86, 1.45, .13), (-30, .92, 1.40, .10), (30, .84, 1.47, .12), (95, .90, 1.42, .11), (160, .88, 1.44, .13), (215, .92, 1.40, .09), (-60, .48, 1.68, .09), (70, .42, 1.71, .10), (190, .45, 1.70, .08)):
        c = np.radians(az)
        dots.append(ball((q * 2, q * 2, .09), dot, (np.cos(c) * r, np.sin(c) * r, z), (0, 50 if r > .6 else 25, az), (14, 8)))
    return [shell, top, tube(edge, .05, mat("ceramic_trim", "E3B98C"), k=2, n=10)] + dots


# --- Laufraeder: Gestell und drehender Teil getrennt; Achse nach vorn, offen zum Kind hin ------------------------------

WHEEL_R, AXLE = .80, .92                                                # innen gemessen; passend zu den .tres


def _stand(material, foot):
    p = [tube([(s * .62, .47, .05), (s * .16, .50, AXLE - .10), (0, .50, AXLE)], [.055, .05, .055], material, k=3) for s in (-1, 1)]
    return p + [box((1.62, .15, .10), foot, (0, .47, .05), .04), box((1.62, .13, .09), foot, (0, -.42, .045), .04)] + [box((.12, .95, .08), foot, (s * .70, .02, .04), .03) for s in (-1, 1)] + [ball(.20, foot, (0, .53, AXLE), n=(16, 10))]


def _tread(material, wide=.80, thick=.05):
    q = WHEEL_R
    return lathe([(q, -wide / 2), (q + thick, -wide / 2 - .01), (q + thick + .02, -wide / 2 + .03), (q + thick, 0), (q + thick + .02, wide / 2 - .03), (q + thick, wide / 2 + .01), (q, wide / 2)], material, (0, 0, 0), (90, 0, 0), n=48, k=1, ring=True)


def _rungs(material, count=22, r=.020):
    return [tube([(np.cos(a) * (WHEEL_R - .004), -.37, np.sin(a) * (WHEEL_R - .004)), (np.cos(a) * (WHEEL_R - .004), .37, np.sin(a) * (WHEEL_R - .004))], r, material, n=6, k=1) for a in np.linspace(0, 2 * np.pi, count, False)]


def wheel_simple():
    return _stand(mat("plain_leg", TEAL), mat("plain_foot", "4F9393"))


def wheel_simple_rotor():
    m = mat("plain_wheel", "F6B95A")
    p = [_tread(m), *_rungs(mat("plain_rung", "FBE0AE"))]
    return p + [tube([(0, .38, 0), (np.cos(a) * WHEEL_R, .38, np.sin(a) * WHEEL_R)], .034, m, n=8, k=1) for a in np.linspace(0, 2 * np.pi, 6, False)] + [lathe([(.17, -.03), (.17, .03), (1e-4, .05)], m, (0, .38, 0), (90, 0, 0), n=20, k=1)]


def wheel_wood():
    return _stand(mat("wood_leg", DARK), mat("wood_body", WOOD))


def wheel_wood_rotor():
    light, ring = mat("wood_light", LIGHT), mat("wood_body", WOOD)
    disc = lathe([(1e-4, -.02), (WHEEL_R + .03, -.02), (WHEEL_R + .03, .02), (1e-4, .02)], light, (0, .39, 0), (90, 0, 0), n=48, k=1)
    return [_tread(ring), disc, *_rungs(mat("fabric_cork", "C79A68"), 28, .016)] + [ball((.16, .03, .16), mat("wood_leg", DARK), (np.cos(a) * .56, .372, np.sin(a) * .56), n=(12, 8)) for a in np.linspace(.3, .3 + 2 * np.pi, 5, False)] + paw(.42, mat("wood_leg", DARK), (0, .37, .0), depth=.03)


def wheel_premium():
    return _stand(mat("metal_gold", GOLD), mat("ceramic_foot", "FFF7EC"))


def wheel_premium_rotor():
    pearl, gold = mat("ceramic_wheel", "BFD9EC"), mat("metal_gold", GOLD)
    p = [_tread(pearl), *_rungs(mat("fabric_soft", "EAF4FA"), 30, .018)]
    p += [lathe([(WHEEL_R + .07, s * .37 - .02), (WHEEL_R + .095, s * .37), (WHEEL_R + .07, s * .37 + .02)], gold, (0, 0, 0), (90, 0, 0), n=48, k=1, ring=True) for s in (-1, 1)]
    for a in np.linspace(0, 2 * np.pi, 5, False):
        p += [tube([(0, .38, 0), (np.cos(a) * WHEEL_R, .38, np.sin(a) * WHEEL_R)], .030, gold, n=8, k=1), cut(STAR * .30, .05, mat("ceramic_star", "FFE08A"), (np.cos(a + .63) * .50, .37, np.sin(a + .63) * .50), (0, -np.degrees(a), 0), .014)]
    return p + [ball(.24, gold, (0, .37, 0), n=(18, 12))]


# --- Tunnel ----------------------------------------------------------------------------------------------------------

def tunnel_wood():
    """Ausgehoehlter Baumstamm."""
    bark = _arch(1.9, .57, .42, .08, mat("wood_bark", "9A6A40"), lambda x, i: .035 * np.sin(i * 1.7 + 2 * np.sin(x * 3)) + .015 * np.sin(x * 9 + i))
    p = [bark]
    for s in (-1, 1):                                                   # helle Schnittkanten mit Rinde
        pts = [(s * .955, .61, .0), (s * .955, .61, .42)] + [(s * .955, np.cos(a) * .61, .42 + np.sin(a) * .61) for a in np.linspace(.25, np.pi - .25, 9)] + [(s * .955, -.61, .42), (s * .955, -.61, 0)]
        p.append(tube(pts, .058, mat("wood_light", LIGHT), k=3, n=8))
    leaf = mat("fabric_leaf", "8DB56C")
    return p + [ball((.20, .13, .05), leaf, (-.35 + .17 * i, -.22 + .1 * (i % 2), 1.085 - .02 * i), (18, 10, 40 * i), (12, 8)) for i in range(3)] + [lathe([(.10, 0), (.13, .02), (.12, .12), (1e-4, .13)], bark.data.materials[0], (.45, -.18, 1.02), (12, 0, 0), n=14, k=2)]


def tunnel_cork():
    """Korkroehre: warm, krumm und knubbelig."""
    m = mat("fabric_cork", "B98654")
    shell = _arch(1.8, .57, .42, .09, m, lambda x, i: .05 * np.sin(i * 2.3 + x * 4) * np.cos(x * 7 + i) + .03 * np.sin(x * 13), cols=33)
    rng = np.random.default_rng(4)
    knobs = []
    for _ in range(26):
        a, x = rng.uniform(.1, np.pi - .1), rng.uniform(-.82, .82)
        q = rng.uniform(.05, .10)
        knobs.append(ball((q * 2.4, q * 2, q), mat("fabric_cork2", "9C6C40"), (x, np.cos(a) * .64, .42 + np.sin(a) * .64), (90 - np.degrees(a), 0, 0), (10, 7)))
    return [shell] + knobs


def tunnel_pipes():
    """Roehrensystem: durchsichtige bunte Roehren mit Kupplungen."""
    p = []
    for x, c in ((-.80, "7CC4C4"), (0, "F6B95A"), (.80, "EC8C9A")):
        part = _arch(.76, .57, .42, .035, mat("glass_" + c, c, .42), cols=5)
        part.data.transform(Matrix.Translation((x, 0, 0)))
        p.append(part)
    for x, c in ((-1.20, "4F9393"), (-.40, "4F9393"), (.40, "D9743F"), (1.20, "D9743F")):
        ring = _arch(.13, .57, .42, .075, mat("plain_" + c, c), cols=4)
        ring.data.transform(Matrix.Translation((x, 0, 0)))
        p.append(ring)
    return p


# --- Naepfe, Futter, Trinkflasche ----------------------------------------------------------------------------------------

def _dish(material, inner, r=.30, h=.17, wave=None):
    out = lathe([(r * .82, 0), (r * .98, .02), (r * 1.04, h * .55), (r, h), (r * .90, h + .005), (r * .84, h * .62), (r * .60, h * .38), (1e-4, h * .34)], material, n=36, wave=wave)
    return [out, lathe([(r * .82, h * .60), (r * .58, h * .40), (1e-4, h * .36)], inner, n=30, k=3)]


def ham_bowl_ceramic():
    return _dish(mat("ceramic_dish", "8FC1C1"), mat("ceramic_in", "F7F1E6")) + [cut(HEART * .13, .03, mat("ceramic_loveheart", "F0708A"), (0, -.305, .085), bevel=.008)]


def ham_bowl_wood():
    return _dish(mat("wood_body", WOOD), mat("wood_light", LIGHT), wave=lambda a, i: .02 * np.sin(5 * a)) + [ball((.12, .035, .10), mat("wood_leg", DARK), (0, -.31, .085), n=(12, 8))]


def ham_bowl_premium():
    gold = mat("metal_gold", GOLD)
    return _dish(mat("ceramic_pearl", "FFF7EC"), mat("ceramic_in2", "FCE7DC"), .31, .19) + [lathe([(.285, .185), (.325, .185), (.325, .205), (.285, .205)], gold, n=36, k=1, ring=True), lathe([(.27, 0), (.33, .0), (.32, .035), (.27, .035)], gold, n=36, k=1, ring=True),
            cut(STAR * .13, .03, gold, (0, -.32, .10), bevel=.006)]


def _pile(shapes, count, seed, r=.21, base=.075):
    """Haeufchen: shapes = Liste (Groesse, Material)."""
    rng = np.random.default_rng(seed)
    p = [ball((r * 2, r * 2, .10), shapes[0][1], (0, 0, base), n=(18, 8))]
    for i in range(count):
        a, q = i * 2.4, r * .93 * np.sqrt((i + .5) / count)
        size, m = shapes[i % len(shapes)]
        p.append(ball(size, m, (np.cos(a) * q, np.sin(a) * q, base + .050 * np.sqrt(max(1 - (q / r) ** 2, 0)) + .012), tuple(rng.uniform(-40, 40, 2)) + (rng.uniform(0, 180),), (8, 6)))
    return p


def ham_fill_mix():
    return _pile([((.09, .055, .035), mat("plain_corn", "F0C24F")), ((.07, .05, .04), mat("plain_oat", "D8B27A")), ((.10, .05, .03), mat("plain_seed", "6B5344")), ((.06, .06, .05), mat("plain_pea", "8FB560"))], 34, 1)


def ham_fill_veg():
    p = [ball((.40, .40, .09), mat("fabric_salad", "9CC46B"), (0, 0, .085), n=(16, 8))]
    p += [lathe([(.055, -.016), (.06, 0), (.055, .016), (1e-4, .018)], mat("plain_carrot", "F08A3C"), (np.cos(a) * .12, np.sin(a) * .12, .135), (35, 20, np.degrees(a)), n=14, k=1) for a in np.linspace(0, 2 * np.pi, 6, False)]
    return p + [ball((.13, .10, .08), mat("plain_broccoli", "6FA04A"), (0, .0, .155), n=(12, 8)), box((.09, .07, .06), mat("plain_cucumber", "CFE3A0"), (.05, -.08, .15), .015, (20, 10, 30))]


def ham_fill_sunflower():
    return _pile([((.12, .06, .035), mat("plain_shell", "4A3B32")), ((.115, .055, .035), mat("plain_shell2", "E9DCC2"))], 24, 3)


def _sack(color, band, badge):
    m = mat("fabric_sack", color)
    return [pillow((.44, .30, .50), m, (0, 0, .25), e=(.45, .5)), tube([(-.16, 0, .49), (-.10, 0, .56), (.10, 0, .56), (.16, 0, .49)], .05, m, k=4), tube([(np.cos(a) * .14, np.sin(a) * .09, .50) for a in np.linspace(0, 2 * np.pi, 10, False)], .018, mat("fabric_band", band), closed=True, k=2)] + badge


def ham_food_mix():
    return _sack("EFD9B4", CORAL, [cut(HEART * .20, .03, mat("fabric_badge", TEAL), (0, -.150, .26), bevel=.008)] + [ball((.07, .03, .045), mat("plain_corn", "F0C24F"), (x, -.17, z), (0, a, 0), (8, 6)) for x, z, a in ((-.05, .27, 30), (.05, .28, -30), (0, .22, 90))])


def ham_food_veg():
    basket = mat("wood_basket", "C99A62")
    p = [lathe([(.18, 0), (.24, .02), (.27, .18), (.29, .19), (.28, .21), (.24, .20), (.21, .06), (1e-4, .05)], basket, n=30, wave=lambda a, i: .015 * np.sin(14 * a))]
    p += [lathe([(1e-4, 0), (.03, .05), (.06, .22), (.055, .27), (1e-4, .29)], mat("plain_carrot", "F08A3C"), (x, y, .13), r, n=14) for x, y, r in ((-.08, 0, (12, -22, 0)), (.03, -.05, (18, 8, 0)))]
    p += [ball((.17, .10, .05), mat("fabric_leaf", "7DB35A"), (x, .02, z), (0, a, 0), (10, 7)) for x, z, a in ((-.23, .45, 60), (-.15, .50, 100), (.09, .46, 80), (.16, .42, 30))]
    return p + [ball((.20, .18, .16), mat("plain_broccoli", "6FA04A"), (.13, .05, .25), n=(14, 10)), ball((.15, .14, .12), mat("plain_radish", "E86A7E"), (.02, .12, .24), n=(14, 10))]


def ham_food_sunflower():
    petal = mat("fabric_petal", "F8C545")
    flower = [ball((.17, .035, .085), petal, (np.cos(a) * .13, -.165, .27 + np.sin(a) * .13), (0, -np.degrees(a), 0), (10, 7)) for a in np.linspace(0, 2 * np.pi, 10, False)]
    return _sack("CFE3C4", GOLD, flower + [ball((.17, .06, .17), mat("fabric_core", "6B4A34"), (0, -.175, .27), n=(14, 10))])


def ham_bottle():
    """Trinkflasche an einem Holzpfosten, Roehrchen auf Maulhoehe."""
    wood, metal = mat("wood_body", WOOD), mat("metal_spout", "D8DDE0")
    p = [box((.46, .40, .06), wood, (0, .06, .03), .025), box((.11, .09, 1.30), wood, (0, .17, .68), .03), ball(.17, mat("wood_leg", DARK), (0, .17, 1.36), n=(14, 10))]
    p += [lathe([(.05, .56), (.13, .60), (.17, .68), (.17, 1.12), (.14, 1.20), (.05, 1.23), (1e-4, 1.235)], mat("glass_bottle", "D8EEF4", .30), (0, 0, 0), n=28)]
    p += [lathe([(.075, .50), (.085, .52), (.085, .60), (.06, .62)], mat("plain_cap", TEAL), n=20, k=1), tube([(0, 0, .53), (0, -.02, .47), (0, -.12, .46), (0, -.23, .505)], [.034, .032, .028, .024], metal, k=4, n=10), ball(.045, metal, (0, -.24, .510), n=(10, 8))]
    return p + [tube([(np.cos(a) * .178, np.sin(a) * .178, z) for a in np.linspace(0, 2 * np.pi, 14, False)], .014, mat("plain_strap", CORAL), closed=True, k=2, n=8) for z in (.80, 1.05)]


def ham_bottle_water():
    """Wasserstand; der Ursprung liegt am Boden der Flasche, damit er sich in der Hoehe stauchen laesst."""
    return [lathe([(.04, 0), (.115, .03), (.150, .11), (.150, .46), (1e-4, .465)], mat("glass_water", "6FC3E0", .62), n=24, k=2)]


# --- Spielzeug --------------------------------------------------------------------------------------------------------------

def toy_chew():
    """Knabberholz: Zweige, mit Bast zusammengebunden."""
    p = []
    for i, (y, z, a) in enumerate(((-.09, .08, 4), (.09, .08, -6), (0, .22, 2))):
        c = np.radians(a)
        ends = [(s * .46 * np.cos(c), y + s * .46 * np.sin(c), z) for s in (-1, 1)]
        p.append(tube([ends[0], (0, y, z + .012), ends[1]], [.082, .076, .082], mat("wood_bark", "9A6A40"), k=3))
        p += [ball((.03, .145, .145), mat("wood_light", LIGHT), e, n=(12, 8)) for e in ends]
    return p + [tube([(x, np.cos(a) * .185, .125 + np.sin(a) * .175) for a in np.linspace(0, 2 * np.pi, 12, False)], .020, mat("fabric_bast", "EBD3A4"), closed=True, k=2, n=8) for x in (-.16, .16)] + [ball((.16, .10, .04), mat("fabric_leaf", "8DB56C"), (.1, -.1, .31), (10, 10, 30), (10, 7))]


def toy_busy():
    """Beschaeftigungsspielzeug: Bogen mit bunten Perlen und Gloeckchen."""
    wood = mat("wood_body", WOOD)
    p = [box((1.0, .44, .07), mat("wood_light", LIGHT), (0, 0, .035), .03), tube([(-.42, 0, .05), (-.42, 0, .62), (-.25, 0, .90), (.25, 0, .90), (.42, 0, .62), (.42, 0, .05)], .045, wood, k=5)]
    for x, beads in ((-.22, ("EC8C78", "F6B95A", "5FA8A8")), (.22, ("8DB56C", "B9A5DB", "F0708A"))):
        p.append(tube([(x, 0, .88), (x, 0, .30)], .012, mat("fabric_string", CREAM), n=6, k=1))
        p += [ball(.15, mat("plain_bead" + c, c), (x, 0, .70 - i * .15), n=(14, 10)) for i, c in enumerate(beads)]
    gold = mat("metal_gold", GOLD)
    return p + [tube([(0, 0, .90), (0, 0, .62)], .012, mat("fabric_string", CREAM), n=6, k=1), lathe([(.13, .42), (.135, .44), (.10, .50), (.08, .60), (.03, .63), (1e-4, .635)], gold, n=22), ball(.06, gold, (0, 0, .42), n=(10, 8))]


def toy_forage():
    """Futtersuchspielzeug: Brett mit Mulden, Deckelchen und versteckten Kernen."""
    p = [box((1.05, .74, .12), mat("wood_body", WOOD), (0, 0, .06), .045), box((.97, .66, .03), mat("wood_light", LIGHT), (0, 0, .118), .012)]
    colors = ("5FA8A8", "EC8C78", "F6B95A", "8DB56C", "B9A5DB", "F0708A")
    for i, c in enumerate(colors):
        x, y = (i % 3 - 1) * .31, (.16 if i < 3 else -.16)
        p.append(lathe([(.125, .125), (.13, .14), (.11, .145), (.10, .13), (1e-4, .128)], mat("wood_leg", DARK), (x, y, 0), n=20, k=1))
        if i % 2 == 0:
            p += [lathe([(.10, 0), (.115, .015), (.10, .045), (1e-4, .055)], mat("plain_lid" + c, c), (x, y, .145), n=20), ball(.055, mat("wood_light", LIGHT), (x, y, .205), n=(10, 8))]
        else:
            p += [ball((.07, .045, .03), mat("plain_seed", "6B5344"), (x + dx, y + dy, .15), (0, 0, a), (8, 6)) for dx, dy, a in ((-.03, .02, 20), (.03, -.02, 80), (.01, .04, 130))]
    return p


# --- Einstreu ------------------------------------------------------------------------------------------------------------------

FLOOR = (7.2, 4.8)                                                       # Hamster-Meter


def _bedding(kind, ground, flakes, seed, long=.17, wide=.045, count=420):
    """Unebene Schicht mit losen Flocken. flakes = Farben."""
    w, d = FLOOR
    nx, ny = 44, 30
    xs, ys = np.linspace(-w / 2, w / 2, nx), np.linspace(-d / 2, d / 2, ny)
    hill = lambda x, y: .022 * np.sin(x * 2.1 + seed) * np.cos(y * 2.7) + .014 * np.sin(x * 5.3 + y * 4.1) + .10 * np.clip((np.maximum(np.abs(x) / (w / 2), np.abs(y) / (d / 2)) - .93) / .07, 0, 1) ** 2 - .012
    bm = bmesh.new()
    v = [[bm.verts.new((x, y, hill(x, y))) for y in ys] for x in xs]
    for i in range(nx - 1):
        for j in range(ny - 1):
            bm.faces.new((v[i][j], v[i + 1][j], v[i + 1][j + 1], v[i][j + 1]))
    parts = [_object(bm, mat(kind + "_ground", ground))]
    rng = np.random.default_rng(seed)
    for color in flakes:
        bm = bmesh.new()
        for _ in range(count // len(flakes)):
            x, y, a = rng.uniform(-w / 2 + .1, w / 2 - .1), rng.uniform(-d / 2 + .1, d / 2 - .1), rng.uniform(0, 2 * np.pi)
            l, b, up, roll = long * rng.uniform(.6, 1.3), wide * rng.uniform(.7, 1.3), rng.uniform(.010, .045), rng.uniform(-.5, .5)
            c, s = np.cos(a), np.sin(a)
            rows = []
            for t in (-1, 0, 1):
                z = hill(x, y) + .010 + up * (1 - t * t)
                rows.append([bm.verts.new((x + c * l * t / 2 - s * e * b / 2, y + s * l * t / 2 + c * e * b / 2, z + roll * e * b / 2)) for e in (-1, 1)])
            for r0, r1 in zip(rows, rows[1:]):
                f = bm.faces.new((r0[0], r1[0], r1[1], r0[1]))
        parts.append(_object(bm, mat(kind + "_" + color, color)))
    return parts


def bedding_paper():
    return _bedding("fabric", "F3EEE6", ("FFFFFF", "F7F2EA", "DCEBEE", "F9E3DC"), 1)


def bedding_natural():
    return _bedding("fabric", "D9BC8C", ("EBD3A4", "C9A56E", "F0DDB6", "B98F58"), 2, .20, .05)


def bedding_premium():
    return _bedding("plush", "F0E3CF", ("FBF1DF", "F6E2C0", "C7B2E0", "9CC46B", "F3A9B4"), 3, .14, .055, 460)


def _litter_bag(color, stripe, badge):
    m = mat("plain_bag", color)
    return [pillow((.62, .34, .78), m, (0, 0, .39), e=(.28, .4)), box((.60, .05, .07), mat("plain_fold", stripe), (0, 0, .80), .02), box((.46, .03, .34), mat("plain_label", CREAM), (0, -.165, .40), .012)] + badge


def litter_paper():
    return _litter_bag("8FC1D6", "6FA6BD", [box((.24, .02, .05), mat("plain_strip" + c, c), (x, -.19, z), .008, (0, a, 0)) for x, z, a, c in ((-.04, .46, 25, "FFFFFF"), (.05, .39, -20, "BBD8E4"), (-.03, .33, 8, "F3C5B6"))])


def litter_natural():
    return _litter_bag("B9CF8F", "8DB56C", [ball((.22, .03, .11), mat("fabric_leaf", "6FA04A"), (x, -.19, .41), (0, a, 0), (12, 8)) for x, a in ((-.07, -50), (.07, 50))] + [tube([(0, -.19, .28), (0, -.195, .42)], .012, mat("fabric_leaf", "6FA04A"), n=6, k=1)])


def litter_premium():
    return _litter_bag("C4B0E0", GOLD, [cut(STAR * .26, .03, mat("metal_gold", GOLD), (0, -.19, .41), bevel=.008)])


ROOM = [cage]
def toy_nut():
    """Walnuss am Band zum Hinterherziehen, Nase nach vorn (-Y), Band nach hinten."""
    shell, seam = mat("wood_nut", "C08A54"), mat("wood_nutseam", "9A6A3E")
    parts = [ball((.25, .29, .24), shell, (0, 0, .12), n=(28, 18)), tube([(0, np.sin(a) * .150, .12 + np.cos(a) * .125) for a in np.linspace(0, 2 * np.pi, 20, False)], .011, seam, True)]
    for x in (-1, 1):
        for k in (.035, .08):
            parts.append(tube([(x * (k + .012 * np.sin(6 * a)), np.sin(a) * .148 * np.sqrt(1 - (k / .13) ** 2), .12 + np.cos(a) * .122 * np.sqrt(1 - (k / .13) ** 2)) for a in np.linspace(-2.6, 2.6, 18)], .007, seam, n=8))
    parts += [tube([(0, .14, .14), (.05, .24, .06), (-.04, .36, .02), (.03, .48, .02)], .016, mat("fabric_ribbon", CORAL)), ball(.07, mat("plain_bead", TEAL), (.03, .50, .035), n=(14, 10))]
    for s in (-1, 1):
        parts.append(pillow((.13, .07, .035), mat("fabric_ribbon", CORAL), (s * .065, .135, .20), (0, s * 14, s * 20), (.8, .8)))
    from mathutils import Matrix
    for part in parts:
        part.data.transform(Matrix.Scale(1.28, 4))
    return parts


def toy_marble():
    """Holzkugel mit bunten Streifen; Mittelpunkt im Ursprung."""
    r = .19
    parts = [ball(2 * r, mat("wood_ball", LIGHT), n=(32, 20))]
    for z0, z1, c, n in ((-.16, .16, TEAL, "a"), (.42, .60, CORAL, "b"), (-.60, -.42, GOLD, "c")):
        parts.append(lathe([(np.cos(q) * r * 1.018, np.sin(q) * r * 1.018) for q in np.linspace(np.arcsin(z0), np.arcsin(z1), 6)], mat("plain_marble" + n, c), n=40, k=1))
    return parts


CAGE = [house_wood, house_cozy, house_ceramic, wheel_simple, wheel_simple_rotor, wheel_wood, wheel_wood_rotor, wheel_premium, wheel_premium_rotor,
        tunnel_wood, tunnel_cork, tunnel_pipes, ham_bowl_ceramic, ham_bowl_wood, ham_bowl_premium, ham_fill_mix, ham_fill_veg, ham_fill_sunflower,
        ham_food_mix, ham_food_veg, ham_food_sunflower, ham_bottle, ham_bottle_water, toy_chew, toy_busy, toy_forage, toy_nut, toy_marble,
        bedding_paper, bedding_natural, bedding_premium, litter_paper, litter_natural, litter_premium]
