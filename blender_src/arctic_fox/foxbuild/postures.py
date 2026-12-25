"""Koerperhaltungen (stehen, sitzen, schlafen) und Zwischenstufen davon."""
import numpy as np
from mathutils import Matrix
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
WALK_SECONDS = .8
WALK_STANCE = .62                                                    # Anteil des Zyklus mit Bodenkontakt
WALK_REACH = .046                                                    # Pfote schwingt so weit vor und zurueck
WALK_SPEED = 2 * WALK_REACH / (WALK_STANCE * WALK_SECONDS)           # hierbei rutschen die Pfoten nicht
WALK_OFFSET = {("hind", "L"): 0., ("front", "L"): .25, ("hind", "R"): .5, ("front", "R"): .75}


def walk(rig, phase, amount=1.):
    """Laufpose; phase 0..1 im Zyklus, amount blendet zwischen Stand (0) und vollem Gang (1)."""
    p = Pose(rig)
    wave = lambda k, shift=0.: amount * np.sin(2 * np.pi * (k * phase + shift))
    p.shift["hips"] = np.array([.006 * wave(1, .20), 0, -.012 * amount + .005 * wave(2, .10)])
    p.turn("hips", x=1.2 * wave(2), y=3.5 * wave(1, .20), z=3.5 * wave(1, .05))
    p.turn("spine", y=-2 * wave(1, .20), z=-3 * wave(1, .05))
    p.turn("chest", y=-3 * wave(1, .20), z=-2 * wave(1, .05))
    p.turn("neck", x=3 * amount + 1.5 * wave(2, .25))
    p.turn("head", x=-3 * amount - 2.2 * wave(2, .18), y=2 * wave(1, .15), z=1.5 * wave(1, .05))
    for i in range(1, 7):
        p.turn(f"tail_{i:02d}", x=.8 * wave(2, -.06 * i), z=(1.6 + .9 * i) * wave(1, -.07 * i))
    for (kind, s), (ankle, _) in _stand(p).items():
        u = (phase + WALK_OFFSET[kind, s]) % 1
        if u < WALK_STANCE:
            y, lift = -1 + 2 * u / WALK_STANCE, 0.
        else:
            v = (u - WALK_STANCE) / (1 - WALK_STANCE)
            y, lift = 1 - 2 * float(smoothstep(0, 1, v)), float(np.sin(np.pi * v))
        ankle += amount * np.array([0, WALK_REACH * y, .036 * lift])
        p.leg(kind, s, ankle, 1 if kind == "hind" else -1, paw=amount * 24 * lift)
    if amount < .25:                                                 # im Stand exakt die Ruhepose
        for bone in LEG_BONES:
            p.local[bone] = _slerp(np.eye(3), p.local[bone], float(smoothstep(0, .25, amount)))
    return p


def hold(rig, name):
    p = Pose(rig)
    _place_feet(p, POSTURES[name](p))
    return p


def close_eyes(p, k):
    """k = 0 offen, 1 geschlossen. Liefert die Skalierungen, die den dunklen Lidrand verschwinden lassen."""
    full = max(0., (k - .55) / .45)
    scales = {}
    for s, _ in SIDES:
        p.turn(f"eyelid_upper_{s}", x=LID_OPEN["upper"] * k)
        p.turn(f"eyelid_lower_{s}", x=-LID_OPEN["lower"] * k)
        scales[f"eyelid_upper_{s}"] = scales[f"eyelid_lower_{s}"] = 1 + .045 * full
        scales[f"eye_rim_{s}"] = 1 - .14 * full
    return scales
