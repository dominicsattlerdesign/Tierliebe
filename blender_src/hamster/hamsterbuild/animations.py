"""Animationen des Hamsters. Clip-Namen wie beim Fuchs, damit IdleLife, MoodLayer und CurveLayer unveraendert passen."""
import bpy
import numpy as np
from . import animations as fox, hamster_postures as own, postures
from .posing import Pose, rot
from .sdf import smoothstep

FPS, TAU = fox.FPS, fox.TAU
NOSE = ["nose", "mouth_corner_L", "mouth_corner_R"]


def _wiggle(p, k):
    """Zitternde Schnuppernase; die Schnurrhaarkissen gehen mit."""
    p.shift["nose"] = np.array([0, -.002 * k, .0065 * k])
    for s, x in (("L", 1), ("R", -1)):
        p.shift[f"mouth_corner_{s}"] = np.array([x * .001 * k, 0, .003 * k])


def _full(rig, name, seconds, pose, nose=None):
    """Clip aus einer Pose-Funktion pose(rig, t); nose(t) = Staerke der Schnuppernase."""
    c = fox._Clip(rig, name)
    for f in range(round(seconds * FPS) + 1):
        p = pose(rig, f / FPS)
        bones = fox._posture_bones(p)
        if nose:
            _wiggle(p, nose(f / FPS))
            bones += NOSE
        c.pose(p, f, bones, fox._breathe(0))


def _idle(rig):
    """8 Sekunden: atmet schnell, schaut umher, legt einmal den Kopf schief."""
    c = fox._Clip(rig, "idle-loop")
    n = 8 * FPS
    for f in range(0, n + 1, 3):
        t = f / n
        breath = .5 - .5 * np.cos(TAU * 8 * t)
        c.scale("ribcage", f, (1 + .035 * breath, 1 + .010 * breath, 1 + .040 * breath))
        curious = np.exp(-((t - .62) / .09) ** 2)
        look = np.exp(-((t - .25) / .08) ** 2)
        c.rot("neck", f, x=.8 * breath, y=5 * look)
        c.rot("head", f, x=-1.2 * breath - 3 * look, y=4 * np.sin(TAU * t) + 9 * look - 5 * curious, z=1.5 * np.sin(TAU * 2 * t) + 10 * curious)
        c.rot("tail_01", f, z=7 * np.sin(TAU * 6 * t))


def _sit(rig):
    """8 Sekunden: sitzt mit Pfoetchen vor der Brust und schaut sich um."""
    c = fox._Clip(rig, "sit-loop")
    n = 8 * FPS
    for f in range(0, n + 1, 2):
        t = f / n
        breath = .5 - .5 * np.cos(TAU * 8 * t)
        p = postures.hold(rig, "sit")
        curious = np.exp(-((t - .35) / .10) ** 2)
        p.local["neck"] = p.local["neck"] @ rot(x=.8 * breath)
        p.local["head"] = p.local["head"] @ rot(x=-1.4 * breath, y=4 * np.sin(TAU * t) + 7 * curious, z=4 * np.sin(TAU * t) - 9 * curious)
        p.shift.setdefault("neck", np.zeros(3))
        c.pose(p, f, fox._posture_bones(p), fox._breathe(.7 * breath))


def _wheel(rig):
    c = fox._Clip(rig, "wheel-loop")
    n = round(postures.RUN_SECONDS * FPS)
    for f in range(n + 1):
        p = own.run(rig, f / n, wheel=True)
        p.shift["neck"] = np.zeros(3)
        c.pose(p, f, fox._posture_bones(p), fox._breathe(0))


def _nose_twitch(rig):
    c = fox._Clip(rig, "nose_twitch")
    for f in range(37):
        p = Pose(rig)
        _wiggle(p, np.sin(TAU * f / 5) * float(np.sin(np.pi * f / 36)) ** .5)
        c.pose(p, f, ["nose"])


def _sniff_nose(t):
    return np.sin(TAU * 6 * t) * float(smoothstep(.1, .3, t) * smoothstep(own.SNIFF_SECONDS, own.SNIFF_SECONDS - .3, t))


def _nibble(rig, name, seconds, spans, eyes=.25):
    """Schnelles Knabbern in den Zeitraeumen spans, die Backen gehen mit."""
    def on(t):
        return sum(fox._bump(t, a, a + .12, b - .12, b) for a, b in spans)

    def keys(t):
        k, bite = on(t), .5 - .5 * np.cos(TAU * 6 * t)
        return dict(jaw=7 * k * bite, corner=(.003 * k * bite, 0, .004 * k * (1 - bite)), nod=(1.2 * k * bite, 0, 0))
    fox._mouth_clip(rig, name, seconds, keys, lambda t: eyes * on(t))


def _groom_mouth(rig):
    def keys(t):
        lick = fox._bump(t, .45, .6, .9, 1.05) + fox._bump(t, 3.4, 3.55, 3.75, 3.85)
        bite = .5 - .5 * np.cos(TAU * 5 * t)
        return dict(jaw=6 * lick * bite, out=.5 * lick * bite, curl=(4 * lick, 8 * lick, 10 * lick), ears=16 * fox._bump(t, .95, 1.2, 3.3, 3.6))
    fox._mouth_clip(rig, "groom_mouth", own.GROOM_SECONDS, keys, lambda t: .92 * fox._bump(t, .95, 1.15, 3.3, 3.55), ears=True)


def _joy_mouth(rig):
    def keys(t):
        k = fox._bump(t, .25, .5, 1.9, 2.3)
        return dict(jaw=12 * k, out=.15 * k, corner=(.004 * k, .001 * k, .008 * k), ears=-6 * k)
    fox._mouth_clip(rig, "joy_mouth", own.JOY_SECONDS, keys, lambda t: .30 * fox._bump(t, .4, .6, 1.8, 2.2), ears=True)


# lids: Argumente fuer close_eyes; ears: (anlegen, zur Seite klappen, aufdrehen) in Grad; gaze: Augen, + nach unten
MOODS = {
    "happy": dict(lids=dict(k=0., lower=.30), mouth=dict(jaw=7, out=.06, corner=(.003, .002, .008), nod=(-4, 0, 0)), ears=(4, -6, 0)),
    "curious": dict(lids=dict(k=0.), mouth=dict(nod=(-4, 0, 0)), ears=(-9, 5, 0), gaze=-3),
    "sad": dict(lids=dict(k=.28, lower=0., tilt=13), mouth=dict(corner=(.001, 0, -.007), nod=(9, 0, 0)), ears=(20, -26, 0), gaze=-7),
    "tired": dict(lids=dict(k=.46, lower=.12, tilt=9), mouth=dict(corner=(-.002, 0, -.002), nod=(8, 0, 0)), ears=(16, -20, 0), gaze=5),
    "startled": dict(lids=dict(k=0.), mouth=dict(jaw=5, corner=(-.010, .003, -.006), nod=(-2, 0, 0)), ears=(26, -18, 0)),
    "offended": dict(lids=dict(k=.36, lower=.12, tilt=-11), mouth=dict(corner=(-.002, 0, -.004), nod=(-8, 0, 0)), ears=(16, -8, 0)),
}


def _mood(rig, name, lids, mouth, ears, gaze=0.):
    c = fox._Clip(rig, f"mood_{name}")
    p = Pose(rig)
    postures.close_eyes(p, **lids)
    fox._mouth(p, **mouth)
    for s, side in (("L", 1), ("R", -1)):
        p.turn(f"ear_01_{s}", x=ears[0], y=side * ears[2], z=side * ears[1])
        p.turn(f"ear_02_{s}", x=ears[0] * .5, z=side * ears[1] * .5)
        p.turn(f"eye_{s}", x=gaze)
    bones = fox.MOUTH_BONES + fox.LIDS + [f"{b}_{s}" for b in ("ear_01", "ear_02", "eye") for s in "LR"]
    for f in (0, 1):
        c.pose(p, f, bones)


def build(rig):
    bpy.context.scene.render.fps = FPS
    makers = [
        _idle, _sit, fox._sleep, fox._walk, fox._run, _wheel,
        lambda r: fox._walk_ramp(r, "walk_start", True), lambda r: fox._walk_ramp(r, "walk_stop", False),
        lambda r: fox._run_ramp(r, "run_start", True), lambda r: fox._run_ramp(r, "run_stop", False),
        lambda r: fox._transition(r, "sit_down", "stand", "sit", .8, nod=5),
        lambda r: fox._transition(r, "stand_up", "sit", "stand", .75, nod=6),
        lambda r: fox._transition(r, "lie_down", "sit", "sleep", 1.7, eyes=(.45, .95)),
        lambda r: fox._transition(r, "wake_up", "sleep", "sit", 1.5, eyes=(.45, .1)),
        *[lambda r, a=side * a: fox._turn(r, a) for a in postures.TURNS for side in (1, -1)],
        *[lambda r, n=n: fox._eat(r, n) for n in own.EAT_SECONDS],
        lambda r: _nibble(r, "eat_bite_mouth", own.EAT_SECONDS["eat_bite"], [(.05, 1.5)]),
        *[lambda r, n=n: fox._drink(r, n) for n in postures.DRINK_SECONDS], fox._drink_mouth,
        lambda r: _full(r, "sniff", own.SNIFF_SECONDS, own.sniff, _sniff_nose),
        lambda r: _full(r, "groom", own.GROOM_SECONDS, own.groom), _groom_mouth,
        lambda r: _full(r, "gnaw", own.GNAW_SECONDS, own.gnaw),
        lambda r: _nibble(r, "gnaw_mouth", own.GNAW_SECONDS, [(.4, 1.45), (1.6, 2.6)], eyes=.3),
        fox._joy, _joy_mouth, fox._play, fox._startle, fox._stretch, fox._stretch_mouth,
        *[lambda r, n=n: _mood(r, n, **MOODS[n]) for n in MOODS],
        fox._yawn, fox._chew, fox._lick, fox._pant, fox._blink, _nose_twitch,
        lambda r: fox._ear_twitch(r, "L"), lambda r: fox._ear_twitch(r, "R"),
    ]
    for make in makers:
        make(rig)
        rig.animation_data.action = None
        for b in rig.pose.bones:
            b.rotation_quaternion = (1, 0, 0, 0)
            b.location = (0, 0, 0)
            b.scale = (1, 1, 1)
    return len(makers)
