"""Haltungen und Bewegungen des Australian Shepherds. Gehen, Rennen, Drehen, Fressen, Freudentanz und Spielen sind die
des Fuchses, Schleichen (Hueteblick), Springen und Schnuppern die der Katze; Tricks und Bellen sind eigen."""
import numpy as np
from . import cat_postures as cat, postures as fox
from .posing import Pose, rot
from .sdf import smoothstep

SIDES, course, arc = fox.SIDES, fox._course, fox._arc
_blend, _tail, _legs, _settle, paw_to = cat._blend, cat._tail, cat._legs, cat._settle, cat.paw_to
TAU = 2 * np.pi

SIT_TAIL = (np.array([-12, -35, -58, -82, -104, -122.]), np.array([.135, .115, .118, .118, .112, .095]))
LIE_TAIL = (np.array([-6, -20, -38, -58, -80, -100.]), np.array([.125, .112, .115, .115, .108, .092]))
SLEEP_TAIL = (np.array([-38, -78, -116, -146, -162, -170.]), np.array([.120, .115, .122, .125, .118, .10]))


def _lie(p):
    """Liegt wach in Sphinx-Haltung, die Vorderpfoten weit vorn."""
    p.shift["hips"] = np.array([0, 0, -.178])
    p.turn("hips", x=-4)
    p.turn("chest", x=-3)
    p.turn("neck", x=2)
    p.turn("head", x=5)
    feet = {}
    for s, x in SIDES:
        for kind, body, reach, z, yaw in (("front", "chest", (x * -.002, -.150, 0), .050, -5. * x), ("hind", "hips", (x * .042, -.030, 0), .060, x * 20.)):
            t = p.world(f"{kind}_upper_leg_{s}")[1] + p.world(body)[0] @ np.array(reach)
            t[2] = z
            feet[kind, s] = (t, yaw)
    p.tail(*LIE_TAIL)
    return feet


# --- Bellen, Schuetteln, Tricks -----------------------------------------------------------------------------------------
BARK_SECONDS = 1.9
BARKS = ((.32, .62), (.80, 1.10), (1.22, 1.50))


def bark(rig, t):
    """Dreimal Wuff: Bei jedem Bellen ruckt der Koerper vor und die Vorderpfoten heben kurz ab."""
    p = Pose(rig)
    k = _blend(t, 0, .25, 1.5, BARK_SECONDS)
    wuff = sum(arc(t, a, b) for a, b in BARKS)
    p.shift["hips"] = np.array([0, .018 * k - .030 * wuff, -.012 * k + .010 * wuff])
    p.turn("hips", x=-3 * k - 4 * wuff)
    p.turn("chest", x=-2 * wuff)
    p.turn("neck", x=-6 * k + 7 * wuff)
    p.turn("head", x=-4 * k - 7 * wuff)
    _tail(p, x=4 * k, wave=16 * k, phase=TAU * 3.2 * t)

    def move(kind, s, x):
        return (np.array([0, -.010 * wuff, .030 * wuff]), 8 * wuff) if kind == "front" else (np.zeros(3), 0.)
    _legs(p, move)
    return _settle(p, t, BARK_SECONDS)


SHAKE_SECONDS = 2.0


def shake(rig, t):
    """Schuettelt sich von der Nase bis zur Schwanzspitze; die Welle laeuft nach hinten."""
    p = Pose(rig)
    on = lambda late: _blend(t, .20 + late, .45 + late, 1.25 + late, 1.55 + late) * np.sin(TAU * 5.2 * (t - late))
    low = _blend(t, 0, .25, 1.5, SHAKE_SECONDS)
    p.shift["hips"] = np.array([.010 * on(.16), 0, -.016 * low])
    p.turn("hips", x=3 * low, y=9 * on(.18))
    p.turn("spine", y=7 * on(.12))
    p.turn("chest", y=9 * on(.06))
    p.turn("neck", x=9 * low, z=8 * on(.03))
    p.turn("head", x=-2 * low, z=24 * on(0))
    for i in range(1, 7):
        p.turn(f"tail_{i:02d}", z=(5 + 2 * i) * on(.18 + .02 * i))
    _legs(p, lambda kind, s, x: (np.array([x * .008 * low, 0, 0]), 0.))
    return _settle(p, t, SHAKE_SECONDS)


PAW_SECONDS = 4.6


def give_paw(rig, t):
    """Setzt sich, hebt die linke Pfote zum Kind, haelt sie hin und stellt sie wieder ab."""
    p = fox.between(rig, "stand", "sit", course(t, (0, 0), (.95, 1), (3.65, 1), (PAW_SECONDS, 0)))
    k = _blend(t, 1.0, 1.45, 3.15, 3.55)
    shy = np.sin(TAU * 1.1 * (t - 1.45)) * _blend(t, 1.45, 1.8, 2.8, 3.1)
    p.shift["hips"] = p.shift["hips"] + [-.014 * k, 0, 0]
    p.local["chest"] = p.local.get("chest", np.eye(3)) @ rot(y=-4 * k)
    p.local["head"] = p.local["head"] @ rot(x=-3 * k, y=3 * shy, z=9 * k)
    for i in range(1, 7):
        bone = f"tail_{i:02d}"
        p.local[bone] = p.local[bone] @ rot(z=1.6 * i * np.sin(TAU * 2.6 * t - .4 * i) * _blend(t, .9, 1.3, 3.3, 3.6))
    if k > 0:
        ankle = p.world("front_paw_L")[1]
        chest = p.world("chest")[1]
        goal = np.array([.088, chest[1] - .175, chest[2] - .020 + .016 * shy])
        path = (1 - k) * ankle + k * goal + [0, -.020 * np.sin(np.pi * k), .025 * np.sin(np.pi * k)]
        paw_to(p, "L", path, pitch=-26 * k)
    return p


PRETTY_SECONDS = 4.4


def sit_pretty(rig, t):
    """Maennchen: sitzt auf dem Po, der Koerper richtet sich auf, die Pfoten haengen vor der Brust."""
    p = fox.between(rig, "stand", "sit", course(t, (0, 0), (.95, 1), (3.45, 1), (PRETTY_SECONDS, 0)))
    k = _blend(t, .95, 1.50, 2.85, 3.35)
    sway = np.sin(TAU * .9 * t) * k
    p.shift["hips"] = p.shift["hips"] + [.006 * sway, .012 * k, .012 * k]
    p.local["hips"] = p.local["hips"] @ rot(x=-27 * k, y=2 * sway)
    p.local["spine"] = p.local["spine"] @ rot(x=-6 * k)
    p.local["neck"] = p.local["neck"] @ rot(x=11 * k)
    p.local["head"] = p.local["head"] @ rot(x=16 * k, z=4 * sway)
    feet = fox._sit(Pose(rig))
    if k > 0:
        for s, x in SIDES:
            # Die Hinterpfoten bleiben am Boden
            here, yaw = p.world(f"hind_paw_{s}")[1], feet["hind", s][1]
            base = fox.between(rig, "stand", "sit", course(t, (0, 0), (.95, 1), (3.45, 1), (PRETTY_SECONDS, 0)))
            p.leg("hind", s, base.world(f"hind_paw_{s}")[1], 1, yaw=yaw)
            ankle = base.world(f"front_paw_{s}")[1]
            r, chest = p.world("chest")
            goal = chest + r @ np.array([x * .062, -.150, -.075 + .010 * sway * x])
            paw_to(p, s, (1 - k) * ankle + k * goal, pitch=42 * k)
        p.tail(*SIT_TAIL)
    return p


ROLL_SECONDS = 4.2


def roll(rig, t):
    """Rolle: hinlegen, einmal ueber den Ruecken, wieder aufstehen."""
    down = course(t, (0, 0), (.95, 1), (3.15, 1), (ROLL_SECONDS, 0))
    p = fox.between(rig, "stand", "lie", down)
    turn = 360. * float(smoothstep(.95, 3.05, t))
    over = .5 - .5 * np.cos(np.radians(turn))                            # 1 = liegt auf dem Ruecken
    if turn <= 0 or turn >= 360:
        return p
    r, at = p.world("hips")
    # Kopf in Verlaengerung des Rueckens, sonst muesste er durch den Boden
    p.local["neck"] = p.local["neck"] @ rot(x=68 * over)
    p.local["head"] = p.local["head"] @ rot(x=-40 * over)
    loose = np.sin(TAU * 1.5 * t) * over
    for s, x in SIDES:
        for kind, a, b in (("front", 26, -58), ("hind", -22, 34)):
            up, low = f"{kind}_upper_leg_{s}", f"{kind}_lower_leg_{s}"
            p.local[up] = p.local[up] @ rot(x=(a + 7 * loose * x) * over)
            p.local[low] = p.local[low] @ rot(x=(b - 6 * loose * x) * over * .4)
    for i in range(1, 7):
        p.local[f"tail_{i:02d}"] = fox._slerp(p.local[f"tail_{i:02d}"], np.eye(3), .8 * over)
    p.local["hips"] = p.rest["hips"][:3, :3].T @ rot(y=turn) @ rot(x=-7 * over) @ r @ p.rest["hips"][:3, :3]
    side = np.sin(np.radians(turn))
    p.shift["hips"] = p.shift["hips"] + [-.17 * side, 0, .040 * over + .035 * abs(side)]
    # Der grosse Kopf bestimmt, wie hoch der Koerper dabei liegt
    rh, ah = p.world("head")
    middle = ah + rh @ p.rest["head"][:3, :3].T @ np.array([0, -.06, .13])
    p.shift["hips"] = p.shift["hips"] + [0, 0, max(0., .235 - middle[2]) * float(smoothstep(0, .25, over))]
    return p


HOWL_SECONDS = 2.6


def tilt(rig, t):
    """Legt den Kopf schief und lauscht, erst zur einen, dann zur anderen Seite."""
    p = Pose(rig)
    k = _blend(t, 0, .3, 2.2, HOWL_SECONDS)
    side = course(t, (.1, 0), (.42, 1), (1.15, 1), (1.45, -1), (2.1, -1), (2.5, 0))
    p.turn("neck", x=-3 * k, z=5 * side)
    p.turn("head", x=-5 * k, y=5 * side, z=23 * side)
    _tail(p, x=2 * k, wave=6 * k, phase=TAU * 1.2 * t)
    _legs(p, lambda kind, s, x: (np.zeros(3), 0.))
    return _settle(p, t, HOWL_SECONDS)


def install():
    fox.SIT_TAIL, fox.SLEEP_TAIL = SIT_TAIL, SLEEP_TAIL
    fox.TAILS = {"sit": SIT_TAIL, "lie": LIE_TAIL, "sleep": SLEEP_TAIL}
    fox.POSTURES["lie"] = _lie
    # Laengere Beine: groessere Schritte, und die laengere Schnauze reicht beim Fressen von selbst weiter hinunter
    fox.WALK_REACH = {"front": .092, "hind": .092}
    fox.WALK_SPEED = 2 * .092 / (fox.WALK_STANCE * fox.WALK_SECONDS)
    fox.RUN_REACH = .112
    fox.RUN_SPEED = 2 * fox.RUN_REACH / (fox.RUN_STANCE * fox.RUN_SECONDS)
    less = np.array([0, 0, 0, -3., 0, 0])
    fox.EAT_CHEW, fox.EAT_DIP, fox.DRINK_BOW = fox.EAT_CHEW + less, fox.EAT_DIP + less, fox.DRINK_BOW + less
