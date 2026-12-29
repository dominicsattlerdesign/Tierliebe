"""Baut eine der weiteren Fischarten komplett neu.

    python blender_src/fish/build.py guppy        (oder betta, neon, platy, cory)
"""
import os
import sys
import tempfile
import time

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
NAME = sys.argv[-1]

import bpy  # noqa: E402
import numpy as np  # noqa: E402
from kit import load, w  # noqa: E402

TARGET_FACES = 3800
GLB = os.path.join(REPO, "animals", NAME, "model", f"{NAME}.glb")


def finalize(ob):
    w.mesh.set_co(ob.data, w.shape.proportions(w.mesh.get_co(ob.data)))
    return ob


def shader(m):
    return next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")


def main():
    t0 = time.time()
    log = lambda s: print(f"[{NAME} {time.time() - t0:5.1f}s] {s}", flush=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    kind = load(NAME)
    from kit import fins, skin
    os.makedirs(os.path.dirname(GLB), exist_ok=True)
    tmp = tempfile.mkdtemp(prefix=f"{NAME}_tex_")
    mesh, rig, mouth, materials, textures = w.mesh, w.rig, w.mouth, w.materials, w.textures

    body = mesh.build_body(TARGET_FACES)
    lip_edge = mouth.cut(body)
    textures.unwrap(body)
    tex = skin.bake(kind, NAME, body, int(os.environ.get("FISH_TEXTURE_SIZE", 768)), tmp)
    co = mesh.get_co(body.data)
    lip = np.empty(len(co), int)
    body.data.attributes["lip"].data.foreach_get("value", lip)
    finalize(body)
    log(f"Koerper: {len(co)} Vertices")

    mats = materials.simple()
    shader(mats["lid"]).inputs["Base Color"].default_value = (*kind.LID, 1)
    shader(mats["lid"]).inputs["Roughness"].default_value = .4
    skin_mat = materials.body(tex)
    if "glow" in tex:
        node = skin_mat.node_tree.nodes.new("ShaderNodeTexImage")
        node.image = tex["glow"]
        skin_mat.node_tree.links.new(node.outputs[0], shader(skin_mat).inputs["Emission Color"])
        shader(skin_mat).inputs["Emission Strength"].default_value = 1.
    body.data.materials.append(skin_mat)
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

    fin_mat = materials.textured("fox_fin", fins.texture(NAME, tmp, kind.fin_paint), .42, two_sided=True)
    image = next(n for n in fin_mat.node_tree.nodes if n.type == "TEX_IMAGE")
    fin_mat.node_tree.links.new(image.outputs["Alpha"], shader(fin_mat).inputs["Alpha"])
    fin_mat.surface_render_method = "BLENDED"
    sails = []
    for fin, weights in kind.sails():
        fin.data.materials.append(fin_mat)
        rig.bind_weights(finalize(fin), skeleton, weights)
        sails.append(fin)
    sails = mesh.join(sails)
    sails.name = sails.data.name = f"{NAME}_fins"
    for thing, weights, color in getattr(kind, "extras", lambda: [])():
        m = materials._principled("fox_extra", color, .5)[0]
        thing.data.materials.append(m)
        rig.bind_weights(finalize(thing), skeleton, weights)
    clips = w.animations.build(skeleton)
    for make in getattr(kind, "MORE_CLIPS", []):
        make(skeleton)
        skeleton.animation_data.action = None
        clips += 1
    log(f"Flossen: {len(sails.data.vertices)} Vertices; {len(skeleton.data.bones)} Knochen; {clips} Animationen")

    for things in (bpy.data.objects, bpy.data.meshes, bpy.data.materials, bpy.data.images, bpy.data.armatures):
        for thing in things:
            thing.name = thing.name.replace("arctic_fox", NAME).replace("fox_", f"{NAME}_")
    bpy.ops.export_scene.gltf(filepath=GLB, export_format="GLB", export_yup=True, export_tangents=True, export_normals=True,
                              export_texcoords=True, export_skins=True, export_def_bones=False, export_morph=True,
                              export_morph_normal=True, export_animations=True, export_animation_mode="ACTIONS",
                              export_optimize_animation_size=True, export_optimize_animation_keep_anim_armature=True,
                              export_image_format="AUTO")
    log(f"Export: {GLB} ({os.path.getsize(GLB) / 1e6:.1f} MB)")


main()
