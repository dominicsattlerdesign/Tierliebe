"""Bewegungen des Vogels. Namen wie bei den anderen Tieren, damit IdleLife und MoodLayer passen.

Dazu kommt das Fliegen: take_off -> fly-loop -> land. Alles geschieht auf der Stelle; vorwaerts und hoch bewegt ihn
das Spiel (PetFlyer). Regel: Blinzeln, Schnabel und nod gehoeren den Gesten, die Haltungen lassen sie in Ruhe.
"""
import bpy
import numpy as np
from . import animations as fox, beak, plumage, postures
from .posing import Pose, rot
from .sdf import smoothstep

FPS, TAU = fox.FPS, fox.TAU
bump = fox._bump
SIDES = (("L", 1), ("R", -1))
WALK_SECONDS, WALK_STANCE, WALK_REACH, WALK_LIFT = .64, .60, .058, .040
WALK_SPEED = 2 * WALK_REACH / (WALK_STANCE * WALK_SECONDS)
TURNS = {45: (1, .5), 90: (2, .85), 180: (4, 1.5)}
FLAP_SECONDS = .34
RAYS = [f"{b}_{i}_{s}" for b in ("ray", "raytip") for i in range(1, plumage.RAYS + 1) for s in "LR"]
SHIFTED = [f"ray_{i}_{s}" for i in range(1, plumage.RAYS + 1) for s in "LR"]
WINGS = [f"wing_{s}" for s in "LR"] + RAYS
LEGS = [f"{b}_{s}" for b in ("hind_upper_leg", "hind_lower_leg", "hind_paw") for s in "LR"]
BODY = ["hips", "chest", "neck", "head", "crest", "tail_01", "tail_02", "tail_side_L", "tail_side_R"] + LEGS + WINGS
BEAK = ["nod", "jaw", "tongue_01", "tongue_02"]


def _quat_slerp(d, k):
    from mathutils import Matrix, Quaternion
    return np.array(Quaternion().slerp(Matrix(d).to_quaternion(), float(k)).to_matrix())


def _open_table():
    out = {}
    for i in range(plumage.RAYS):
        (a, fa), (b, fb) = plumage.folded(float(i)), plumage.spread(float(i))
        out[i] = (fb @ fa.T, b - a)
    return out


OPEN = _open_table()


def swing(p, bone, x=0., y=0., z=0.):
    """Drehung um die Weltachsen, obendrauf auf die bisherige."""
    r = p.rest[bone][:3, :3]
    p.local[bone] = p.local.get(bone, np.eye(3)) @ (r.T @ rot(x, y, z) @ r)


def wings(p, k=0., flap=0., bend=0., sweep=0., lift=0., only=None):
    """k: 0 angelegt, 1 ausgebreitet; flap: + hebt den Fluegel (Grad); bend: Spitzen biegen sich nach oben;
    sweep: + nach vorn; lift: angelegten Fluegel vom Koerper abspreizen."""
    mirror = np.diag([-1., 1, 1])
    for s, side in SIDES:
        if only not in (None, s):
            continue
        swing(p, f"wing_{s}", y=-side * (flap * k + lift), z=-side * sweep * k)
        for i in range(plumage.RAYS):
            kk = float(smoothstep(0, 1, np.clip(k * 1.25 - .0625 * i, 0, 1)))
            d, move = OPEN[i]
            turn = _quat_slerp(d, kk)
            if side < 0:
                turn, move = mirror @ turn @ mirror, move * [-1, 1, 1]
            bone, tip = f"ray_{i + 1}_{s}", f"raytip_{i + 1}_{s}"
            r = p.rest[bone][:3, :3]
            p.local[bone] = r.T @ turn @ r
            p.shift[bone] = move * kk
            # Spitze: um die Querachse der Feder biegen
            across = plumage.folded(float(i))[1][:, 2] * ([1, 1, 1] if side > 0 else [-1, 1, 1])
            from mathutils import Matrix, Vector
            r = p.rest[tip][:3, :3]
            angle = np.radians(bend) * kk * (1 if side > 0 else -1)
            p.local[tip] = r.T @ np.array(Matrix.Rotation(angle, 3, Vector(across))) @ r


def stand(p, down=0., lean=0., roll=0., sway=0., feet=None, spread_feet=0.):
    """Rumpf absenken und neigen (lean + = Brust nach unten); die Fuesse bleiben stehen."""
    p.shift["hips"] = np.array([sway, 0, -down])
    swing(p, "hips", x=lean, y=roll)
    for s, side in SIDES:
        at, pitch, yaw = beak.ANKLE * [side, 1, 1], 0., 0.
        if feet:
            at, pitch, yaw = feet(s, side, at)
        p.leg("hind", s, at, 1, paw=pitch, yaw=yaw)


def head_level(p, share=1., **more):
    """Der Kopf bleibt ruhig, auch wenn der Rumpf wippt: das typische Vogelnicken."""
    d = p.world("neck")[0]
    inv = _quat_slerp(d.T, share)
    r = p.rest["head"][:3, :3]
    p.local["head"] = r.T @ inv @ rot(**more) @ r


def tail(p, lift=0., fan=0., wag=0., curl=0.):
    swing(p, "tail_01", x=-lift, z=wag)
    swing(p, "tail_02", x=-curl, z=.6 * wag)
    for s, side in SIDES:
        swing(p, f"tail_side_{s}", z=-side * fan, x=-.3 * curl)


def _clip(rig, name, seconds, pose, eyes=None, puff=None, step=1):
    c = fox._Clip(rig, name)
    n = round(seconds * FPS)
    for f in range(0, n + 1, step):
        t = f / FPS
        p = pose(t)
        p.shift.setdefault("hips", np.zeros(3))
        for b in SHIFTED:
            p.shift.setdefault(b, np.zeros(3))
        k = puff(t) if puff else 0.
        scales = {"ribcage": (1 + .055 * k, 1 + .02 * k, 1 + .055 * k)}
        if eyes:
            scales |= postures.close_eyes(p, eyes(t))
        c.pose(p, f, BODY + (fox.LIDS if eyes else []), scales)


def beak_clip(rig, name, seconds, keys, eyes=None):
    """Schnabel- und Kopfgeste. keys(t) -> dict(jaw, tongue, nod)."""
    c = fox._Clip(rig, name)
    for f in range(round(seconds * FPS) + 1):
        t, p = f / FPS, Pose(rig)
        _beak(p, **keys(t))
        c.pose(p, f, BEAK + (fox.LIDS if eyes else []), postures.close_eyes(p, eyes(t)) if eyes else None)


def _beak(p, jaw=0., tongue=0., nod=(0., 0., 0.)):
    p.turn("nod", *nod)
    p.turn("jaw", x=jaw)
    p.turn("tongue_01", x=-.55 * jaw * tongue - 10 * tongue)
    p.turn("tongue_02", x=-12 * tongue)


def _breath(seconds, count):
    return lambda t: .5 - .5 * np.cos(TAU * count * t / seconds)


# --- Haltungen ------------------------------------------------------------------------------------------------------
LOOKS = {"stand": dict(down=0., lean=0., puff=0., head=0., tail=0.), "sit": dict(down=.050, lean=-7., puff=.55, head=6., tail=-5.),
         "sleep": dict(down=.064, lean=-3., puff=1.5, head=21., tail=-7.)}


def _mix(a, b, u):
    return {k: a[k] + (b[k] - a[k]) * u for k in a}


def _hold(rig, look, breath=0., head=(0., 0., 0.), roll=0., sway=0., wag=0., crest=0.):
    p = Pose(rig)
    stand(p, down=look["down"], lean=look["lean"] - .8 * breath, roll=roll, sway=sway)
    swing(p, "neck", x=.35 * look["head"] + .8 * breath, z=.35 * head[2])
    head_level(p, .75, x=.65 * look["head"] + head[0], y=head[1], z=.65 * head[2])
    tail(p, lift=look["tail"] + 1.5 * breath, wag=wag)
    wings(p, lift=2.5 * breath + 3 * look["puff"])
    swing(p, "crest", x=-crest)
    return p


def _dart(t, *looks):
    """Voegel drehen den Kopf ruckartig: (Zeit, Wert)-Paare mit schnellem Wechsel dazwischen."""
    out = np.array(looks[0][1], float)
    for (_, a), (when, b) in zip(looks[:-1], looks[1:]):
        out = out + (np.array(b, float) - a) * float(smoothstep(when - .09, when + .09, t))
    return out


def _idle(rig):
    breath = _breath(6., 4)
    def pose(t):
        h = _dart(t, (0, (0, 0, 0)), (1.3, (2, 9, 17)), (2.5, (-3, -4, -12)), (3.6, (0, 13, -6)), (4.7, (0, 0, 0)))
        return _hold(rig, LOOKS["stand"], breath(t), h, sway=.004 * np.sin(TAU * t / 6), roll=1.2 * np.sin(TAU * t / 6), wag=3 * np.sin(TAU * t / 3),
                     crest=10 * bump(t, 3.5, 3.7, 4.4, 4.8))
    _clip(rig, "idle-loop", 6., pose, puff=breath)


def _sit(rig):
    breath = _breath(6., 3)
    def pose(t):
        h = _dart(t, (0, (0, 0, 0)), (1.8, (0, -8, -14)), (3.4, (3, 7, 9)), (4.9, (0, 0, 0)))
        return _hold(rig, LOOKS["sit"], breath(t), h, wag=1.5 * np.sin(TAU * t / 3))
    _clip(rig, "sit-loop", 6., pose, puff=lambda t: LOOKS["sit"]["puff"] + breath(t))


def _sleep(rig):
    breath = _breath(8., 2)
    _clip(rig, "sleep-loop", 8., lambda t: _hold(rig, LOOKS["sleep"], breath(t), (0, 7, 12)), eyes=lambda t: 1.,
          puff=lambda t: LOOKS["sleep"]["puff"] + 1.2 * breath(t), step=2)


def _between(rig, name, a, b, seconds, eyes=None):
    la, lb = LOOKS[a], LOOKS[b]
    ease = lambda t: float(smoothstep(0, 1, t / seconds))
    def pose(t):
        u = ease(t)
        asleep = (a == "sleep") * (1 - u) + (b == "sleep") * u
        shuffle = np.sin(TAU * 2 * t / seconds) * np.sin(np.pi * t / seconds) ** 2
        return _hold(rig, _mix(la, lb, u), 0, (0, 7 * asleep, 12 * asleep), roll=3.5 * shuffle, wag=5 * shuffle)
    lids = (lambda t: float(smoothstep(min(eyes), max(eyes), t / seconds)) if eyes[0] < eyes[1] else 1 - float(smoothstep(min(eyes), max(eyes), t / seconds))) if eyes else None
    _clip(rig, name, seconds, pose, lids, puff=lambda t: la["puff"] + (lb["puff"] - la["puff"]) * ease(t))


# --- Laufen ---------------------------------------------------------------------------------------------------------
def _step(u, stance=WALK_STANCE):
    """(vor 1 .. zurueck -1, Hoehe) eines Fusses im Zyklus u."""
    u %= 1
    if u < stance:
        return 1 - 2 * u / stance, 0.
    s = (u - stance) / (1 - stance)
    return -1 + 2 * float(smoothstep(0, 1, s)), np.sin(np.pi * s)


def waddle(rig, u, amount=1.):
    p = Pose(rig)
    ph = TAU * u
    def feet(s, side, at):
        way, up = _step(u + (0 if side > 0 else .5))
        return at + np.array([-.012 * side * amount, -WALK_REACH * way * amount, WALK_LIFT * up * amount]), 18 * up * amount, 0.
    # Das Standbein traegt: Der Rumpf schaukelt darueber
    rock = np.sin(ph - .9)
    stand(p, down=.012 * amount + .005 * amount * np.cos(2 * ph), lean=5 * amount, roll=-6.5 * rock * amount, sway=.013 * rock * amount, feet=feet)
    swing(p, "hips", z=4 * np.sin(ph) * amount)
    bob = np.sin(2 * ph + .6)
    p.shift["neck"] = np.array([0, -.012 * bob * amount, 0])
    head_level(p, .9 * amount + .75 * (1 - amount), x=1.5 * bob * amount)
    tail(p, lift=3 * amount, wag=7 * np.sin(ph - 1.4) * amount)
    wings(p, lift=2.5 * amount + 1.5 * amount * np.cos(2 * ph))
    return p


def _walk(rig):
    def pose(t):
        p = waddle(rig, t / WALK_SECONDS)
        return p
    _walk_clip(rig, "walk-loop", WALK_SECONDS, pose)


def _walk_clip(rig, name, seconds, pose):
    c = fox._Clip(rig, name)
    for f in range(round(seconds * FPS) + 1):
        p = pose(f / FPS)
        for b in SHIFTED:
            p.shift.setdefault(b, np.zeros(3))
        c.pose(p, f, BODY, {"ribcage": (1, 1, 1)})


def _walk_ramp(rig, name, start):
    seconds = WALK_SECONDS * .75
    def pose(t):
        u = t / seconds
        k = float(smoothstep(0, 1, u if start else 1 - u))
        return waddle(rig, ((u - 1) if start else u) * .75 % 1, k)
    _walk_clip(rig, name, seconds, pose)


def _turn(rig, angle):
    """Trippelt auf der Stelle herum; die Fuesse stehen dabei fest und werden abwechselnd umgesetzt."""
    steps, seconds = TURNS[abs(angle)]
    def pose(t):
        u = t / seconds
        yaw = angle * float(smoothstep(0, 1, u))
        p = Pose(rig)
        def feet(s, side, at):
            first = 0. if (side > 0) == (angle > 0) else .5
            done, up = 0., 0.
            for i in range(steps):
                a = (i + first) / (steps + .5)
                k = np.clip((u - a) / (.5 / (steps + .5) + 1e-6), 0, 1)
                done += float(smoothstep(0, 1, k)) / steps
                up = max(up, np.sin(np.pi * k))
            left = angle * done - yaw
            return rot(z=left) @ at + np.array([0, 0, .030 * up]), 10 * up, left
        on = np.sin(np.pi * u)
        stand(p, down=.010 * on, roll=4 * np.sin(TAU * steps * u) * on, feet=feet)
        head_level(p, .75, z=.22 * angle ** 1 * on * .6 if abs(angle) < 180 else np.sign(angle) * 26 * on)
        tail(p, wag=-np.sign(angle) * 12 * on)
        wings(p, lift=(9 if abs(angle) > 90 else 4) * on)
        return p
    _clip(rig, f"turn_{'left' if angle > 0 else 'right'}_{abs(angle)}", seconds, pose)


# --- Fliegen --------------------------------------------------------------------------------------------------------
def fly(rig, ph, k=1., lean=30., tuck=1., power=1.):
    """ph: Fluegelschlag im Bogenmass; k: Fluegel offen; tuck: Beine angezogen."""
    p = Pose(rig)
    beat = np.sin(ph)
    def feet(s, side, at):
        hold = np.array([side * .080, .150, .165])
        return at + (hold - at) * tuck, 62 * tuck, 0.
    p.shift["hips"] = np.array([0, 0, .040 * tuck - .020 * k * power * np.cos(ph + .5)])
    swing(p, "hips", x=lean)
    for s, side in SIDES:
        # Die Fuesse haengen am Rumpf, deshalb gedreht wie er
        at, pitch, _ = feet(s, side, beak.ANKLE * [side, 1, 1])
        o = p.rest["hips"][:3, 3]
        at = at * (1 - tuck) + tuck * (o + p.shift["hips"] + rot(x=lean) @ (np.array([side * .080, .085, .125]) - o))
        p.leg("hind", s, at, 1, paw=pitch + lean * tuck)
    head_level(p, .92)
    wings(p, k, flap=power * (10 + 46 * beat), bend=-power * 26 * np.sin(ph - 1.15), sweep=power * 9 * np.cos(ph))
    tail(p, lift=.42 * lean * tuck, fan=9 * k + 2 * np.cos(ph), curl=3 * np.sin(ph - 1))
    swing(p, "crest", x=14 * k)
    return p


def _fly(rig):
    _clip(rig, "fly-loop", FLAP_SECONDS, lambda t: fly(rig, TAU * t / FLAP_SECONDS))


TAKE_OFF, LAND = .62, .70


def _take_off(rig):
    """Ducken, abstossen, erster kraeftiger Schlag; endet genau im Takt der Flugschleife."""
    def pose(t):
        crouch, go = bump(t, 0, .15, .19, .30), float(smoothstep(.17, .42, t))
        ph = TAU * (t - TAKE_OFF) / FLAP_SECONDS * (1.0 if t > .28 else .9)
        ph = TAU * (t - TAKE_OFF) / FLAP_SECONDS
        if go <= 0:
            return _hold(rig, dict(LOOKS["stand"], down=.055 * crouch, lean=16 * crouch), 0)
        p = fly(rig, ph, k=float(smoothstep(.14, .30, t)), lean=16 * crouch * (1 - go) + 30 * go, tuck=go, power=.65 + .35 * go)
        p.shift["hips"] = p.shift["hips"] * go + np.array([0, 0, -.055 * crouch])
        return p
    _clip(rig, "take_off", TAKE_OFF, pose)


def _land(rig):
    """Bremst mit weit gestellten Fluegeln und aufgefaechertem Schwanz, Fuesse voran, faltet die Fluegel."""
    def pose(t):
        flare, down = bump(t, 0, .16, .24, .42), float(smoothstep(.02, .26, t))
        shut = float(smoothstep(.34, .62, t))
        ph = TAU * t / FLAP_SECONDS
        touch = bump(t, .24, .34, .38, .62)
        if shut >= 1:
            return _hold(rig, LOOKS["stand"], 0)
        p = Pose(rig)
        lean = 30 * (1 - down) - 26 * flare + 8 * touch
        tuck = 1 - down
        for_feet = lambda s, side, at: (at, 0., 0.)
        p.shift["hips"] = np.array([0, 0, .040 * tuck - .045 * touch - .020 * (1 - shut) * (1 - down) * np.cos(ph + .5)])
        swing(p, "hips", x=lean)
        for s, side in SIDES:
            o = p.rest["hips"][:3, 3]
            held = o + p.shift["hips"] + rot(x=lean) @ (np.array([side * .080, .085, .125]) - o)
            at = beak.ANKLE * [side, 1, 1] + np.array([0, -.035 * flare, .012 * flare])
            p.leg("hind", s, at * (1 - tuck) + held * tuck, 1, paw=(62 + lean) * tuck - 24 * flare)
        head_level(p, .92 - .17 * shut)
        wings(p, 1 - shut, flap=10 + 46 * np.sin(ph) * (1 - .35 * down) + 14 * flare, bend=-26 * np.sin(ph - 1.15), sweep=9 * np.cos(ph) + 14 * flare)
        tail(p, lift=.42 * lean * tuck - 14 * flare, fan=(9 + 12 * flare) * (1 - shut) + 2 * np.cos(ph) * (1 - down))
        swing(p, "crest", x=14 * (1 - down))
        return p
    _clip(rig, "land", LAND, pose)


# --- Auftritte ------------------------------------------------------------------------------------------------------
def _flap(rig):
    """Bleibt stehen und schlaegt kraeftig mit den Fluegeln."""
    def pose(t):
        k = bump(t, .10, .45, 1.65, 2.1)
        ph = TAU * 2.9 * t
        p = Pose(rig)
        stand(p, down=.02 * bump(t, 0, .2, .25, .5) - .018 * k * (.5 + .5 * np.cos(ph)), lean=-9 * k)
        head_level(p, .85, x=-4 * k)
        wings(p, k, flap=16 + 38 * np.sin(ph), bend=-22 * np.sin(ph - 1.1), sweep=8 * np.cos(ph))
        tail(p, lift=-6 * k, fan=12 * k)
        swing(p, "crest", x=-16 * k)
        return p
    _clip(rig, "flap", 2.2, pose)
    beak_clip(rig, "flap_mouth", 2.2, lambda t: dict(jaw=13 * bump(t, .4, .6, 1.5, 1.8), tongue=.4))


def _preen(rig):
    """Putzt erst das Gefieder am linken Fluegel, schuettelt sich dann auf."""
    def pose(t):
        a, shake = bump(t, .15, .65, 2.35, 2.75), bump(t, 2.80, 2.95, 3.35, 3.6)
        comb = np.sin(TAU * 2.6 * t) * bump(t, .6, .8, 2.2, 2.4)
        s = np.sin(TAU * 9 * t) * shake
        p = Pose(rig)
        stand(p, down=.015 * a, lean=5 * a, roll=-5 * a + 4 * s)
        swing(p, "neck", x=14 * a, z=24 * a + 6 * s)
        head_level(p, .5, x=20 * a + 5 * comb, y=-20 * a, z=34 * a + 8 * s)
        wings(p, lift=24 * a, only="L")
        wings(p, lift=3 * a + 9 * shake + 5 * s, only="R")
        if shake > 0:
            swing(p, "wing_L", y=-9 * shake + 5 * s)
        tail(p, wag=-8 * a + 14 * s, fan=5 * shake)
        swing(p, "crest", x=-18 * shake)
        return p
    _clip(rig, "preen", 3.8, pose, eyes=lambda t: .55 * bump(t, .5, .9, 2.1, 2.5) + .8 * bump(t, 2.8, 2.95, 3.3, 3.5), puff=lambda t: 1.6 * bump(t, 2.7, 2.95, 3.3, 3.7))
    beak_clip(rig, "preen_mouth", 3.8, lambda t: dict(jaw=(5 + 5 * np.sin(TAU * 5.2 * t)) * bump(t, .6, .8, 2.2, 2.4)))


def _chirp_like(rig, name, seconds, notes, bow=8., rock=0.):
    """notes = [(Beginn, Dauer, wie weit auf)]"""
    env = lambda t: sum(k * bump(t, a, a + .3 * d, a + .6 * d, a + d) for a, d, k in notes)
    def pose(t):
        on, e = bump(t, 0, .25, seconds - .45, seconds), env(t)
        p = Pose(rig)
        stand(p, down=.012 * on - .010 * e, lean=-bow * on + 3 * e, roll=rock * np.sin(TAU * 1.6 * t) * on)
        swing(p, "neck", x=-4 * on)
        head_level(p, .6, x=-7 * on - 4 * e, y=(rock * 1.6 * np.sin(TAU * 1.6 * t + .6)) * on, z=6 * on * np.sin(TAU * .5 * t))
        wings(p, lift=5 * on + 11 * e)
        tail(p, lift=-5 * e, fan=4 * e, wag=4 * rock * .3 * np.sin(TAU * 1.6 * t) * on)
        swing(p, "crest", x=-20 * on)
        return p
    _clip(rig, name, seconds, pose, puff=lambda t: .5 * env(t))
    beak_clip(rig, f"{name}_mouth", seconds, lambda t: dict(jaw=24 * env(t), tongue=.8 * env(t)))


CHIRP_NOTES = [(.30, .20, .7), (.56, .20, .85), (.86, .36, 1.), (1.36, .18, .6)]
TALK_NOTES = [(.35, .30, .9), (.75, .24, .7), (1.15, .42, 1.), (1.80, .22, .6), (2.10, .30, .9)]


def _joy(rig):
    """Tanzt: wippt tief im Takt, hebt abwechselnd die Fuesse, am Ende die Fluegel hoch."""
    def pose(t):
        on, end = bump(t, 0, .25, 2.5, 2.9), bump(t, 1.75, 1.95, 2.45, 2.75)
        beat = TAU * 2.0 * t
        dip = (.5 - .5 * np.cos(beat)) * on
        p = Pose(rig)
        def feet(s, side, at):
            up = max(0., np.sin(beat / 2 + (0 if side > 0 else np.pi))) ** 1.5 * on * (1 - end)
            return at + np.array([0, -.01 * up, .034 * up]), 14 * up, 0.
        side = np.sin(beat / 2) * on
        stand(p, down=.045 * dip, lean=8 * dip - 6 * end, roll=8 * side, sway=.012 * side, feet=feet)
        head_level(p, .5, x=13 * dip - 7 * end, y=-14 * side)
        wings(p, k=.95 * end, flap=34 + 24 * np.sin(TAU * 4 * t), bend=-16 * np.sin(TAU * 4 * t - 1.1), lift=(9 + 13 * dip) * on * (1 - end))
        tail(p, wag=12 * side, fan=7 * on + 6 * end)
        swing(p, "crest", x=-24 * on)
        return p
    _clip(rig, "joy", 2.9, pose)
    beak_clip(rig, "joy_mouth", 2.9, lambda t: dict(jaw=17 * bump(t, .2, .4, 2.4, 2.7) * (.75 + .25 * np.sin(TAU * 2 * t)), tongue=.6 * bump(t, .2, .4, 2.4, 2.7)),
              lambda t: .28 * bump(t, .3, .6, 2.2, 2.6))


def _look_around(rig):
    """Dreht den Kopf in kurzen Rucken weit nach links und rechts."""
    def pose(t):
        h = _dart(t, (0, (0, 0, 0)), (.35, (0, 0, 32)), (.95, (-4, 16, 46)), (1.55, (0, 0, -20)), (2.05, (-3, -15, -44)), (2.75, (0, 0, 0)))
        return _hold(rig, LOOKS["stand"], 0, h, crest=14 * bump(t, .2, .5, 2.4, 2.9), wag=.10 * h[2])
    _clip(rig, "look_around", 3.0, pose)


def _watch(rig):
    """Beobachtet neugierig: reckt sich vor, Kopf ganz schief, zurueck, andere Seite."""
    def pose(t):
        a, b = bump(t, .10, .32, 1.35, 1.55), bump(t, 1.45, 1.67, 2.65, 3.0)
        p = Pose(rig)
        stand(p, down=.018 * (a + b), lean=17 * a + 13 * b, sway=.010 * (a - b))
        p.shift["neck"] = np.array([0, -.020 * (a + b), .006 * (a + b)])
        head_level(p, .8, x=-5 * (a + b), y=33 * a - 31 * b, z=7 * a - 8 * b)
        tail(p, lift=6 * (a + b), wag=5 * np.sin(TAU * 1.2 * t) * (a + b))
        wings(p, lift=3 * (a + b))
        swing(p, "crest", x=-26 * (a + b))
        return p
    c = fox._Clip(rig, "watch")
    for f in range(round(3.0 * FPS) + 1):
        p = pose(f / FPS)
        for b in SHIFTED:
            p.shift.setdefault(b, np.zeros(3))
        c.pose(p, f, BODY, {"ribcage": (1, 1, 1)})


def _bow(rig, k, dip=0., turn=0.):
    """Zum Napf hinunter: k = gebueckt, dip = Schnabel im Futter."""
    p = Pose(rig)
    stand(p, down=.030 * k + .010 * dip, lean=(37 + 3 * dip) * k)
    swing(p, "neck", x=2 * dip)
    r = p.rest["head"][:3, :3]
    p.local["head"] = r.T @ rot(x=(-3 + 7 * dip) * k, z=turn) @ r
    tail(p, lift=.45 * 40 * k)
    wings(p, lift=3 * k)
    return p


def _eat(rig):
    _clip(rig, "eat_start", .7, lambda t: _bow(rig, float(smoothstep(0, .65, t))))
    def bite(t):
        dip, up = bump(t, .05, .25, .38, .55), bump(t, .55, .85, 1.55, 1.8)
        return _bow(rig, 1 - .72 * up, dip, turn=5 * np.sin(TAU * 1.3 * t) * up)
    _clip(rig, "eat_bite", 1.8, bite)
    beak_clip(rig, "eat_bite_mouth", 1.8, lambda t: (lambda k: dict(jaw=20 * bump(t, .02, .20, .30, .42) + 8 * k * (.5 - .5 * np.cos(TAU * 5 * t)), tongue=.7 * k, nod=(2 * k * np.sin(TAU * 5 * t), 0, 0)))(bump(t, .75, .85, 1.45, 1.6)))
    _clip(rig, "eat_stop", .7, lambda t: _bow(rig, 1 - float(smoothstep(.05, .7, t))))


def _drink(rig):
    """Schnabel eintauchen, Kopf in den Nacken, schlucken."""
    _clip(rig, "drink_start", .7, lambda t: _bow(rig, float(smoothstep(0, .65, t))))
    def sip(t):
        dip, up = bump(t, .05, .28, .48, .62), bump(t, .60, 1.0, 1.55, 1.95)
        p = _bow(rig, 1 - .95 * up, dip)
        swing(p, "head", x=-24 * up)
        swing(p, "neck", x=-12 * up)
        return p
    _clip(rig, "drink_lap", 2.0, sip)
    beak_clip(rig, "drink_lap_mouth", 2.0, lambda t: dict(jaw=9 * bump(t, .05, .22, .45, .58) + 6 * (.5 - .5 * np.cos(TAU * 4.5 * t)) * bump(t, 1.0, 1.1, 1.5, 1.6), tongue=.8 * bump(t, .1, .25, .45, .55)),
              lambda t: .6 * bump(t, 1.0, 1.15, 1.45, 1.6))
    _clip(rig, "drink_stop", .7, lambda t: _bow(rig, 1 - float(smoothstep(.05, .7, t))))


def _nibble(rig):
    """Spielt mit etwas vor dem Schnabel: anstupsen, knabbern, daran ziehen."""
    def pose(t):
        a = bump(t, .10, .35, 2.7, 3.0)
        peck = bump(t, .35, .47, .52, .70) + bump(t, .80, .92, .97, 1.15)
        pull = bump(t, 1.4, 1.7, 2.3, 2.6)
        w = np.sin(TAU * 2.4 * t) * pull
        p = Pose(rig)
        stand(p, down=.010 * a, lean=8 * a + 10 * peck - 6 * pull, roll=4 * w)
        p.shift["neck"] = np.array([0, -.020 * peck + .008 * pull, 0])
        head_level(p, .85, x=-3 * a + 5 * peck, y=16 * w, z=9 * w)
        wings(p, lift=4 * a + 12 * pull)
        tail(p, wag=8 * w, fan=5 * pull)
        swing(p, "crest", x=-18 * a)
        return p
    _walk_clip(rig, "nibble", 3.0, pose)
    beak_clip(rig, "nibble_mouth", 3.0, lambda t: dict(jaw=16 * (bump(t, .30, .42, .46, .56) + bump(t, .75, .87, .91, 1.0)) + 18 * bump(t, 1.2, 1.35, 1.40, 1.5) + 5 * (.5 - .5 * np.cos(TAU * 5 * t)) * bump(t, 1.5, 1.6, 2.4, 2.5), tongue=.5))


def _swing_clip(rig):
    """Holt auf der Schaukel Schwung: lehnt sich vor und zurueck."""
    def pose(t):
        w = np.sin(TAU * t / 1.6)
        p = Pose(rig)
        stand(p, down=.020 + .010 * w, lean=12 * w)
        head_level(p, .8, x=-4 * w)
        wings(p, lift=14 + 7 * w)
        tail(p, lift=-8 * w, fan=4)
        return p
    _clip(rig, "pump", 3.2, pose)
    beak_clip(rig, "pump_mouth", 3.2, lambda t: dict(jaw=11 * bump(t, .2, .5, 2.6, 3.0), tongue=.4))


def _startle(rig):
    def pose(t):
        k = bump(t, 0, .09, .40, 1.1)
        p = Pose(rig)
        stand(p, down=-.012 * k, lean=-9 * k)
        head_level(p, .8, x=-5 * k)
        wings(p, k=.45 * k, flap=26, lift=8 * k)
        tail(p, fan=11 * k, lift=5 * k)
        swing(p, "crest", x=-30 * k)
        return p
    _clip(rig, "startle", 1.2, pose)


def _stretch(rig):
    """Streckt einen Fluegel und das Bein derselben Seite nach hinten, dann beide Fluegel hoch."""
    def pose(t):
        a, b = bump(t, .10, .70, 1.25, 1.75), bump(t, 1.75, 2.25, 2.75, 3.2)
        p = Pose(rig)
        def feet(s, side, at):
            return (at + np.array([.015 * a, .055 * a, .050 * a]), 55 * a, 0.) if side > 0 else (at, 0., 0.)
        stand(p, down=.012 * a - .008 * b, lean=11 * a + 9 * b, roll=-6 * a, sway=-.022 * a, feet=feet)
        head_level(p, .85, y=5 * a, x=-3 * b)
        wings(p, k=.80 * a + .55 * b, flap=-22 * a + 62 * b, bend=8, only="L")
        wings(p, k=.55 * b, flap=62 * b, bend=8, only="R")
        tail(p, fan=14 * a + 5 * b, wag=5 * a)
        return p
    _clip(rig, "stretch", 3.3, pose)


def _yawn(rig):
    beak_clip(rig, "yawn", 2.4, lambda t: (lambda k, s: dict(jaw=27 * k + 6 * s, tongue=k, nod=(-9 * k, 4 * k, 0)))(bump(t, .15, .9, 1.35, 1.8), bump(t, 1.95, 2.05, 2.10, 2.25)),
              lambda t: bump(t, .3, .85, 1.45, 1.9))


def _lick(rig):
    """Schnalzt mit der Zunge."""
    beak_clip(rig, "lick", 1.2, lambda t: (lambda a: dict(jaw=9 * a, tongue=1.2 * a, nod=(-2 * a, 0, 0)))(bump(t, .05, .2, .25, .42) + bump(t, .5, .64, .7, .9)))


def _pant(rig):
    beak_clip(rig, "pant", 2.6, lambda t: (lambda k: dict(jaw=k * (10 + 3 * np.sin(TAU * 3 * t)), tongue=.6 * k, nod=(-3 * k, 0, 0)))(bump(t, 0, .3, 2.2, 2.6)))


def _glance(rig, name, side):
    c = fox._Clip(rig, name)
    for f in range(0, 37):
        k = bump(f / FPS, 0, .10, .75, .95)
        for s in "LR":
            c.rot(f"eye_{s}", f, z=side * 13 * k, x=-4 * k)


MOODS = {
    "happy": dict(lids=dict(k=0., lower=.26), beak=dict(jaw=7, nod=(-4, 0, 0)), crest=-12),
    "curious": dict(lids=dict(k=0.), beak=dict(nod=(-3, 0, 0)), gaze=-3, crest=-24),
    "sad": dict(lids=dict(k=.28, lower=0., tilt=13), beak=dict(nod=(10, 0, 0)), gaze=-7, crest=16),
    "tired": dict(lids=dict(k=.46, lower=.12, tilt=9), beak=dict(nod=(8, 0, 0)), gaze=5, crest=14),
    "startled": dict(lids=dict(k=0.), beak=dict(jaw=9, nod=(-2, 0, 0)), crest=-30),
    "offended": dict(lids=dict(k=.36, lower=.12, tilt=-11), beak=dict(nod=(-7, 0, 0)), crest=6),
}


def _mood(rig, name, lids, beak, gaze=0., crest=0.):
    c = fox._Clip(rig, f"mood_{name}")
    p = Pose(rig)
    postures.close_eyes(p, **lids)
    _beak(p, **beak)
    swing(p, "crest", x=crest)
    for s in "LR":
        p.turn(f"eye_{s}", x=gaze)
    for f in (0, 1):
        c.pose(p, f, BEAK + ["crest", "eye_L", "eye_R"] + fox.LIDS)


def build(rig):
    bpy.context.scene.render.fps = FPS
    makers = [
        _idle, _sit, _sleep, _walk, _fly, _take_off, _land,
        lambda r: _walk_ramp(r, "walk_start", True), lambda r: _walk_ramp(r, "walk_stop", False),
        lambda r: _between(r, "sit_down", "stand", "sit", .8), lambda r: _between(r, "stand_up", "sit", "stand", .7),
        lambda r: _between(r, "lie_down", "sit", "sleep", 1.8, (.4, .95)), lambda r: _between(r, "wake_up", "sleep", "sit", 1.5, (.5, .1)),
        *[lambda r, a=side * a: _turn(r, a) for a in TURNS for side in (1, -1)],
        _flap, _preen, lambda r: _chirp_like(r, "chirp", 1.9, CHIRP_NOTES), lambda r: _chirp_like(r, "talk", 2.8, TALK_NOTES, 4., 7.),
        _joy, _look_around, _watch, _eat, _drink, _nibble, _swing_clip, _startle, _stretch, _yawn, _lick, _pant, fox._blink,
        lambda r: _glance(r, "glance_L", 1), lambda r: _glance(r, "glance_R", -1),
        *[lambda r, n=n: _mood(r, n, **MOODS[n]) for n in MOODS],
    ]
    for make in makers:
        make(rig)
        rig.animation_data.action = None
        for b in rig.pose.bones:
            b.rotation_quaternion, b.location, b.scale = (1, 0, 0, 0), (0, 0, 0), (1, 1, 1)
    print(f"Lauftempo {WALK_SPEED:.3f} m/s")
    return len(bpy.data.actions)
