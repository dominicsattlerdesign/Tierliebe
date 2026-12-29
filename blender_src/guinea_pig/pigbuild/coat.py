"""Haarkleid: Der lange Mantel haengt am Rumpf, nicht an den Beinen, die sich darunter bewegen."""
import bmesh
import bpy
import numpy as np
from . import mesh, rig, shape
from .mesh import get_co
from .sdf import gradient, normalize, smoothstep


def bind(body, skeleton, co):
    """Die Knochenbindung rechnet mit der Haut allein; lose Straehnen wuerden sie stoeren."""
    skin = body.copy()
    skin.data = body.data.copy()
    bpy.context.collection.objects.link(skin)
    bm = bmesh.new()
    bm.from_mesh(skin.data)
    bm.verts.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=bm.verts[_first:], context="VERTS")
    bm.to_mesh(skin.data)
    bm.free()
    empty = rig.bind_body(skin, skeleton, co[:_first])
    calm_weights(skin, body, co)
    bpy.data.objects.remove(skin)
    body.parent = skeleton
    body.modifiers.new("Armature", "ARMATURE").object = skeleton
    return empty


def calm_weights(skin, body, co):
    names = [g.name for g in skin.vertex_groups]
    ix = {k: i for i, k in enumerate(names)}
    W = np.zeros((len(co), len(names)))
    for v in skin.data.vertices:
        for g in v.groups:
            W[v.index, g.group] = g.weight
    q = shape.mirror(co)
    legs = np.minimum(shape.d_leg_front(q), shape.d_leg_hind(q))
    # 1 = Haar, 0 = Pfote; die Pfoten schauen unten und vorn heraus
    hair = np.maximum(smoothstep(.004, .022, legs), smoothstep(.085, .125, co[:, 2])) * smoothstep(-.012, -.002, shape.d_torso(q) * -1 + .010)
    spine = np.stack([smoothstep(.16, .30, co[:, 1]), np.zeros(len(co)), smoothstep(.12, -.02, co[:, 1])], 1)
    spine[:, 1] = np.clip(1 - spine[:, 0] - spine[:, 2], 0, 1)
    for k, i in ix.items():
        if "_leg_" in k or "_paw_" in k or k.startswith("tail"):
            moved = W[:, i] * (hair if not k.startswith("tail") else 1.)
            W[:, i] -= moved
            for b, name in enumerate(("hips", "spine", "chest")):
                W[:, ix[name]] += moved * spine[:, b]
    hang_locks(co, W, names)
    order = np.argsort(-W, 1)
    np.put_along_axis(W, order[:, 4:], 0, 1)
    W /= np.maximum(W.sum(1, keepdims=True), 1e-9)
    for i, k in enumerate(names):
        g = body.vertex_groups.new(name=k)
        for v in np.nonzero(W[:, i] > 1e-4)[0]:
            g.add([int(v)], float(W[v, i]), "REPLACE")


def install(looks):
    """Augen etwas heller als beim Hamster, Straehnen einzeln getoent."""
    fox_eye = looks.textures.eye_texture

    def eye_texture(folder):
        img = fox_eye(folder)
        px = looks._pixels(img)[..., :3]
        y, x = np.mgrid[0:px.shape[0], 0:px.shape[1]] / px.shape[0] - .5
        inside = smoothstep(79, 72, np.degrees(np.hypot(x, y) * 2 * np.pi))[..., None]
        looks.bpy.data.images.remove(img)
        return looks.textures.save_png("hamster_eye_albedo", px * (1 - inside) + px * inside * np.array([.74, .64, .60]), folder)

    paint = looks.color_fur

    def color_fur(tex, body, size, folder):
        paint(tex, body, size, folder)
        tone = np.concatenate([np.full(_first, .93), _shade])[:, None]
        buf, mask = looks.textures.rasterize(body.data, size, tone)
        img = looks._pixels(tex["albedo"])[..., :3].copy()
        img[mask] *= buf[mask]
        looks.bpy.data.images.remove(tex["albedo"])
        tex["albedo"] = looks.textures.save_png("hamster_body_albedo", looks.textures.dilate(img, mask), folder)

    looks.eye_texture, looks.color_fur = eye_texture, color_fur
    _with_locks()


# --- Lange Straehnen --------------------------------------------------------------------------------------------
# Jede ist ein schmales, gewoelbtes Blatt, das vom Ruecken herabfaellt. Sie gehoeren zum Koerpermesh und tragen selbst
# kurzes Fell, deshalb sieht man keine Kante zwischen Straehne und Fell.

SEGMENTS = 7
FUZZ = .024
_first = 0                                                           # ab hier sind Eckpunkte Straehnen
_along = np.zeros((0, 3))
_root = np.zeros((0, 3))
_fuzz = np.zeros(0)
_shade = np.zeros(0)                                                  # Helligkeit: jede Straehne ein wenig anders


def _dist(p):
    return shape.fox(np.atleast_2d(p))


def _normal(p):
    return normalize(gradient(shape.fox, np.atleast_2d(p)))


def _path(start, length, lift, turn, flow=None):
    """Der Straehne folgen: der Fellrichtung nach, immer knapp ueber dem Koerper, am Ende frei fallend."""
    p, out = start.copy(), []
    step = length / SEGMENTS
    way = None
    for k in range(SEGMENTS + 1):
        n = _normal(p)[0]
        d = normalize(shape.comb(p[None], n[None]))[0] if flow is None else normalize(flow - n * (flow @ n))
        side = np.cross(n, d)
        d = normalize(d + side * turn * k / SEGMENTS)
        d = normalize(d + np.array([0, 0, -2.5]) * smoothstep(.26, .12, p[2]))      # unten faellt es senkrecht
        way = d if way is None else normalize(.35 * way + .65 * d)
        out.append((p.copy(), n, way))
        p = p + way * step
        if p[2] > .16:
            p = p + _normal(p)[0] * (lift * (k + 1) / SEGMENTS + .006 - _dist(p)[0])
        p[2] = max(p[2], .020)
    return out


def _roots(co, rng):
    """Wurzeln: gleichmaessig ueber Ruecken, Seiten, Po, Nacken und Backen verteilt, dazu der Schopf."""
    q = shape.mirror(co)
    n = _normal(co)
    w = shape.region_weights(co)
    eye = np.linalg.norm(q - shape.EYE_C, axis=1)
    torso = (w["torso"] > .8) & (co[:, 2] > .16) & (n[:, 2] > -.35) & (co[:, 1] > -.12) & (shape.d_head(q) > .035)
    breast = (w["torso"] > .8) & (co[:, 1] <= -.12) & (co[:, 2] > .24) & (co[:, 2] < .46)
    nape = (w["head"] > .8) & (co[:, 1] > -.06) & (co[:, 2] > .50) & (shape.d_ear(q) > .02)
    cheek = (w["head"] > .8) & (q[:, 0] > .20) & (co[:, 2] < .70) & (eye > .125) & (co[:, 1] > -.27) & (shape.d_ear(q) > .02)
    crown = (w["head"] > .8) & (q[:, 0] < .105) & (co[:, 2] > .845) & (co[:, 1] > -.25) & (co[:, 1] < -.05)
    kinds = [(torso, .058, .44, .085, .038), (breast, .046, .32, .085, .032), (nape, .056, .30, .060, .032), (cheek, .044, .24, .062, .027),
             (crown, .030, .165, .034, .024)]
    found = []
    for where, gap, length, lift, width in kinds:
        picked = []
        for i in rng.permutation(np.nonzero(where)[0]):
            if all(np.linalg.norm(co[i] - o) > gap for o in picked):
                picked.append(co[i])
        found += [(p, length * rng.uniform(.82, 1.15), lift * rng.uniform(.6, 1.2), width * rng.uniform(.85, 1.2),
                   np.array([p[0] * 7 + np.sign(p[0]) * .25 + rng.uniform(-.25, .25), -1., -.30]) if where is crown else None) for p in picked]
    return found


def add_locks(body):
    """Haengt die Straehnen an das Koerpermesh."""
    global _first, _along, _root, _fuzz, _shade
    rng = np.random.default_rng(4)
    co = get_co(body.data)
    verts, faces, along, root, fuzz, shade = [], [], [], [], [], []
    for start, length, lift, width, flow in _roots(co, rng):
        base = len(verts)
        tone = rng.uniform(.86, 1.07)
        path = _path(start - _normal(start)[0] * .006, length, lift, rng.uniform(-.22, .22), flow)
        for k, (p, n, way) in enumerate(path):
            t = k / SEGMENTS
            half = width * (.55 + .45 * np.sin(np.pi * min(t * 1.5, 1.) / 2 + .0)) * (1 - t ** 2.6) + .0012
            side = normalize(np.cross(n, way))
            arch = .30 * half
            for x in (-1, 0, 1):
                verts.append(p + side * x * half + n * (arch * (1 - abs(x)) - .10 * half))
                along.append(way)
                root.append(start)
                fuzz.append(FUZZ * (1 - .7 * t))
                shade.append(tone * (.88 + .12 * min(t * 2.5, 1.)) * (1 if x else 1.03))
            if k:
                for x in (0, 1):
                    a = base + (k - 1) * 3 + x
                    faces.append((a, a + 1, a + 4, a + 3))
    me = bpy.data.meshes.new("locks")
    me.from_pydata([tuple(v) for v in verts], [], faces)
    ob = bpy.data.objects.new("locks", me)
    bpy.context.collection.objects.link(ob)
    # Vorderseite nach aussen
    v = np.array(verts)
    f = np.array(faces)
    facing = np.sum(np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 3]] - v[f[:, 0]]) * _normal(v[f[:, 0]]), 1)
    if np.median(facing) < 0:
        me.flip_normals()
    for p in me.polygons:
        p.use_smooth = True
    _first, _along, _root, _fuzz, _shade = len(co), np.array(along), np.array(root), np.array(fuzz), np.array(shade)
    mesh.join([body, ob])
    print(f"Straehnen: {len(verts) // (3 * (SEGMENTS + 1))}, {len(faces) * 2} Dreiecke")


def _with_locks():
    """Felllaenge und Fellrichtung der Straehnen kommen von ihnen selbst, nicht von der Stelle im Raum."""
    fur_length, comb, tint = shape.fur_length, shape.comb, shape.tint
    whole = lambda p: _first and len(p) == _first + len(_along)

    def length(p, n):
        out = fur_length(p, n)
        if whole(p):
            out[_first:] = np.minimum(_fuzz, np.maximum(p[_first:, 2] - .010, .003))
        return out

    def direction(p, n):
        out = comb(p, n)
        if whole(p):
            m = n[_first:]
            out[_first:] = normalize(_along - m * np.sum(_along * m, 1, keepdims=True)) * 1.2
        return out

    def color(p):
        if whole(p):
            p = p.copy()
            p[_first:, 2] = np.maximum(p[_first:, 2], .13)              # Haarspitzen sind nicht rosa wie die Pfoten
        return tint(p)

    shape.fur_length, shape.comb, shape.tint = length, direction, color


def hang_locks(co, W, names):
    """Jede Straehne folgt der Koerperstelle, an der sie waechst."""
    skin = co[:_first]
    for i in range(len(_root)):
        W[_first + i] = W[np.argmin(np.sum((skin - _root[i]) ** 2, 1))]
