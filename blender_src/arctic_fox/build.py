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
import numpy as np  # noqa: E402
from foxbuild import animations, lashes, materials, mesh, mouth, rig, shape, textures  # noqa: E402

TARGET_FACES = 9000
TEXTURE_SIZE = int(os.environ.get("FOX_TEXTURE_SIZE", 2048))   # 512 fuer schnelle Probelaeufe
GLB = os.path.join(REPO, "animals", "arctic_fox", "model", "arctic_fox.glb")
BLEND = os.path.join(HERE, "arctic_fox.blend")
STRANDS = os.path.join(REPO, "shared", "fur", "fur_strands_3d.png")


def finalize(ob):
    """Einzelteil auf die endgueltigen Proportionen bringen."""
    mesh.set_co(ob.data, shape.proportions(mesh.get_co(ob.data)))
    return ob


def main():
    t0 = time.time()
    log = lambda s: print(f"[fox {time.time() - t0:5.1f}s] {s}", flush=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for f in (GLB, STRANDS):
        os.makedirs(os.path.dirname(f), exist_ok=True)
    tmp = tempfile.mkdtemp(prefix="fox_tex_")

    body = mesh.build_body(TARGET_FACES)
    log(f"Koerper: {len(body.data.vertices)} Vertices, {len(body.data.polygons)} Flaechen")
    lip_edge = mouth.cut(body)
    textures.unwrap(body)
    tex = textures.body_textures(body, TEXTURE_SIZE, tmp)
    sdf_co = mesh.get_co(body.data)
    textures.body_fur(body)                                     # ab hier endgueltige Proportionen
    eye_img = textures.eye_texture(tmp)
    mouth_img, tongue_img = textures.mouth_textures(tmp)
    textures.strand_volume(STRANDS)
    log("Texturen fertig")

    mats = materials.simple()
    body.data.materials.append(materials.body(tex))
    skeleton = rig.build_armature()
    log(f"Skelett: {len(skeleton.data.bones)} Knochen, Vertices ohne Auto-Gewicht: {rig.bind_body(body, skeleton, sdf_co)}")

    # Lidrand als zweite Surface des Koerpers, damit er die Mimik mitmacht
    rim = mesh.build_eye_rim()
    rim.data.materials.append(mats["rim"])
    rim_co = mesh.get_co(rim.data)
    finalize(rim)
    for s, x in (("L", 1), ("R", -1)):
        side = np.nonzero(rim_co[:, 0] * x > 0)[0].tolist()
        rim.vertex_groups.new(name=f"eye_rim_{s}").add(side, 1.0, "REPLACE")
    cavity, weights = mouth.build_cavity(*lip_edge)
    cavity.data.materials.append(materials.textured("fox_mouth", mouth_img, .62, two_sided=True))
    cavity_co = mesh.get_co(cavity.data)
    rig.bind_weights(finalize(cavity), None, weights)
    mesh.join([body, rim, cavity])
    rig.add_shape_keys(body, np.concatenate([sdf_co, rim_co, cavity_co]))
    tongue = mouth.build_tongue()
    tongue.data.materials.append(materials.textured("fox_tongue", tongue_img, .38))
    weights = mouth.tongue_weights(mesh.get_co(tongue.data))
    rig.bind_weights(finalize(tongue), skeleton, weights)
    teeth, weights = mouth.build_teeth(*lip_edge)
    teeth.data.materials.append(mats["teeth"])
    rig.bind_weights(finalize(teeth), skeleton, weights)

    eye_mat = materials.eye(eye_img)
    lids = []
    for s, x in (("L", 1), ("R", -1)):
        eye = mesh.build_eye(x, f"arctic_fox_eye_{s}")
        eye.data.materials.append(eye_mat)
        rig.bind_rigid(finalize(eye), skeleton, f"eye_{s}")
        for part in ("upper", "lower"):
            upper = part == "upper"
            lid = mesh.build_lid(x, upper, f"lid_{part}_{s}")
            lid.data.materials.append(mats["lid"])
            lid.data.materials.append(mats["lid_edge"])
            uv = lid.data.uv_layers[0].data
            for p in lid.data.polygons:
                p.material_index = int(upper and max(uv[i].uv[1] for i in p.loop_indices) < .11)
            textures.lid_fur(lid, x, upper)
            rig.open_lid(lid, x, upper)
            rig.bind_rigid(finalize(lid), skeleton, f"eyelid_{part}_{s}")
            lids.append(lid)
    lids = mesh.join(lids)
    lids.name = lids.data.name = "arctic_fox_eyelids"
    lash, weights = lashes.build()
    lash.data.materials.append(mats["lash"])
    lash_co = mesh.get_co(lash.data)
    rig.bind_weights(finalize(lash), skeleton, weights)
    rig.add_shape_keys(lash, lash_co)                           # Wimpern folgen den Brauen
    glints = mesh.build_glints()
    glints.data.materials.append(mats["glint"])
    rig.bind_rigid(finalize(glints), skeleton, "head")
    nose = mesh.build_nose()
    nose.data.materials.append(mats["nose"])
    rig.bind_rigid(finalize(nose), skeleton, "nose")

    log(f"{animations.build(skeleton)} Animationen")

    bpy.ops.file.pack_all()
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=BLEND, compress=True)
    bpy.ops.export_scene.gltf(filepath=GLB, export_format="GLB", export_yup=True, export_tangents=True, export_normals=True,
                              export_texcoords=True, export_skins=True, export_def_bones=False, export_morph=True,
                              export_morph_normal=True, export_animations=True, export_animation_mode="ACTIONS",
                              export_optimize_animation_size=True, export_optimize_animation_keep_anim_armature=True,
                              export_image_format="AUTO")
    log(f"Export: {GLB} ({os.path.getsize(GLB) / 1e6:.1f} MB)")


main()
