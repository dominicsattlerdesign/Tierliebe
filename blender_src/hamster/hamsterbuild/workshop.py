"""Leiht sich die Werkstatt des Fuchses (blender_src/arctic_fox/foxbuild), ohne dort etwas zu aendern.

Mesh, Mund, Lider, Texturen, Gewichte und Clip-Werkzeuge sind dieselben; beim Laden treten nur die Form und die
Haltungen des Hamsters an die Stelle der des Fuchses. Fuchs und Hamster also nie im selben Python-Lauf bauen.
"""
import importlib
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

lashes.LASHES[:] = [(b, length * .74) for b, length in lashes.LASHES]
_put("hamster_rig", "skeleton.py").install()
_put("hamster_postures", "postures.py").install()
from foxbuild import animations as fox_animations  # noqa: E402,F401
animations = _put("hamster_animations", "animations.py")
looks = _put("hamster_looks", "looks.py")
