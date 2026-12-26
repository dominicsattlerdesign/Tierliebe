"""Haltungen und Bewegungen des Hamsters. Gehen, Drehen, Strecken und Erschrecken rechnet foxbuild/postures.py
mit den Massen von hier; alles, was nur ein Hamster tut, steht hier."""
import numpy as np
from . import posing, postures as fox, shape
from .posing import LEGS, Pose, rot
from .sdf import smoothstep

SIDES = fox.SIDES
MOUTH = (0, -.420, .552)                                             # Maul in den Koordinaten von shape.py


def at(p, bone, point):
    """Wohin ein Punkt (Koordinaten von shape.py) mit seinem Knochen gewandert ist."""
    d, o = p.world(bone)
    return o + d @ (shape.proportions([point])[0] - p.rest[bone][:3, 3])


def paw_to(p, s, ankle, pitch=0., yaw=0., bend=-1):
    """Vorderpfote frei in die Luft. Ist der kurze Arm zu kurz, wird er etwas laenger."""
    up, low, foot = (n + s for n in LEGS["front"])
    a, b, c = (p.rest[n][:3, 3] for n in (up, low, foot))
    longest = np.linalg.norm(b - a) + np.linalg.norm(c - b) - .004
    way = np.asarray(ankle, float) - p.world(up)[1]
    far = np.linalg.norm(way)
    missing = way * max(1 - longest / far, 0.)
    # Ein Teil kommt aus der Schulter, der Rest streckt den Arm: So zieht er das Brustfell nicht mit
    p.shift[up] = p.world(p.parent[up])[0].T @ (.3 * missing)
    p.shift[low] = p.shift[foot] = np.zeros(3)
    p.leg("front", s, ankle - .7 * missing, bend, paw=pitch, yaw=yaw)
    p.shift[low] = p.world(up)[0].T @ (.35 * missing)
    p.shift[foot] = p.world(low)[0].T @ (.35 * missing)


def rear_up(p, k, look=0.):
    """Maennchen machen: k = 0 auf allen vieren, 1 aufrecht. look > 0 = Blick nach unten."""
    p.shift["hips"] = np.array([0, -.010 * k, -.055 * k])
    p.turn("hips", x=-46 * k)
    p.turn("spine", x=-8 * k)
    p.turn("chest", x=-4 * k)
    p.turn("neck", x=20 * k)
    p.turn("head", x=30 * k + look)


def hind_feet(p, spread=0.):
    for (kind, s), (ankle, _) in fox._stand(p).items():
        if kind == "hind":
            side = 1 if s == "L" else -1
            p.leg(kind, s, ankle + [side * .012 * spread, -.02 * spread, 0], 1, yaw=side * 12 * spread)


def held_paws(p, s, side, up=0.):
    """Pfoetchen vor der Brust, wie es sitzende Hamster tun; up = 1 am Maul."""
    chest = at(p, "chest", (side * .075, -.255, .330))
    mouth = at(p, "head", (side * .052, MOUTH[1] - .012, MOUTH[2] - .062))
    return (1 - up) * chest + up * mouth


# --- Haltungen: jede liefert je Pfote (Knoechel, Drehung, Neigung) ---------------------------------------------

def _stand(p):
    return {k: (a, 0., 0.) for k, (a, _) in fox._stand(p).items()}


def _sit(p):
    rear_up(p, .62)
    feet = _stand(p)
    for s, side in SIDES:
        feet["front", s] = (held_paws(p, s, side), side * -14., 38.)
        feet["hind", s] = (feet["hind", s][0] + [side * .012, -.030, 0], side * 14., 0.)
    return feet


def _sleep(p):
    """Zur Kugel gerollt, der Kopf liegt auf den Pfoetchen."""
    p.shift["hips"] = np.array([.01, -.02, -.076])
    p.shift["neck"] = np.array([.045, -.055, -.165])
    p.orient("hips", rot(z=12) @ rot(x=4))
    p.turn("spine", x=5, z=9)
    p.turn("chest", x=6, z=9)
    p.orient("neck", rot(z=-14) @ rot(x=34))
    p.orient("head", rot(z=-24) @ rot(y=-10) @ rot(x=15))
    feet = {}
    for s, side in SIDES:
        feet["front", s] = (at(p, "chest", (side * .080, -.200, .10)) * [1, 1, 0] + [0, 0, .062], side * -10., 0.)
        feet["hind", s] = (at(p, "hips", (side * .165, .120, .10)) * [1, 1, 0] + [0, 0, .064], side * 16., 0.)
    return feet


POSTURES = {"stand": _stand, "sit": _sit, "sleep": _sleep}


def _place(p, feet):
    for (kind, s), (ankle, yaw, pitch) in feet.items():
        if kind == "front":
            paw_to(p, s, ankle, pitch, yaw)
        else:
            p.leg(kind, s, ankle, 1, paw=pitch, yaw=yaw)


def hold(rig, name):
    p = Pose(rig)
    _place(p, POSTURES[name](p))
    return p


def between(rig, a, b, t):
    pa, pb, p = Pose(rig), Pose(rig), Pose(rig)
    fa, fb = POSTURES[a](pa), POSTURES[b](pb)
    u = float(smoothstep(0, 1, t))
    for bone in set(pa.local) | set(pb.local):
        p.local[bone] = fox._slerp(pa.local.get(bone, np.eye(3)), pb.local.get(bone, np.eye(3)), u)
    for bone in set(pa.shift) | set(pb.shift):
        p.shift[bone] = (1 - u) * pa.shift.get(bone, np.zeros(3)) + u * pb.shift.get(bone, np.zeros(3))
    feet = {}
    for key in fa:
        (xa, ya, qa), (xb, yb, qb) = fa[key], fb[key]
        start = .10 if key[1] == "L" else .25
        k = float(smoothstep(start, start + .55, t))
        ankle = (1 - k) * xa + k * xb
        ankle[2] += min(.4 * np.linalg.norm(xb - xa), .025) * np.sin(np.pi * k)
        feet[key] = (ankle, (1 - k) * ya + k * yb, (1 - k) * qa + k * qb)
    _place(p, feet)
    rest_in(p, (float(1 - smoothstep(0, .15, t)) if a == "stand" else 0.) + (float(smoothstep(.85, 1, t)) if b == "stand" else 0.))
    return p


def rest_in(p, amount):
    """Beine anteilig in die Ruhepose, damit Clips genau dort beginnen und enden."""
    fox._plant(p, amount)
    for s, _ in SIDES:
        for bone in LEGS["front"]:
            if bone + s in p.shift:
                p.shift[bone + s] = p.shift[bone + s] * (1 - amount)


# --- Trippeln und Rennen ---------------------------------------------------------------------------------------

# Drehpunkt der runden Zehen (vor dem Knoechel, Radius), aus der Form der Pfoten gemessen
TOES = {"front": (.065, .040), "hind": (.125, .048)}
HEEL = .025
ANKLE = .065


def roll(kind, pitch):
    """Weg des Knoechels, wenn die Pfote um pitch Grad (+ = Zehen nach unten) auf dem Boden abrollt, ohne zu rutschen."""
    ahead, radius = TOES[kind] if pitch > 0 else (HEEL, 0.)
    center = np.array([0, -ahead, radius - ANKLE])
    return center - rot(x=pitch) @ center - [0, radius * np.radians(pitch), 0]


_fox_walk = fox.walk


def walk(rig, phase, amount=1.):
    """Koerper wie beim Fuchs, aber die Pfoten rollen ueber die eigenen, laengeren Zehen ab."""
    p = _fox_walk(rig, phase, amount)
    for (kind, s), (ankle, _) in fox._stand(p).items():
        y, lift, pitch = fox._step((phase + fox.WALK_OFFSET[kind, s]) % 1)
        pitch *= .55 if kind == "hind" else .8                        # lange Pfoten an kurzen Beinen: sonst zieht der Schenkel das Bauchfell hoch
        ankle = ankle + amount * np.array([0, fox.WALK_REACH[kind] * y, fox.WALK_LIFT[kind] * lift]) + roll(kind, pitch * amount)
        p.leg(kind, s, ankle, 1 if kind == "hind" else -1, paw=pitch * amount)
    if amount < .25:                                                 # im Stand exakt die Ruhepose
        fox._plant(p, 1 - float(smoothstep(0, .25, amount)))
    return p


RUN_OFFSET = {("hind", "L"): 0., ("front", "R"): .08, ("hind", "R"): .5, ("front", "L"): .58}


def run(rig, phase, wheel=False):
    """Flinkes Trippeln, der runde Po wackelt. Im Laufrad geht der Koerper vorn hoeher und die Pfoten greifen hinauf."""
    p = Pose(rig)
    wave = lambda k, shift=0.: np.sin(2 * np.pi * (k * phase + shift))
    extra = float(np.sin(np.pi * phase) ** 2) if wheel else 0.       # an der Schleifennaht gleich wie run
    p.shift["hips"] = np.array([.010 * wave(1, .2), 0, -.012 + .012 * wave(2, .1)])
    p.turn("hips", x=3 + 3 * wave(2, .05) - 5 * extra, y=4 * wave(1, .2), z=7 * wave(1, .25))
    p.turn("spine", x=2 * wave(2, .15), z=-5 * wave(1, .25))
    p.turn("chest", x=-2 * wave(2, .20), z=-6 * wave(1, .22))
    p.turn("neck", x=4 - 3 * wave(2, .30), z=2 * wave(1, .22))
    p.turn("head", x=-6 + 2 * wave(2, .22), z=2 * wave(1, .20))
    p.turn("tail_01", z=10 * wave(1, .1))
    for (kind, s), (ankle, _) in fox._stand(p).items():
        y, lift, pitch = fox._step((phase + RUN_OFFSET[kind, s]) % 1, fox.RUN_STANCE)
        p.shift[f"{kind}_upper_leg_{s}"] = np.array([0, .022 * y, .008 * lift])
        pitch *= .5 if kind == "hind" else .7
        ankle += np.array([0, fox.RUN_REACH * y, fox.RUN_LIFT[kind] * lift + (.022 * extra if kind == "front" else 0.)])
        ankle += roll(kind, pitch)
        p.leg(kind, s, ankle, 1 if kind == "hind" else -1, paw=pitch)
    return p


# --- Auftritte ---------------------------------------------------------------------------------------------------

JOY_SECONDS = 2.6


def joy(rig, t):
    """Freut sich: richtet sich auf, huepft zweimal mit hochgerissenen Pfoetchen und plumpst zurueck."""
    p = Pose(rig)
    c = lambda *points: fox._course(t, *points)
    k = c((0, 0), (.40, .80), (2.0, .80), (2.45, 0))
    air = fox._arc(t, .62, .94) + fox._arc(t, 1.12, 1.44)
    squash = c((.42, 0), (.58, 1), (.66, 0)) + c((.94, 0), (1.02, 1), (1.14, 0)) + c((1.44, 0), (1.54, 1), (1.72, 0))
    sway = c((.3, 0), (.6, 1), (1.9, 1), (2.3, 0)) * np.sin(2 * np.pi * 1.95 * (t - .5))
    rear_up(p, k)
    p.shift["hips"] = p.shift["hips"] + [.010 * sway, 0, .085 * air - .030 * squash]
    p.local["hips"] = p.local["hips"] @ rot(z=5 * sway)
    p.local["head"] = p.local["head"] @ rot(x=-6 * air + 4 * squash, y=7 * sway)
    for (kind, s), (ankle, _) in fox._stand(p).items():
        side = 1 if s == "L" else -1
        if kind == "hind":
            p.leg(kind, s, ankle + [0, 0, .080 * air], 1, paw=24 * air)
        else:
            free = float(smoothstep(.10, .55, k))
            up = at(p, "head", (side * .215, -.330, .470)) + [0, 0, .035 * air + .012 * np.sin(2 * np.pi * 4 * t)]
            paw_to(p, s, (1 - free) * ankle + free * up, pitch=-28 * free, yaw=side * 18 * free)
    rest_in(p, 1 - float(smoothstep(0, .10, t) * smoothstep(JOY_SECONDS, JOY_SECONDS - .12, t)))
    return p


SNIFF_SECONDS = 3.0


def sniff(rig, t):
    """Schnuppert am Boden nach links und rechts, dann halb aufgerichtet in die Luft."""
    p = Pose(rig)
    c = lambda *points: fox._course(t, *points)
    low, up = c((0, 0), (.35, 1), (1.25, 1), (1.65, 0)), c((1.35, 0), (1.80, 1), (2.45, 1), (2.9, 0))
    quick = np.sin(2 * np.pi * 7 * t)
    rear_up(p, .34 * up)
    p.local["hips"] = p.local["hips"] @ rot(x=7 * low)
    p.local["neck"] = p.local["neck"] @ rot(x=17 * low - 3 * up)
    p.local["head"] = p.local["head"] @ rot(x=6 * low - 10 * up + 1.3 * quick * (low + up),
                                            y=c((.3, 0), (.60, 15), (1.05, -15), (1.4, 0), (1.9, -9), (2.35, 9), (2.8, 0)))
    for (kind, s), (ankle, _) in fox._stand(p).items():
        side = 1 if s == "L" else -1
        if kind == "hind":
            p.leg(kind, s, ankle, 1)
        else:
            free = float(smoothstep(.15, .7, up))
            paw_to(p, s, (1 - free) * ankle + free * held_paws(p, s, side), pitch=36 * free)
    rest_in(p, 1 - float(smoothstep(0, .08, t) * smoothstep(SNIFF_SECONDS, SNIFF_SECONDS - .10, t)))
    return p


GROOM_SECONDS = 4.4


def groom(rig, t):
    """Putzt sich: setzt sich auf, leckt die Pfoetchen an und streicht viermal von den Ohren bis zur Nase."""
    p = Pose(rig)
    c = lambda *points: fox._course(t, *points)
    k = c((0, 0), (.45, .72), (3.85, .72), (4.3, 0))
    wash = c((.95, 0), (1.15, 1), (3.35, 1), (3.55, 0))
    w = 2 * np.pi * (t - 1.05) / .575
    down = .5 - .5 * np.cos(w)                                          # 0 = an den Ohren, 1 = an der Nase
    nibble = c((.45, 0), (.60, 1), (.90, 1), (1.05, 0)) + c((3.4, 0), (3.55, 1), (3.75, 1), (3.85, 0))
    rear_up(p, k, look=c((.4, 0), (.8, 9), (1.2, 22), (3.4, 22), (4.1, 0)))
    tilt = wash * np.sin(np.pi * (t - 1.05) / 1.15)
    p.local["head"] = p.local["head"] @ rot(x=6 * wash * down + 1.5 * nibble * np.sin(2 * np.pi * 6 * t), z=0, y=7 * tilt)
    for (kind, s), (ankle, _) in fox._stand(p).items():
        side = 1 if s == "L" else -1
        if kind == "hind":
            p.leg(kind, s, ankle + [side * .010 * k, -.02 * k, 0], 1, yaw=side * 12 * k)
            continue
        free = float(smoothstep(.15, .6, k))
        ear = at(p, "head", (side * .250, -.330, .600))
        cheek = at(p, "head", (side * .200, -.430, .530))
        nose = at(p, "head", (side * .070, MOUTH[1] - .040, MOUTH[2] - .015))
        stroke = (1 - down) ** 2 * ear + 2 * down * (1 - down) * cheek + down ** 2 * nose
        goal = (1 - wash) * held_paws(p, s, side, up=float(np.clip(nibble, 0, 1))) + wash * stroke
        paw_to(p, s, (1 - free) * ankle + free * goal, pitch=(30 - 60 * wash) * free, yaw=-side * (14 + 26 * wash) * free)
    rest_in(p, 1 - float(smoothstep(0, .10, t) * smoothstep(GROOM_SECONDS, GROOM_SECONDS - .12, t)))
    return p


PLAY_SECONDS = 3.2


def play(rig, t):
    """Beschaeftigt sich mit etwas vor der Nase: scharrt mit beiden Pfoetchen und stupst es an."""
    p = Pose(rig)
    c = lambda *points: fox._course(t, *points)
    low = c((0, 0), (.35, 1), (2.75, 1), (3.1, 0))
    dig = c((.35, 0), (.5, 1), (1.45, 1), (1.6, 0)) + c((2.05, 0), (2.2, 1), (2.6, 1), (2.75, 0))
    push = c((1.55, 0), (1.80, 1), (2.05, 0))
    beat = 2 * np.pi * 5 * t
    p.shift["hips"] = np.array([.006 * dig * np.sin(beat), -.045 * push, -.012 * low])
    p.turn("hips", x=6 * low, z=4 * dig * np.sin(beat))
    p.turn("chest", x=4 * low, z=-3 * dig * np.sin(beat))
    p.turn("neck", x=13 * low + 5 * push)
    p.turn("head", x=5 * low - 9 * push, y=8 * low * np.sin(2 * np.pi * .8 * t))
    p.turn("tail_01", z=14 * low * np.sin(2 * np.pi * 4 * t))
    for (kind, s), (ankle, _) in fox._stand(p).items():
        if kind == "hind":
            p.leg(kind, s, ankle, 1)
            continue
        w = beat + (0 if s == "L" else np.pi)
        paw_to(p, s, ankle + [0, -.045 * low + .050 * dig * np.sin(w), .030 * dig * max(np.cos(w), 0)], pitch=18 * dig * max(np.cos(w), 0))
    rest_in(p, 1 - float(smoothstep(0, .10, t) * smoothstep(PLAY_SECONDS, PLAY_SECONDS - .10, t)))
    return p


GNAW_SECONDS = 3.0


def gnaw(rig, t):
    """Nagt an Holz vor sich: Pfoetchen darauf, schnelle kleine Kopfbewegungen, zwischendurch neu ansetzen."""
    p = Pose(rig)
    c = lambda *points: fox._course(t, *points)
    low = c((0, 0), (.4, 1), (2.6, 1), (2.95, 0))
    bite = c((.4, 0), (.55, 1), (1.35, 1), (1.45, 0)) + c((1.6, 0), (1.72, 1), (2.45, 1), (2.6, 0))
    p.turn("hips", x=4 * low)
    p.turn("neck", x=13 * low)
    p.turn("head", x=4 * low + 2.2 * bite * np.sin(2 * np.pi * 8 * t), y=c((.4, 0), (.8, 13), (1.3, 13), (1.65, -13), (2.4, -13), (2.8, 0)))
    for (kind, s), (ankle, _) in fox._stand(p).items():
        if kind == "hind":
            p.leg(kind, s, ankle, 1)
        else:
            paw_to(p, s, ankle + [0, -.035 * low, .060 * low], pitch=20 * low)
    rest_in(p, 1 - float(smoothstep(0, .10, t) * smoothstep(GNAW_SECONDS, GNAW_SECONDS - .10, t)))
    return p


EAT_SECONDS = {"eat_start": 1.5, "eat_bite": 1.6, "eat_stop": .9}


def eat(rig, clip, t):
    """Nimmt ein Koernchen aus dem Napf, setzt sich auf und knabbert es aus den Pfoetchen."""
    p = Pose(rig)
    c = lambda *points: fox._course(t, *points)
    k, bow, hold_up, nib = .50, 0., 1., 0.
    if clip == "eat_start":
        bow = c((0, 0), (.42, 1), (.72, 1), (1.05, 0))
        k, hold_up = c((.70, 0), (1.35, .50)), c((.72, 0), (1.25, 1))
    elif clip == "eat_stop":
        k, hold_up = c((0, .50), (.70, 0)), c((0, 1), (.45, 0))
    else:
        nib = c((.05, 0), (.2, 1), (1.35, 1), (1.5, 0))
    rear_up(p, k)
    buzz = np.sin(2 * np.pi * 6 * t)
    p.local["hips"] = p.local["hips"] @ rot(x=8 * bow)
    p.local["neck"] = p.local["neck"] @ rot(x=25 * bow)
    p.local["head"] = p.local["head"] @ rot(x=4 * bow + 5 * hold_up + 1.6 * nib * buzz, y=4 * nib * np.sin(2 * np.pi * t / 1.6))
    for (kind, s), (ankle, _) in fox._stand(p).items():
        side = 1 if s == "L" else -1
        if kind == "hind":
            p.leg(kind, s, ankle + [side * .010 * k, -.03 * k, 0], 1, yaw=side * 12 * k)
            continue
        free = float(smoothstep(.02, .30, k))
        goal = held_paws(p, s, side, up=hold_up) + [0, 0, .006 * nib * buzz]
        ankle = ankle + [0, -.050 * bow, .045 * bow]
        paw_to(p, s, (1 - free) * ankle + free * goal, pitch=(1 - free) * 25 * bow - 12 * free, yaw=-side * 22 * free)
    rest_in(p, float(1 - smoothstep(0, .12, t)) if clip == "eat_start" else float(smoothstep(.78, .9, t)) if clip == "eat_stop" else 0.)
    return p


def drink(rig, clip, t):
    """Schleckt am Roehrchen der Trinkflasche: reckt sich ein wenig hinauf."""
    p = Pose(rig)
    end = fox.DRINK_SECONDS[clip]
    low, on, w, gulp = 1., 0., 0., 0.
    if clip == "drink_start":
        low = fox._course(t, (0, 0), (end - .1, 1))
    elif clip == "drink_stop":
        low = fox._course(t, (0, 1), (.95, 0))
    else:
        on, w = fox.lap(t)
        gulp = fox._course(t, (1.06, 0), (1.22, 1), (1.39, 0))
    p.shift["hips"] = np.array([0, -.012 * low, .004 * low])
    p.turn("hips", x=-5 * low)
    p.turn("neck", x=-3 * low + 1.2 * on * np.sin(w - .6))
    p.turn("head", x=-9 * low + 3 * gulp - 1.4 * on * np.sin(w - .6))
    for (kind, s), (ankle, _) in fox._stand(p).items():
        if kind == "hind":
            p.leg(kind, s, ankle, 1)
        else:
            paw_to(p, s, ankle)
    rest_in(p, float(1 - smoothstep(0, .05, low)))
    return p


def install():
    """Setzt Masse und Haltungen des Hamsters in die gemeinsame Werkstatt ein."""
    posing.Pose.tail = lambda self, *_: None                             # kein Schwanz, der abgelegt werden will
    fox.WALK_SECONDS, fox.WALK_REACH, fox.WALK_LIFT = .40, {"front": .050, "hind": .050}, {"front": .034, "hind": .030}
    fox.WALK_SPEED = 2 * .050 / (fox.WALK_STANCE * fox.WALK_SECONDS)
    fox.RUN_SECONDS, fox.RUN_STANCE, fox.RUN_REACH, fox.RUN_LIFT = 10 / 30, .42, .074, {"front": .044, "hind": .040}
    fox.RUN_SPEED = 2 * fox.RUN_REACH / (fox.RUN_STANCE * fox.RUN_SECONDS)
    fox.TURNS = {45: (2, .55), 90: (3, .85), 180: (5, 1.35)}
    fox.POSTURES, fox.between, fox.hold, fox.walk, fox.run = POSTURES, between, hold, walk, run
    fox.JOY_SECONDS, fox.PLAY_SECONDS, fox.EAT_SECONDS = JOY_SECONDS, PLAY_SECONDS, EAT_SECONDS
    fox.joy, fox.play, fox.eat, fox.drink = joy, play, eat, drink
