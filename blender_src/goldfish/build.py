"""Baut den Baby-Goldfisch komplett neu: Mesh -> Schuppen -> Flossen -> Rig -> Animationen -> .blend + .glb

    blender -b --factory-startup --python blender_src/goldfish/build.py
oder ohne Blender-Installation:  pip install bpy && python blender_src/goldfish/build.py
"""
import os
import sys
import tempfile
import time

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(HERE, "fishbuild"))

import bpy  # noqa: E402
import numpy as np  # noqa: E402
import workshop as w  # noqa: E402

TARGET_FACES = 5000
TEXTURE_SIZE = int(os.environ.get("GOLDFISH_TEXTURE_SIZE", 1024))
GLB = os.path.join(REPO, "animals", "goldfish", "model", "goldfish.glb")
BLEND = os.path.join(HERE, "goldfish.blend")


def finalize(ob):
    w.mesh.set_co(ob.data, w.shape.proportions(w.mesh.get_co(ob.data)))
    return ob


def fin_material(img):
    m = w.materials.textured("goldfish_fin", img, .42, two_sided=True)
    nt = m.node_tree
    tex = next(n for n in nt.nodes if n.type == "TEX_IMAGE")
    b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    nt.links.new(tex.outputs["Alpha"], b.inputs["Alpha"])
    m.surface_render_method = "BLENDED"
    return m


def main():
    t0 = time.time()
    log = lambda s: print(f"[goldfish {time.time() - t0:5.1f}s] {s}", flush=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    os.makedirs(os.path.dirname(GLB), exist_ok=True)
    tmp = tempfile.mkdtemp(prefix="goldfish_tex_")
    mesh, rig, mouth, materials, textures = w.mesh, w.rig, w.mouth, w.materials, w.textures

    body = mesh.build_body(TARGET_FACES)
    lip_edge = mouth.cut(body)
    log(f"Koerper: {len(body.data.vertices)} Vertices")
    textures.unwrap(body)
    tex = w.scales.bake(body, TEXTURE_SIZE, tmp)
    co = mesh.get_co(body.data)
    lip = np.empty(len(co), int)
    body.data.attributes["lip"].data.foreach_get("value", lip)
    finalize(body)
    log("Schuppen fertig")

    mats = materials.simple()
    paint = lambda m, c: setattr(next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"], "default_value", (*c, 1))
    paint(mats["lid"], (.93, .165, .016))
    next(n for n in mats["lid"].node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Roughness"].default_value = .4
    body.data.materials.append(materials.body(tex))
    skeleton = rig.build_armature()
    rig.bind_weights(body, skeleton, w.skeleton.body_weights(co, lip))

    rim = mesh.build_eye_rim()
    rim.data.materials.append(mats["rim"])
    rim_co = mesh.get_co(rim.data)
    finalize(rim)
    for s, x in (("L", 1), ("R", -1)):
        rim.vertex_groups.new(name=f"eye_rim_{s}").add(np.nonzero(rim_co[:, 0] * x > 0)[0].tolist(), 1.0, "REPLACE")
    mouth_img, tongue_img = textures.mouth_textures(tmp)
    cavity, weights = mouth.build_cavity(*lip_edge)
    cavity.data.materials.append(materials.textured("fox_mouth", mouth_img, .62, two_sided=True))
    cavity_co = mesh.get_co(cavity.data)
    rig.bind_weights(finalize(cavity), None, weights)
    mesh.join([body, rim, cavity])
    rig.add_shape_keys(body, np.concatenate([co, rim_co, cavity_co]))
    tongue = mouth.build_tongue()
    tongue.data.materials.append(materials.textured("fox_tongue", tongue_img, .38))
    weights = mouth.tongue_weights(mesh.get_co(tongue.data))
    rig.bind_weights(finalize(tongue), skeleton, weights)

    eye_mat, lids = materials.eye(textures.eye_texture(tmp)), []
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
            rig.open_lid(lid, x, upper)
            rig.bind_rigid(finalize(lid), skeleton, f"eyelid_{part}_{s}")
            lids.append(lid)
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

    fin_mat, fins = fin_material(w.fins.texture(tmp)), []
    for fin, weights in w.fins.build():
        fin.data.materials.append(fin_mat)
        rig.bind_weights(finalize(fin), skeleton, weights)
        fins.append(fin)
    fins = mesh.join(fins)
    fins.name = fins.data.name = "goldfish_fins"
    log(f"Flossen: {len(fins.data.vertices)} Vertices; {len(skeleton.data.bones)} Knochen; {w.animations.build(skeleton)} Animationen")

    for things in (bpy.data.objects, bpy.data.meshes, bpy.data.materials, bpy.data.images, bpy.data.armatures):
        for thing in things:
            thing.name = thing.name.replace("arctic_fox", "goldfish").replace("fox_", "goldfish_")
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
