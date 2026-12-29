"""Baut den Baby-Ara komplett neu: Mesh -> Federkleid -> Schnabel -> Federn -> Rig -> Animationen -> .blend + .glb

    blender -b --factory-startup --python blender_src/parrot/build.py
oder ohne Blender-Installation:  pip install bpy && python blender_src/parrot/build.py
"""
import os
import sys
import tempfile
import time

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(HERE, "birdbuild"))

import bpy  # noqa: E402
import numpy as np  # noqa: E402
import workshop as w  # noqa: E402

TARGET_FACES = 5000
TEXTURE_SIZE = int(os.environ.get("PARROT_TEXTURE_SIZE", 1024))
GLB = os.path.join(REPO, "animals", "parrot", "model", "parrot.glb")
BLEND = os.path.join(HERE, "parrot.blend")


def finalize(ob):
    w.mesh.set_co(ob.data, w.shape.proportions(w.mesh.get_co(ob.data)))
    return ob


def main():
    t0 = time.time()
    log = lambda s: print(f"[parrot {time.time() - t0:5.1f}s] {s}", flush=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    os.makedirs(os.path.dirname(GLB), exist_ok=True)
    tmp = tempfile.mkdtemp(prefix="parrot_tex_")
    mesh, rig, materials, textures = w.mesh, w.rig, w.materials, w.textures

    body = mesh.build_body(TARGET_FACES)
    log(f"Koerper: {len(body.data.vertices)} Vertices")
    textures.unwrap(body)
    tex = w.coat.bake(body, TEXTURE_SIZE, tmp)
    co = mesh.get_co(body.data)
    finalize(body)
    log("Federkleid fertig")

    mats = materials.simple()
    lid = next(n for n in mats["lid"].node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    lid.inputs["Base Color"].default_value = (.93, .80, .72, 1)
    lid.inputs["Roughness"].default_value = .7
    skin = materials._principled("parrot_foot", (.130, .110, .118), .62)[0]
    claw = materials._principled("parrot_claw", (.018, .014, .014), .40)[0]
    horn = materials._principled("parrot_beak_lower", (.030, .023, .023), .38)[0]
    throat = materials._principled("parrot_throat", (.230, .045, .050), .80)[0]
    tongue_mat = materials._principled("parrot_tongue", (.560, .260, .260), .45)[0]
    beak_mat = materials.textured("parrot_beak", w.beak.texture(tmp), .34)
    feather = materials.textured("parrot_feather", w.plumage.texture(tmp), .72, two_sided=True)

    body.data.materials.append(materials.body(tex))
    skeleton = rig.build_armature()
    rig.bind_weights(body, skeleton, w.skeleton.body_weights(co))
    rim = mesh.build_eye_rim()
    rim.data.materials.append(mats["rim"])
    rim_co = mesh.get_co(rim.data)
    finalize(rim)
    for s, x in (("L", 1), ("R", -1)):
        rim.vertex_groups.new(name=f"eye_rim_{s}").add(np.nonzero(rim_co[:, 0] * x > 0)[0].tolist(), 1.0, "REPLACE")
    mesh.join([body, rim])
    rig.add_shape_keys(body, np.concatenate([co, rim_co]))

    parts = []
    for (ob, weights), used in ((w.beak.upper(), [beak_mat]), (w.beak.lower(), [horn]), (w.beak.throat(), [throat]), (w.beak.tongue(), [tongue_mat]),
                                (w.beak.foot(1), [skin, claw]), (w.beak.foot(-1), [skin, claw])):
        for m in used:
            ob.data.materials.append(m)
        rig.bind_weights(finalize(ob), skeleton, weights)
        parts.append(ob)
    parts = mesh.join(parts)
    parts.name = parts.data.name = "parrot_beak_feet"

    plumes = []
    for ob, weights in (w.plumage.wing(1), w.plumage.wing(-1), w.plumage.tail(), w.plumage.crest()):
        ob.data.materials.append(feather)
        rig.bind_weights(finalize(ob), skeleton, weights)
        plumes.append(ob)
    plumes = mesh.join(plumes)
    plumes.name = plumes.data.name = "parrot_feathers"

    eye_mat, lids = materials.eye(textures.eye_texture(tmp)), []
    for s, x in (("L", 1), ("R", -1)):
        eye = mesh.build_eye(x, f"arctic_fox_eye_{s}")
        eye.data.materials.append(eye_mat)
        rig.bind_rigid(finalize(eye), skeleton, f"eye_{s}")
        for part in ("upper", "lower"):
            upper = part == "upper"
            ob = mesh.build_lid(x, upper, f"lid_{part}_{s}")
            ob.data.materials.append(mats["lid"])
            ob.data.materials.append(mats["lid_edge"])
            uv = ob.data.uv_layers[0].data
            for p in ob.data.polygons:
                p.material_index = int(upper and max(uv[i].uv[1] for i in p.loop_indices) < .11)
            rig.open_lid(ob, x, upper)
            rig.bind_rigid(finalize(ob), skeleton, f"eyelid_{part}_{s}")
            lids.append(ob)
    lids = mesh.join(lids)
    lids.name = lids.data.name = "arctic_fox_eyelids"
    lash, weights = w.lashes.build()
    lash.data.materials.append(mats["lash"])
    lash_co = mesh.get_co(lash.data)
    rig.bind_weights(finalize(lash), skeleton, weights)
    rig.add_shape_keys(lash, lash_co)
    glints = mesh.build_glints()
    glints.data.materials.append(mats["glint"])
    rig.bind_rigid(finalize(glints), skeleton, "head")
    log(f"Federn: {len(plumes.data.vertices)} Vertices; {len(skeleton.data.bones)} Knochen; {w.animations.build(skeleton)} Animationen")

    for things in (bpy.data.objects, bpy.data.meshes, bpy.data.materials, bpy.data.images, bpy.data.armatures):
        for thing in things:
            thing.name = thing.name.replace("arctic_fox", "parrot").replace("fox_", "parrot_")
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
