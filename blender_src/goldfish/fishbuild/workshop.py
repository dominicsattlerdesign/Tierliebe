"""Leiht sich die Werkstatt des Fuchses (blender_src/arctic_fox/foxbuild), ohne dort etwas zu aendern.

Koerper-Mesh, Mund, Lider, Augen und Clip-Werkzeuge sind dieselben; Form, Skelett, Flossen, Schuppen und Bewegungen
gehoeren dem Fisch. Weitere Fischarten brauchen nur eine eigene shape.py (Koerper, Farben) und fins.py (Flossen).
Fuchs, Hamster und Fisch nie im selben Python-Lauf bauen.
"""
import importlib.util
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
FOX = os.path.join(os.path.dirname(os.path.dirname(HERE)), "arctic_fox")


def _put(name, file):
    spec = importlib.util.spec_from_file_location(f"foxbuild.{name}", os.path.join(HERE, file))
    module = importlib.util.module_from_spec(spec)
    sys.modules[f"foxbuild.{name}"] = module
    spec.loader.exec_module(module)
    setattr(sys.modules["foxbuild"], name, module)
    return module


sys.path.insert(0, FOX)
import foxbuild  # noqa: E402,F401

shape = _put("shape", "shape.py")
from foxbuild import lashes, materials, mesh, mouth, posing, postures, rig, sdf, textures  # noqa: E402,F401

lashes.LASHES[:] = [(b, length * .80) for b, length in lashes.LASHES]
skeleton = _put("fish_skeleton", "skeleton.py")
fins = _put("fish_fins", "fins.py")
scales = _put("fish_scales", "scales.py")
animations = _put("fish_animations", "animations.py")
