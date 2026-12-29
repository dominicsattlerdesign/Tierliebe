"""Clips des Australian Shepherds. Namen wie bei Fuchs und Katze, damit alle Verhalten des Spiels unveraendert passen;
dazu Bellen, Schuetteln, Kopf schief legen, Tragen im Maul und die Tricks."""
import bpy
import numpy as np
from . import animations as fox, aussie_postures as own, cat_postures as cat, hamster_animations, postures
from .posing import rot

FPS, TAU = fox.FPS, fox.TAU
_bump, _full = fox._bump, hamster_animations._full
CARRY_SECONDS = 12.0


def _lie(rig):
    """8 Sekunden: liegt wach, atmet ruhig, schaut aufmerksam umher, der Schwanz wischt."""
    c = fox._Clip(rig, "lie-loop")
    n = 8 * FPS
    for f in range(0, n + 1, 2):
        t = f / n
        breath = .5 - .5 * np.cos(TAU * 3 * t)
        p = postures.hold(rig, "lie")
        look = np.exp(-((t - .28) / .09) ** 2) - np.exp(-((t - .66) / .09) ** 2)
        p.local["neck"] = p.local["neck"] @ rot(x=1.0 * breath)
        p.local["head"] = p.local["head"] @ rot(x=-1.6 * breath, y=9 * look, z=-7 * look)
        for i, amount in ((3, 3.), (4, 5.), (5, 7.), (6, 9.)):
            bone = f"tail_{i:02d}"
            p.local[bone] = p.local[bone] @ rot(z=amount * np.sin(TAU * 6 * t - .5 * i) * np.sin(np.pi * t) ** 2)
        p.shift.setdefault("neck", np.zeros(3))
        c.pose(p, f, fox._posture_bones(p), fox._breathe(breath))


def _enjoy(rig, clip, seconds, how):
    """Fressen und Trinken mit genuesslich geschlossenen Augen; mit offenen saehe er von oben grimmig aus."""
    c = fox._Clip(rig, clip)
    for f in range(round(seconds * FPS) + 1):
        t = f / FPS
        p = how(rig, clip, t)
        shut = np.clip((t - .55) / .35, 0, 1) if clip.endswith("_start") else np.clip(1 - (t - .15) / .35, 0, 1) if clip.endswith("_stop") else 1.
        scales = postures.close_eyes(p, float(shut * shut * (3 - 2 * shut)))
        c.pose(p, f, fox._posture_bones(p) + fox.LIDS, dict(fox._breathe(0), **scales))


def _enjoy_mouth(make):
    """Das Maul dazu wie beim Fuchs, nur bleiben die Augen zu."""
    def made(rig):
        usual = fox._mouth_clip
        fox._mouth_clip = lambda r, name, seconds, keys, lids=None, **more: usual(r, name, seconds, keys, lambda t: 1., **more)
        try:
            make(rig)
        finally:
            fox._mouth_clip = usual
    return made


def _bark_mouth(rig):
    def keys(t):
        wuff = sum(_bump(t, a - .05, a + .05, b - .16, b) for a, b in own.BARKS)
        return dict(jaw=3 * _bump(t, .1, .25, 1.5, 1.8) + 17 * wuff, out=.10 * wuff, corner=(.001 * wuff, .004 * wuff, .004 * wuff), ears=9 * wuff)
    fox._mouth_clip(rig, "bark_mouth", own.BARK_SECONDS, keys, lambda t: .22 * sum(_bump(t, a - .05, a + .05, b - .1, b) for a, b in own.BARKS), ears=True)


def _smile(rig, name, seconds, a, b, tongue=.5):
    """Lacht mit haengender Zunge, waehrend die Haltung laeuft."""
    def keys(t):
        k = _bump(t, a, a + .4, b - .5, b)
        w = TAU * 3.2 * t
        return dict(jaw=k * (9.5 + 1.8 * np.sin(w)), out=k * tongue * (1 + .06 * np.sin(w - .5)), curl=(3 * k, 14 * k + 2 * k * np.sin(w - 1.2), 24 * k + 4 * k * np.sin(w - 1.8)),
                    corner=(.003 * k, .003 * k, .008 * k), ears=4 * k)
    fox._mouth_clip(rig, name, seconds, keys, None, ears=True)


def _carry(rig):
    """Haelt etwas im Maul: Das Spiel haengt es an den Kiefer und beendet die Geste, wenn er es fallen laesst."""
    def keys(t):
        k = _bump(t, 0, .22, CARRY_SECONDS - .25, CARRY_SECONDS)
        return dict(jaw=13 * k + .5 * k * np.sin(TAU * 1.3 * t), corner=(.001 * k, .002 * k, .005 * k))
    fox._mouth_clip(rig, "carry", CARRY_SECONDS, keys)


def _focus(rig, name, seconds, a, b):
    """Ohren aufgestellt, Mund zu: beim Beobachten, Lauschen und Hueten."""
    fox._mouth_clip(rig, name, seconds, lambda t: dict(ears=-12 * _bump(t, a, a + .3, b - .4, b)), None, ears=True)


MOODS = dict(fox.MOODS)
MOODS["happy"] = dict(lids=dict(k=0., lower=.32), mouth=dict(jaw=10, out=.42, curl=(3, 12, 20), corner=(.003, .003, .009), nod=(-4, 0, 0)), ears=(5, -4, 0), tail=5.)
MOODS["curious"] = dict(MOODS["curious"], ears=(-13, 5, 0), tail=4.)


def build(rig):
    bpy.context.scene.render.fps = FPS
    full = lambda name, seconds, how: lambda r: _full(r, name, seconds, how)
    makers = [
        fox._idle, fox._sit, _lie, fox._sleep, fox._walk, fox._run,
        lambda r: fox._walk_ramp(r, "walk_start", True), lambda r: fox._walk_ramp(r, "walk_stop", False),
        lambda r: fox._run_ramp(r, "run_start", True), lambda r: fox._run_ramp(r, "run_stop", False),
        lambda r: fox._transition(r, "sit_down", "stand", "sit", 1.0, nod=6), lambda r: fox._transition(r, "stand_up", "sit", "stand", .95, nod=8),
        lambda r: fox._transition(r, "lie_down", "sit", "lie", 1.1, nod=4), lambda r: fox._transition(r, "get_up", "lie", "sit", 1.0, nod=4),
        lambda r: fox._transition(r, "curl_up", "lie", "sleep", 1.8, eyes=(.40, .95)), lambda r: fox._transition(r, "wake_up", "sleep", "lie", 1.6, eyes=(.45, .1)),
        *[lambda r, a=side * a: fox._turn(r, a) for a in postures.TURNS for side in (1, -1)],
        *[lambda r, n=n: _enjoy(r, n, postures.EAT_SECONDS[n], postures.eat) for n in postures.EAT_SECONDS], _enjoy_mouth(fox._eat_mouth),
        *[lambda r, n=n: _enjoy(r, n, postures.DRINK_SECONDS[n], postures.drink) for n in postures.DRINK_SECONDS], _enjoy_mouth(fox._drink_mouth),
        full("sneak", cat.SNEAK_SECONDS, cat.sneak), lambda r: _focus(r, "sneak_mouth", cat.SNEAK_SECONDS, .1, 4.3),
        full("jump_up", cat.JUMP_SECONDS, cat.jump), full("jump_down", cat.JUMP_SECONDS, lambda g, t: cat.jump(g, t, False)),
        full("peek", cat.PEEK_SECONDS, cat.peek), lambda r: _focus(r, "peek_mouth", cat.PEEK_SECONDS, .1, 3.9),
        full("sniff", cat.SNIFF_SECONDS, cat.sniff),
        full("bark", own.BARK_SECONDS, own.bark), _bark_mouth, full("shake", own.SHAKE_SECONDS, own.shake),
        full("tilt", own.HOWL_SECONDS, own.tilt), lambda r: _focus(r, "tilt_mouth", own.HOWL_SECONDS, .05, 2.5),
        full("give_paw", own.PAW_SECONDS, own.give_paw), lambda r: _smile(r, "give_paw_mouth", own.PAW_SECONDS, 1.2, 4.0),
        full("sit_pretty", own.PRETTY_SECONDS, own.sit_pretty), lambda r: _smile(r, "sit_pretty_mouth", own.PRETTY_SECONDS, 1.4, 3.6, .3),
        full("roll", own.ROLL_SECONDS, own.roll), lambda r: _smile(r, "roll_mouth", own.ROLL_SECONDS, .9, 3.6, .3), _carry,
        fox._joy, lambda r: _smile(r, "joy_mouth", postures.JOY_SECONDS, .1, 2.75), fox._startle, fox._stretch, fox._stretch_mouth, fox._play, fox._play_mouth,
        *[lambda r, n=n: fox._mood(r, n, **MOODS[n]) for n in MOODS],
        fox._yawn, fox._chew, fox._lick, fox._pant, fox._blink, lambda r: fox._ear_twitch(r, "L"), lambda r: fox._ear_twitch(r, "R"),
    ]
    for make in makers:
        make(rig)
        rig.animation_data.action = None
        for b in rig.pose.bones:
            b.rotation_quaternion, b.location, b.scale = (1, 0, 0, 0), (0, 0, 0), (1, 1, 1)
    return len(makers)
