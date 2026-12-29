"""Werkstatt fuer weitere Fischarten. Leiht sich alles vom Goldfisch (blender_src/goldfish/fishbuild) und tauscht nur
aus, was eine Art anders hat; am Goldfisch selbst aendert sich nichts. Je Python-Lauf genau eine Art bauen.

Eine neue Art ist eine Datei in kinds/: Koerperform, Farben, Flossen, Bewegungsart. Die Kennwerte stehen in Kind.
"""
import importlib
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(HERE)), "goldfish", "fishbuild"))

import workshop as w  # noqa: E402


def load(name):
    """Holt eine Art und setzt ihre Form in die gemeinsamen Werkzeuge ein."""
    from . import moves
    kind = importlib.import_module(f"kinds.{name}")
    w.shape.d_trunk = kind.trunk
    if hasattr(kind, "head"):
        w.shape.d_head = kind.head
    w.lashes.HEIGHTS[:] = [w.lashes._open_height(b) for b, _ in w.lashes.LASHES]
    w.fins.NU, w.fins.NV = 30, 10
    if hasattr(kind, "bones"):
        table = w.rig.bone_table
        w.rig.bone_table = lambda: {**table(), **kind.bones()}
    moves.use(w.animations, getattr(kind, "GAIT", {}))
    for clip, maker in getattr(kind, "CLIPS", {}).items():
        setattr(w.animations, clip, maker)
    return kind
