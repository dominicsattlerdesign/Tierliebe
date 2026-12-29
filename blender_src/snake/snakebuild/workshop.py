"""Leiht sich die Werkstatt des Fuchses (blender_src/arctic_fox/foxbuild), ohne dort etwas zu aendern.

Kopf-Mesh, Mund, Lider, Augen und Clip-Werkzeuge sind dieselben; Form, Skelett, Haut, Zunge und Bewegungen gehoeren der
Schlange. Nie zwei Tierarten im selben Python-Lauf bauen.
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

lashes.LASHES[:] = [(b, length * .86) for b, length in lashes.LASHES]
skeleton = _put("snake_skeleton", "skeleton.py")
tongue = _put("snake_tongue", "tongue.py")
skin = _put("snake_skin", "skin.py")
eyes = _put("snake_eyes", "eyes.py")
animations = _put("snake_animations", "animations.py")
