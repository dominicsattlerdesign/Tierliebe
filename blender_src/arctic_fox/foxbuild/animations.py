"""Animationen des Fuchses als Blender-Actions; jede landet unter ihrem Namen im GLB.

Regel: Blinzeln, Ohrenzucken und Mundgesten bewegen nur Knochen, die Haltungen nicht nutzen, damit alles
gleichzeitig laufen kann. Ausnahme: Beim Schlafen steuern die Schlafclips selbst die Lider. "-loop" markiert Schleifen fuer Godot.
"""
import bpy
import numpy as np
from mathutils import Euler
from . import lashes, postures
from .posing import Pose, rot
from .sdf import smoothstep

FPS = 30
TAU = 2 * np.pi


class _Clip:
    def __init__(self, rig, name):
        self.rig = rig
        rig.animation_data_create()
        self.action = bpy.data.actions.new(name)
        self.action.use_fake_user = True
        rig.animation_data.action = self.action

    def rot(self, bone, frame, x=0., y=0., z=0.):
        b = self.rig.pose.bones[bone]
        b.rotation_mode = "QUATERNION"
        b.rotation_quaternion = Euler(np.radians([x, y, z])).to_quaternion()
        b.keyframe_insert("rotation_quaternion", frame=frame)

    def pose(self, pose, frame, bones, scales=None):
        pose.apply(self.rig)
        for name in bones:
            b = self.rig.pose.bones[name]
            b.keyframe_insert("rotation_quaternion", frame=frame)
            if name in pose.shift:
                b.keyframe_insert("location", frame=frame)
        for name, s in (scales or {}).items():
            self.scale(name, frame, s)

    def scale(self, bone, frame, s):
        b = self.rig.pose.bones[bone]
        b.scale = (s, s, s) if np.isscalar(s) else s
        b.keyframe_insert("scale", frame=frame)


def _posture_bones(p):
    return [b for b in p.rest if b != "root" and not b.startswith(("ear_", "eye", "nod", "jaw", "lip_", "mouth_", "tongue", "nose", "ribcage"))]


LIDS = [f"eyelid_{k}_{s}" for k in ("upper", "lower") for s in "LR"] + lashes.NAMES


def _breathe(depth):
    return {"ribcage": (1 + .050 * depth, 1 + .015 * depth, 1 + .060 * depth)}


def _transition(rig, name, a, b, seconds, nod=0., eyes=None):
    """eyes: (Zeit, Zeit) in 0..1, zwischen denen die Augen zu- bzw. (rueckwaerts) aufgehen."""
    c = _Clip(rig, name)
    n = round(seconds * FPS)
    for f in range(n + 1):
        t = f / n
        p = postures.between(rig, a, b, t)
        p.local["head"] = p.local.get("head", np.eye(3)) @ rot(x=nod * np.sin(np.pi * t) ** 2)
        scales = _breathe(0)
        if eyes:
            closed = float(smoothstep(min(eyes), max(eyes), t))
            scales |= postures.close_eyes(p, closed if eyes[0] < eyes[1] else 1 - closed)
        for bone in ("hips", "neck"):
            p.shift.setdefault(bone, np.zeros(3))
        c.pose(p, f, _posture_bones(p) + (LIDS if eyes else []), scales)


def _sit(rig):
    """8 Sekunden: sitzt aufrecht, atmet, schaut sich um, die Schwanzspitze klopft leicht."""
    c = _Clip(rig, "sit-loop")
    n = 8 * FPS
    for f in range(0, n + 1, 2):
        t = f / n
        breath = .5 - .5 * np.cos(TAU * 3 * t)
        p = postures.hold(rig, "sit")
        curious = np.exp(-((t - .35) / .10) ** 2)
        p.local["neck"] = p.local["neck"] @ rot(x=1.2 * breath)
        p.local["head"] = p.local["head"] @ rot(x=-2 * breath, y=2.5 * np.sin(TAU * t) + 6 * curious,
                                                z=5 * np.sin(TAU * t) - 9 * curious)
        for i, amount in ((4, 3.), (5, 5.), (6, 7.)):
            bone = f"tail_{i:02d}"
            p.local[bone] = p.local[bone] @ rot(z=amount * np.sin(TAU * (3 * t - .08 * i)) * np.sin(np.pi * t) ** 2)
        p.shift.setdefault("neck", np.zeros(3))
        c.pose(p, f, _posture_bones(p), _breathe(breath))


def _sleep(rig):
    """8 Sekunden: zwei tiefe, langsame Atemzuege, der Kopf hebt sich kaum merklich mit."""
    c = _Clip(rig, "sleep-loop")
    n = 8 * FPS
    for f in range(0, n + 1, 2):
        breath = .5 - .5 * np.cos(TAU * 2 * f / n)
        p = postures.hold(rig, "sleep")
        p.local["neck"] = p.local["neck"] @ rot(x=-1.5 * breath)
        p.local["head"] = p.local["head"] @ rot(x=.8 * breath)
        scales = postures.close_eyes(p, 1) | _breathe(1.4 * breath)
        c.pose(p, f, _posture_bones(p) + LIDS, scales)


def _walk(rig):
    c = _Clip(rig, "walk-loop")
    n = round(postures.WALK_SECONDS * FPS)
    for f in range(n + 1):
        p = postures.walk(rig, f / n)
        p.shift["neck"] = np.zeros(3)
        c.pose(p, f, _posture_bones(p), _breathe(0))


def _walk_ramp(rig, name, start):
    """Anlaufen endet und Anhalten beginnt bei Phase 0 der Laufschleife."""
    c = _Clip(rig, name)
    n = round(postures.WALK_SECONDS * .75 * FPS)
    for f in range(n + 1):
        t = f / n
        p = postures.walk(rig, (t - 1 if start else t) * .75 % 1, float(smoothstep(0, 1, t if start else 1 - t)))
        p.shift["neck"] = np.zeros(3)
        c.pose(p, f, _posture_bones(p), _breathe(0))


def _run(rig):
    c = _Clip(rig, "run-loop")
    n = round(postures.RUN_SECONDS * FPS)
    for f in range(n + 1):
        p = postures.run(rig, f / n)
        p.shift["neck"] = np.zeros(3)
        c.pose(p, f, _posture_bones(p), _breathe(0))


def _run_ramp(rig, name, start):
    """Vom Laufen ins Rennen und zurueck, je ein Zyklus von Phase 0 bis 0; das Tempo der Schritte wechselt gleitend."""
    c = _Clip(rig, name)
    n = round((postures.WALK_SECONDS + postures.RUN_SECONDS) / 2 * FPS)
    ratio = postures.WALK_SECONDS / postures.RUN_SECONDS
    for f in range(n + 1):
        t = f / n
        u = t if start else 1 - t
        phase = (u + (ratio - 1) * u * u / 2) / (1 + (ratio - 1) / 2)     # wird mit u schneller
        p = postures.speed_up(rig, phase if start else 1 - phase, float(smoothstep(0, 1, u)))
        p.shift["neck"] = np.zeros(3)
        c.pose(p, f, _posture_bones(p), _breathe(0))


def _turn(rig, angle):
    c = _Clip(rig, f"turn_{'left' if angle > 0 else 'right'}_{abs(angle)}")
    n = round(postures.TURNS[abs(angle)][1] * FPS)
    for f in range(n + 1):
        p = postures.turn(rig, angle, f / n)
        c.pose(p, f, _posture_bones(p), _breathe(0))


def _idle(rig):
    """8 Sekunden: atmen, Kopf wiegt und schaut kurz neugierig, Schwanz schwingt weich nach."""
    c = _Clip(rig, "idle-loop")
    n = 8 * FPS
    for f in range(0, n + 1, 4):
        t = f / n
        breath = .5 - .5 * np.cos(TAU * 3 * t)
        c.scale("ribcage", f, (1 + .050 * breath, 1 + .015 * breath, 1 + .060 * breath))
        curious = np.exp(-((t - .62) / .10) ** 2)                     # einmal je Schleife Kopf schief legen
        c.rot("neck", f, x=1.2 * breath)
        c.rot("head", f, x=-2.0 * breath + 1.0 * np.sin(TAU * t), y=3.0 * np.sin(TAU * t) - 5 * curious,
              z=1.2 * np.sin(TAU * 2 * t) + 9 * curious)
        strength = .7 + .3 * np.sin(TAU * t - 1)
        for i in range(6):
            sway = np.sin(TAU * (4 * t - .085 * i))                   # Spitze folgt dem Ansatz verzoegert
            c.rot(f"tail_{i + 1:02d}", f, x=.8 * breath, z=(3.0 + 1.3 * i) * strength * sway)


def _blink(rig):
    c = _Clip(rig, "blink")
    # (Bild, wie weit geschlossen); das Lid schliesst schneller, als es oeffnet
    keys = np.array([(0, 0), (2, .55), (3, 1), (5, 1), (7, .55), (10, 0)])
    for f in range(11):                                              # jedes Bild, damit die Wimpern dem Lid im Bogen folgen
        k = float(np.interp(f, *keys.T))
        p = Pose(rig)
        scales = postures.close_eyes(p, k)
        c.pose(p, f, LIDS, scales)


TONGUE = [f"tongue_{i:02d}" for i in range(1, 5)]
CORNERS = ["mouth_corner_L", "mouth_corner_R"]
MOUTH_BONES = ["nod", "jaw", "lip_lower"] + TONGUE + CORNERS


def _mouth(p, jaw=0., slide=0., out=0., curl=(0., 0., 0.), lift=0., rise=.029, sweep=0., corner=(0., 0., 0.), nod=(0., 0., 0.), ears=0.):
    """jaw: Kiefer in Grad; out: Zunge heraus (1 = haengt ueber die Lippe); curl: Biegung der drei vorderen
    Zungenglieder (+ nach unten); rise: Hoehe der Zunge ueber der Unterlippe in Metern; sweep: Zunge zur Seite; corner: Mundwinkel (auseinander, zurueck, hoch) in Metern;
    nod: Kopf zusaetzlich zur Haltung; ears: Ohren anlegen in Grad."""
    p.turn("nod", *nod)
    p.turn("jaw", x=jaw, z=slide)
    p.shift["lip_lower"] = np.array([0, 0, -.011 * float(smoothstep(0, 9, jaw)) - .009 * float(smoothstep(.3, .9, out))])
    p.shift["tongue_01"] = np.array([0, -.052 * out, rise * float(smoothstep(0, .6, out))])
    p.turn("tongue_01", x=-lift)
    for bone, c in zip(TONGUE[1:], curl):
        p.turn(bone, x=c, z=sweep / 3)
    for bone, sign in zip(CORNERS, (1, -1)):
        p.shift[bone] = np.array([sign * corner[0], corner[1], corner[2]])
    if ears:
        for s in "LR":
            p.turn(f"ear_01_{s}", x=ears)


def _mouth_clip(rig, name, seconds, keys, eyes=None, ears=False):
    """keys(t) liefert die Argumente fuer _mouth (t in Sekunden), eyes(t) wie weit die Augen zu sind."""
    c = _Clip(rig, name)
    n = round(seconds * FPS)
    bones = MOUTH_BONES + (LIDS if eyes else []) + (["ear_01_L", "ear_01_R"] if ears else [])
    for f in range(n + 1):
        p = Pose(rig)
        _mouth(p, **keys(f / FPS))
        c.pose(p, f, bones, postures.close_eyes(p, eyes(f / FPS)) if eyes else None)


def _bump(t, a, b, c, d):
    """0 bis a, 1 von b bis c, 0 ab d."""
    return float(smoothstep(a, b, t) * smoothstep(d, c, t))


def _yawn(rig):
    """Holt Luft, Kopf geht zurueck, Zunge rollt sich auf; danach zweimal zufrieden schmatzen."""
    def keys(t):
        wide = _bump(t, .15, 1.15, 1.75, 2.25)
        roll = _bump(t, .45, 1.35, 1.65, 2.15)                       # Zunge folgt dem Kiefer
        head = _bump(t, .0, 1.25, 1.70, 2.45)
        smack = _bump(t, 2.35, 2.47, 2.50, 2.66) + .7 * _bump(t, 2.72, 2.84, 2.87, 3.05)
        tremble = np.sin(TAU * 6 * t) * _bump(t, 1.1, 1.3, 1.6, 1.8)
        return dict(jaw=25 * wide + .7 * tremble + 4 * smack, out=.30 * roll, lift=5 * roll,
                    curl=(-6 * roll, -20 * roll, -32 * roll + 2 * tremble),
                    corner=(-.002 * wide, .007 * wide, -.003 * wide + .002 * smack),
                    nod=(-13 * head + 2.5 * smack, 3 * head, 0), ears=13 * wide)
    _mouth_clip(rig, "yawn", 3.2, keys, lambda t: _bump(t, .35, 1.05, 1.85, 2.45), ears=True)


def _pant(rig):
    """Schnelles, flaches Atmen; die Zunge haengt locker und schwingt von hinten nach vorn verzoegert nach."""
    def keys(t):
        wide, tongue = _bump(t, 0, .40, 3.70, 4.2), _bump(t, .18, .75, 3.35, 3.95)
        w = TAU * 3.2 * t
        slow = np.sin(TAU * .45 * t)
        beat = lambda lag, k: tongue * k * np.sin(w - lag)
        return dict(jaw=wide * (12.5 + slow) + wide * 1.9 * np.sin(w), out=tongue * .92 + beat(.5, .05),
                    curl=(3 * tongue + beat(.8, 1.5), 26 * tongue + beat(1.3, 3.), 50 * tongue + beat(1.9, 6.)),
                    sweep=5 * slow * tongue, corner=(.003 * wide, .004 * wide, .007 * wide + .0008 * wide * np.sin(w)),
                    nod=(-3 * wide + .9 * wide * np.sin(w - .4), 1.5 * slow * wide, 0))
    _mouth_clip(rig, "pant", 4.2, keys)


def _chew(rig):
    """Kiefer mahlt im Kreis, Lippen fast zu, Mundwinkel und Kopf gehen mit; am Ende schlucken."""
    def keys(t):
        k, w = _bump(t, 0, .25, 2.0, 2.3), TAU * 2.4 * t
        gulp = _bump(t, 2.25, 2.45, 2.5, 2.8)
        bite = (.5 - .5 * np.cos(w)) * (.75 + .25 * np.sin(w * .37))
        return dict(jaw=6.5 * k * bite, slide=2.6 * k * np.sin(w - .9),
                    corner=(.002 * k * bite, 0, .0035 * k * (1 - bite) + .002 * gulp),
                    nod=(1.8 * k * bite - 4 * gulp, 1.2 * k * np.sin(w * .5), 0))
    _mouth_clip(rig, "chew", 2.8, keys)


def _lick(rig):
    """Zunge kommt flach heraus, rollt sich hoch, wischt ueber die Nase und verschwindet wieder."""
    def keys(t):
        wide, out = _bump(t, 0, .22, .85, 1.15), _bump(t, .08, .36, .72, 1.02)
        up = _bump(t, .20, .48, .70, .96)
        wipe = np.sin(np.pi * np.clip((t - .40) / .40, 0, 1) - np.pi / 2) * up
        smack = _bump(t, 1.15, 1.26, 1.29, 1.45)
        return dict(jaw=11 * wide + 4 * smack, out=1.95 * out, rise=.010, sweep=16 * wipe,
                    curl=(8 * out * (1 - up) - 24 * up, -46 * up, -34 * up),
                    corner=(0, 0, .004 * wide), nod=(-3 * up + 2 * smack, 2.5 * wipe, 0))
    _mouth_clip(rig, "lick", 1.5, keys, lambda t: .32 * _bump(t, .25, .5, .7, .95))


def _joy(rig):
    c = _Clip(rig, "joy")
    for f in range(round(postures.JOY_SECONDS * FPS) + 1):
        p = postures.joy(rig, f / FPS)
        c.pose(p, f, _posture_bones(p), _breathe(0))


def _startle(rig):
    c = _Clip(rig, "startle")
    for f in range(round(postures.STARTLE_SECONDS * FPS) + 1):
        p = postures.startle(rig, f / FPS)
        c.pose(p, f, _posture_bones(p), _breathe(0))


def _stretch(rig):
    c = _Clip(rig, "stretch")
    for f in range(round(postures.STRETCH_SECONDS * FPS) + 1):
        p = postures.stretch(rig, f / FPS)
        c.pose(p, f, _posture_bones(p), _breathe(0))


def _stretch_mouth(rig):
    """Gaehnt genuesslich, waehrend die Brust unten ist."""
    def keys(t):
        wide, roll = _bump(t, .55, 1.10, 1.50, 1.95), _bump(t, .70, 1.15, 1.45, 1.85)
        return dict(jaw=23 * wide, out=.28 * roll, lift=5 * roll, curl=(-6 * roll, -20 * roll, -32 * roll),
                    corner=(-.002 * wide, .007 * wide, -.003 * wide), nod=(-7 * wide, 0, 0), ears=15 * wide)
    _mouth_clip(rig, "stretch_mouth", postures.STRETCH_SECONDS, keys,
                lambda t: max(_bump(t, .45, .95, 1.60, 2.05), .5 * _bump(t, 2.2, 2.6, 3.4, 3.8)), ears=True)


def _play(rig):
    c = _Clip(rig, "play")
    for f in range(round(postures.PLAY_SECONDS * FPS) + 1):
        p = postures.play(rig, f / FPS)
        c.pose(p, f, _posture_bones(p), _breathe(0))


def _play_mouth(rig):
    """Lacht bei der Aufforderung, Mund zu beim Zielen, offen im Sprung."""
    def keys(t):
        laugh, leap = _bump(t, .10, .35, 1.40, 1.70), _bump(t, 2.20, 2.40, 2.70, 2.95)
        pant = .5 + .5 * np.sin(TAU * 3.2 * t)
        return dict(jaw=laugh * (10 + 3 * pant) + 12 * leap, out=.18 * laugh * (.7 + .3 * pant), curl=(3 * laugh, 6 * laugh, 8 * laugh),
                    corner=(.004 * laugh, .001 * laugh, .005 * laugh + .002 * leap))
    _mouth_clip(rig, "play_mouth", postures.PLAY_SECONDS, keys)


def _eat(rig, clip):
    c = _Clip(rig, clip)
    for f in range(round(postures.EAT_SECONDS[clip] * FPS) + 1):
        p = postures.eat(rig, clip, f / FPS)
        c.pose(p, f, _posture_bones(p), _breathe(0))


def _drink(rig, clip):
    c = _Clip(rig, clip)
    for f in range(round(postures.DRINK_SECONDS[clip] * FPS) + 1):
        p = postures.drink(rig, clip, f / FPS)
        c.pose(p, f, _posture_bones(p), _breathe(0))


def _drink_mouth(rig):
    """Mund zu drink_lap: Zunge schnellt vor, taucht ein, rollt sich beim Zurueckziehen nach hinten; am Ende schlucken."""
    def keys(t):
        on, w = postures.lap(t)
        reach, scoop = .5 - .5 * np.cos(w), .5 - .5 * np.cos(w - .9)
        gulp = _bump(t, 1.12, 1.22, 1.25, 1.36)
        return dict(jaw=on * (8 + 4 * reach), out=on * (.25 + 1.35 * reach), rise=.022,
                    curl=(on * (4 + 8 * scoop), on * (8 + 20 * scoop), on * (10 + 34 * scoop)),
                    corner=(.001 * on, .002 * on, .002 * on + .002 * gulp), nod=(1.5 * gulp, 0, 0))
    _mouth_clip(rig, "drink_lap_mouth", postures.DRINK_SECONDS["drink_lap"], keys, lambda t: .8 * _bump(t, 1.08, 1.20, 1.24, 1.39))


def _eat_mouth(rig):
    """Mund zu eat_bite: aufmachen beim Senken, zuschnappen, dann dreimal kauen und schlucken."""
    def keys(t):
        wide = _bump(t, .08, .32, .40, .54)
        k, w = _bump(t, .85, 1.0, 1.65, 1.85), TAU * 2.9 * (t - .85)
        bite = .5 - .5 * np.cos(w)
        return dict(jaw=17 * wide + 7 * k * bite, slide=2.6 * k * np.sin(w - .9), out=.35 * _bump(t, .16, .36, .40, .52),
                    curl=(4 * wide, 8 * wide, 10 * wide), corner=(.002 * (wide + k * bite), 0, .004 * k * (1 - bite)),
                    nod=(-3 * wide, 0, 0))
    _mouth_clip(rig, "eat_bite_mouth", postures.EAT_SECONDS["eat_bite"], keys, lambda t: .34 * _bump(t, .75, 1.05, 1.6, 1.95))


def _mood(rig, name, lids, mouth, ears, tail=0., gaze=0.):
    """Stimmung als stehende Pose; das Spiel legt sie als Unterschied zur Ruhepose ueber alles andere.

    lids: Argumente fuer close_eyes; ears: (anlegen, zur Seite klappen, aufdrehen) in Grad; tail: heben je Glied;
    gaze: Augen, + nach unten."""
    c = _Clip(rig, f"mood_{name}")
    p = Pose(rig)
    postures.close_eyes(p, **lids)
    _mouth(p, **mouth)
    for s, side in (("L", 1), ("R", -1)):
        p.turn(f"ear_01_{s}", x=ears[0], y=side * ears[2], z=side * ears[1])
        p.turn(f"ear_02_{s}", x=ears[0] * .5, z=side * ears[1] * .5)
        p.turn(f"eye_{s}", x=gaze)
    for i in range(1, 7):
        p.turn(f"tail_{i:02d}", x=tail)
    bones = MOUTH_BONES + LIDS + [f"{b}_{s}" for b in ("ear_01", "ear_02", "eye") for s in "LR"] + [f"tail_{i:02d}" for i in range(1, 7)]
    for f in (0, 1):
        c.pose(p, f, bones)


MOODS = {
    "happy": dict(lids=dict(k=0., lower=.34), mouth=dict(jaw=9, out=.12, corner=(.003, .003, .008), nod=(-5, 0, 0)), ears=(7, -8, 0), tail=2.),
    "curious": dict(lids=dict(k=0.), mouth=dict(nod=(-3, 0, 0)), ears=(-9, 4, 0), tail=2., gaze=-3),
    "sad": dict(lids=dict(k=.30, lower=0., tilt=13), mouth=dict(corner=(.001, 0, -.007), nod=(10, 0, 0)), ears=(22, -34, 0), tail=-9., gaze=-7),
    "tired": dict(lids=dict(k=.46, lower=.12, tilt=11), mouth=dict(corner=(-.002, 0, -.003), nod=(8, 0, 0)), ears=(16, -30, 0), tail=-7., gaze=5),
    "startled": dict(lids=dict(k=0.), mouth=dict(jaw=5.5, corner=(-.012, .003, -.008), nod=(-2, 0, 0)), ears=(38, -30, 0), tail=-3.),
    "offended": dict(lids=dict(k=.36, lower=.12, tilt=-11), mouth=dict(corner=(-.002, 0, -.004), nod=(-9, 0, 0)), ears=(20, -9, 0), tail=-3.),
}


def _ear_twitch(rig, side):
    c = _Clip(rig, f"ear_twitch_{side}")
    sign = 1 if side == "L" else -1
    for f, k in ((0, 0), (2, 1), (4, -.25), (6, .7), (9, -.1), (12, 0)):
        c.rot(f"ear_01_{side}", f, x=-7 * k, z=-14 * k * sign)
    for f, k in ((0, 0), (3, 1), (5, -.4), (7, .8), (10, -.15), (13, 0)):
        c.rot(f"ear_02_{side}", f, z=-12 * k * sign)


def build(rig):
    bpy.context.scene.render.fps = FPS
    makers = [_idle, _sit, _sleep, _walk,
              lambda r: _walk_ramp(r, "walk_start", True),
              lambda r: _walk_ramp(r, "walk_stop", False),
              lambda r: _transition(r, "sit_down", "stand", "sit", 1.1, nod=6),
              lambda r: _transition(r, "stand_up", "sit", "stand", 1.0, nod=8),
              lambda r: _transition(r, "lie_down", "sit", "sleep", 2.0, eyes=(.45, .95)),
              lambda r: _transition(r, "wake_up", "sleep", "sit", 1.8, eyes=(.45, .1)),
              _run, lambda r: _run_ramp(r, "run_start", True), lambda r: _run_ramp(r, "run_stop", False),
              *[lambda r, a=side * a: _turn(r, a) for a in postures.TURNS for side in (1, -1)],
              *[lambda r, n=n: _eat(r, n) for n in postures.EAT_SECONDS], _eat_mouth,
              *[lambda r, n=n: _drink(r, n) for n in postures.DRINK_SECONDS], _drink_mouth,
              _joy, _startle, _stretch, _stretch_mouth, _play, _play_mouth, *[lambda r, n=n: _mood(r, n, **MOODS[n]) for n in MOODS], _yawn, _pant, _chew, _lick, _blink, lambda r: _ear_twitch(r, "L"), lambda r: _ear_twitch(r, "R")]
    for make in makers:
        make(rig)
        rig.animation_data.action = None
        for b in rig.pose.bones:                                      # zurueck in die Ruhepose
            b.rotation_quaternion = (1, 0, 0, 0)
            b.location = (0, 0, 0)
            b.scale = (1, 1, 1)
    return len(makers)
