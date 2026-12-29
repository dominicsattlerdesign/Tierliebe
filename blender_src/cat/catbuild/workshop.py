"""Leiht sich die Werkstatt von Fuchs und Hamster, ohne dort etwas zu aendern.

Eigen sind Form und Fellfarbe (shape), Haltungen (postures), Clips (clips) und Augen und Schnurrhaare (looks). Alles
andere kommt aus blender_src/arctic_fox/foxbuild; vom Hamster stammen nur ein paar Handgriffe.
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
from foxbuild import shape  # noqa: E402

cat_shape = _put("cat_shape", HERE, "shape.py")
cat_shape.install(shape)
from foxbuild import lashes, materials, mesh, mouth, posing, postures, rig, sdf, textures  # noqa: E402,F401

# Die aeusserste Wimper stuende bei den groesseren Augen einzeln ab
lashes.LASHES[:] = [(b, length * .80) for b, length in lashes.LASHES[1:]]
lashes.HEIGHTS[:] = lashes.HEIGHTS[1:]
lashes.NAMES[:] = [name for name, *_ in lashes.bones()]
fur_looks = _put("hamster_looks", HAMSTER, "looks.py")
_put("hamster_postures", HAMSTER, "postures.py")                     # nur at() und paw_to(); eingesetzt wird es nicht
own = _put("cat_postures", HERE, "postures.py")
own.install()
from foxbuild import animations  # noqa: E402,F401
_put("hamster_animations", HAMSTER, "animations.py")
clips = _put("cat_clips", HERE, "clips.py")
looks = _put("cat_looks", HERE, "looks.py")
