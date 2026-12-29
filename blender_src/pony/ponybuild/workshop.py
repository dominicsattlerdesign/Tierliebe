"""Leiht sich die Werkstatt von Fuchs, Hamster, Katze und Australian Shepherd, ohne dort etwas zu aendern.

Eigen sind Form und Fellmasken (shape), Hufe und Nuestern (parts), Haltungen und Gaenge (postures) und Clips (clips).
Alles andere kommt aus blender_src/arctic_fox/foxbuild; von den anderen Tieren stammen nur ein paar Handgriffe.
"""
import importlib.util
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
SOURCES = os.path.dirname(os.path.dirname(HERE))


def _put(name, folder, file):
    spec = importlib.util.spec_from_file_location(f"foxbuild.{name}", os.path.join(folder, file))
    module = importlib.util.module_from_spec(spec)
    sys.modules[f"foxbuild.{name}"] = module
    spec.loader.exec_module(module)
    setattr(sys.modules["foxbuild"], name, module)
    return module


_from = lambda animal, build, file: _put(f"{animal}_{file}", os.path.join(SOURCES, animal, build), file + ".py")

sys.path.insert(0, os.path.join(SOURCES, "arctic_fox"))
import foxbuild  # noqa: E402,F401
from foxbuild import shape  # noqa: E402

own_shape = _put("pony_shape", HERE, "shape.py")
own_shape.install(shape)
from foxbuild import lashes, materials, mesh, mouth, posing, postures, rig, sdf, textures  # noqa: E402,F401

own_shape.install_rig(rig)
_from("hamster", "hamsterbuild", "looks")
_from("hamster", "hamsterbuild", "postures")
_from("cat", "catbuild", "postures")
_from("aussie", "aussiebuild", "postures")                            # nur shake() und tilt()
own = _put("pony_postures", HERE, "postures.py")
own.install()
from foxbuild import animations  # noqa: E402,F401
_from("hamster", "hamsterbuild", "animations")
_from("aussie", "aussiebuild", "clips")                                # nur Fressen mit geschlossenen Augen und Ohrenspiel
parts = _put("pony_parts", HERE, "parts.py")
clips = _put("pony_clips", HERE, "clips.py")
_put("aussie_looks", os.path.join(SOURCES, "aussie", "aussiebuild"), "looks.py")
from foxbuild import aussie_looks as looks  # noqa: E402,F401
