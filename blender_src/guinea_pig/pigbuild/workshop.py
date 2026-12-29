"""Leiht sich die Werkstatt von Fuchs und Hamster, ohne dort etwas zu aendern.

Eigen sind Form und Fell (shape), Skelettmasse (skeleton), Haltungen (postures), ein paar Clips (clips) und das
Haarkleid (coat). Alles andere kommt aus blender_src/arctic_fox/foxbuild und blender_src/hamster/hamsterbuild.
"""
import importlib.util
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
SOURCES = os.path.dirname(os.path.dirname(HERE))
HAMSTER = os.path.join(SOURCES, "hamster", "hamsterbuild")


def _put(name, folder, file):
    spec = importlib.util.spec_from_file_location(f"foxbuild.{name}", os.path.join(folder, file))
    module = importlib.util.module_from_spec(spec)
    sys.modules[f"foxbuild.{name}"] = module
    spec.loader.exec_module(module)
    setattr(sys.modules["foxbuild"], name, module)
    return module


sys.path.insert(0, os.path.join(SOURCES, "arctic_fox"))
import foxbuild  # noqa: E402,F401

shape = _put("shape", HERE, "shape.py")
from foxbuild import lashes, materials, mesh, mouth, posing, postures, rig, sdf, textures  # noqa: E402,F401

lashes.LASHES[:] = [(b, length * .82) for b, length in lashes.LASHES]
_skeleton = _put("hamster_rig", HAMSTER, "skeleton.py")
_put("pig_rig", HERE, "skeleton.py").install(_skeleton)
_own = _put("hamster_postures", HAMSTER, "postures.py")
_put("pig_postures", HERE, "postures.py").install(_own)
from foxbuild import animations as fox_animations  # noqa: E402,F401
animations = _put("hamster_animations", HAMSTER, "animations.py")
_put("pig_clips", HERE, "clips.py").install(animations)
looks = _put("hamster_looks", HAMSTER, "looks.py")
coat = _put("pig_coat", HERE, "coat.py")
coat.install(looks)
