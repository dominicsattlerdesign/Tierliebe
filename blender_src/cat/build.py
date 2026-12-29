"""Baut die Katze komplett neu: Mesh -> UV/Texturen -> Rig -> Animationen -> .blend + .glb

    blender -b --factory-startup --python blender_src/cat/build.py
oder ohne Blender-Installation:  pip install bpy && python blender_src/cat/build.py
Nur die weiteren Fell- und Augenfarben (animals/cat/coats), das Modell bleibt wie es ist:  ... build.py --colors
"""
import os
import shutil
import sys
import tempfile
import time

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(HERE, "catbuild"))

import bpy  # noqa: E402
import numpy as np  # noqa: E402
import workshop as w  # noqa: E402

TARGET_FACES = 8000
TEXTURE_SIZE = int(os.environ.get("CAT_TEXTURE_SIZE", 1024))      # so gross ist es nie im Bild wie der Fuchs
GLB = os.path.join(REPO, "animals", "cat", "model", "cat.glb")
COATS = os.path.join(REPO, "animals", "cat", "coats")
BLEND = os.path.join(HERE, "cat.blend")


def finalize(ob):
    w.mesh.set_co(ob.data, w.shape.proportions(w.mesh.get_co(ob.data)))
    return ob


def colors(plain, body, tmp):
    """Dieselbe Textur in allen anderen Farben; Silber und Gruen stecken im Modell."""
    os.makedirs(COATS, exist_ok=True)
    shape = w.cat_shape
    for name in shape.COATS:
        shape.wear(name)
        tex = {"albedo": plain.copy()}
        w.fur_looks.color_fur(tex, body, TEXTURE_SIZE, tmp)
        shutil.copy(os.path.join(tmp, "hamster_body_albedo.png"), os.path.join(tmp if name == "silver" else COATS, f"coat_{name}.png"))
        # Lidfarbe fuer game/data/animals/cat.tres: das Fell knapp ueber dem Auge
        over_eye = w.shape.tint(np.array([[.125, -.345, .752], [-.125, -.345, .752], [.16, -.31, .752], [-.16, -.31, .752]])).mean(0)
        print(name, "Lid", np.round(over_eye ** 2.2 * [.73, .70, .65], 3).tolist(), tmp)
    for color in w.looks.EYES:
        if color != "green":
            w.looks.eye_texture(COATS, 512, color)


def main():
    t0 = time.time()
    log = lambda s: print(f"[cat {time.time() - t0:5.1f}s] {s}", flush=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    os.makedirs(os.path.dirname(GLB), exist_ok=True)
    tmp = tempfile.mkdtemp(prefix="cat_tex_")
    mesh, rig, mouth, materials, textures = w.mesh, w.rig, w.mouth, w.materials, w.textures

    body = mesh.build_body(TARGET_FACES)
    lip_edge = mouth.cut(body)
    log(f"Koerper: {len(body.data.vertices)} Vertices")
    textures.unwrap(body)
    tex = textures.body_textures(body, TEXTURE_SIZE, tmp)
    if "--colors" in sys.argv:
        return colors(tex["albedo"], body, tmp)
    w.fur_looks.color_fur(tex, body, TEXTURE_SIZE, tmp)
    sdf_co = mesh.get_co(body.data)
    textures.body_fur(body)
    eye_img = w.looks.eye_texture(tmp)
    mouth_img, tongue_img = textures.mouth_textures(tmp)
    log("Texturen fertig")

    mats = materials.simple()
    paint = lambda m, c: setattr(next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"], "default_value", (*c, 1))
    paint(mats["nose"], (.82, .36, .37))
    paint(mats["lid"], w.shape.LID)
    body.data.materials.append(materials.body(tex))
    skeleton = rig.build_armature()
    log(f"Skelett: {len(skeleton.data.bones)} Knochen, Vertices ohne Auto-Gewicht: {rig.bind_body(body, skeleton, sdf_co)}")

    rim = mesh.build_eye_rim()
    rim.data.materials.append(mats["rim"])
    rim_co = mesh.get_co(rim.data)
    finalize(rim)
    for s, x in (("L", 1), ("R", -1)):
        rim.vertex_groups.new(name=f"eye_rim_{s}").add(np.nonzero(rim_co[:, 0] * x > 0)[0].tolist(), 1.0, "REPLACE")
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

    eye_mat, lids = materials.eye(eye_img), []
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
            centre = w.shape.EYE_C * [x, 1, 1]                             # groessere Augen: etwas Abstand zu den Glanzpunkten
            mesh.set_co(lid.data, centre + (mesh.get_co(lid.data) - centre) * 1.010)
            textures.lid_fur(lid, x, upper)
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
    nose = mesh.build_nose()
    w.fur_looks.small_nose(nose)
    nose.data.materials.append(mats["nose"])
    rig.bind_rigid(finalize(nose), skeleton, "nose")
    hairs = w.looks.whiskers()
    hairs.data.materials.append(materials._principled("fox_whisker", (.94, .93, .90), .5)[0])
    rig.bind_rigid(finalize(hairs), skeleton, "head")
    log(f"{w.clips.build(skeleton)} Animationen, Tempo {w.postures.WALK_SPEED:.3f} / {w.postures.RUN_SPEED:.3f} m/s, schleichend {w.own.SNEAK_SPEED:.3f}")

    for things in (bpy.data.objects, bpy.data.meshes, bpy.data.materials, bpy.data.images, bpy.data.armatures):
        for thing in things:
            thing.name = thing.name.replace("arctic_fox", "cat").replace("fox_", "cat_").replace("hamster_", "cat_")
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
