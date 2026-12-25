"""UVs, Fell-Attribute und Texturen (Albedo, Normal, ORM, Auge, 3D-Straehnenmuster)."""
import os
import bpy
import numpy as np
from . import shape
from .mesh import activate, get_co, set_co, smooth_normals
from .sdf import normalize, smoothstep

FUR_WARM = np.array([.925, .875, .805])
FUR_WHITE = np.array([.985, .972, .950])
SKIN_DARK = np.array([.150, .100, .090])
EAR_PINK = np.array([.930, .735, .700])
PAD = np.array([.560, .400, .390])


def unwrap(ob):
    activate(ob)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=np.radians(55), island_margin=.004, area_weight=.3)
    bpy.ops.object.mode_set(mode="OBJECT")
    ob.data.uv_layers[0].name = "UVMap"


def _loops(me, layer=0):
    vi = np.empty(len(me.loops), int)
    me.loops.foreach_get("vertex_index", vi)
    uv = np.empty(len(me.loops) * 2)
    me.uv_layers[layer].data.foreach_get("uv", uv)
    return vi, uv.reshape(-1, 2)


def write_fur_layers(ob, rest, length, direction):
    """UV1 = Fellrichtung im Tangentenraum, UV2/UV3 = Ruheposition xyz + Felllaenge.

    V wird beim glTF-Export gespiegelt (v -> 1-v), deshalb liegt hier 1-Wert in V.
    """
    me = ob.data
    me.calc_tangents(uvmap="UVMap")
    vi, _ = _loops(me)
    t = np.empty(len(vi) * 3); me.loops.foreach_get("tangent", t); t = t.reshape(-1, 3)
    b = np.empty(len(vi) * 3); me.loops.foreach_get("bitangent", b); b = b.reshape(-1, 3)
    d = direction[vi]
    sets = {"fur_comb": np.stack([np.sum(d * t, 1), 1 - np.sum(d * b, 1)], 1),
            "fur_rest_xy": np.stack([rest[vi, 0], 1 - rest[vi, 1]], 1),
            "fur_rest_z_len": np.stack([rest[vi, 2], 1 - length[vi]], 1)}
    me.free_tangents()
    for name, data in sets.items():
        me.uv_layers.new(name=name).data.foreach_set("uv", data.ravel())
    me.uv_layers.active_index = 0


def body_fur(ob):
    """Fell-Attribute des Koerpers; bringt das Mesh dabei auf die endgueltigen Proportionen."""
    co = get_co(ob.data)
    n = smooth_normals(co)
    length, direction = shape.fur_length(co, n), shape.comb(co, n)
    rest = shape.proportions(co)
    set_co(ob.data, rest)
    write_fur_layers(ob, rest, length, direction)


def lid_fur(ob, side, upper):
    """Kurzes Fell auf dem geschlossenen Lid, zur Lidkante hin auslaufend."""
    co = get_co(ob.data)
    c = shape.EYE_C * [side, 1, 1]
    vi, uv = _loops(ob.data)
    u, v = np.zeros(len(co)), np.zeros(len(co))
    u[vi], v[vi] = uv[:, 0], uv[:, 1]
    length = .0065 * smoothstep(.05, .22, v) * smoothstep(.0, .12, u) * smoothstep(1., .88, u)
    n = normalize(co - c)
    d = np.tile([0, 0, -1. if upper else 1.], (len(co), 1))
    d = normalize(d - n * np.sum(d * n, 1, keepdims=True))
    write_fur_layers(ob, co, length, d)


def rasterize(me, size, attrs):
    """Vertex-Attribute (V,K) in den UV-Raum rastern -> (size,size,K), Maske."""
    vi, uv = _loops(me)
    me.calc_loop_triangles()
    tri = np.empty(len(me.loop_triangles) * 3, int)
    me.loop_triangles.foreach_get("loops", tri)
    tri = tri.reshape(-1, 3)
    out = np.zeros((size, size, attrs.shape[1]), np.float32)
    mask = np.zeros((size, size), bool)
    inside = np.zeros((size, size), bool)       # echte Treffer haben Vorrang vor dem Randueberstand
    overlap = 0
    px = uv * size - .5
    for a, b, c in tri:
        A, B, C = px[a], px[b], px[c]
        lo = np.maximum(np.floor(np.minimum(np.minimum(A, B), C)).astype(int) - 1, 0)
        hi = np.minimum(np.ceil(np.maximum(np.maximum(A, B), C)).astype(int) + 2, size)
        den = (B[1] - C[1]) * (A[0] - C[0]) + (C[0] - B[0]) * (A[1] - C[1])
        if abs(den) < 1e-9:
            continue
        y, x = np.mgrid[lo[1]:hi[1], lo[0]:hi[0]]
        w0 = ((B[1] - C[1]) * (x - C[0]) + (C[0] - B[0]) * (y - C[1])) / den
        w1 = ((C[1] - A[1]) * (x - C[0]) + (A[0] - C[0]) * (y - C[1])) / den
        w2 = 1 - w0 - w1
        wmin = np.minimum(np.minimum(w0, w1), w2)
        cell = inside[lo[1]:hi[1], lo[0]:hi[0]]
        overlap += int((cell & (wmin > .02)).sum())
        m = (wmin >= 0) | ((wmin > -.05) & ~cell)
        cell |= wmin >= 0
        val = w0[m, None] * attrs[vi[a]] + w1[m, None] * attrs[vi[b]] + w2[m, None] * attrs[vi[c]]
        out[y[m], x[m]] = val
        mask[y[m], x[m]] = True
    print(f"UV-Ueberlappung: {overlap} Texel von {int(mask.sum())}")
    return out, mask


def dilate(img, mask, n=12):
    """UV-Inseln nach aussen erweitern, damit Mipmaps keine Naehte zeigen."""
    img, mask = img.copy(), mask.copy()
    for _ in range(n):
        for ax, s in ((0, 1), (0, -1), (1, 1), (1, -1)):
            src, sm = np.roll(img, s, ax), np.roll(mask, s, ax)
            m = sm & ~mask
            img[m] = src[m]
            mask |= sm
    return img


def _noise3(p, vol):
    """Trilineares, kachelbares 3D-Rauschen."""
    s = vol.shape[0]
    i = np.floor(p).astype(np.int32)
    f = (p - i).astype(np.float32)
    f = f * f * (3 - 2 * f)
    r = 0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = np.abs(1 - dx - f[:, 0]) * np.abs(1 - dy - f[:, 1]) * np.abs(1 - dz - f[:, 2])
                r = r + w * vol[(i[:, 0] + dx) % s, (i[:, 1] + dy) % s, (i[:, 2] + dz) % s]
    return r


def save_png(name, rgb, folder, data=False):
    h, w = rgb.shape[:2]
    img = bpy.data.images.new(name, w, h, alpha=False, is_data=data)
    if data:
        img.colorspace_settings.name = "Non-Color"
    px = np.ones((h, w, 4), np.float32)
    px[..., :3] = np.clip(rgb, 0, 1)
    img.pixels.foreach_set(px.ravel())
    img.filepath_raw = os.path.join(folder, name + ".png")
    img.file_format = "PNG"
    img.save()
    return img


def body_textures(ob, size, folder):
    me = ob.data
    co = get_co(me)
    n = smooth_normals(co)
    length, direction, ao = shape.fur_length(co, n), shape.comb(co, n), shape.ambient_occlusion(co, n)
    w = shape.region_weights(co)
    ear_l = shape.ear_local(shape.mirror(co))
    ear_in = w["ear"] * smoothstep(.004, -.014, shape.d_ear_cup(ear_l)) * smoothstep(-.012, .006, ear_l[:, 1]) \
        * smoothstep(.0, .03, ear_l[:, 2])
    buf, mask = rasterize(me, size, np.concatenate([co, n, direction, length[:, None], ao[:, None], ear_in[:, None], w["tail"][:, None]], 1))
    f = buf[mask]
    p, nn, d = f[:, :3], normalize(f[:, 3:6]), normalize(f[:, 6:9])
    ln, ao, ear, tail = f[:, 9], f[:, 10], f[:, 11], f[:, 12]
    q = shape.mirror(p)

    # Gekaemmte Straehnen: Rauschen entlang der Fellrichtung verwischen (LIC)
    vol = np.random.default_rng(7).random((64, 64, 64)).astype(np.float32)
    fine, coarse = 0, 0
    steps = np.linspace(-1, 1, 9)
    for s in steps:
        fine = fine + _noise3((p + d * s * .016) * 330, vol)
        coarse = coarse + _noise3((p + d * s * .045) * 95 + 11.3, vol)
    std = lambda v: np.clip((v / len(steps) - .5) * 3.2 + .5, 0, 1)
    fine, coarse = std(fine), std(coarse)
    hgt = .45 * fine + .55 * coarse
    furry = smoothstep(.002, .012, ln)

    # Farbe
    warm = .12 + .35 * (1 - hgt) * furry + .35 * smoothstep(.0, -.8, nn[:, 2])
    warm = np.clip(warm - .25 * tail * smoothstep(.55, .75, p[:, 2]), 0, 1)
    col = FUR_WHITE + (FUR_WARM - FUR_WHITE) * warm[:, None]

    def blend(c, m):
        nonlocal col
        col = col + (np.asarray(c) - col) * np.clip(m, 0, 1)[:, None]

    blend(EAR_PINK, .62 * ear)
    front = smoothstep(-.22, -.28, p[:, 1])
    blush = np.exp(-((q[:, 0] - .165) / .045) ** 2 - ((p[:, 2] - .555) / .028) ** 2) * front
    blend([.965, .760, .715], .30 * blush)
    pads = smoothstep(-.75, -.92, nn[:, 2]) * smoothstep(.016, .006, p[:, 2])
    blend(PAD, .9 * pads)
    eye = np.linalg.norm(q - shape.EYE_C, axis=1) - shape.SOCKET_R
    blend(SKIN_DARK, smoothstep(.0065, .0035, eye))                          # dunkler Lidrand
    nose = np.linalg.norm((q - shape.NOSE_C) / [1.25, 1, 1], axis=1)
    blend(SKIN_DARK, .85 * smoothstep(.034, .028, nose))
    md = shape.mouth_distance(p)
    blend([.70, .52, .49], .55 * smoothstep(.0095, .002, md))
    blend(SKIN_DARK, smoothstep(.0042, .0022, md))

    # Normalmap aus Hoehenfeld. Pixelgroesse in Weltmass ueber lokale UV-Ableitung der Position.
    H = np.zeros((size, size), np.float32)
    H[mask] = (hgt * .0032 * furry - .0035 * smoothstep(.007, .001, md))
    P = dilate(buf[..., :3], mask, 2)
    H = dilate(H, mask, 2)
    dx = np.linalg.norm(np.roll(P, -1, 1) - np.roll(P, 1, 1), axis=2)[mask]
    dy = np.linalg.norm(np.roll(P, -1, 0) - np.roll(P, 1, 0), axis=2)[mask]
    ref_x, ref_y = np.median(dx), np.median(dy)
    gx = (np.roll(H, -1, 1) - np.roll(H, 1, 1))[mask] / np.clip(dx, ref_x * .5, ref_x * 2)
    gy = (np.roll(H, -1, 0) - np.roll(H, 1, 0))[mask] / np.clip(dy, ref_y * .5, ref_y * 2)
    nt = normalize(np.stack([-np.clip(gx, -1, 1), -np.clip(gy, -1, 1), np.ones_like(gx)], 1))

    def image(vals, fill):
        im = np.empty((size, size, 3), np.float32)
        im[:] = fill
        im[mask] = vals
        return dilate(im, mask)

    # Um die Augen kaum Verschattung: Schatten an den inneren Ecken wirken wie Stirnrunzeln
    ao = ao + (1 - ao) * .85 * smoothstep(.060, .015, eye)
    ao = np.clip(ao * (.86 + .14 * hgt), 0, 1)
    rough = np.clip(.88 - .35 * smoothstep(.006, .003, md), 0, 1)
    return {
        "albedo": save_png("fox_body_albedo", image(col, FUR_WHITE), folder),
        "normal": save_png("fox_body_normal", image(nt * .5 + .5, (.5, .5, 1)), folder, True),
        "orm": save_png("fox_body_orm", image(np.stack([ao, rough, np.zeros_like(ao)], 1), (1, .88, 0)), folder, True),
    }


def eye_texture(folder, size=1024):
    y, x = np.mgrid[0:size, 0:size]
    x, y = (x + .5) / size - .5, (y + .5) / size - .5
    a = np.degrees(np.hypot(x, y) * 2 * np.pi)                                # Winkel zur Blickachse
    th = np.arctan2(y, x)
    up = np.sin(th) * np.clip(a / 45, 0, 1)
    rng = np.random.default_rng(3)
    fib = sum(rng.uniform(.3, 1) * np.sin(th * k + rng.uniform(0, 6.3)) for k in (17, 29, 41, 58, 73, 97)) / 6
    # Fast das ganze Auge ist Iris: Weisse Raender wirken aufgerissen, dunkle Knopfaugen niedlich.
    white, iris_r, pupil_r = np.array([.62, .55, .51]), 74.0, 33.0
    top, low = np.array([.170, .090, .062]), np.array([.660, .390, .225])
    iris = top + (low - top) * smoothstep(.35, -1.0, up)[..., None]
    iris = iris * (1 + .14 * fib * smoothstep(pupil_r, pupil_r + 14, a))[..., None]
    iris = iris * (1 - .75 * smoothstep(iris_r - 22, iris_r, a))[..., None]     # weicher, dunkler Irisrand
    m = smoothstep(pupil_r + 9, pupil_r - 5, a)[..., None]                    # weicher Pupillenrand
    col = iris * (1 - m) + np.array([.030, .018, .018]) * m
    m = smoothstep(iris_r - 3, iris_r + 4, a)[..., None]
    col = col * (1 - m) + white * m
    col = col * (1 - .35 * smoothstep(22, 62, np.sin(th) * a))[..., None]     # Schatten des Oberlids
    return save_png("fox_eye_albedo", col, folder)


def _ramp(t, stops):
    """Farbverlauf: stops = [(Position, Farbe)]."""
    pos = [p for p, _ in stops]
    return np.stack([np.interp(t, pos, [c[k] for _, c in stops]) for k in range(3)], -1)


def mouth_textures(folder, size=256):
    """Mundhoehle (Lippe -> Zahnfleisch -> dunkler Rachen, Gaumenfalten) und Zunge (Furche, Papillen)."""
    v, u = (np.mgrid[0:size, 0:size] + .5) / size                       # Zeile 0 = v 0
    cavity = _ramp(v, [(0, (.17, .11, .10)), (.08, (.30, .13, .12)), (.20, (.70, .31, .31)), (.42, (.60, .21, .22)),
                       (.66, (.44, .09, .10)), (1, (.17, .02, .03))])
    palate = (u < .5) * smoothstep(.25, .4, v) * smoothstep(.95, .7, v)
    cavity *= (1 - .16 * palate * (.5 + .5 * np.sin(v * 75 + 2.5 * np.cos(u * 4 * np.pi))))[..., None]
    cavity *= (1 - .10 * (u > .5) * smoothstep(.3, .6, v))[..., None]

    tongue = _ramp(v, [(0, (.42, .16, .18)), (.35, (.72, .37, .39)), (.70, (.89, .56, .56)), (1, (.93, .62, .61))])
    x = np.cos(2 * np.pi * u)                                            # quer ueber die Zunge, oben fuer u < .5
    top = u < .5
    groove = np.exp(-(x / .13) ** 2) * top * smoothstep(1., .80, v)
    tongue *= (1 - .20 * groove)[..., None]
    tongue *= (1 - .10 * smoothstep(.6, 1., np.abs(x)) - .16 * ~top)[..., None]
    rng = np.random.default_rng(3)
    dots = rng.random((size // 2, size // 2)).repeat(2, 0).repeat(2, 1)
    tongue *= (1 + .07 * (dots - .5) * top)[..., None]
    return save_png("fox_mouth", cavity, folder), save_png("fox_tongue", tongue, folder)


def strand_volume(path, n=64, cells=10, cols=8, seed=5):
    """Kachelbares Worley-Volumen fuer den Fell-Shader (R = Naehe zum Halm, G = Zufall je Halm), als Schichtbild."""
    rng = np.random.default_rng(seed)
    pts = rng.random((cells, cells, cells, 3))
    rnd = rng.random((cells, cells, cells))
    g = (np.arange(n) + .5) / n * cells
    p = np.stack(np.meshgrid(g, g, g, indexing="ij"), -1).reshape(-1, 3)
    base = np.floor(p).astype(int)
    best, val = np.full(len(p), 9.), np.zeros(len(p))
    for o in np.ndindex(3, 3, 3):
        c = base + np.array(o) - 1
        w = c % cells
        dist = np.linalg.norm(c + pts[w[:, 0], w[:, 1], w[:, 2]] - p, axis=1)
        m = dist < best
        best[m], val[m] = dist[m], rnd[w[m, 0], w[m, 1], w[m, 2]]
    vol = np.stack([np.clip(1 - best / 1.0, 0, 1), val, np.zeros(len(p))], -1).reshape(n, n, n, 3)
    rows = n // cols
    sheet = np.zeros((rows * n, cols * n, 3), np.float32)
    for z in range(n):
        r, c = divmod(z, cols)
        sheet[r * n:(r + 1) * n, c * n:(c + 1) * n] = vol[:, :, z].transpose(1, 0, 2)
    img = save_png(os.path.basename(path)[:-4], sheet[::-1], os.path.dirname(path), True)
    bpy.data.images.remove(img)
