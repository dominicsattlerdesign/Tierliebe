"""Animationen des Fuchses als Blender-Actions; jede landet unter ihrem Namen im GLB.

Regel: Blinzeln und Ohrenzucken bewegen nur Knochen, die Haltungen nicht nutzen, damit alles
gleichzeitig laufen kann. Ausnahme: Beim Schlafen steuern die Schlafclips selbst die Lider. "-loop" markiert Schleifen fuer Godot.
"""
import bpy
import numpy as np
from mathutils import Euler
from . import postures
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
    return [b for b in p.rest if b != "root" and not b.startswith(("ear_", "eye", "jaw", "nose", "ribcage"))]


LIDS = [f"eyelid_{k}_{s}" for k in ("upper", "lower") for s in "LR"]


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
    for f, k in ((0, 0), (2, .55), (3, 1), (5, 1), (7, .55), (10, 0)):
        p = Pose(rig)
        scales = postures.close_eyes(p, k)
        c.pose(p, f, LIDS, scales)


def _ear_twitch(rig, side):
    c = _Clip(rig, f"ear_twitch_{side}")
    sign = 1 if side == "L" else -1
    for f, k in ((0, 0), (2, 1), (4, -.25), (6, .7), (9, -.1), (12, 0)):
        c.rot(f"ear_01_{side}", f, x=-7 * k, z=-14 * k * sign)
    for f, k in ((0, 0), (3, 1), (5, -.4), (7, .8), (10, -.15), (13, 0)):
        c.rot(f"ear_02_{side}", f, z=-12 * k * sign)


def build(rig):
    bpy.context.scene.render.fps = FPS
    makers = [_idle, _sit, _sleep,
              lambda r: _transition(r, "sit_down", "stand", "sit", 1.1, nod=6),
              lambda r: _transition(r, "stand_up", "sit", "stand", 1.0, nod=8),
              lambda r: _transition(r, "lie_down", "sit", "sleep", 2.0, eyes=(.45, .95)),
              lambda r: _transition(r, "wake_up", "sleep", "sit", 1.8, eyes=(.45, .1)),
              _blink, lambda r: _ear_twitch(r, "L"), lambda r: _ear_twitch(r, "R")]
    for make in makers:
        make(rig)
        rig.animation_data.action = None
        for b in rig.pose.bones:                                      # zurueck in die Ruhepose
            b.rotation_quaternion = (1, 0, 0, 0)
            b.location = (0, 0, 0)
            b.scale = (1, 1, 1)
    return len(makers)
