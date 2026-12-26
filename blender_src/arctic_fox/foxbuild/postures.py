"""Koerperhaltungen (stehen, sitzen, schlafen) und Zwischenstufen davon."""
import numpy as np
from mathutils import Matrix, Vector
from . import lashes
from .posing import LEGS, Pose, rot
from .rig import LID_OPEN
from .sdf import smoothstep

SIDES = (("L", 1), ("R", -1))
LEG_BONES = {n + s for names in LEGS.values() for n in names for s, _ in SIDES}
# Schwanz liegt beim Sitzen und Schlafen auf derselben (rechten) Seite: Richtung und Hoehe je Glied
SIT_TAIL = (np.array([-15, -45, -75, -105, -130, -150.]), np.array([.15, .165, .175, .17, .15, .125]))
SLEEP_TAIL = (np.array([-40, -80, -120, -150, -165, -170.]), np.array([.14, .155, .165, .165, .15, .13]))

TAILS = {"sit": SIT_TAIL, "sleep": SLEEP_TAIL}


def _stand(p):
    return {(k, s): (p.rest[f"{k}_paw_{s}"][:3, 3].copy(), 0.) for k in LEGS for s, _ in SIDES}


def _sit(p):
    p.shift["hips"] = np.array([0, -.045, -.135])
    p.turn("hips", x=-34)
    p.turn("spine", x=-4)
    p.turn("chest", x=6)
    p.turn("neck", x=14)
    p.turn("head", x=16)
    feet = _stand(p)
    for s, x in SIDES:
        feet["hind", s] = (feet["hind", s][0] + [x * .035, -.09, 0], x * 14.)
    p.tail(*SIT_TAIL)
    return feet


def _sleep(p):
    p.shift["hips"] = np.array([.02, 0, -.125])
    p.shift["neck"] = np.array([0, -.01, -.015])
    p.orient("hips", rot(z=14) @ rot(x=1))
    p.turn("spine", x=2, z=10)
    p.turn("chest", x=5, z=12)
    p.orient("neck", rot(z=-26) @ rot(x=76))
    p.orient("head", rot(z=-34) @ rot(y=-9) @ rot(x=13))
    feet = {}
    for s, x in SIDES:
        for kind, body, reach, z, yaw in (("front", "chest", (x * .01, -.13, 0), .06, -12.), ("hind", "hips", (x * .03, 0, 0), .07, x * 14.)):
            t = p.world(f"{kind}_upper_leg_{s}")[1] + p.world(body)[0] @ np.array(reach)
            t[2] = z
            feet[kind, s] = (t, yaw)
    p.tail(*SLEEP_TAIL)
    return feet


POSTURES = {"stand": _stand, "sit": _sit, "sleep": _sleep}


def _slerp(a, b, t):
    return np.array(Matrix(a).to_quaternion().slerp(Matrix(b).to_quaternion(), t).to_matrix())


def _place_feet(p, feet):
    for (kind, s), (ankle, yaw) in feet.items():
        p.leg(kind, s, ankle, 1 if kind == "hind" else -1, yaw=yaw)


def between(rig, a, b, t):
    """Haltung zwischen a und b, t von 0 bis 1. Fuesse, die ihren Platz wechseln, machen einen kleinen Schritt."""
    pa, pb, p = Pose(rig), Pose(rig), Pose(rig)
    fa, fb = POSTURES[a](pa), POSTURES[b](pb)
    u = float(smoothstep(0, 1, t))
    for bone in set(pa.local) | set(pb.local):
        p.local[bone] = _slerp(pa.local.get(bone, np.eye(3)), pb.local.get(bone, np.eye(3)), u)
    for bone in set(pa.shift) | set(pb.shift):
        zero = np.zeros(3)
        p.shift[bone] = (1 - u) * pa.shift.get(bone, zero) + u * pb.shift.get(bone, zero)
    if "stand" not in (a, b):
        p.tail(*((1 - u) * x + u * y for x, y in zip(TAILS[a], TAILS[b])))
    feet = {}
    for key in fa:
        (xa, ya), (xb, yb) = fa[key], fb[key]
        start = .15 if key[1] == "L" else .35                       # linke und rechte Pfote nacheinander
        k = float(smoothstep(start, start + .45, t))
        ankle = (1 - k) * xa + k * xb
        ankle[2] += min(.5 * np.linalg.norm(xb - xa), .035) * np.sin(np.pi * k)
        feet[key] = (ankle, (1 - k) * ya + k * yb)
    _place_feet(p, feet)
    # Im Stand gilt exakt die Ruhepose, nicht die (fast gleiche) IK-Loesung
    rest = (1 - smoothstep(0, .2, t) if a == "stand" else 0) + (smoothstep(.8, 1, t) if b == "stand" else 0)
    if rest > 0:
        for bone in LEG_BONES:
            p.local[bone] = _slerp(p.local[bone], np.eye(3), float(rest))
    return p


# Gang auf der Stelle: linke Hinter-, linke Vorder-, rechte Hinter-, rechte Vorderpfote
WALK_SECONDS = .80
WALK_STANCE = .60                                                    # Anteil des Zyklus mit Bodenkontakt
WALK_REACH = {"front": .080, "hind": .080}                           # Pfote schwingt so weit vor und zurueck
WALK_SPEED = 2 * WALK_REACH["front"] / (WALK_STANCE * WALK_SECONDS)  # hierbei rutschen die Pfoten nicht
WALK_LIFT = {"front": .062, "hind": .050}
WALK_OFFSET = {("hind", "L"): 0., ("front", "L"): .22, ("hind", "R"): .5, ("front", "R"): .72}


def _step(u, stance=WALK_STANCE):
    """Weg einer Pfote im Zyklus: (vor/zurueck -1..1, Hoehe 0..1, Pfotenneigung in Grad, + = Zehen nach unten)."""
    if u < stance:
        v = u / stance
        # setzt mit der Ferse zuerst auf und rollt am Ende ueber die Zehen ab
        return -1 + 2 * v, 0., -10 * float(smoothstep(.12, 0, v)) + 27 * float(smoothstep(.62, 1, v))
    v = (u - stance) / (1 - stance)
    lift = np.sin(np.pi * v ** .85)
    return 1 - 2 * float(smoothstep(0, 1, v)), float(lift), 27 + 20 * float(np.sin(np.pi * min(v * 1.6, 1))) - 37 * float(smoothstep(.25, 1, v))


def walk(rig, phase, amount=1.):
    """Laufpose; phase 0..1 im Zyklus, amount blendet zwischen Stand (0) und vollem Gang (1)."""
    p = Pose(rig)
    wave = lambda k, shift=0.: amount * np.sin(2 * np.pi * (k * phase + shift))
    p.shift["hips"] = np.array([.012 * wave(1, .20), 0, -.022 * amount + .011 * wave(2, .12)])
    p.turn("hips", x=2.2 * wave(2, .05), y=5.5 * wave(1, .20), z=8 * wave(1, .25))
    p.turn("spine", x=-1.5 * wave(2, .15), y=-4 * wave(1, .20), z=-7 * wave(1, .25))
    p.turn("chest", x=-1.5 * wave(2, .20), y=-5 * wave(1, .10), z=-7 * wave(1, .22))
    p.turn("neck", x=4 * amount + 3.5 * wave(2, .30), z=3 * wave(1, .22))
    p.turn("head", x=-4 * amount - 4.5 * wave(2, .22), y=3.5 * wave(1, .12), z=3 * wave(1, .20))
    for i in range(1, 7):
        p.turn(f"tail_{i:02d}", x=2.2 * wave(2, -.07 * i), z=(3 + 1.6 * i) * wave(1, .1 - .08 * i))
    for (kind, s), (ankle, _) in _stand(p).items():
        y, lift, pitch = _step((phase + WALK_OFFSET[kind, s]) % 1)
        # Schulterblatt und Huefte wandern mit der Pfote, das macht die kurzen Beine laenger
        p.shift[f"{kind}_upper_leg_{s}"] = amount * np.array([0, (.026 if kind == "front" else .018) * y, .010 * lift])
        bone = f"{kind}_paw_{s}"
        pitch *= amount
        toe = (_toe(p, bone) if pitch > 0 else _heel(p, bone)) - p.rest[bone][:3, 3]
        ankle += amount * np.array([0, WALK_REACH[kind] * y, WALK_LIFT[kind] * lift])
        ankle += toe - rot(x=pitch) @ toe                            # Drehpunkt sind Zehen bzw. Ferse, nicht der Knoechel
        p.leg(kind, s, ankle, 1 if kind == "hind" else -1, paw=pitch)
    if amount < .25:                                                 # im Stand exakt die Ruhepose
        for bone in LEG_BONES:
            p.local[bone] = _slerp(np.eye(3), p.local[bone], float(smoothstep(0, .25, amount)))
    return p


# Welpengalopp: Hinterpfoten stossen fast zusammen ab, Flug, Vorderpfoten landen fast zusammen
RUN_SECONDS = 14 / 30
RUN_STANCE = .32
RUN_REACH = .098
RUN_SPEED = 2 * RUN_REACH / (RUN_STANCE * RUN_SECONDS)
RUN_LIFT = {"front": .085, "hind": .070}
RUN_OFFSET = {("front", "L"): 0., ("front", "R"): .09, ("hind", "L"): .52, ("hind", "R"): .60}


def run(rig, phase):
    p = Pose(rig)
    wave = lambda peak, k=1: np.cos(2 * np.pi * k * (phase - peak))      # 1 bei Phase peak
    p.shift["hips"] = np.array([0, 0, -.010 + .032 * wave(.90)])
    p.turn("hips", x=3 + 11 * wave(.20), z=2 * wave(.45))
    p.turn("spine", x=9 * wave(.42), z=-2 * wave(.45))                   # rund beim Sammeln, lang im Flug
    p.turn("chest", x=6 * wave(.45))
    p.turn("neck", x=6 - 5 * wave(.30))
    p.orient("head", rot(x=-3 + 5 * wave(.12), z=1.5 * wave(.45)))       # Blick bleibt ruhig nach vorn
    for i in range(1, 7):
        p.turn(f"tail_{i:02d}", x=-5 + (3 + .9 * i) * wave(.35 + .07 * i), z=2 * wave(.4 + .08 * i))
    for (kind, s), (ankle, _) in _stand(p).items():
        u = (phase + RUN_OFFSET[kind, s]) % 1
        y, lift, pitch = _step(u, RUN_STANCE)
        # in der Luft weiter ausgreifen als am Boden: vorn vor der Landung, hinten nach dem Abstoss
        y += -.55 * np.exp(-((u - .84) / .09) ** 2) if kind == "front" else .55 * np.exp(-((u - .47) / .09) ** 2)
        p.shift[f"{kind}_upper_leg_{s}"] = np.array([0, (.034 if kind == "front" else .026) * y, .012 * lift])
        bone = f"{kind}_paw_{s}"
        toe = (_toe(p, bone) if pitch > 0 else _heel(p, bone)) - p.rest[bone][:3, 3]
        ankle += np.array([0, RUN_REACH * y, RUN_LIFT[kind] * lift])
        ankle += toe - rot(x=pitch) @ toe
        p.leg(kind, s, ankle, 1 if kind == "hind" else -1, paw=pitch)
    return p


def speed_up(rig, phase, amount):
    """Zwischen Laufen (0) und Rennen (1); beide in derselben Phase."""
    if amount in (0, 1):
        return run(rig, phase) if amount else walk(rig, phase)
    a, b, p = walk(rig, phase), run(rig, phase), Pose(rig)
    for bone in set(a.local) | set(b.local):
        p.local[bone] = _slerp(a.local.get(bone, np.eye(3)), b.local.get(bone, np.eye(3)), amount)
    for bone in set(a.shift) | set(b.shift):
        p.shift[bone] = (1 - amount) * a.shift.get(bone, np.zeros(3)) + amount * b.shift.get(bone, np.zeros(3))
    return p


TURNS = {45: (1, .75), 90: (2, 1.2), 180: (4, 2.1)}                     # Winkel: (Schritte je Pfote, Sekunden)
TURN_OFFSET = {("hind", "L"): 0., ("front", "L"): .2, ("hind", "R"): .4, ("front", "R"): .6}


def turn(rig, angle, t):
    """Umdrehen auf der Stelle mit kleinen Schritten, t 0..1; angle > 0 = nach links.

    Der Koerper selbst bleibt in der Animation gerade: Das Spiel dreht das Tier dabei um angle * smoothstep(t),
    dann stehen die Pfoten in der Welt still."""
    p = Pose(rig)
    steps, seconds = TURNS[abs(angle)]
    side = np.sign(angle)
    body = lambda u: angle * float(smoothstep(0, 1, u))
    on = float(smoothstep(0, .18, t) * smoothstep(1, .80, t))
    bob = on * np.sin(2 * np.pi * (2 * steps * t))
    sway = on * np.sin(2 * np.pi * steps * t)
    p.shift["hips"] = np.array([.007 * sway, 0, -.014 * on + .006 * bob])
    p.turn("hips", y=3 * sway, z=-side * 5 * on)                          # Po folgt etwas spaeter
    p.turn("spine", z=side * 5 * on)
    p.turn("chest", y=-2.5 * sway, z=side * 5 * on)
    early = float(smoothstep(0, .14, t) * smoothstep(.96, .62, t))        # Kopf schaut zuerst in die neue Richtung
    p.turn("neck", x=2 * on, y=side * 10 * early)                        # Hals und Kopf stehen aufrecht: y = zur Seite schauen
    p.turn("head", x=-2 * on + 1.5 * bob, y=side * 17 * early, z=side * 3 * early)
    late = float(smoothstep(.05, .35, t) * smoothstep(1, .75, t))
    for i in range(1, 7):
        p.turn(f"tail_{i:02d}", z=-side * (3 + 1.2 * i) * late + 2 * on * np.sin(2 * np.pi * steps * t - .4 * i))
    for (kind, s), (ankle, _) in _stand(p).items():
        starts = [(c + TURN_OFFSET[kind, s]) / steps for c in range(steps)]
        swing = .38 / steps
        plants = [0.] + [body((a + swing + b) / 2) for a, b in zip(starts, starts[1:])] + [angle]
        now, lift = plants[0], 0.
        for c, a in enumerate(starts):
            k = float(np.clip((t - a) / swing, 0, 1))
            now += (plants[c + 1] - plants[c]) * float(smoothstep(0, 1, k))
            lift += np.sin(np.pi * k)
        yaw = now - body(t)
        place = rot(z=yaw) @ ankle
        place[2] += .040 * lift
        p.shift[f"{kind}_upper_leg_{s}"] = .30 * (place - ankle) * [1, 1, 0]
        p.leg(kind, s, place, 1 if kind == "hind" else -1, yaw=yaw)
    rest = float(1 - smoothstep(0, .08, t) * smoothstep(1, .92, t))
    for bone in LEG_BONES:
        p.local[bone] = _slerp(p.local[bone], np.eye(3), rest)
    return p


JOY_SECONDS = 2.8


def joy(rig, t):
    """Freudentanz aus dem Stand: ducken, zwei kleine Huepfer, dann vorn runter, Po hoch und wedeln. t in Sekunden."""
    p = Pose(rig)
    ease = lambda a, b, c, d: float(smoothstep(a, b, t) * smoothstep(d, c, t))
    arc = lambda a, b: float(np.sin(np.pi * np.clip((t - a) / (b - a), 0, 1)))
    hops = ((.30, .66, 1.), (.84, 1.20, -1.))                            # (Absprung, Landung, Seite)
    squash = ease(.0, .20, .24, .34) + ease(.62, .72, .76, .88) + ease(1.16, 1.26, 1.32, 1.52)
    air = sum(arc(a, b) for a, b, _ in hops)
    twist = sum(s * ease(a - .08, (a + b) / 2, (a + b) / 2, b + .14) for a, b, s in hops)
    bow = ease(1.36, 1.68, 2.24, 2.66)
    wag_on = ease(.05, .35, 2.35, 2.75)
    wag = lambda lag: wag_on * np.sin(2 * np.pi * 3.4 * t - lag)
    p.shift["hips"] = np.array([.010 * wag(.4) * (1 - air), 0, .078 * air - .030 * squash - .004 * bow])
    p.turn("hips", x=25 * bow - 5 * arc(.30, .66) - 5 * arc(.84, 1.20), y=3 * wag(.3), z=9 * twist + 5 * wag(.2) * bow)
    p.turn("spine", x=3 * bow, z=-3 * wag(.5) * bow)
    p.turn("chest", x=3 * squash, y=-3 * wag(.3), z=-4 * twist - 3 * wag(.6) * bow)
    p.turn("neck", x=-15 * bow + 5 * squash, z=-3 * twist)
    p.turn("head", x=-17 * bow - 5 * air + 4 * squash, y=4 * wag(.9) * bow, z=7 * twist)
    for i in range(1, 7):
        p.turn(f"tail_{i:02d}", x=3 * squash - 3 * air - 2 * bow, z=(5 + 1.3 * i) * wag(.45 * i))
    for (kind, s), (ankle, _) in _stand(p).items():
        front = kind == "front"
        lag = .0 if front else .03                                      # vorn zuerst hoch
        lift = sum(arc(a + lag, b + lag * .4) for a, b, _ in hops)
        ankle += np.array([0, (-.066 * bow - .012 * lift) if front else .016 * lift, .082 * lift])
        p.leg(kind, s, ankle, -1 if front else 1, paw=(16 if front else 26) * lift)
    rest = 1 - ease(0, .12, JOY_SECONDS - .14, JOY_SECONDS)
    for bone in LEG_BONES:
        p.local[bone] = _slerp(p.local[bone], np.eye(3), rest)
    return p


STARTLE_SECONDS = 1.7


def startle(rig, t):
    """Erschrecken aus dem Stand: zusammenzucken, kleiner Satz, geduckt landen und zurueckweichen, langsam aufrichten."""
    p = Pose(rig)
    ease = lambda a, b, c, d: float(smoothstep(a, b, t) * smoothstep(d, c, t))
    air = float(np.sin(np.pi * np.clip((t - .08) / .28, 0, 1)))
    flinch = ease(.0, .06, .08, .16)
    crouch = ease(.28, .42, .85, 1.60)                                   # geduckt nach der Landung
    back = ease(.06, .34, .90, 1.62)                                     # Gewicht nach hinten
    p.shift["hips"] = np.array([0, .034 * back, .066 * air - .018 * flinch - .036 * crouch])
    p.turn("hips", x=-7 * air - 5 * back)
    p.turn("spine", x=5 * crouch)
    p.turn("chest", x=-4 * air + 4 * crouch)
    p.turn("neck", x=-9 * air - 7 * back)
    p.turn("head", x=5 * air + 9 * crouch)
    for i in range(1, 7):
        p.turn(f"tail_{i:02d}", x=-5 * air + 3 * crouch)
    for (kind, s), (ankle, _) in _stand(p).items():
        front = kind == "front"
        lift = float(np.sin(np.pi * np.clip((t - (.08 if front else .11)) / (.28 if front else .22), 0, 1)))
        ankle += np.array([(.010 if s == "L" else -.010) * back, (-.020 if front else .004) * lift, (.078 if front else .056) * lift])
        p.leg(kind, s, ankle, -1 if front else 1, paw=(18 if front else 20) * lift)
    rest = 1 - ease(0, .06, STARTLE_SECONDS - .14, STARTLE_SECONDS)
    for bone in LEG_BONES:
        p.local[bone] = _slerp(p.local[bone], np.eye(3), rest)
    return p


def _course(t, *points):
    """Weicher Verlauf durch (Zeit, Wert)-Punkte ohne Ueberschwingen (monoton kubisch), am Anfang und Ende flach."""
    x, y = np.array(points, float).T
    if t <= x[0] or t >= x[-1]:
        return float(y[0] if t <= x[0] else y[-1])
    h, d = np.diff(x), np.diff(y) / np.diff(x)
    m = np.zeros(len(x))
    for i in range(1, len(d)):
        if d[i - 1] * d[i] > 0:
            m[i] = (h[i - 1] + h[i]) / (h[i - 1] / d[i - 1] + h[i] / d[i])
    i = int(np.searchsorted(x, t, "right")) - 1
    u = (t - x[i]) / h[i]
    return float((1 + 2 * u) * (1 - u) ** 2 * y[i] + u * (1 - u) ** 2 * h[i] * m[i]
                 + u * u * (3 - 2 * u) * y[i + 1] + u * u * (u - 1) * h[i] * m[i + 1])


def _arc(t, a, b):
    return float(np.sin(np.pi * np.clip((t - a) / (b - a), 0, 1)))


STRETCH_SECONDS = 4.4


def stretch(rig, t):
    """Strecken nach dem Schlafen: Vorderpfoten vor, Brust runter, Po hoch; dann nach vorn schieben und
    erst das linke, dann das rechte Hinterbein nach hinten ausstrecken."""
    p = Pose(rig)
    c = lambda *points: _course(t, *points)
    strain = c((.8, 0), (1.15, 1), (1.6, 1), (1.85, 0)) * np.sin(2 * np.pi * 7 * t)      # zittert vor Anspannung
    p.shift["hips"] = np.array([c((2.1, 0), (2.5, -.014), (2.9, -.014), (3.2, .014), (3.55, .014), (4.0, 0)),
                                c((0, 0), (.8, .024), (1.65, .030), (2.45, -.040), (3.5, -.040), (4.2, 0)),
                                c((0, 0), (.8, .013), (1.65, .016), (2.45, -.020), (3.5, -.020), (4.2, 0))])
    p.turn("hips", x=c((0, 0), (.8, 29), (1.65, 32), (2.45, -2), (3.5, -2), (4.2, 0)) + .3 * strain)
    p.turn("spine", x=c((0, 0), (.8, 3), (1.65, 4), (2.45, -3), (3.5, -3), (4.2, 0)))
    p.turn("chest", x=c((0, 0), (.8, 2), (1.65, 1), (2.45, -3), (3.5, -3), (4.2, 0)) + .3 * strain)
    p.turn("neck", x=c((0, 0), (.45, 2), (1.0, -15), (1.65, -18), (2.45, -7), (3.5, -7), (4.2, 0)))
    p.turn("head", x=c((0, 0), (1.0, -8), (1.65, -8), (2.45, -4), (3.5, -4), (4.2, 0)),
           z=c((2.2, 0), (2.6, 5), (2.9, 5), (3.25, -5), (3.6, -5), (4.2, 0)))
    for i in range(1, 7):
        p.turn(f"tail_{i:02d}", x=c((0, 0), (.9, 3 if i < 4 else -5), (1.65, 3 if i < 4 else -6), (2.5, -4), (3.5, -4), (4.3, 0)) + .4 * strain)
    for (kind, s), (ankle, _) in _stand(p).items():
        if kind == "front":
            a, b = (.05, 1.75) if s == "L" else (.25, 1.95)              # vorsetzen und spaeter zurueck, links zuerst
            ankle += np.array([0, -.058 * (smoothstep(a, a + .4, t) - smoothstep(b, b + .4, t)), .022 * (_arc(t, a, a + .4) + _arc(t, b, b + .4))])
            p.leg(kind, s, ankle, -1, paw=8 * (_arc(t, a, a + .4) + _arc(t, b, b + .4)))
        else:
            a = 2.15 if s == "L" else 2.95
            out = c((a, 0), (a + .4, 1), (a + .6, 1), (a + .95, 0))
            shake = np.sin(2 * np.pi * 8 * t) * c((a + .25, 0), (a + .4, 1), (a + .55, 1), (a + .65, 0))
            ankle += np.array([0, .075 * out, .066 * out + .002 * shake])
            p.leg(kind, s, ankle, 1, paw=52 * out)
    _plant(p, _course(t, (0, 1), (.12, 0), (STRETCH_SECONDS - .15, 0), (STRETCH_SECONDS, 1)))
    return p


PLAY_SECONDS = 4.4


def play(rig, t):
    """Spielen: Spielaufforderung mit wedelndem Po, anschleichen und zielen, Maeusesprung mit beiden
    Vorderpfoten voran, neugierig nachsehen, zurueckhuepfen."""
    p = Pose(rig)
    c = lambda *points: _course(t, *points)
    bow = c((0, 0), (.34, 1), (1.45, 1), (1.85, 0))
    aim = c((1.75, 0), (1.9, 1), (2.12, 1), (2.26, 0))                   # Po wackelt vor dem Absprung
    wag = lambda lag: bow * np.sin(2 * np.pi * 3.2 * t - lag) + .9 * aim * np.sin(2 * np.pi * 5 * t - lag)
    p.shift["hips"] = np.array([.012 * wag(.4),
                                c((1.45, 0), (1.9, .022), (2.14, .026), (2.5, -.060), (2.78, -.115), (3.5, -.115), (3.86, 0)),
                                c((0, 0), (.14, -.014), (.34, .0), (1.45, .0), (1.88, -.044), (2.14, -.050), (2.28, .002), (2.52, .195),
                                  (2.78, .058), (2.95, -.026), (3.2, -.012), (3.5, -.028), (3.68, .040), (3.88, -.020), (4.25, 0))])
    p.turn("hips", x=c((0, 0), (.34, 24), (1.45, 24), (1.88, 5), (2.14, 3), (2.33, -24), (2.54, 10), (2.80, 33), (3.0, 12), (3.5, 8), (3.68, -5), (3.9, 3), (4.25, 0)),
           z=7 * wag(.2), y=3 * wag(.3))
    p.turn("spine", x=c((0, 0), (.34, 3), (1.45, 3), (1.88, 6), (2.14, 6), (2.32, -4), (2.54, 8), (2.80, 5), (3.5, 3), (4.0, 0)), z=-4 * wag(.5))
    p.turn("chest", x=c((1.45, 0), (1.88, 5), (2.14, 5), (2.32, -4), (2.54, 6), (2.80, 5), (3.5, 3), (4.0, 0)), z=-4 * wag(.6))
    p.turn("neck", x=c((0, 0), (.34, -14), (1.45, -14), (1.88, 6), (2.14, 4), (2.32, -2), (2.54, 10), (2.80, 6), (3.05, 15), (3.45, 14), (3.8, -4), (4.25, 0)))
    look = c((2.95, 0), (3.12, 1), (3.24, 1), (3.40, -1), (3.55, -1), (3.8, 0))   # Kopf schief: wo ist sie hin?
    p.turn("head", x=c((0, 0), (.34, -16), (1.45, -16), (1.88, -7), (2.14, -7), (2.54, 4), (2.80, 0), (3.05, 5), (3.45, 5), (3.8, -3), (4.25, 0)),
           y=5 * bow * np.sin(2 * np.pi * 1.1 * t) + 9 * look, z=3 * look)
    for i in range(1, 7):
        p.turn(f"tail_{i:02d}", x=c((0, 0), (.4, 2), (1.45, 2), (1.9, -5), (2.14, -5), (2.4, -7), (2.70, 6), (3.0, 3), (3.5, 0), (3.7, -3), (4.0, 2), (4.3, 0)),
               z=(4 + 1.2 * i) * wag(.45 * i))
    for (kind, s), (ankle, _) in _stand(p).items():
        side = 1 if s == "L" else -1
        if kind == "front":
            late = 0 if s == "L" else .10
            step = _arc(t, .0, .30) + _arc(t, 1.42 + late, 1.70 + late)
            ankle += np.array([side * c((2.17, 0), (2.7, -.026), (3.5, -.026), (3.8, 0)),
                               c((0, 0), (.30, -.066), (1.42 + late, -.066), (1.70 + late, 0), (2.17, 0), (2.36, -.040), (2.58, -.150), (2.78, -.178), (3.48, -.178), (3.80, 0)),
                               .030 * step + c((2.17, 0), (2.36, .140), (2.56, .215), (2.70, .085), (2.78, .004), (2.80, 0)) + .050 * _arc(t, 3.48, 3.80)])
            p.leg(kind, s, ankle, -1, paw=16 * step + c((2.17, 0), (2.36, 45), (2.58, 25), (2.78, 0)) + 18 * _arc(t, 3.48, 3.80))
        else:
            hop = _arc(t, 3.54, 3.84)
            ankle += np.array([0, c((2.27, 0), (2.36, .020), (2.54, .055), (2.72, .0), (2.90, -.095), (3.54, -.095), (3.84, 0)),
                               c((2.25, 0), (2.36, .055), (2.54, .200), (2.72, .150), (2.90, 0)) + .050 * hop])
            p.leg(kind, s, ankle, 1, paw=c((2.29, 0), (2.40, 42), (2.54, 65), (2.72, 35), (2.88, 0)) + 20 * hop)
    _plant(p, _course(t, (0, 1), (.10, 0), (PLAY_SECONDS - .2, 0), (PLAY_SECONDS - .05, 1)))
    return p


def _plant(p, amount):
    """Beine anteilig in die Ruhepose, damit Clips genau dort beginnen und enden."""
    for bone in LEG_BONES:
        p.local[bone] = _slerp(p.local[bone], np.eye(3), amount)


EAT_SECONDS = {"eat_start": 1.3, "eat_bite": 2.0, "eat_stop": 1.0}
# Beugung in Grad (Huefte, Ruecken, Brust, Hals, Kopf) und wie weit die Huefte sinkt
EAT_CHEW = np.array([11, 4.5, 5.5, 28, -12, .011])                      # Schnauze etwa 11 cm ueber dem Boden
EAT_DIP = np.array([13, 5, 6, 35.7, -9, .012])                          # Schnauze am Futter, etwa 2 cm ueber dem Boden


def eat(rig, clip, t):
    """Fressen vom Boden. eat_start fuehrt vom Stand zur Kauhaltung, eat_bite von dort zu einem Bissen und
    zurueck (beliebig oft), eat_stop wieder in den Stand. t in Sekunden."""
    p = Pose(rig)
    end = EAT_SECONDS[clip]
    ease = lambda a, b, c, d: float(smoothstep(a, b, t) * smoothstep(d, c, t))
    low, dip, sniff, tug, chew = 1., 0., 0., 0., 0.
    if clip == "eat_start":
        low = float(smoothstep(0, .85, t))
        sniff = ease(.55, .80, 1.05, end) * np.sin(2 * np.pi * 4.5 * t)
    elif clip == "eat_stop":
        low = float(smoothstep(.85, 0, t))
    else:
        dip = ease(0, .36, .55, .95)
        tug = ease(.42, .52, .55, .72)                                  # zupft den Bissen los
        chew = ease(.90, 1.10, 1.75, end)
    bow = low * EAT_CHEW + dip * (EAT_DIP - EAT_CHEW)
    beat = 2 * (t - end if clip == "eat_start" else t)                  # Schwanz wedelt durch alle Clips im selben Takt
    wag = low * (.6 + .4 * chew if clip == "eat_bite" else .6)
    p.shift["hips"] = np.array([0, 0, -bow[5]])
    p.turn("hips", x=bow[0])
    p.turn("spine", x=bow[1])
    p.turn("chest", x=bow[2])
    p.turn("neck", x=bow[3] - 1.5 * tug)
    p.turn("head", x=bow[4] + 1.6 * sniff + 1.0 * chew * np.sin(2 * np.pi * 2.4 * t),
           y=2.5 * chew * np.sin(2 * np.pi * 1.2 * (t - .9)), z=4 * tug + 3 * chew)
    for i in range(1, 7):
        p.turn(f"tail_{i:02d}", x=-1.5 * low, z=wag * (2.5 + .8 * i) * np.sin(2 * np.pi * beat - .45 * i))
    for (kind, s), (ankle, _) in _stand(p).items():
        p.leg(kind, s, ankle, 1 if kind == "hind" else -1)
    rest = float(1 - smoothstep(0, .15, low))
    for bone in LEG_BONES:
        p.local[bone] = _slerp(p.local[bone], np.eye(3), rest)
    return p


DRINK_SECONDS = {"drink_start": 1.2, "drink_lap": 1.4, "drink_stop": 1.1}
DRINK_LAPS, DRINK_FROM, DRINK_TO = 4, .06, 1.12                          # Zungenschlaege je drink_lap und ihr Zeitraum
DRINK_BOW = np.array([13, 5, 6, 34, -19, .012])                         # Schnauze dicht ueber dem Wasser


def lap(t):
    """(Staerke, Phase im Bogenmass) des Zungenschlags in drink_lap; Koerper und Mund laufen im selben Takt."""
    on = float(smoothstep(DRINK_FROM - .05, DRINK_FROM + .09, t) * smoothstep(DRINK_TO + .04, DRINK_TO - .10, t))
    return on, 2 * np.pi * DRINK_LAPS * (t - DRINK_FROM) / (DRINK_TO - DRINK_FROM)


def drink(rig, clip, t):
    """Trinken vom Boden, aufgebaut wie eat(): hinunter, eine beliebig oft wiederholbare Runde Schlecken, wieder hoch."""
    p = Pose(rig)
    end = DRINK_SECONDS[clip]
    low, on, w, gulp = 1., 0., 0., 0.
    if clip == "drink_start":
        low = _course(t, (0, 0), (end - .1, 1))
    elif clip == "drink_stop":
        low = _course(t, (0, 1), (.95, 0))
    else:
        on, w = lap(t)
        gulp = _course(t, (1.06, 0), (1.22, 1), (1.39, 0))               # Kopf hebt sich kurz beim Schlucken
    bow = low * DRINK_BOW
    beat = 2 * (t - end if clip == "drink_start" else t) / DRINK_SECONDS["drink_lap"]
    p.shift["hips"] = np.array([0, 0, -bow[5]])
    p.turn("hips", x=bow[0])
    p.turn("spine", x=bow[1])
    p.turn("chest", x=bow[2] - .5 * gulp)
    p.turn("neck", x=bow[3] - 2.5 * gulp + .8 * on * np.sin(w - .6))
    p.turn("head", x=bow[4] - 2 * gulp - 1.3 * on * np.sin(w - .6))
    for i in range(1, 7):
        p.turn(f"tail_{i:02d}", x=-1.5 * low, z=low * (1.2 + .5 * i) * np.sin(2 * np.pi * beat / 2 - .45 * i))
    for (kind, s), (ankle, _) in _stand(p).items():
        p.leg(kind, s, ankle, 1 if kind == "hind" else -1)
    _plant(p, float(1 - smoothstep(0, .05, low)))
    return p


def _heel(p, bone):
    m = p.rest[bone][:3, 3]
    return np.array([m[0], m[1] + .035, .005])


def _toe(p, bone):
    """Zehenballen am Boden."""
    m = p.rest[bone]
    tip = m[:3, 3] + m[:3, 1] * .098
    return np.array([tip[0], tip[1], .012])


def hold(rig, name):
    p = Pose(rig)
    _place_feet(p, POSTURES[name](p))
    return p


def close_eyes(p, k, lower=None, tilt=0.):
    """k = 0 offen, 1 geschlossen; lower = Unterlid, falls anders; tilt = Oberlid aussen tiefer in Grad. Liefert die Skalierungen, die den dunklen Lidrand verschwinden lassen."""
    full = max(0., (k - .55) / .45)
    scales = {}
    for s, side in SIDES:
        p.turn(f"eyelid_upper_{s}", x=LID_OPEN["upper"] * k)
        p.turn(f"eyelid_lower_{s}", x=-LID_OPEN["lower"] * (k if lower is None else lower))
        if tilt:
            r = p.rest[f"eyelid_upper_{s}"][:3, :3]
            p.local[f"eyelid_upper_{s}"] = r.T @ lashes.lid_slant(tilt, side) @ r @ p.local[f"eyelid_upper_{s}"]
        scales[f"eyelid_upper_{s}"] = scales[f"eyelid_lower_{s}"] = 1 + .045 * full
        scales[f"eye_rim_{s}"] = 1 - .14 * full
    for bone, move, turn in lashes.close(k, LID_OPEN["upper"], tilt):
        r = p.rest[bone][:3, :3]
        p.shift[bone] = move
        p.local[bone] = r.T @ turn @ r
    return scales
