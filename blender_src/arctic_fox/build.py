"""Baut den Baby-Polarfuchs komplett neu: Mesh -> UV/Texturen -> Rig -> .blend + .glb

    blender -b --factory-startup --python blender_src/arctic_fox/build.py
oder ohne Blender-Installation:  pip install bpy && python blender_src/arctic_fox/build.py
"""
import os
import sys
import tempfile
import time

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)

import bpy  # noqa: E402
from foxbuild import materials, mesh, rig, textures  # noqa: E402

TARGET_FACES = 9000
TEXTURE_SIZE = int(os.environ.get("FOX_TEXTURE_SIZE", 2048))   # 512 fuer schnelle Probelaeufe
GLB = os.path.join(REPO, "animals", "arctic_fox", "model", "arctic_fox.glb")
BLEND = os.path.join(HERE, "arctic_fox.blend")
STRANDS = os.path.join(REPO, "shared", "fur", "fur_strands_3d.png")


def main():
    t0 = time.time()
    log = lambda s: print(f"[fox {time.time() - t0:5.1f}s] {s}", flush=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for f in (GLB, STRANDS):
        os.makedirs(os.path.dirname(f), exist_ok=True)
    tmp = tempfile.mkdtemp(prefix="fox_tex_")

    body = mesh.build_body(TARGET_FACES)
    log(f"Koerper: {len(body.data.vertices)} Vertices, {len(body.data.polygons)} Flaechen")
    textures.unwrap(body)
    textures.fur_attributes(body)
    tex = textures.body_textures(body, TEXTURE_SIZE, tmp)
    eye_img = textures.eye_texture(tmp)
    textures.strand_volume(STRANDS)
    log("Texturen fertig")

    mats = materials.simple()
    body.data.materials.append(materials.body(tex))
    skeleton = rig.build_armature()
    log(f"Skelett: {len(skeleton.data.bones)} Knochen, Vertices ohne Auto-Gewicht: {rig.bind_body(body, skeleton)}")
    rig.add_shape_keys(body)

    eye_mat = materials.eye(eye_img)
    for s, x in (("L", 1), ("R", -1)):
        eye = mesh.build_eye(x, f"arctic_fox_eye_{s}")
        eye.data.materials.append(eye_mat)
        rig.bind_rigid(eye, skeleton, f"eye_{s}")
        for part in ("upper", "lower"):
            lid = mesh.build_lid(x, part == "upper", f"arctic_fox_eyelid_{part}_{s}")
            lid.data.materials.append(mats["lid"])
            if part == "upper":
                lid.data.materials.append(mats["lid_edge"])
            uv = lid.data.uv_layers[0].data
            for p in lid.data.polygons:
                p.material_index = int(part == "upper" and max(uv[i].uv[1] for i in p.loop_indices) < .11)
            rig.open_lid(lid, x, part == "upper")
            rig.bind_rigid(lid, skeleton, f"eyelid_{part}_{s}")
    glints = mesh.build_glints()
    glints.data.materials.append(mats["glint"])
    rig.bind_rigid(glints, skeleton, "head")
    nose = mesh.build_nose()
    nose.data.materials.append(mats["nose"])
    rig.bind_rigid(nose, skeleton, "nose")

    bpy.ops.file.pack_all()
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=BLEND, compress=True)
    bpy.ops.export_scene.gltf(filepath=GLB, export_format="GLB", export_yup=True, export_tangents=True, export_normals=True,
                              export_texcoords=True, export_skins=True, export_def_bones=False, export_morph=True,
                              export_morph_normal=True, export_animations=False, export_image_format="AUTO")
    log(f"Export: {GLB} ({os.path.getsize(GLB) / 1e6:.1f} MB)")


main()
