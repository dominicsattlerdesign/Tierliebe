"""PBR-Materialien, die 1:1 nach glTF exportierbar sind."""
import bpy


def _principled(name, color=(1, 1, 1), rough=.5, emission=None):
    m = bpy.data.materials.new(name)
    if m.node_tree is None:
        m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = 0
    if emission:
        b.inputs["Emission Color"].default_value = (1, 1, 1, 1)
        b.inputs["Emission Strength"].default_value = emission
    m.use_backface_culling = True
    return m, b, m.node_tree


def _tex(nt, img, x, y):
    n = nt.nodes.new("ShaderNodeTexImage")
    n.image, n.location = img, (x, y)
    return n


def _gltf_occlusion_group():
    g = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
    g.interface.new_socket("Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
    g.nodes.new("NodeGroupInput")
    return g


def body(tex):
    m, b, nt = _principled("fox_fur_body")
    nt.links.new(_tex(nt, tex["albedo"], -700, 300).outputs[0], b.inputs["Base Color"])
    orm = _tex(nt, tex["orm"], -900, 0)
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    sep.location = (-600, 0)
    nt.links.new(orm.outputs[0], sep.inputs[0])
    nt.links.new(sep.outputs[1], b.inputs["Roughness"])
    nt.links.new(sep.outputs[2], b.inputs["Metallic"])
    occ = nt.nodes.new("ShaderNodeGroup")
    occ.node_tree, occ.location = _gltf_occlusion_group(), (0, -300)
    nt.links.new(sep.outputs[0], occ.inputs[0])
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nm.location = (-400, -300)
    nt.links.new(_tex(nt, tex["normal"], -700, -300).outputs[0], nm.inputs["Color"])
    nt.links.new(nm.outputs[0], b.inputs["Normal"])
    return m


def eye(img):
    m, b, nt = _principled("fox_eye", rough=.06)
    nt.links.new(_tex(nt, img, -500, 300).outputs[0], b.inputs["Base Color"])
    return m


def textured(name, img, rough, two_sided=False):
    m, b, nt = _principled(name, rough=rough)
    nt.links.new(_tex(nt, img, -500, 300).outputs[0], b.inputs["Base Color"])
    m.use_backface_culling = not two_sided
    return m


def simple():
    lid = _principled("fox_eyelid", (.93, .90, .85), .9)[0]
    lid.use_backface_culling = False
    edge = _principled("fox_eyelid_edge", (.016, .009, .008), .45)[0]
    edge.use_backface_culling = False
    return {
        "nose": _principled("fox_nose", (.010, .008, .009), .26)[0],
        "teeth": _principled("fox_teeth", (.90, .86, .76), .28)[0],
        "lid": lid,
        "lid_edge": edge,
        "rim": _principled("fox_eye_rim", (.016, .009, .008), .85)[0],
        "lash": _principled("fox_eyelash", (.022, .012, .010), .55)[0],
        "glint": _principled("fox_eye_glint", (1, 1, 1), .3, 1.0)[0],
    }
