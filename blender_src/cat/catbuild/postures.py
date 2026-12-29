"""Haltungen und Bewegungen der Katze. Gehen, Rennen, Drehen, Strecken, Fressen und der Maeusesprung sind die des Fuchses."""
import numpy as np
from . import hamster_postures as paws, postures as fox
from .posing import Pose, rot
from .sdf import smoothstep

at, paw_to = paws.at, paws.paw_to
SIDES, course, arc = fox.SIDES, fox._course, fox._arc

# Der duenne Schwanz liegt flach auf: Richtung und Hoehe je Glied
SIT_TAIL = (np.array([-12, -45, -80, -112, -140, -160.]), np.array([.120, .070, .058, .058, .056, .046]))
LIE_TAIL = (np.array([-8, -26, -48, -72, -98, -122.]), np.array([.105, .066, .058, .058, .056, .046]))
SLEEP_TAIL = (np.array([-35, -80, -122, -152, -168, -176.]), np.array([.110, .068, .058, .060, .058, .050]))


def _lie(p):
    """Liegt wach auf dem Bauch, Vorderpfoten nach vorn."""
    p.shift["hips"] = np.array([0, 0, -.118])
    p.turn("hips", x=-3)
    p.turn("chest", x=-3)
    p.turn("neck", x=3)
    p.turn("head", x=3)
    feet = {}
    for s, x in SIDES:
        for kind, body, reach, z, yaw in (("front", "chest", (x * -.004, -.125, 0), .048, -5. * x), ("hind", "hips", (x * .040, -.030, 0), .060, x * 20.)):
            t = p.world(f"{kind}_upper_leg_{s}")[1] + p.world(body)[0] @ np.array(reach)
            t[2] = z
            feet[kind, s] = (t, yaw)
    p.tail(*LIE_TAIL)
    return feet


def _blend(t, a, b, c, d):
    return float(smoothstep(a, b, t) * smoothstep(d, c, t))


def _tail(p, x=0., z=0., wave=0., phase=0.):
    for i in range(1, 7):
        p.turn(f"tail_{i:02d}", x=x, z=z + wave * (.4 + .2 * i) * np.sin(phase - .5 * i))


def _legs(p, move):
    """move(kind, Seite, x) -> (Verschiebung des Knoechels, Pfotenneigung)."""
    for (kind, s), (ankle, _) in fox._stand(p).items():
        by, pitch = move(kind, s, 1 if s == "L" else -1)
        if kind == "front":
            paw_to(p, s, ankle + by, pitch)
        else:
            p.leg(kind, s, ankle + by, 1, paw=pitch)


def _settle(p, t, end, a=.10, b=.14):
    fox._plant(p, course(t, (0, 1), (a, 0), (end - b, 0), (end, 1)))
    return p


# --- Schleichen: Tempo und Verlauf braucht auch das Spiel (PetClimber.creep) ------------------------------------------
SNEAK_SECONDS = 4.4
SNEAK_CYCLE, SNEAK_STANCE, SNEAK_REACH = 1.10, .66, .075
SNEAK_SPEED = 2 * SNEAK_REACH / (SNEAK_STANCE * SNEAK_CYCLE)
SNEAK_WALK = (.45, .85, 2.95, 3.35)                                   # losgehen, volles Tempo, langsamer, steht


def sneak(rig, t):
    """Geduckt anschleichen, erstarren, mit dem Po wackeln."""
    p = Pose(rig)
    low = _blend(t, 0, .55, 3.95, SNEAK_SECONDS)
    go = _blend(t, *SNEAK_WALK)
    phase = max(t - SNEAK_WALK[0], 0) / SNEAK_CYCLE
    wag = _blend(t, 3.25, 3.45, 3.80, 4.05) * np.sin(2 * np.pi * 4.5 * t)
    p.shift["hips"] = np.array([.010 * wag, 0, -.062 * low + .004 * go * np.sin(4 * np.pi * phase)])
    p.turn("hips", x=2 * low, y=3 * go * np.sin(2 * np.pi * phase), z=5 * wag)
    p.turn("spine", x=-2 * low, z=-3 * wag)
    p.turn("chest", x=5 * low, y=-3 * go * np.sin(2 * np.pi * phase), z=-2 * wag)
    p.turn("neck", x=27 * low)
    p.turn("head", x=-29 * low)
    _tail(p, x=-8 * low, wave=9 * low, phase=2 * np.pi * .9 * t)

    def move(kind, s, x):
        y, lift, pitch = fox._step((phase + fox.WALK_OFFSET[kind, s]) % 1, SNEAK_STANCE)
        return go * np.array([0, SNEAK_REACH * y, .040 * lift]), .6 * go * max(pitch, 0)
    _legs(p, move)
    return _settle(p, t, SNEAK_SECONDS)


# --- Springen und Klettern: Das Spiel hebt das Tier zwischen LIFT_OFF und LANDING -----------------------------------------
JUMP_SECONDS, LIFT_OFF, LANDING = 1.30, .42, .82


def jump(rig, t, up=True):
    """Ducken, abstossen, gestreckt fliegen, weich landen. up=False: kopfueber hinunter, Vorderpfoten zuerst."""
    p = Pose(rig)
    c = lambda *points: course(t, *points)
    k = 1 if up else -1
    p.shift["hips"] = np.array([0, c((0, 0), (.34, .030), (.46, -.020), (.80, 0)), c((0, 0), (.34, -.062), (.46, .010), (.76, .015), (.92, -.055), (JUMP_SECONDS, 0))])
    p.turn("hips", x=c((0, 0), (.34, 4 if up else 10), (.50, -24 * k), (.70, -6 * k), (.86, 9 if up else 13), (1.02, 3), (JUMP_SECONDS, 0)))
    p.turn("spine", x=c((0, 0), (.34, 6), (.50, -5), (.72, 7), (.95, 5), (JUMP_SECONDS, 0)))
    p.turn("neck", x=c((0, 0), (.30, -12 if up else 16), (.55, 0 if up else 12), (.88, 8), (JUMP_SECONDS, 0)))
    p.turn("head", x=c((0, 0), (.30, -14 if up else 12), (.55, -4), (.90, 6), (JUMP_SECONDS, 0)))
    _tail(p, x=c((0, 0), (.34, -5), (.52, -8), (.80, 4), (JUMP_SECONDS, 0)))

    def move(kind, s, x):
        if kind == "front":
            return np.array([0, c((.38, 0), (.55, -.075), (.82, -.030), (1.05, 0), (JUMP_SECONDS, 0)),
                             c((.38, 0), (.55, .105 if up else .040), (.74, .070 if up else .015), (.82, 0))]), c((.38, 0), (.55, 18), (.82, 0))
        return np.array([0, c((.40, 0), (.55, .075), (.80, -.020), (1.05, 0)), c((.42, 0), (.56, .060), (.74, .095), (.86, 0))]), c((.40, 0), (.54, 50), (.86, 0))
    _legs(p, move)
    return _settle(p, t, JUMP_SECONDS)


def _upright(p, k, lean, look):
    """Richtet sich auf den Hinterbeinen auf, etwa an einem Stamm. k = 0 bis 1, lean = Neigung in Grad."""
    p.shift["hips"] = np.array([0, .045 * k, -.040 * k])
    p.turn("hips", x=-lean * k)
    p.turn("spine", x=-7 * k)
    p.turn("chest", x=-5 * k)
    p.turn("neck", x=(.36 * lean) * k)
    p.turn("head", x=(.40 * lean + look) * k)
    _tail(p, x=-.10 * lean * k)


CLIMB_SECONDS, CLIMB_FROM, CLIMB_TO = 2.70, .50, 2.15


def climb(rig, t):
    """An einem Stamm hinauf: aufrichten, abwechselnd nachgreifen, ueber die Kante schwingen."""
    p = Pose(rig)
    k = _blend(t, 0, .45, CLIMB_TO - .20, CLIMB_TO + .22)
    grab = _blend(t, .40, .60, CLIMB_TO - .25, CLIMB_TO)
    phase = 2 * np.pi * 2.1 * (t - CLIMB_FROM)
    _upright(p, k, 66, -22)
    p.shift["hips"] = p.shift["hips"] + [.012 * grab * np.sin(phase), -.02 * k, .02 * k]
    p.local["spine"] = p.local["spine"] @ rot(z=6 * grab * np.sin(phase))
    over = _blend(t, CLIMB_TO - .15, CLIMB_TO + .10, CLIMB_TO + .15, CLIMB_SECONDS)
    chest = p.world("chest")[1]

    def move(kind, s, x):
        ankle = p.rest[f"{kind}_paw_{s}"][:3, 3]
        beat = np.sin(phase + (0 if (s == "L") == (kind == "front") else np.pi))
        if kind == "front":
            goal = np.array([x * .070, chest[1] - .185, chest[2] + .135 + .060 * grab * beat])
            return k * (goal - ankle) + [0, -.03 * over, .05 * over], -35 * k
        goal = np.array([x * .085, ankle[1] - .150, .075 + .050 * grab * beat])
        return k * (goal - ankle) + [0, 0, .06 * over], -40 * k
    _legs(p, move)
    return _settle(p, t, CLIMB_SECONDS)


SCRATCH_SECONDS = 3.8


def scratch(rig, t):
    """Kratzt am Stamm: aufrecht, die Pfoten ziehen abwechselnd nach unten."""
    p = Pose(rig)
    k = _blend(t, 0, .55, 3.15, SCRATCH_SECONDS)
    on = _blend(t, .45, .70, 2.95, 3.25)
    phase = 2 * np.pi * 1.7 * t
    _upright(p, k, 47, -10)
    p.local["chest"] = p.local["chest"] @ rot(z=5 * on * np.sin(phase))
    _tail(p, x=-4 * k, wave=8 * k, phase=2 * np.pi * .8 * t)
    chest = p.world("chest")[1]

    def move(kind, s, x):
        if kind == "hind":
            return np.array([x * .012 * k, -.010 * k, 0]), 0.
        ankle = p.rest[f"front_paw_{s}"][:3, 3]
        saw = np.sin(phase + (0 if s == "L" else np.pi))
        goal = np.array([x * .060, chest[1] - .205 - .012 * on * np.cos(phase + (0 if s == "L" else np.pi)), chest[2] + .120 + .065 * on * saw])
        return k * (goal - ankle), -28 * k
    _legs(p, move)
    return _settle(p, t, SCRATCH_SECONDS)


BOARD_SECONDS = 3.6


def knead(rig, t):
    """Tretelt und kratzt auf dem Boden: Brust tief, Po hoch, Pfoten ziehen abwechselnd zu sich."""
    p = Pose(rig)
    k = _blend(t, 0, .5, 3.0, BOARD_SECONDS)
    on = _blend(t, .4, .6, 2.9, 3.15)
    phase = 2 * np.pi * 1.6 * t
    p.shift["hips"] = np.array([0, .030 * k, -.004 * k])
    p.turn("hips", x=20 * k, z=3 * on * np.sin(phase))
    p.turn("chest", x=3 * k, y=4 * on * np.sin(phase))
    p.turn("neck", x=-8 * k)
    p.turn("head", x=-4 * k, y=4 * on * np.sin(phase))
    _tail(p, x=3 * k, wave=7 * k, phase=2 * np.pi * .8 * t)

    def move(kind, s, x):
        if kind == "hind":
            return np.zeros(3), 0.
        w = phase + (0 if s == "L" else np.pi)
        return np.array([0, -.055 * k + .050 * on * np.sin(w), .024 * on * max(np.cos(w), 0.) * -1 + .024 * on]), 12 * on * max(-np.cos(w), 0.)
    _legs(p, move)
    return _settle(p, t, BOARD_SECONDS)


BAT_SECONDS = 2.8


def bat(rig, t):
    """Tatzt mit der linken Pfote dreimal nach etwas vor sich."""
    p = Pose(rig)
    k = _blend(t, 0, .4, 2.3, BAT_SECONDS)
    hits = sum(arc(t, a, a + .42) for a in (.50, 1.05, 1.62))
    swing = sum(np.sin(2 * np.pi * np.clip((t - a) / .42, 0, 1)) for a in (.50, 1.05, 1.62))
    p.shift["hips"] = np.array([-.022 * k, .034 * k, -.030 * k])
    p.turn("hips", x=-9 * k, z=-3 * swing)
    p.turn("chest", y=-4 * k, z=-5 * swing)
    p.turn("neck", x=8 * k + 3 * hits, z=4 * swing)
    p.turn("head", x=6 * k, z=7 * k * np.sin(2 * np.pi * .7 * t))
    _tail(p, x=2 * k, wave=10 * k, phase=2 * np.pi * 1.2 * t)

    def move(kind, s, x):
        if kind == "front" and s == "L":
            return np.array([-.030 * k - .070 * swing, -.050 * k - .085 * hits, .085 * k + .075 * hits]), 10 * k - 25 * hits
        return np.zeros(3), 0.
    _legs(p, move)
    return _settle(p, t, BAT_SECONDS)


GROOM_SECONDS = 6.0
GROOM_LICK, GROOM_WIPE = (1.15, 2.55), (2.75, 4.75)


def groom(rig, t):
    """Setzt sich, leckt die Pfote und wischt sich damit zweimal uebers Gesicht."""
    p = fox.between(rig, "stand", "sit", course(t, (0, 0), (.95, 1), (5.05, 1), (GROOM_SECONDS, 0)))
    up = _blend(t, .85, 1.15, 4.80, 5.10)
    lick = _blend(t, *(GROOM_LICK[0] - .05, GROOM_LICK[0] + .1, GROOM_LICK[1] - .1, GROOM_LICK[1] + .05)) * np.sin(2 * np.pi * 2.4 * t)
    wipe = np.clip((t - GROOM_WIPE[0]) / (GROOM_WIPE[1] - GROOM_WIPE[0]), 0, 1)
    face = _blend(t, GROOM_LICK[1] + .05, GROOM_WIPE[0] + .15, GROOM_WIPE[1] - .1, GROOM_WIPE[1] + .15)
    stroke = .5 - .5 * np.cos(2 * np.pi * 2 * wipe)                      # 0 = am Ohr, 1 = an der Schnauze
    p.local["neck"] = p.local["neck"] @ rot(x=9 * up)
    p.local["head"] = p.local["head"] @ rot(x=(12 + 4 * lick) * up - 5 * face + 9 * face * stroke, y=-9 * up, z=-12 * face * (1 - .5 * stroke))
    ankle = p.world("front_paw_L")[1]
    mouth = at(p, "head", (.045, -.470, .505 + .012 * lick))
    ear = at(p, "head", (.205, -.375, .715))
    chin = at(p, "head", (.105, -.462, .540))
    goal = (1 - face) * mouth + face * ((1 - stroke) * ear + stroke * chin)
    if up > 0:
        paw_to(p, "L", (1 - up) * ankle + up * goal, pitch=(18 - 50 * face) * up)
    return p


PEEK_SECONDS = 4.0


def peek(rig, t):
    """Beobachtet gebannt: Hals lang, ganz still, nur die Schwanzspitze zuckt."""
    p = Pose(rig)
    k = _blend(t, 0, .6, 3.4, PEEK_SECONDS)
    p.shift["hips"] = np.array([0, -.012 * k, -.022 * k])
    p.turn("hips", x=-3 * k)
    p.turn("neck", x=15 * k)
    look = course(t, (.7, 0), (1.0, 1), (1.7, 1), (2.0, -1), (2.7, -1), (3.1, 0))
    p.turn("head", x=-17 * k, y=5 * look, z=8 * look)
    for i in range(1, 7):
        p.turn(f"tail_{i:02d}", x=-3 * k, z=k * (13 * np.sin(2 * np.pi * 1.7 * t) if i > 4 else 1.5 * np.sin(2 * np.pi * .8 * t)))
    _legs(p, lambda kind, s, x: (np.zeros(3), 0.))
    return _settle(p, t, PEEK_SECONDS)


SNIFF_SECONDS = 2.4


def sniff(rig, t):
    p = Pose(rig)
    k = _blend(t, 0, .5, 1.9, SNIFF_SECONDS)
    p.shift["hips"] = np.array([0, 0, -.010 * k])
    p.turn("hips", x=6 * k)
    p.turn("neck", x=(24 + 2 * np.sin(2 * np.pi * 1.1 * t)) * k)
    p.turn("head", x=(-4 + 1.6 * np.sin(2 * np.pi * 4 * t)) * k, z=6 * k * np.sin(2 * np.pi * .8 * t))
    _tail(p, wave=5 * k, phase=2 * np.pi * .8 * t)
    _legs(p, lambda kind, s, x: (np.zeros(3), 0.))
    return _settle(p, t, SNIFF_SECONDS)


MEOW_SECONDS = 1.6


def meow(rig, t):
    p = Pose(rig)
    k = _blend(t, .05, .40, .95, 1.5)
    p.shift["hips"] = np.array([0, 0, .004 * k])
    p.turn("neck", x=-7 * k)
    p.turn("head", x=-9 * k, z=5 * k)
    _tail(p, x=3 * k, wave=4 * k, phase=2 * np.pi * .7 * t)
    _legs(p, lambda kind, s, x: (np.zeros(3), 0.))
    return _settle(p, t, MEOW_SECONDS)


JOY_SECONDS = 3.0


def joy(rig, t):
    """Freut sich auf Katzenart: Schwanz steil auf und zitternd, zwei Huepferchen vorn, dann reibt sie den Kopf."""
    p = Pose(rig)
    on = _blend(t, 0, .35, 2.5, JOY_SECONDS)
    hop = arc(t, .30, .62) + arc(t, .74, 1.06)
    side = course(t, (1.05, 0), (1.45, 1), (1.65, 1), (2.10, -1), (2.35, -1), (2.80, 0))
    p.shift["hips"] = np.array([-.016 * side, 0, .006 * hop - .006 * on])
    p.turn("hips", x=-11 * hop, z=4 * side)
    p.turn("chest", x=-4 * hop, y=6 * side, z=-4 * side)
    p.turn("neck", x=6 * abs(side), z=-9 * side)
    p.turn("head", x=-6 * hop + 7 * abs(side), y=7 * side, z=-17 * side)
    for i in range(1, 7):
        p.turn(f"tail_{i:02d}", x=3 * on, z=1.6 * on * np.sin(2 * np.pi * 7 * t - .6 * i) + 3 * side)

    def move(kind, s, x):
        return (np.array([0, -.018 * hop, .085 * hop]), 22 * hop) if kind == "front" else (np.zeros(3), 0.)
    _legs(p, move)
    return _settle(p, t, JOY_SECONDS)


def install():
    fox.SIT_TAIL, fox.SLEEP_TAIL = SIT_TAIL, SLEEP_TAIL
    # Etwas kuerzerer Schritt: Sonst ist das Hinterbein beim Abstossen am Anschlag und die Pfote rutscht
    fox.RUN_REACH = .088
    fox.RUN_SPEED = 2 * fox.RUN_REACH / (fox.RUN_STANCE * fox.RUN_SECONDS)
    fox.TAILS = {"sit": SIT_TAIL, "lie": LIE_TAIL, "sleep": SLEEP_TAIL}
    fox.POSTURES["lie"] = _lie
    fox.JOY_SECONDS, fox.joy = JOY_SECONDS, joy
