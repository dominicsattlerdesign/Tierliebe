"""Leiht sich die Werkstatt von Fuchs, Hamster und Katze, ohne dort etwas zu aendern.

Eigen sind Form und Fellmasken (shape), Haltungen (postures), Clips (clips) und Augen (looks). Alles andere kommt aus
blender_src/arctic_fox/foxbuild; vom Hamster und von der Katze stammen nur ein paar Handgriffe.
"""
import importlib.util
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
SOURCES = os.path.dirname(os.path.dirname(HERE))
HAMSTER = os.path.join(SOURCES, "hamster", "hamsterbuild")
CAT = os.path.join(SOURCES, "cat", "catbuild")


def _put(name, folder, file):
    spec = importlib.util.spec_from_file_location(f"foxbuild.{name}", os.path.join(folder, file))
    module = importlib.util.module_from_spec(spec)
    sys.modules[f"foxbuild.{name}"] = module
    spec.loader.exec_module(module)
    setattr(sys.modules["foxbuild"], name, module)
    return module


sys.path.insert(0, os.path.join(SOURCES, "arctic_fox"))
import foxbuild  # noqa: E402,F401
from foxbuild import shape  # noqa: E402

own_shape = _put("aussie_shape", HERE, "shape.py")
own_shape.install(shape)
from foxbuild import lashes, materials, mesh, mouth, posing, postures, rig, sdf, textures  # noqa: E402,F401

own_shape.install_ear_bones(rig)
lashes.LASHES[:] = [(b, length * .85) for b, length in lashes.LASHES[1:]]
lashes.HEIGHTS[:] = lashes.HEIGHTS[1:]
lashes.NAMES[:] = [name for name, *_ in lashes.bones()]
fur_looks = _put("hamster_looks", HAMSTER, "looks.py")
_put("hamster_postures", HAMSTER, "postures.py")                     # nur at() und paw_to(); eingesetzt wird es nicht
_put("cat_postures", CAT, "postures.py")                             # Handgriffe, Schleichen und Springen; nicht eingesetzt
own = _put("aussie_postures", HERE, "postures.py")
own.install()
from foxbuild import animations  # noqa: E402,F401
_put("hamster_animations", HAMSTER, "animations.py")
clips = _put("aussie_clips", HERE, "clips.py")
looks = _put("aussie_looks", HERE, "looks.py")
