"""Clips des Ponys. Namen wie bei den anderen Tieren, damit alle Verhalten des Spiels unveraendert passen; dazu Galopp,
Grasen, Heu zupfen, Wiehern, Schnauben, Scharren und Anschmiegen."""
import bpy
import numpy as np
from . import animations as fox, aussie_clips as dog, aussie_postures, cat_postures as cat, hamster_animations, pony_postures as own, postures
from .posing import rot
from .sdf import smoothstep

FPS, TAU = fox.FPS, fox.TAU
_bump, _full = fox._bump, hamster_animations._full


def _idle(rig):
    """8 Sekunden: steht, atmet, schaut umher; der Schweif schwingt und schlaegt einmal zur Seite."""
    c = fox._Clip(rig, "idle-loop")
    n = 8 * FPS
    for f in range(0, n + 1, 3):
        t = f / n
        breath = .5 - .5 * np.cos(TAU * 3 * t)
        c.scale("ribcage", f, (1 + .035 * breath, 1 + .012 * breath, 1 + .042 * breath))
        look = np.exp(-((t - .30) / .09) ** 2) - .8 * np.exp(-((t - .68) / .10) ** 2)
        c.rot("neck", f, x=1.0 * breath + 1.2 * np.sin(TAU * t), y=5 * look)
        c.rot("head", f, x=-1.2 * breath, y=6 * look, z=2.5 * np.sin(TAU * t) + 4 * look)
        swish = np.exp(-((t - .52) / .06) ** 2) * np.sin(TAU * 7 * (t - .46))
        for i in range(6):
            c.rot(f"tail_{i + 1:02d}", f, x=2 * swish, z=(1.6 + .8 * i) * np.sin(TAU * (3 * t - .09 * i)) + (6 + 3 * i) * swish)


def _rest_loop(rig, name, posture, breaths, tail, eyes=0., nod=0.):
    """8 Sekunden in einer Haltung: atmen, etwas umschauen, der Schweif schwingt."""
    c = fox._Clip(rig, f"{name}-loop")
    n = 8 * FPS
    for f in range(0, n + 1, 2):
        t = f / n
        breath = .5 - .5 * np.cos(TAU * breaths * t)
        p = own.hold(rig, posture)
        look = np.exp(-((t - .30) / .09) ** 2) - np.exp(-((t - .68) / .09) ** 2)
        p.local["neck"] = p.local["neck"] @ rot(x=(1.2 + nod) * breath, y=(4 * look if posture == "lie" else 0))
        p.local["head"] = p.local["head"] @ rot(x=-1.2 * breath, y=(7 * look if posture == "lie" else 0))
        for i in range(1, 7):
            bone = f"tail_{i:02d}"
            p.local[bone] = p.local.get(bone, np.eye(3)) @ rot(z=tail * (.4 + .2 * i) * np.sin(TAU * 2 * t - .5 * i))
        for bone in ("hips", "neck"):
            p.shift.setdefault(bone, np.zeros(3))
        scales = fox._breathe(breath)
        bones = fox._posture_bones(p)
        if eyes:
            scales |= postures.close_eyes(p, eyes)
            bones += fox.LIDS
        c.pose(p, f, bones, scales)


def _gallop(rig):
    c = fox._Clip(rig, "gallop-loop")
    n = round(own.GALLOP.seconds * FPS)
    for f in range(n + 1):
        p = own.gallop(rig, f / n)
        p.shift["neck"] = np.zeros(3)
        c.pose(p, f, fox._posture_bones(p), fox._breathe(0))


def _speed_up(rig, phase, amount):
    if amount in (0, 1):
        return own.trot(rig, phase) if amount else own.walk(rig, phase)
    return own._mix(rig, own.walk(rig, phase), own.trot(rig, phase), amount)


def _gallop_ramp(rig, name, start):
    """Vom Trab in den Galopp und zurueck, je ein Zyklus von Phase 0 bis 0."""
    c = fox._Clip(rig, name)
    n = round((own.TROT.seconds + own.GALLOP.seconds) / 2 * FPS)
    for f in range(n + 1):
        t = f / n
        k = float(smoothstep(0, 1, t if start else 1 - t))
        p = own._mix(rig, own.trot(rig, t % 1), own.gallop(rig, t % 1), k)
        p.shift["neck"] = np.zeros(3)
        c.pose(p, f, fox._posture_bones(p), fox._breathe(0))


def _mouth(name, seconds, keys, eyes=None, ears=False):
    return lambda rig: fox._mouth_clip(rig, name, seconds, keys, eyes, ears=ears)


def _munch(name, seconds, bites, chews, eyes):
    """Zupfen und mahlen: der Unterkiefer schiebt dabei seitlich wie bei jedem Pflanzenfresser."""
    def keys(t):
        pick = sum(_bump(t, a - .10, a + .04, a + .12, a + .30) for a in bites)
        k = sum(_bump(t, a, a + .15, b - .15, b) for a, b in chews)
        w = TAU * 2.2 * t
        grind = .5 - .5 * np.cos(w)
        return dict(jaw=13 * pick + 6 * k * grind, slide=3.6 * k * np.sin(w - .9), corner=(.001 * k, 0, .003 * k * (1 - grind)))
    return _mouth(name, seconds, keys, lambda t: eyes * _bump(t, .5, 1.1, seconds - 1.1, seconds - .4))


def _whinny_mouth(t):
    k = _bump(t, .35, .55, 1.80, 2.15)
    return dict(jaw=k * (13 + 3.2 * np.sin(TAU * 6.5 * t)), corner=(.002 * k, .002 * k, .004 * k), ears=-10 * _bump(t, 0, .3, 2.2, 2.7))


def _snort_mouth(rig):
    """Die Nuestern blaehen sich, die Lippen flattern."""
    c = fox._Clip(rig, "snort_mouth")
    for f in range(round(own.SNORT_SECONDS * FPS) + 1):
        t = f / FPS
        k = _bump(t, .40, .50, .92, 1.10)
        p = own.Pose(rig)
        fox._mouth(p, jaw=k * (3.5 + 2.5 * np.sin(TAU * 11 * t)), corner=(.002 * k, 0, .002 * k * np.sin(TAU * 11 * t)))
        p.shift["nose"] = np.array([0, -.002 * k, .003 * k])
        c.pose(p, f, fox.MOUTH_BONES + ["nose"] + fox.LIDS, dict(postures.close_eyes(p, .55 * k), nose=1 + .35 * k))


def _cuddle_mouth(t):
    k = _bump(t, .2, .7, 2.6, 3.2)
    return dict(corner=(.002 * k, .001 * k, .006 * k), ears=6 * k)


def _ears(rig, side):
    """Ein Ohr dreht sich nach einem Geraeusch."""
    c = fox._Clip(rig, f"ear_twitch_{side}")
    x = 1 if side == "L" else -1
    for f, k in ((0, 0), (4, 1), (12, 1), (16, -.3), (20, .5), (26, 0)):
        c.rot(f"ear_01_{side}", f, x=6 * k, y=34 * k * x, z=-7 * k * x)


MOODS = dict(fox.MOODS)
MOODS["happy"] = dict(lids=dict(k=0., lower=.32), mouth=dict(jaw=4.5, corner=(.003, .002, .009), nod=(-3, 0, 0)), ears=(-6, 3, 0), tail=5.)
MOODS["curious"] = dict(lids=dict(k=0.), mouth=dict(nod=(-3, 0, 0)), ears=(-12, 4, 0), tail=4., gaze=-3)
MOODS["sad"] = dict(MOODS["sad"], ears=(16, -30, 0), tail=-3.)
MOODS["tired"] = dict(MOODS["tired"], ears=(12, -34, 0), tail=-3.)
MOODS["startled"] = dict(MOODS["startled"], ears=(-12, 4, 0), tail=8.)
MOODS["offended"] = dict(MOODS["offended"], ears=(38, -8, 0), tail=-3.)


def build(rig):
    bpy.context.scene.render.fps = FPS
    postures.speed_up = _speed_up
    full = lambda name, seconds, how: lambda r: _full(r, name, seconds, how)
    step = lambda name, a, b, seconds, **more: lambda r: fox._transition(r, name, a, b, seconds, **more)
    makers = [
        _idle, lambda r: _rest_loop(r, "sit", "sit", 2, 3.5, eyes=.42, nod=1.2), lambda r: _rest_loop(r, "lie", "lie", 3, 3.),
        lambda r: _rest_loop(r, "sleep", "sleep", 2, 0., eyes=1.), fox._walk, fox._run, _gallop,
        lambda r: fox._walk_ramp(r, "walk_start", True), lambda r: fox._walk_ramp(r, "walk_stop", False),
        lambda r: fox._run_ramp(r, "run_start", True), lambda r: fox._run_ramp(r, "run_stop", False),
        lambda r: _gallop_ramp(r, "gallop_start", True), lambda r: _gallop_ramp(r, "gallop_stop", False),
        step("sit_down", "stand", "sit", 1.3), step("stand_up", "sit", "stand", 1.1),
        step("lie_down", "sit", "lie", 2.4, nod=5), step("get_up", "lie", "sit", 2.2, nod=5),
        step("curl_up", "lie", "sleep", 2.0, eyes=(.40, .95)), step("wake_up", "sleep", "lie", 1.8, eyes=(.45, .1)),
        *[lambda r, a=side * a: fox._turn(r, a) for a in postures.TURNS for side in (1, -1)],
        *[lambda r, n=n: dog._enjoy(r, n, postures.EAT_SECONDS[n], postures.eat) for n in postures.EAT_SECONDS], dog._enjoy_mouth(fox._eat_mouth),
        *[lambda r, n=n: dog._enjoy(r, n, postures.DRINK_SECONDS[n], postures.drink) for n in postures.DRINK_SECONDS],
        _mouth("drink_lap_mouth", postures.DRINK_SECONDS["drink_lap"], lambda t: dict(jaw=3.0 * postures.lap(t)[0] * (.5 - .5 * np.cos(postures.lap(t)[1]))), lambda t: 1.),
        full("graze", own.GRAZE_SECONDS, own.graze), _munch("graze_mouth", own.GRAZE_SECONDS, (1.60, 2.90, 4.20), ((1.95, 2.75), (3.25, 4.05), (4.55, 5.6)), .62),
        full("hay", own.HAY_SECONDS, own.hay), _munch("hay_mouth", own.HAY_SECONDS, (.95, 2.95), ((1.4, 2.8), (3.4, 5.1)), .5),
        full("joy", own.JOY_SECONDS, own.joy), lambda r: dog._smile(r, "joy_mouth", own.JOY_SECONDS, .1, 3.0, 0.),
        full("whinny", own.WHINNY_SECONDS, own.whinny), _mouth("whinny_mouth", own.WHINNY_SECONDS, _whinny_mouth, None, True),
        full("snort", own.SNORT_SECONDS, own.snort), _snort_mouth,
        full("scrape", own.PAW_SECONDS, own.scrape), full("sniff", own.SNIFF_SECONDS, own.sniff),
        full("peek", own.PEEK_SECONDS, own.peek), lambda r: dog._focus(r, "peek_mouth", own.PEEK_SECONDS, .1, 3.9),
        full("cuddle", own.CUDDLE_SECONDS, own.cuddle), _mouth("cuddle_mouth", own.CUDDLE_SECONDS, _cuddle_mouth, lambda t: _bump(t, .3, .8, 2.5, 3.1), True),
        full("shake", aussie_postures.SHAKE_SECONDS, aussie_postures.shake),
        full("jump_up", cat.JUMP_SECONDS, cat.jump), full("jump_down", cat.JUMP_SECONDS, lambda g, t: cat.jump(g, t, False)),
        fox._startle, full("stretch", own.STRETCH_SECONDS, own.stretch),
        *[lambda r, n=n: fox._mood(r, n, **MOODS[n]) for n in MOODS],
        fox._yawn, fox._chew, fox._lick, fox._blink, lambda r: _ears(r, "L"), lambda r: _ears(r, "R"),
    ]
    for make in makers:
        make(rig)
        rig.animation_data.action = None
        for b in rig.pose.bones:
            b.rotation_quaternion, b.location, b.scale = (1, 0, 0, 0), (0, 0, 0), (1, 1, 1)
    return len(makers)
