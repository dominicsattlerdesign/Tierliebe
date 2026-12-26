"""Farben und Kleinteile, die nur der Hamster hat: goldenes Fell, dunkle Knopfaugen, rosa Nase, Nagezaehne."""
import bmesh
import bpy
import numpy as np
from . import mesh, mouth, shape, textures
from .mesh import get_co
from .sdf import smoothstep


def _pixels(img):
    px = np.empty(img.size[0] * img.size[1] * 4, np.float32)
    img.pixels.foreach_get(px)
    return px.reshape(img.size[1], img.size[0], 4)


def color_fur(tex, body, size, folder):
    """Faerbt das weisse Grundfell ein. Dunkle Linien (Mund, Lidrand) bleiben, um die Nase wird es rosa."""
    co = get_co(body.data)
    nose = np.linalg.norm((shape.mirror(co) - shape.NOSE_C) / [1.25, 1, 1], axis=1)
    buf, mask = textures.rasterize(body.data, size, np.concatenate([co, nose[:, None]], 1))
    old = _pixels(tex["albedo"])[mask][:, :3]
    p, nose = buf[mask][:, :3], buf[mask][:, 3]
    line = smoothstep(.010, .004, shape.mouth_distance(p))
    new = np.clip(old * 1.03, 0, 1) * shape.tint(p)
    near = (smoothstep(.034, .022, nose) * (1 - line))[:, None]
    new = new * (1 - near) + shape.PINK * np.array([.96, .93, .93]) * near
    img = np.empty((size, size, 3), np.float32)
    img[:] = shape.GOLD
    img[mask] = new
    bpy.data.images.remove(tex["albedo"])
    tex["albedo"] = textures.save_png("hamster_body_albedo", textures.dilate(img, mask), folder)


def eye_texture(folder):
    """Dieselben Augen wie der Fuchs, nur fast schwarzbraun."""
    img = textures.eye_texture(folder)
    px = _pixels(img)[..., :3]
    y, x = np.mgrid[0:px.shape[0], 0:px.shape[1]] / px.shape[0] - .5
    inside = smoothstep(79, 72, np.degrees(np.hypot(x, y) * 2 * np.pi))[..., None]
    bpy.data.images.remove(img)
    return textures.save_png("hamster_eye_albedo", px * (1 - inside) + px * inside * np.array([.60, .52, .50]), folder)


def small_nose(ob):
    co = get_co(ob.data)
    mesh.set_co(ob.data, shape.NOSE_C + [0, .004, 0] + (co - shape.NOSE_C) * [.74, .80, .72])


def build_teeth(edge, side):
    """Zwei kleine Nagezaehne oben, zwei winzige unten."""
    bm = bmesh.new()
    upper = bm.verts.layers.int.new("upper")
    for s in (1, -1):
        at = side == s
        order = np.argsort(edge[at, 0])
        ex, ey = edge[at, 0][order], edge[at, 1][order]
        for x in (-.0052, .0052):
            r, h = (.0050, .0150) if s > 0 else (.0042, .0080)
            root = np.array([x, np.interp(x, ex, ey) + (.0105 if s > 0 else .0140), mouth.lip_line(x) + s * .003])
            for v in bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=8, radius=1)["verts"]:
                down = (1 - v.co.z) / 2
                v.co = root + np.array([np.sign(v.co.x) * abs(v.co.x) ** .7 * r, v.co.y * r * .55, -s * (down * h - .002)])
                v[upper] = int(s > 0)
    ob = mesh._finish(bm, "arctic_fox_teeth")
    up = np.array([d.value for d in ob.data.attributes["upper"].data], float)
    co = get_co(ob.data)
    jaw = (1 - up) * mouth.jaw_share(co, np.full(len(co), -1))
    return ob, {"head": 1 - jaw, "jaw": jaw}
