"""Was ein Meerschweinchen anders macht als ein Hamster: Es bleibt meist auf allen vieren, kauert, liegt lang da,
frisst vom Boden und huepft vor Freude mit allen Pfoten zugleich in die Luft (Popcorn)."""
import numpy as np
from . import postures as fox, posing
from .posing import Pose, rot
from .sdf import smoothstep

own = None                                                            # Haltungen des Hamsters, setzt install()
SIDES = fox.SIDES
PEEK_SECONDS, WHEEK_SECONDS, BROWSE_SECONDS = 3.8, 1.8, 3.0


def _sit(p):
    """Kauert gemuetlich, die Pfoetchen unter der Brust."""
    p.shift["hips"] = np.array([0, -.020, -.022])
    p.turn("hips", x=-9)
    p.turn("neck", x=5)
    p.turn("head", x=5)
    feet = own._stand(p)
    for s, side in SIDES:
        feet["front", s] = (feet["front", s][0] + [0, .010, 0], 0., 0.)
    return feet


def _sleep(p):
    """Liegt lang da, das Kinn auf dem Boden."""
    p.shift["hips"] = np.array([.0, .0, -.030])
    p.shift["neck"] = np.array([.010, -.045, -.150])
    p.turn("hips", x=2, z=5)
    p.turn("spine", x=3, z=6)
    p.turn("chest", x=5, z=6)
    p.orient("neck", rot(z=-6) @ rot(x=24))
    p.orient("head", rot(z=-14) @ rot(y=-6) @ rot(x=3))
    feet = own._stand(p)
    for s, side in SIDES:
        feet["front", s] = (own.at(p, "chest", (side * .125, -.190, .10)) * [1, 1, 0] + [0, 0, .062], side * -6., 0.)
    return feet


def _stand_legs(p, hind_air=0., tuck=0., front_air=None):
    for (kind, s), (ankle, _) in fox._stand(p).items():
        up = hind_air if kind == "hind" or front_air is None else front_air
        back = .030 * tuck * (1 if kind == "hind" else -.6)
        p.leg(kind, s, ankle + [0, back, up], 1 if kind == "hind" else -1, paw=26 * tuck)


JOY_SECONDS = 2.6


def joy(rig, t):
    """Popcorn: drei Luftspruenge mit allen vieren, der mittlere am hoechsten, dabei wirft es Kopf und Po herum."""
    p = Pose(rig)
    c = lambda *points: fox._course(t, *points)
    jumps = ((.35, .67, .7, 1), (.98, 1.36, 1., -1), (1.66, 1.96, .6, 1))
    air = sum(h * fox._arc(t, a, b) for a, b, h, _ in jumps)
    kick = sum(d * h * fox._arc(t, a, b) for a, b, h, d in jumps)
    squash = sum(c((a - .16, 0), (a - .03, 1), (a + .06, 0)) + c((b - .03, 0), (b + .07, 1), (b + .24, 0)) for a, b, _, _ in jumps)
    p.shift["hips"] = np.array([.012 * kick, 0, .135 * air - .022 * min(squash, 1.)])
    p.turn("hips", x=7 * air, y=5 * kick, z=13 * kick)
    p.turn("spine", z=-9 * kick)
    p.turn("chest", x=-4 * air, z=-12 * kick)
    p.turn("neck", x=-5 * air + 3 * squash)
    p.turn("head", x=-9 * air + 4 * squash, y=10 * kick, z=-6 * kick)
    _stand_legs(p, .115 * air, air)
    own.rest_in(p, 1 - float(smoothstep(0, .10, t) * smoothstep(JOY_SECONDS, JOY_SECONDS - .12, t)))
    return p


EAT_SECONDS = {"eat_start": .8, "eat_bite": 1.6, "eat_stop": .7}


def eat(rig, clip, t):
    """Frisst mit gesenktem Kopf aus dem Napf und mahlt dabei."""
    p = Pose(rig)
    c = lambda *points: fox._course(t, *points)
    low = {"eat_start": lambda: c((0, 0), (.75, 1)), "eat_stop": lambda: c((0, 1), (.65, 0))}.get(clip, lambda: 1.)()
    chew = c((.05, 0), (.2, 1), (1.4, 1), (1.55, 0)) if clip == "eat_bite" else 0.
    dip = c((.0, 0), (.25, 1), (.6, .2), (1.6, 0)) if clip == "eat_bite" else 0.
    p.turn("hips", x=5 * low)
    p.turn("neck", x=17 * low + 3 * dip)
    p.turn("head", x=6 * low + 3 * dip + 1.6 * chew * np.sin(2 * np.pi * 5 * t), y=3 * chew * np.sin(2 * np.pi * 1.25 * t))
    for (kind, s), (ankle, _) in fox._stand(p).items():
        if kind == "hind":
            p.leg(kind, s, ankle, 1)
        else:
            own.paw_to(p, s, ankle + [0, -.012 * low, 0])
    own.rest_in(p, 1 - low)
    return p


def drink(rig, clip, t):
    """Trinkt mit gesenktem Kopf aus dem Napf."""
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
    p.turn("hips", x=5 * low)
    p.turn("neck", x=17 * low + 1.2 * on * np.sin(w - .6))
    p.turn("head", x=5 * low - 4 * gulp - 1.4 * on * np.sin(w - .6))
    for (kind, s), (ankle, _) in fox._stand(p).items():
        if kind == "hind":
            p.leg(kind, s, ankle, 1)
        else:
            own.paw_to(p, s, ankle + [0, -.012 * low, 0])
    own.rest_in(p, 1 - low)
    return p


def browse(rig, t):
    """Zupft Heu aus der Raufe: reckt sich vor, packt zu, zieht es mit einem Ruck heraus und mahlt."""
    p = Pose(rig)
    c = lambda *points: fox._course(t, *points)
    reach = c((0, 0), (.35, 1), (.70, 1), (.95, 0))
    tug = c((.60, 0), (.80, 1), (1.05, 0))
    chew = c((1.0, 0), (1.15, 1), (2.6, 1), (2.8, 0))
    p.shift["hips"] = np.array([0, -.030 * reach + .018 * tug, 0])
    p.turn("hips", x=-4 * reach)
    p.turn("neck", x=-8 * reach)
    p.turn("head", x=-10 * reach + 9 * tug + 1.6 * chew * np.sin(2 * np.pi * 5 * t), y=8 * tug + 3 * chew * np.sin(2 * np.pi * 1.2 * t))
    _stand_legs(p)
    own.rest_in(p, 1 - float(smoothstep(0, .08, t) * smoothstep(BROWSE_SECONDS, BROWSE_SECONDS - .10, t)))
    return p


def peek(rig, t):
    """Stellt sich neugierig auf die Hinterbeine und schaut hinueber, nach links und nach rechts."""
    p = Pose(rig)
    c = lambda *points: fox._course(t, *points)
    k = c((0, 0), (.60, .74), (3.0, .74), (3.6, 0))
    own.rear_up(p, k)
    look = c((.7, 0), (1.05, 1), (1.55, 1), (1.95, -1), (2.5, -1), (2.9, 0))
    p.local["neck"] = p.local["neck"] @ rot(y=10 * look)
    p.local["head"] = p.local["head"] @ rot(x=-4 * k, y=14 * look, z=6 * look)
    for (kind, s), (ankle, _) in fox._stand(p).items():
        side = 1 if s == "L" else -1
        if kind == "hind":
            p.leg(kind, s, ankle, 1, yaw=side * 8 * k)
        else:
            free = float(smoothstep(.10, .5, k))
            own.paw_to(p, s, (1 - free) * ankle + free * own.held_paws(p, s, side), pitch=34 * free)
    own.rest_in(p, 1 - float(smoothstep(0, .10, t) * smoothstep(PEEK_SECONDS, PEEK_SECONDS - .12, t)))
    return p


def wheek(rig, t):
    """Ruft laut nach Futter: Kopf hoch, zwei lange Quieker."""
    p = Pose(rig)
    c = lambda *points: fox._course(t, *points)
    k = c((0, 0), (.25, 1), (.70, 1), (.85, .5), (1.0, 1), (1.45, 1), (1.75, 0))
    p.shift["hips"] = np.array([0, -.010 * k, .004 * k])
    p.turn("hips", x=-5 * k)
    p.turn("neck", x=-7 * k)
    p.turn("head", x=-11 * k + .8 * k * np.sin(2 * np.pi * 9 * t))
    _stand_legs(p)
    own.rest_in(p, 1 - float(smoothstep(0, .08, t) * smoothstep(WHEEK_SECONDS, WHEEK_SECONDS - .10, t)))
    return p


def install(hamster):
    global own
    own = hamster
    own._sit, own._sleep, own.joy, own.eat, own.drink = _sit, _sleep, joy, eat, drink
    own.POSTURES = {"stand": own._stand, "sit": _sit, "sleep": _sleep}
    own.JOY_SECONDS, own.EAT_SECONDS = JOY_SECONDS, EAT_SECONDS
    own.install()
    # Laenger und schwerer als ein Hamster: ruhigerer Schritt
    fox.WALK_SECONDS, fox.WALK_REACH = .50, {"front": .056, "hind": .056}
    fox.WALK_SPEED = 2 * .056 / (fox.WALK_STANCE * fox.WALK_SECONDS)
    fox.RUN_SECONDS, fox.RUN_REACH = 11 / 30, .080
    fox.RUN_SPEED = 2 * fox.RUN_REACH / (fox.RUN_STANCE * fox.RUN_SECONDS)
