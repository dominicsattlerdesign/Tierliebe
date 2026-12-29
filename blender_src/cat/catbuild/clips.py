"""Clips der Katze. Namen wie beim Fuchs, damit IdleLife, MoodLayer und CurveLayer unveraendert passen; dazu Liegen,
Schleichen, Springen, Klettern, Kratzen, Putzen, Schnurren und Miauen."""
import bpy
import numpy as np
from . import animations as fox, cat_postures as own, hamster_animations, postures
from .posing import rot

FPS, TAU = fox.FPS, fox.TAU
_bump, _full = fox._bump, hamster_animations._full


def _lie(rig):
    """8 Sekunden: liegt wach, atmet ruhig, schaut umher, die Schwanzspitze tippt."""
    c = fox._Clip(rig, "lie-loop")
    n = 8 * FPS
    for f in range(0, n + 1, 2):
        t = f / n
        breath = .5 - .5 * np.cos(TAU * 3 * t)
        p = postures.hold(rig, "lie")
        look = np.exp(-((t - .30) / .09) ** 2) - np.exp(-((t - .68) / .09) ** 2)
        p.local["neck"] = p.local["neck"] @ rot(x=1.0 * breath)
        p.local["head"] = p.local["head"] @ rot(x=-1.6 * breath, y=5 * look, z=-5 * look)
        for i, amount in ((5, 8.), (6, 14.)):
            bone = f"tail_{i:02d}"
            p.local[bone] = p.local[bone] @ rot(z=amount * np.sin(TAU * 5 * t - .5 * i) * np.sin(np.pi * t) ** 2)
        p.shift.setdefault("neck", np.zeros(3))
        c.pose(p, f, fox._posture_bones(p), fox._breathe(breath))


def _meow_mouth(rig):
    def keys(t):
        k = _bump(t, .20, .42, .72, 1.20)
        return dict(jaw=19 * k, out=.06 * k, corner=(-.005 * k, .002 * k, .002 * k), ears=-6 * k)
    fox._mouth_clip(rig, "meow_mouth", own.MEOW_SECONDS, keys, lambda t: .30 * _bump(t, .3, .5, .9, 1.2), ears=True)


def _purr(rig):
    """Schnurren als Geste, passt ueber jede Haltung: Augen genuesslich zu, Laecheln, der Kopf wiegt sich."""
    def keys(t):
        k = _bump(t, 0, .7, 3.6, 4.4)
        return dict(jaw=.5 * k * np.sin(TAU * 11 * t), corner=(.003 * k, .001 * k, .007 * k),
                    nod=(k * (-6 + 2 * np.sin(TAU * .9 * t)), 4 * k * np.sin(TAU * .45 * t), 6 * k * np.sin(TAU * .45 * t)), ears=9 * k)
    fox._mouth_clip(rig, "purr", 4.4, keys, lambda t: _bump(t, .1, .8, 3.5, 4.2), ears=True)


def _groom_mouth(rig):
    def keys(t):
        lick = _bump(t, own.GROOM_LICK[0], own.GROOM_LICK[0] + .15, own.GROOM_LICK[1] - .15, own.GROOM_LICK[1])
        beat = .5 - .5 * np.cos(TAU * 2.4 * t)
        wipe = _bump(t, 2.65, 2.9, 4.5, 4.8)
        return dict(jaw=lick * (5 + 6 * beat), out=lick * (.5 + .9 * beat), rise=.012, curl=(lick * 6, lick * (6 - 22 * beat), -lick * 18 * beat),
                    corner=(0, 0, .003 * lick), ears=20 * wipe)
    fox._mouth_clip(rig, "groom_mouth", own.GROOM_SECONDS, keys, lambda t: max(.35 * _bump(t, 1.1, 1.3, 2.4, 2.6), _bump(t, 2.65, 2.9, 4.5, 4.8)), ears=True)


def _joy_mouth(rig):
    def keys(t):
        k = _bump(t, .25, .55, 2.2, 2.7)
        return dict(jaw=3 * k, corner=(.004 * k, .001 * k, .009 * k), ears=4 * k)
    fox._mouth_clip(rig, "joy_mouth", own.JOY_SECONDS, keys, lambda t: .98 * _bump(t, 1.05, 1.22, 2.35, 2.55), ears=True)


def _focus_mouth(rig, name, seconds, a, b):
    """Ohren nach vorn, Mund zu: beim Schleichen und Beobachten."""
    fox._mouth_clip(rig, name, seconds, lambda t: dict(ears=-11 * _bump(t, a, a + .4, b - .5, b)), None, ears=True)


MOODS = dict(fox.MOODS)
MOODS["happy"] = dict(lids=dict(k=.12, lower=.40), mouth=dict(jaw=1.5, corner=(.003, .002, .009), nod=(-4, 0, 0)), ears=(4, -6, 0), tail=4.)
MOODS["sad"] = dict(MOODS["sad"], tail=-6.)


def build(rig):
    bpy.context.scene.render.fps = FPS
    makers = [
        fox._idle, fox._sit, _lie, fox._sleep, fox._walk, fox._run,
        lambda r: fox._walk_ramp(r, "walk_start", True), lambda r: fox._walk_ramp(r, "walk_stop", False),
        lambda r: fox._run_ramp(r, "run_start", True), lambda r: fox._run_ramp(r, "run_stop", False),
        lambda r: fox._transition(r, "sit_down", "stand", "sit", 1.0, nod=5), lambda r: fox._transition(r, "stand_up", "sit", "stand", .95, nod=6),
        lambda r: fox._transition(r, "lie_down", "sit", "lie", 1.1, nod=4), lambda r: fox._transition(r, "get_up", "lie", "sit", 1.0, nod=4),
        lambda r: fox._transition(r, "curl_up", "lie", "sleep", 1.8, eyes=(.40, .95)), lambda r: fox._transition(r, "wake_up", "sleep", "lie", 1.6, eyes=(.45, .1)),
        *[lambda r, a=side * a: fox._turn(r, a) for a in postures.TURNS for side in (1, -1)],
        *[lambda r, n=n: fox._eat(r, n) for n in postures.EAT_SECONDS], fox._eat_mouth,
        *[lambda r, n=n: fox._drink(r, n) for n in postures.DRINK_SECONDS], fox._drink_mouth,
        lambda r: _full(r, "sneak", own.SNEAK_SECONDS, own.sneak), lambda r: _focus_mouth(r, "sneak_mouth", own.SNEAK_SECONDS, .1, 4.3),
        lambda r: _full(r, "jump_up", own.JUMP_SECONDS, own.jump), lambda r: _full(r, "jump_down", own.JUMP_SECONDS, lambda g, t: own.jump(g, t, False)),
        lambda r: _full(r, "climb", own.CLIMB_SECONDS, own.climb), lambda r: _full(r, "scratch", own.SCRATCH_SECONDS, own.scratch),
        lambda r: _full(r, "knead", own.BOARD_SECONDS, own.knead), lambda r: _full(r, "bat", own.BAT_SECONDS, own.bat),
        lambda r: _full(r, "groom", own.GROOM_SECONDS, own.groom), _groom_mouth,
        lambda r: _full(r, "peek", own.PEEK_SECONDS, own.peek), lambda r: _focus_mouth(r, "peek_mouth", own.PEEK_SECONDS, .1, 3.9),
        lambda r: _full(r, "sniff", own.SNIFF_SECONDS, own.sniff), lambda r: _full(r, "meow", own.MEOW_SECONDS, own.meow), _meow_mouth, _purr,
        fox._joy, _joy_mouth, fox._startle, fox._stretch, fox._stretch_mouth, fox._play,
        *[lambda r, n=n: fox._mood(r, n, **MOODS[n]) for n in MOODS],
        fox._yawn, fox._chew, fox._lick, fox._pant, fox._blink, lambda r: fox._ear_twitch(r, "L"), lambda r: fox._ear_twitch(r, "R"),
    ]
    for make in makers:
        make(rig)
        rig.animation_data.action = None
        for b in rig.pose.bones:
            b.rotation_quaternion, b.location, b.scale = (1, 0, 0, 0), (0, 0, 0), (1, 1, 1)
    return len(makers)
