"""Bewegungen der Schlange. Namen der Haltungen wie bei den anderen Tieren, damit IdleLife und MoodLayer passen:
stand = Kopf erhoben, walk = gemuetlich schlaengeln, run = flink, sit = eingekringelt mit erhobenem Kopf, sleep = schlaeft.

Die Clips bewegen nur Hals, Kopf und den Zeiger coil; der Koerper folgt im Spiel dem Kopf (snake_body.gd). Hoehen gelten
ueber dem Boden, der Hals (Rohrmitte) sitzt am Ursprung.
"""
import bpy
import numpy as np
from . import animations as fox, postures
from .posing import Pose, rot
from .sdf import smoothstep

FPS, TAU = fox.FPS, fox.TAU
bump = fox._bump
BONES = ["neck", "coil", "head"]
WALK_SECONDS, RUN_SECONDS = 1.6, 1.0
TURNS = {45: .8, 90: 1.2, 180: 1.9}
# Haltung: Halshoehe, nach vorn, Neigung des Kopfs (+ = Nase runter), Neigung des Halses, eingekringelt
LOOKS = {"stand": (.47, .22, 2., 2., 0.), "walk": (.250, .22, 0., -3., 0.), "run": (.225, .28, 0., -1., 0.),
         "sit": (.60, .10, -9., -3., 1.), "sleep": (.425, .10, 3., 4., 1.)}


def swing(p, bone, x=0., y=0., z=0.):
    r = p.rest[bone][:3, :3]
    p.local[bone] = p.local.get(bone, np.eye(3)) @ (r.T @ rot(x, y, z) @ r)


def hold(rig, look, up=0., out=0., side=0., head=(0., 0., 0.), neck=(0., 0., 0.)):
    """look = (Hoehe, vorn, Kopf, Hals, Kringel) oder ein Name aus LOOKS; der Rest kommt obendrauf."""
    h, f, nose, lean, coil = LOOKS[look] if isinstance(look, str) else look
    p = Pose(rig)
    p.shift["neck"] = np.array([side, -(f + out), h + up])
    p.shift["coil"] = np.array([0, 0, coil])
    swing(p, "neck", x=lean + neck[0], y=neck[1], z=neck[2])
    swing(p, "head", x=nose - lean + head[0], y=head[1], z=head[2])
    return p


def mix(a, b, u):
    a, b = (np.array(LOOKS[k] if isinstance(k, str) else k) for k in (a, b))
    return a + (b - a) * u


def _clip(rig, name, seconds, pose, eyes=None, step=1):
    c = fox._Clip(rig, name)
    n = round(seconds * FPS)
    for f in range(0, n + 1, step):
        p = pose(f / FPS)
        scales = postures.close_eyes(p, eyes(f / FPS)) if eyes else None
        c.pose(p, f, BONES + (fox.LIDS if eyes else []), scales)


def _idle(rig):
    """8 Sekunden: Der Kopf pendelt weich, schaut nach links und rechts und wieder zum Kind."""
    def pose(t):
        w = TAU * t / 8
        a, b = bump(t, 1.2, 1.9, 2.7, 3.5), bump(t, 4.6, 5.3, 6.1, 6.9)
        return hold(rig, "stand", up=.020 * np.sin(2 * w), out=.015 * np.sin(w), side=.030 * np.sin(w) + .035 * (a - b),
                    neck=(1.5 * np.sin(2 * w + 1), 0, 9 * (a - b)), head=(-2 * np.sin(2 * w), 4 * (b - a) + 2 * np.sin(w + 1), 13 * (a - b)))
    _clip(rig, "idle-loop", 8., pose, step=2)


def _sit(rig):
    def pose(t):
        w = TAU * t / 8
        a = bump(t, 3.0, 3.9, 5.0, 6.2)
        return hold(rig, "sit", up=.022 * np.sin(2 * w), side=.022 * np.sin(w) + .03 * a, neck=(1.5 * np.sin(2 * w), 0, 8 * a),
                    head=(-1.5 * np.sin(2 * w), 5 * np.sin(w) - 5 * a, 10 * a))
    _clip(rig, "sit-loop", 8., pose, step=2)


def _sleep(rig):
    _clip(rig, "sleep-loop", 8., lambda t: hold(rig, "sleep", up=.007 * np.sin(TAU * t / 4), head=(.8 * np.sin(TAU * t / 4), 0, 0)), eyes=lambda t: 1., step=2)


def _slither(rig, name, seconds, sway):
    """Der Kopf bleibt ruhig nach vorn gerichtet, waehrend der Hals mit der Welle schwingt."""
    def pose(t):
        w = TAU * t / seconds
        return hold(rig, name, side=sway * np.sin(w), up=.006 * np.sin(2 * w), neck=(0, 0, 9 * np.cos(w)), head=(0, 2.5 * np.sin(w), -8 * np.cos(w)))
    return pose


def _walk(rig):
    _clip(rig, "walk-loop", WALK_SECONDS, _slither(rig, "walk", WALK_SECONDS, .034))


def _run(rig):
    _clip(rig, "run-loop", RUN_SECONDS, _slither(rig, "run", RUN_SECONDS, .040))


def _between(rig, name, a, b, seconds, eyes=None):
    def pose(t):
        u = float(smoothstep(0, 1, t / seconds))
        # Die Welle der Laufclips kommt und geht mit
        wave = {"walk": (.034, WALK_SECONDS), "run": (.040, RUN_SECONDS)}
        side = turn = 0.
        for look, k, left in ((a, 1 - u, t), (b, u, t - seconds)):
            if look in wave:
                amp, s = wave[look]
                side += k * amp * np.sin(TAU * left / s)
                turn += k * np.cos(TAU * left / s)
        return hold(rig, mix(a, b, u), side=side, neck=(0, 0, 9 * turn), head=(0, 0, -8 * turn))
    lids = (lambda t: float(smoothstep(*eyes, t / seconds)) if eyes[0] < eyes[1] else 1 - float(smoothstep(eyes[1], eyes[0], t / seconds))) if eyes else None
    _clip(rig, name, seconds, pose, lids)


def _turn(rig, angle):
    """Der Kopf schaut zuerst in die neue Richtung, dann kommt der Hals nach. angle > 0 = nach links."""
    seconds, side = TURNS[abs(angle)], np.sign(angle)
    k = .5 + .5 * abs(angle) / 180
    def pose(t):
        u = t / seconds
        lead, follow = np.sin(np.pi * np.clip(u / .8, 0, 1)) ** 1.2, np.sin(np.pi * u) ** 2
        return hold(rig, "stand", up=.03 * follow * k, side=side * .05 * lead * k, neck=(0, 0, side * 12 * k * lead), head=(0, -side * 6 * k * lead, side * 20 * k * lead))
    _clip(rig, f"turn_{'left' if angle > 0 else 'right'}_{abs(angle)}", seconds, pose)


# --- Fressen und Trinken: Der Napf steht vor ihr, der Kopf senkt sich hinein -----------------------------------------
EAT, EAT_UP = (.300, .30, 24., 10., 0.), (.47, .20, -4., -6., 0.)
DRINK = (.275, .30, 20., 9., 0.)


def _bowl(rig):
    _clip(rig, "eat_start", 1.1, lambda t: hold(rig, mix("stand", EAT, float(smoothstep(0, 1.1, t)))))
    _clip(rig, "eat_stop", .9, lambda t: hold(rig, mix(EAT, "stand", float(smoothstep(0, .9, t)))))
    _clip(rig, "drink_start", 1.1, lambda t: hold(rig, mix("stand", DRINK, float(smoothstep(0, 1.1, t)))))
    _clip(rig, "drink_stop", .9, lambda t: hold(rig, mix(DRINK, "stand", float(smoothstep(0, .9, t)))))

    def bite(t):
        # sanft hinein, zufassen, Kopf heben und schlucken
        dip, lift = bump(t, .0, .35, .55, .95), bump(t, .60, 1.15, 1.75, 2.4)
        gulp = bump(t, 1.2, 1.4, 1.5, 1.7) + bump(t, 1.65, 1.85, 1.9, 2.1)
        look = mix(EAT, EAT_UP, lift)
        return hold(rig, look, up=-.045 * dip, out=.05 * dip, head=(6 * dip - 7 * gulp, 0, 0), neck=(-3 * gulp, 0, 0))
    _clip(rig, "eat_bite", 2.4, bite)
    def keys(t):
        wide = bump(t, .05, .33, .40, .58)
        chew = bump(t, .75, .9, 1.7, 2.0) * (.5 - .5 * np.cos(TAU * 1.6 * t))
        return dict(jaw=26 * wide + 6 * chew, corner=(.004 * wide, -.004 * wide, .003 * chew))
    fox._mouth_clip(rig, "eat_bite_mouth", 2.4, keys, lambda t: .55 * bump(t, 1.15, 1.35, 1.8, 2.05))

    _clip(rig, "drink_lap", 2.4, lambda t: hold(rig, DRINK, up=(-.030 + .010 * np.cos(TAU * t / .8)) * bump(t, 0, .3, 2.1, 2.4), head=(3 * bump(t, 0, .3, 2.1, 2.4), 0, 0)))
    fox._mouth_clip(rig, "drink_lap_mouth", 2.4, lambda t: dict(jaw=5 * bump(t, .1, .3, 2.1, 2.3) * (.5 - .5 * np.cos(TAU * t / .4))))


# --- Auftritte --------------------------------------------------------------------------------------------------------
def _joy(rig):
    """Freudentanz: reckt sich hoch und wiegt den Kopf im Takt hin und her."""
    def pose(t):
        on = bump(t, 0, .6, 3.0, 3.6)
        w = TAU * .85 * (t - .5)
        s = np.sin(w) * bump(t, .4, .8, 2.8, 3.3)
        return hold(rig, "stand", up=.13 * on + .025 * np.cos(2 * w) * on, side=.10 * s, neck=(-5 * on, 10 * s, 0), head=(3 * on, 16 * s, 7 * s))
    _clip(rig, "joy", 3.6, pose)
    fox._mouth_clip(rig, "joy_mouth", 3.6, lambda t: (lambda k: dict(jaw=9 * k, corner=(.004 * k, .001 * k, .006 * k)))(bump(t, .4, .8, 2.8, 3.3)),
                    lambda t: .32 * bump(t, .6, .9, 2.7, 3.1))


def _peek(rig):
    """Reckt sich nach vorn und nach oben, um besser zu sehen, und legt den Kopf schief."""
    def pose(t):
        on, a, b = bump(t, 0, .8, 2.6, 3.3), bump(t, .8, 1.2, 1.6, 2.0), bump(t, 1.8, 2.1, 2.5, 3.0)
        return hold(rig, "stand", up=.10 * on, out=.14 * on, neck=(3 * on, 0, 0), head=(-3 * on, 17 * a - 15 * b, 6 * a - 6 * b))
    _clip(rig, "peek", 3.4, pose)


TASTE = (.255, .26, 6., 4., 0.)


def _sniff(rig):
    """Zuengelt am Boden: Schlangen riechen mit der Zunge."""
    def pose(t):
        u = bump(t, 0, .8, 3.0, 3.8)
        w = np.sin(TAU * .5 * (t - .8)) * u
        return hold(rig, mix("stand", TASTE, u), side=.07 * w, neck=(0, 0, 8 * w), head=(0, 0, 9 * w))
    _clip(rig, "sniff", 3.8, pose)
    fox._mouth_clip(rig, "sniff_mouth", 3.8, lambda t: _flick(t - 1.0) if t < 2.1 else _flick(t - 2.1))


def _startle(rig):
    """Zuckt nur ein Stueck zurueck und schaut gross."""
    _clip(rig, "startle", 1.3, lambda t: (lambda k: hold(rig, "stand", up=.06 * k, out=-.16 * k, head=(-5 * k, 0, 0)))(bump(t, 0, .14, .5, 1.3)))


def _stretch(rig):
    """Nach dem Schlafen: ganz lang nach oben, dann schuettelt sie sich wach."""
    def pose(t):
        k, s = bump(t, .1, 1.1, 1.8, 2.6), np.sin(TAU * 3 * t) * bump(t, 1.7, 1.9, 2.1, 2.5)
        return hold(rig, "stand", up=.20 * k, out=-.03 * k, neck=(-8 * k, 0, 0), head=(-6 * k, 4 * s, 8 * s))
    _clip(rig, "stretch", 2.7, pose)


def _bask(rig):
    """Sonnenbad: eingekringelt, Kopf tief, wiegt sich genuesslich, die Augen halb zu."""
    def pose(t):
        u = bump(t, 0, 1.0, 4.0, 5.0)
        w = np.sin(TAU * t / 2.5) * u
        return hold(rig, mix("sit", (.50, .10, -1., 0., 1.), u), side=.04 * w, head=(0, 9 * w, 5 * w))
    _clip(rig, "bask", 5., pose, eyes=lambda t: 1. * bump(t, .2, 1.0, 4.0, 4.8))


# --- Mund -------------------------------------------------------------------------------------------------------------
def _flick(t):
    """Einmal zuengeln, 0,9 Sekunden: Die Zunge schnellt heraus, wippt zweimal und verschwindet."""
    k = bump(t, 0, .12, .62, .80)
    wave = np.sin(TAU * 3.6 * t) * bump(t, .08, .18, .55, .70)
    return dict(jaw=4.5 * k, out=4.2 * k, rise=.003, lift=2 * k + 3 * wave, curl=(4 * wave, 12 * wave, 18 * wave))


def _lick(rig):
    fox._mouth_clip(rig, "lick", .95, _flick)
    fox._mouth_clip(rig, "pant", 2.2, lambda t: _flick(t) if t < 1.05 else _flick(t - 1.05))


def _yawn(rig):
    def keys(t):
        k, smack = bump(t, .15, 1.1, 1.6, 2.2), bump(t, 2.3, 2.45, 2.5, 2.7)
        return dict(jaw=33 * k + 6 * smack, corner=(-.004 * k, .004 * k, 0), nod=(-12 * k, 0, 0))
    fox._mouth_clip(rig, "yawn", 2.9, keys, lambda t: bump(t, .3, .9, 1.7, 2.3))


def _glance(rig, name, side):
    c = fox._Clip(rig, name)
    for f in range(0, 37):
        k = bump(f / FPS, 0, .10, .75, .95)
        for s in "LR":
            c.rot(f"eye_{s}", f, z=side * 13 * k, x=-4 * k)


MOODS = {
    "happy": dict(lids=dict(k=0., lower=.28), mouth=dict(jaw=5, corner=(.004, .002, .008), nod=(-3, 0, 0))),
    "curious": dict(lids=dict(k=0.), mouth=dict(corner=(-.003, 0, .001), nod=(-4, 0, 0)), gaze=-3),
    "sad": dict(lids=dict(k=.08, lower=.10, tilt=22), mouth=dict(corner=(.001, 0, -.006), nod=(3, 0, 0)), gaze=-5),
    "tired": dict(lids=dict(k=.46, lower=.12, tilt=9), mouth=dict(corner=(-.002, 0, -.002), nod=(6, 0, 0)), gaze=5),
    "startled": dict(lids=dict(k=0.), mouth=dict(jaw=8, corner=(-.010, -.004, -.003), nod=(-2, 0, 0))),
    "offended": dict(lids=dict(k=.36, lower=.12, tilt=-11), mouth=dict(corner=(-.002, 0, -.004), nod=(-6, 0, 0))),
}


def _mood(rig, name, lids, mouth, gaze=0.):
    c = fox._Clip(rig, f"mood_{name}")
    p = Pose(rig)
    postures.close_eyes(p, **lids)
    fox._mouth(p, **mouth)
    for s in "LR":
        p.turn(f"eye_{s}", x=gaze)
    for f in (0, 1):
        c.pose(p, f, fox.MOUTH_BONES + fox.LIDS + ["eye_L", "eye_R"])


def build(rig):
    bpy.context.scene.render.fps = FPS
    go = lambda *a, **k: (lambda r: _between(r, *a, **k))
    makers = [
        _idle, _sit, _sleep, _walk, _run,
        go("walk_start", "stand", "walk", .8), go("walk_stop", "walk", "stand", .9),
        go("run_start", "walk", "run", .6), go("run_stop", "run", "walk", .6),
        go("sit_down", "stand", "sit", 2.2), go("stand_up", "sit", "stand", 1.8),
        go("lie_down", "sit", "sleep", 1.8, eyes=(.4, .95)), go("wake_up", "sleep", "sit", 1.6, eyes=(.5, .1)),
        *[lambda r, a=side * a: _turn(r, a) for a in TURNS for side in (1, -1)],
        _bowl, _joy, _peek, _sniff, _startle, _stretch, _bask, _lick, _yawn, fox._blink,
        lambda r: _glance(r, "glance_L", 1), lambda r: _glance(r, "glance_R", -1),
        *[lambda r, n=n: _mood(r, n, **MOODS[n]) for n in MOODS],
    ]
    for make in makers:
        make(rig)
        rig.animation_data.action = None
        for b in rig.pose.bones:
            b.rotation_quaternion, b.location, b.scale = (1, 0, 0, 0), (0, 0, 0), (1, 1, 1)
    return len(bpy.data.actions)
