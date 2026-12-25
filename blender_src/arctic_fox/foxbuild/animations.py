"""Animationen des Fuchses als Blender-Actions; jede landet unter ihrem Namen im GLB.

Regel: Jede Action bewegt nur ihre eigenen Knochen. So koennen Ruhebewegung, Blinzeln und
Ohrenzucken gleichzeitig laufen, ohne sich zu ueberschreiben. "-loop" markiert Schleifen fuer Godot.
"""
import bpy
import numpy as np
from mathutils import Euler
from .rig import LID_OPEN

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

    def scale(self, bone, frame, s):
        b = self.rig.pose.bones[bone]
        b.scale = (s, s, s) if np.isscalar(s) else s
        b.keyframe_insert("scale", frame=frame)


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
        for s in ("L", "R"):
            c.rot(f"eyelid_upper_{s}", f, x=LID_OPEN["upper"] * k)
            c.rot(f"eyelid_lower_{s}", f, x=-LID_OPEN["lower"] * k)
            # Geschlossen: Lid schliesst buendig ab, der dunkle Lidrand zieht sich darunter zurueck
            full = max(0., (k - .55) / .45)
            c.scale(f"eyelid_upper_{s}", f, 1 + .045 * full)
            c.scale(f"eyelid_lower_{s}", f, 1 + .045 * full)
            c.scale(f"eye_rim_{s}", f, 1 - .14 * full)


def _ear_twitch(rig, side):
    c = _Clip(rig, f"ear_twitch_{side}")
    sign = 1 if side == "L" else -1
    for f, k in ((0, 0), (2, 1), (4, -.25), (6, .7), (9, -.1), (12, 0)):
        c.rot(f"ear_01_{side}", f, x=-7 * k, z=-14 * k * sign)
    for f, k in ((0, 0), (3, 1), (5, -.4), (7, .8), (10, -.15), (13, 0)):
        c.rot(f"ear_02_{side}", f, z=-12 * k * sign)


def build(rig):
    bpy.context.scene.render.fps = FPS
    makers = [_idle, _blink, lambda r: _ear_twitch(r, "L"), lambda r: _ear_twitch(r, "R")]
    for make in makers:
        make(rig)
        rig.animation_data.action = None
        for b in rig.pose.bones:                                      # zurueck in die Ruhepose
            b.rotation_quaternion = (1, 0, 0, 0)
            b.scale = (1, 1, 1)
    return len(makers)
