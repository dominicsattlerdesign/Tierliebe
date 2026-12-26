"""Bewegungen des Fischs. Namen der Haltungen wie bei den anderen Tieren, damit IdleLife und MoodLayer passen:
stand = schweben, walk = sanft schwimmen, run = schnell schwimmen, sit = ruhig stehen, sleep = ruhen.

Alles geschieht auf der Stelle; vorwaerts, hoch und runter bewegt ihn das Spiel (PetSwimmer).
"""
import bpy
import numpy as np
from . import animations as fox, postures
from .posing import Pose, rot
from .sdf import smoothstep

FPS, TAU = fox.FPS, fox.TAU
bump = fox._bump
SIDES = (("L", 1), ("R", -1))
BODY = ["body", "head", "tail_01", "tail_02", "fin_01", "fin_02", "fin_03", "dorsal", "anal"] + \
       [f"{b}_{s}" for b in ("pec_01", "pec_02", "pelvic_01", "pelvic_02") for s in "LR"]
WALK_SECONDS, RUN_SECONDS = 1.2, .5
TURNS = {45: .6, 90: .9, 180: 1.3}
RISE_SECONDS, JOY_SECONDS, INSPECT_SECONDS, BUBBLE_SECONDS, BITE_SECONDS = 1.6, 2.6, 2.8, 2.6, .9


def swing(p, bone, x=0., y=0., z=0.):
    """Drehung um die Weltachsen, obendrauf auf die bisherige."""
    r = p.rest[bone][:3, :3]
    p.local[bone] = p.local.get(bone, np.eye(3)) @ (r.T @ rot(x, y, z) @ r)


def pecs(p, sweep=0., flap=0., lag=0., twist=0., only=None):
    """sweep: + legt die Brustflossen nach hinten an, - stellt sie nach vorn; flap: + hebt; lag: Spitze zusaetzlich."""
    for s, side in SIDES:
        if only in (None, s):
            swing(p, f"pec_01_{s}", x=twist, y=-side * flap, z=side * sweep)
            swing(p, f"pec_02_{s}", y=-side * lag, z=side * .5 * sweep)


def swim(rig, ph, beat, fold=0., scull=0., scull_ph=0.):
    """Welle von Kopf bis Schwanzspitze; ph im Bogenmass, beat = Staerke, fold = Brustflossen anlegen."""
    p = Pose(rig)
    w = lambda lag, k: beat * k * np.sin(ph - lag)
    p.shift["body"] = np.array([.010 * beat * np.sin(ph + .4), 0, 0])
    swing(p, "body", z=w(-.4, 2.6), y=w(.3, 2.2))
    swing(p, "head", z=w(-.9, 3.4))
    for bone, lag, k in (("tail_01", .55, 8), ("tail_02", 1.25, 12), ("fin_01", 1.95, 13), ("fin_02", 2.75, 15), ("fin_03", 3.6, 17)):
        swing(p, bone, z=w(lag, k))
    swing(p, "dorsal", y=w(1.4, 6.), x=5 * fold)
    swing(p, "anal", y=w(1.8, 7.))
    a = scull * np.sin(scull_ph)
    pecs(p, sweep=26 * fold + 11 * scull * np.sin(scull_ph + 1.2), flap=15 * a + 6 * fold, lag=13 * scull * np.sin(scull_ph - 1.1), twist=8 * scull * np.cos(scull_ph))
    for s, side in SIDES:
        k = w(1.2 + .3 * side, 5.) + 3 * scull * np.sin(scull_ph * 1. + side)
        swing(p, f"pelvic_01_{s}", x=9 * fold + .5 * k, y=side * k)
        swing(p, f"pelvic_02_{s}", x=6 * fold, y=side * 1.2 * w(2.0 + .3 * side, 6.))
    return p


def _clip(rig, name, seconds, pose, eyes=None, breath=None, step=1):
    c = fox._Clip(rig, name)
    n = round(seconds * FPS)
    for f in range(0, n + 1, step):
        t = f / FPS
        p = pose(t)
        p.shift.setdefault("body", np.zeros(3))
        k = breath(t) if breath else 0.
        scales = {"ribcage": (1 + .05 * k, 1 + .02 * k, 1 + .05 * k)}
        if eyes:
            scales |= postures.close_eyes(p, eyes(t))
        c.pose(p, f, BODY + (fox.LIDS if eyes else []), scales)


def _breath(seconds, count):
    return lambda t: .5 - .5 * np.cos(TAU * count * t / seconds)


def _hover(rig, name, seconds, beats, sculls, beat, scull, bob, fold=0., pitch=0., low=0.):
    def pose(t):
        u = t / seconds
        p = swim(rig, TAU * beats * u, beat, fold, scull, TAU * sculls * u)
        p.shift["body"] += [.012 * np.sin(TAU * u), .010 * np.sin(TAU * u + 1), bob * np.sin(TAU * 2 * u) - low]
        swing(p, "body", x=pitch + 1.6 * np.sin(TAU * 2 * u + .9))
        return p
    return pose


def _idle(rig):
    pose = _hover(rig, "idle", 6., 5, 6, .55, 1., .016)
    def look(t):
        p = pose(t)
        swing(p, "head", z=7 * np.exp(-((t - 1.8) / .55) ** 2) - 6 * np.exp(-((t - 4.3) / .55) ** 2))
        return p
    _clip(rig, "idle-loop", 6., look, breath=_breath(6., 4), step=2)


def _sit(rig):
    _clip(rig, "sit-loop", 6., _hover(rig, "sit", 6., 3, 4, .36, .75, .011, pitch=2, low=.02), breath=_breath(6., 3), step=2)


SLEEP = dict(beat=.16, scull=.22, bob=.006, fold=.75, pitch=7, low=.05)


def _sleep(rig):
    _clip(rig, "sleep-loop", 8., _hover(rig, "sleep", 8., 2, 2, **SLEEP), eyes=lambda t: 1., breath=lambda t: 1.3 * _breath(8., 2)(t), step=2)


def _swim(rig):
    _clip(rig, "walk-loop", WALK_SECONDS, lambda t: swim(rig, TAU * t / WALK_SECONDS, 1., .30, .55, TAU * t / WALK_SECONDS))


def _fast(rig):
    _clip(rig, "run-loop", RUN_SECONDS, lambda t: swim(rig, TAU * t / RUN_SECONDS, 1.75, 1.0))


# Kennwerte der Haltungen: Schlaege je Sekunde, Staerke, anlegen, rudern, neigen, absinken
LOOKS = {"stand": (.83, .55, 0., 1., 0., 0.), "walk": (1 / WALK_SECONDS, 1., .30, .55, 0., 0.), "run": (1 / RUN_SECONDS, 1.75, 1., 0., 0., 0.),
         "sit": (.5, .36, 0., .75, 2., .02), "sleep": (.25, SLEEP["beat"], SLEEP["fold"], SLEEP["scull"], SLEEP["pitch"], SLEEP["low"])}


def _between(rig, name, a, b, seconds, kick=0., eyes=None):
    """Uebergang; kick = kraeftiger Schlag beim Anschwimmen (+) oder Bremsen mit gespreizten Brustflossen (-)."""
    la, lb = np.array(LOOKS[a]), np.array(LOOKS[b])
    def pose(t):
        u = t / seconds
        rate, beat, fold, scull, pitch, low = la + (lb - la) * float(smoothstep(0, 1, u))
        mid = float(np.sin(np.pi * u) ** 2)
        ph = TAU * (la[0] * t + (lb[0] - la[0]) * t * u / 2)
        p = swim(rig, ph, beat + max(kick, 0) * mid, fold, scull, ph)
        if kick < 0:
            pecs(p, sweep=48 * kick * mid, flap=-10 * kick * mid)
        p.shift["body"] += [0, 0, -low]
        swing(p, "body", x=pitch + 5 * kick * mid)
        return p
    lids = (lambda t: float(smoothstep(*eyes, t / seconds)) if eyes[0] < eyes[1] else 1 - float(smoothstep(eyes[1], eyes[0], t / seconds))) if eyes else None
    _clip(rig, name, seconds, pose, lids)


def _turn(rig, angle):
    """Wendet: Der Koerper biegt sich zum C, dann schnellt der Schwanz zurueck. angle > 0 = nach links."""
    seconds, k = TURNS[abs(angle)], np.sign(angle) * (.45 + .55 * abs(angle) / 180)
    def pose(t):
        u = t / seconds
        c = np.sin(np.pi * np.clip(u / .75, 0, 1)) ** 1.3 - .45 * np.sin(np.pi * np.clip((u - .55) / .45, 0, 1))
        p = swim(rig, TAU * .8 * t, .45, .1, .4, TAU * t)
        swing(p, "body", y=k * 12 * np.sin(np.pi * u) ** 2)                 # legt sich in die Kurve
        swing(p, "head", z=k * 20 * c)
        for i, (bone, deg) in enumerate((("tail_01", 24), ("tail_02", 28), ("fin_01", 20), ("fin_02", 18), ("fin_03", 16))):
            late = np.clip(u - .05 * i, 0, 1)
            cc = np.sin(np.pi * np.clip(late / .75, 0, 1)) ** 1.3 - .7 * np.sin(np.pi * np.clip((late - .55) / .45, 0, 1)) * (1 - u) * 2
            swing(p, bone, z=-k * deg * cc)
        out = np.sin(np.pi * u) ** 2
        pecs(p, sweep=-22 * out, flap=14 * out, only="L" if k < 0 else "R")
        pecs(p, sweep=20 * out, only="L" if k > 0 else "R")
        return p
    _clip(rig, f"turn_{'left' if angle > 0 else 'right'}_{abs(angle)}", seconds, pose)


def _lift(rig, name, up):
    """Auf- oder abwaerts: Nase geneigt, kraeftige Schlaege der Brustflossen."""
    def pose(t):
        on = bump(t, 0, .35, RISE_SECONDS - .45, RISE_SECONDS)
        p = swim(rig, TAU * 1.6 * t, .5 + .5 * on, .1, 1 - on, TAU * t)
        stroke = np.sin(TAU * 2.5 * t)
        pecs(p, sweep=-14 * on, flap=on * (27 * stroke + (6 if up else 24)), lag=on * 24 * np.sin(TAU * 2.5 * t - 1.1))
        swing(p, "body", x=(-24 if up else 26) * on)
        return p
    _clip(rig, name, RISE_SECONDS, pose)


def _bite(rig):
    def pose(t):
        p = swim(rig, TAU * 1.5 * t, .6, .1, .7, TAU * 1.5 * t)
        go = bump(t, .02, .26, .32, .75)
        p.shift["body"] += [0, -.085 * go, .012 * go]
        swing(p, "body", x=-9 * go + 4 * bump(t, .3, .42, .45, .7))
        pecs(p, sweep=30 * go)
        return p
    _clip(rig, "eat_bite", BITE_SECONDS, pose)
    def keys(t):
        wide = bump(t, .02, .22, .27, .38)
        k = bump(t, .42, .50, .76, .88)
        return dict(jaw=24 * wide + 7 * k * (.5 - .5 * np.cos(TAU * 5.5 * t)), corner=(-.010 * wide, -.006 * wide, 0))
    fox._mouth_clip(rig, "eat_bite_mouth", BITE_SECONDS, keys, lambda t: .3 * bump(t, .42, .52, .74, .88))


def _inspect(rig):
    """Neugierig: naeher heran, Kopf schief, zurueck, andere Seite."""
    def pose(t):
        a, b = bump(t, .1, .6, 1.0, 1.4), bump(t, 1.3, 1.75, 2.15, 2.7)
        p = swim(rig, TAU * 1.0 * t, .6, 0, 1., TAU * 1.4 * t)
        p.shift["body"] += [0, -.10 * a - .07 * b, .015 * (a + b)]
        swing(p, "body", y=17 * a - 15 * b, x=-6 * (a + b), z=5 * a - 6 * b)
        swing(p, "head", z=7 * a - 8 * b)
        swing(p, "dorsal", x=-12 * (a + b))
        return p
    _clip(rig, "inspect", INSPECT_SECONDS, pose)


def _bubbles(rig):
    def pose(t):
        on = bump(t, 0, .4, 2.1, BUBBLE_SECONDS)
        p = swim(rig, TAU * .8 * t, .45, 0, .9, TAU * t)
        swing(p, "body", x=-15 * on)
        return p
    _clip(rig, "bubbles", BUBBLE_SECONDS, pose)
    def keys(t):
        o = sum(bump(t, a, a + .12, a + .18, a + .32) for a in (.42, .82, 1.22, 1.62))
        return dict(jaw=13 * o, corner=(-.017 * o, -.012 * o, 0))
    fox._mouth_clip(rig, "bubbles_mouth", BUBBLE_SECONDS, keys)


def _joy(rig):
    """Freudensalto: Schwung holen, Looping, ausschwingen mit wedelndem Schwanz."""
    def pose(t):
        u = float(smoothstep(.45, 1.65, t))
        wag = bump(t, 1.5, 1.8, 2.2, JOY_SECONDS)
        p = swim(rig, TAU * 2.2 * t, .6 + 1.0 * bump(t, .1, .45, 1.5, 1.8) + .9 * wag, .5 * bump(t, .3, .5, 1.4, 1.7), .8, TAU * 2 * t)
        crouch = bump(t, .0, .30, .40, .62)
        a = TAU * u
        p.shift["body"] += [0, -.16 * np.sin(a), .16 * (1 - np.cos(a)) - .05 * crouch]
        swing(p, "body", x=10 * crouch)
        r = p.rest["body"][:3, :3]
        p.local["body"] = (r.T @ rot(x=-360 * u) @ r) @ p.local["body"]
        pecs(p, flap=22 * wag * np.sin(TAU * 3 * t))
        return p
    _clip(rig, "joy", JOY_SECONDS, pose)
    fox._mouth_clip(rig, "joy_mouth", JOY_SECONDS, lambda t: (lambda k: dict(jaw=14 * k, corner=(.004 * k, .001 * k, .007 * k)))(bump(t, .3, .6, 2.1, 2.5)),
                    lambda t: .30 * bump(t, .5, .7, 2.0, 2.4))


def _startle(rig):
    def pose(t):
        k = bump(t, 0, .10, .35, 1.0)
        p = swim(rig, TAU * 2 * t, .6 + .8 * bump(t, .1, .2, .5, 1.0), 0, 1 - k, TAU * t)
        p.shift["body"] += [0, .13 * k, .02 * k]
        pecs(p, sweep=-46 * k, flap=16 * k)
        swing(p, "dorsal", x=-20 * k)
        swing(p, "body", x=-7 * k)
        return p
    _clip(rig, "startle", 1.1, pose)


def _stretch(rig):
    """Nach dem Ruhen: alle Flossen weit spreizen, zittern, loslassen."""
    def pose(t):
        k = bump(t, .1, .8, 1.5, 2.1)
        shake = np.sin(TAU * 8 * t) * bump(t, .7, .9, 1.3, 1.5)
        p = swim(rig, TAU * .7 * t, .5, 0, 1 - .8 * k, TAU * t)
        pecs(p, sweep=-30 * k, flap=20 * k + 4 * shake, lag=12 * k)
        swing(p, "dorsal", x=-18 * k, y=3 * shake)
        swing(p, "body", x=-10 * k)
        for bone in ("tail_02", "fin_01", "fin_02"):
            swing(p, bone, x=-7 * k, z=3 * shake)
        return p
    _clip(rig, "stretch", 2.2, pose)


def _yawn(rig):
    def keys(t):
        k, smack = bump(t, .15, 1.0, 1.5, 2.0), bump(t, 2.15, 2.27, 2.30, 2.45)
        return dict(jaw=26 * k + 5 * smack, corner=(-.007 * k, .004 * k, 0), nod=(-9 * k, 0, 0))
    fox._mouth_clip(rig, "yawn", 2.7, keys, lambda t: bump(t, .3, .9, 1.6, 2.1))


def _smack(rig):
    fox._mouth_clip(rig, "lick", 1.2, lambda t: (lambda a: dict(jaw=9 * a, corner=(-.008 * a, -.004 * a, .002 * a)))(bump(t, .05, .2, .25, .42) + bump(t, .5, .64, .7, .9)))


def _glance(rig, name, side):
    """Nur die Augen schauen kurz zur Seite."""
    c = fox._Clip(rig, name)
    for f in range(0, 37):
        k = bump(f / FPS, 0, .10, .75, .95)
        for s in "LR":
            c.rot(f"eye_{s}", f, z=side * 13 * k, x=-4 * k)


def _gills(rig):
    c = fox._Clip(rig, "gills")
    for f in range(0, 46):
        k = np.sin(np.pi * f / 15) ** 2
        for s, side in SIDES:
            p = Pose(rig)
            p.shift[f"gill_{s}"] = np.array([side * .012 * k, .004 * k, 0])
            c.pose(p, f, [f"gill_{s}"])


MOODS = {
    "happy": dict(lids=dict(k=0., lower=.28), mouth=dict(jaw=8, corner=(.003, .002, .007), nod=(-4, 0, 0))),
    "curious": dict(lids=dict(k=0.), mouth=dict(jaw=3, corner=(-.004, 0, 0), nod=(-4, 0, 0)), gaze=-3),
    "sad": dict(lids=dict(k=.28, lower=0., tilt=13), mouth=dict(corner=(.001, 0, -.006), nod=(10, 0, 0)), gaze=-7),
    "tired": dict(lids=dict(k=.46, lower=.12, tilt=9), mouth=dict(corner=(-.002, 0, -.002), nod=(8, 0, 0)), gaze=5),
    "startled": dict(lids=dict(k=0.), mouth=dict(jaw=10, corner=(-.012, -.004, -.003), nod=(-2, 0, 0))),
    "offended": dict(lids=dict(k=.36, lower=.12, tilt=-11), mouth=dict(corner=(-.002, 0, -.004), nod=(-7, 0, 0))),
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
        _idle, _sit, _sleep, _swim, _fast,
        go("walk_start", "stand", "walk", .6, .5), go("walk_stop", "walk", "stand", .7, -.7),
        go("run_start", "walk", "run", .5, .6), go("run_stop", "run", "walk", .6, -.6),
        go("sit_down", "stand", "sit", .8), go("stand_up", "sit", "stand", .7),
        go("lie_down", "sit", "sleep", 1.8, eyes=(.4, .95)), go("wake_up", "sleep", "sit", 1.5, eyes=(.5, .1)),
        *[lambda r, a=side * a: _turn(r, a) for a in TURNS for side in (1, -1)],
        lambda r: _lift(r, "rise", True), lambda r: _lift(r, "dive", False),
        _bite, _inspect, _bubbles, _joy, _startle, _stretch, _yawn, _smack, fox._blink, _gills,
        lambda r: _glance(r, "glance_L", 1), lambda r: _glance(r, "glance_R", -1),
        *[lambda r, n=n: _mood(r, n, **MOODS[n]) for n in MOODS],
    ]
    for make in makers:
        make(rig)
        rig.animation_data.action = None
        for b in rig.pose.bones:
            b.rotation_quaternion, b.location, b.scale = (1, 0, 0, 0), (0, 0, 0), (1, 1, 1)
    return len(makers)
