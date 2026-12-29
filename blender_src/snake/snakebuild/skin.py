"""Schuppenkleid der Schlange: Relief, Schattierung und die Masken, aus denen das Spiel Grundfarbe und Muster mischt."""
import bmesh
import bpy
import numpy as np
from . import shape, textures
from .mesh import activate, get_co, smooth_normals
from .sdf import normalize, smoothstep

ROW, AROUND = .052, 19                                                       # Reihenabstand in Metern, Schuppen je Ring


def unwrap(ob):
    """Ein langes Rohr am Stueck verschenkt viel Bild: Kopf und Koerperstuecke werden einzeln abgewickelt."""
    activate(ob)
    y = np.array([p.center[1] for p in ob.data.polygons])
    cuts = [-9., .12, .55, 1., 1.45, 1.9, 2.4, 9.]
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_mode(type="FACE")
    for a, b in zip(cuts[:-1], cuts[1:]):
        bm = bmesh.from_edit_mesh(ob.data)
        bm.faces.ensure_lookup_table()
        for f in bm.faces:
            f.select_set(bool(a <= y[f.index] < b))
        bm.select_flush_mode()
        bmesh.update_edit_mesh(ob.data)
        bpy.ops.uv.smart_project(angle_limit=np.radians(66), island_margin=.004, area_weight=.3)
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.average_islands_scale()
    bpy.ops.uv.pack_islands(margin=.004)
    bpy.ops.object.mode_set(mode="OBJECT")
    ob.data.uv_layers[0].name = "UVMap"


def _hash(a, b, k=0.):
    return np.modf(np.abs(np.sin(a * 12.9898 + b * 78.233 + k * 37.719)) * 43758.5453)[0]


def around(p):
    """Winkel um die Koerperachse: 0 = Ruecken, +-pi = Bauch."""
    return np.arctan2(p[:, 0], p[:, 2] - shape.AXIS)


def _scales(p):
    """Rautenfoermige Dachziegel. Liefert (Hoehe 0..1, Naehe zum Rand 0..1, Zufall)."""
    phi = around(p) / (2 * np.pi) * AROUND
    row = p[:, 1] / ROW
    height, rim, rnd = (np.zeros(len(p)) for _ in range(3))
    free = np.ones(len(p), bool)
    first = np.floor(row).astype(int)
    for back in (2, 1, 0, -1):
        r = first - back
        x = phi - .5 * (r % 2)
        col = np.round(x)
        dx, dy = np.abs(x - col), row - r
        dist = (dx / .60) ** 1.35 + (np.abs(dy - .55) / 1.18) ** 1.6
        hit = free & (dist < 1)
        height[hit], rim[hit] = np.clip(dy[hit] / 1.7, 0, 1), dist[hit]
        rnd[hit] = _hash(col[hit] % AROUND, r[hit])
        free &= ~hit
    return height, rim, rnd


def _wobble(p):
    return .5 * np.sin(p[:, 1] * 11 + 2.2 * np.sin(p[:, 0] * 13)) + .3 * np.sin(p[:, 1] * 23 + p[:, 0] * 17 + 1.3) + .2 * np.sin(p[:, 1] * 41 - p[:, 0] * 31)


def patterns(p):
    """Masken (Streifen, Flecken, natuerliche Zeichnung, Ruecken, heller Saum)."""
    y, phi = p[:, 1], around(p)
    side, wob = np.abs(phi), _wobble(p)
    top = smoothstep(2.35, 1.95, side + .10 * wob)                            # der Bauch bleibt frei
    face = smoothstep(-.03, .10, y)                                          # im Gesicht gelten eigene Zeichnungen
    tail = shape.radius(np.clip(y, 0, shape.TIP)) / .138
    crown = smoothstep(.10, .0, y) * smoothstep(.62, .70, p[:, 2])

    # Streifen: Baender quer ueber den Ruecken, zum Schwanz hin enger
    s = (y + .35 * np.maximum(y - 1.8, 0)) / .225 + .10 * wob
    band = np.abs(s - np.round(s)) * 2
    stripes = smoothstep(.56, .44, band + .16 * smoothstep(1.2, 2.2, side)) * top * face
    for c in (-.075, .055):                                                  # zwei Baender ueber dem Scheitel
        stripes = np.maximum(stripes, crown * smoothstep(.034, .022, np.abs(y - c + .35 * p[:, 0] ** 2 / .1)))

    # Flecken: runde Tupfen, unregelmaessig verteilt
    spots = np.zeros(len(p))
    u, v = y / .20, phi / (2 * np.pi) * 6
    for du in (-1, 0, 1):
        for dv in (-1, 0, 1):
            cu, cv = np.floor(u) + du, np.floor(v) + dv
            col = cv % 6
            ox, oy = .5 + .52 * (_hash(cu, col) - .5) + .5 * (cv % 2), .5 + .5 * (_hash(cu, col, 1) - .5)
            r = (.17 + .17 * _hash(cu, col, 2)) * (_hash(cu, col, 3) > .10)
            d = np.hypot((u - cu - ox) * .20, (v - cv - oy) * .145 * np.maximum(tail, .35)) / .20
            spots = np.maximum(spots, smoothstep(r + .035, r - .035, d * (1 + .12 * wob)) * (r > 0))
    spots *= top * face
    for x, yy, r in ((.045, -.05, .026), (.095, .02, .020), (.0, .035, .024)):
        spots = np.maximum(spots, crown * smoothstep(r + .008, r - .004, np.hypot(np.abs(p[:, 0]) - x, y - yy)))

    # Natuerlich: Saettel auf dem Ruecken mit hellem Saum, dazwischen kleine Augen an den Flanken
    k = y / .30
    n = np.round(k + .18 * np.sin(k * 2.1))
    at = (n - .18 * np.sin(n * 2.1)) * .30
    big = np.hypot((y - at) / (.105 + .018 * _hash(n, 1.)), side / (1.20 + .30 * _hash(n, 2.))) + .16 * wob
    k2 = y / .30 - .5
    n2 = np.round(k2)
    small = np.hypot((y - (n2 + .5) * .30) / .062, (side - 1.62) / .42) + .14 * wob
    d = np.minimum(big, small)
    natural = smoothstep(1.06, .94, d) * face * smoothstep(2.6, 2.2, side)
    rim = smoothstep(1.02, 1.10, d) * smoothstep(1.42, 1.26, d) * face * smoothstep(2.6, 2.2, side)
    q = shape.mirror(p)
    # Dunkler Streif von der Schnauze durchs Auge zum Nacken und ein Pfeil auf dem Scheitel
    eye = np.abs(p[:, 2] - (.640 - .10 * np.maximum(y + .2, 0))) - .020 - .016 * smoothstep(-.30, .05, y)
    streak = smoothstep(.007, -.004, eye + .010 * wob) * smoothstep(.10, .17, q[:, 0]) * smoothstep(-.24, -.17, y) * smoothstep(.17, .06, y)
    arrow = crown * smoothstep(.010, -.004, np.abs(q[:, 0] - (.028 + .30 * np.clip(y + .16, 0, 1))) - .017) * smoothstep(-.18, -.13, y)
    natural = np.maximum(natural, np.maximum(streak, arrow))

    # Ruecken gegen Bauch, mit gewellter Kante
    edge = 1.55 + .16 * np.sin(y * 2 * np.pi / .21) + .05 * wob
    back = smoothstep(.10, -.10, side - edge) * smoothstep(-.02, .12, y)
    head = smoothstep(.630, .660, p[:, 2] + .012 * wob - .05 * smoothstep(-.20, -.42, y)) * smoothstep(.12, .0, y)
    back = np.maximum(back, head)
    return stripes, spots, natural, back, rim


def belly(p):
    """Hell unten, im Gesicht am Kinn."""
    side = np.abs(around(p)) + .05 * _wobble(p)
    body = smoothstep(1.85, 2.45, side)
    chin = smoothstep(.560, .515, p[:, 2])
    face = smoothstep(.12, -.02, p[:, 1])
    return body * (1 - face) + chin * face


def bake(ob, size, folder):
    co = get_co(ob.data)
    n = smooth_normals(co)
    buf, mask = textures.rasterize(ob.data, size, np.concatenate([co, n, shape.ambient_occlusion(co, n)[:, None]], 1))
    f = buf[mask].astype(float)
    p, ao = f[:, :3], f[:, 6]
    q = shape.mirror(p)
    y, side = p[:, 1], np.abs(around(p))
    height, rim, rnd = _scales(p)
    # Bauchschilde: breite Querrippen statt Schuppen
    plate = np.modf(np.abs(y / .058 + 100))[0]
    under = smoothstep(2.28, 2.42, side)
    eye = np.linalg.norm(q - shape.EYE_C, axis=1) - shape.SOCKET_R
    face = smoothstep(-.10, .06, y)
    thin = smoothstep(.018, .045, shape.radius(np.clip(y, 0, shape.TIP)))
    on = face * smoothstep(.015, .07, eye) * (1 - under) * thin
    ribs = face * under * thin
    edge = smoothstep(.70, .97, rim)
    # Schattierung um 1: Schuppen verschieden hell, Raender dunkler, ein Schimmer an der Spitze
    shade = 1 + on * (.12 * (rnd - .5) + .10 * (height - .5) - .20 * edge + .09 * np.exp(-((rim - .52) / .16) ** 2))
    shade = shade * (1 - ribs * (.15 * smoothstep(.86, .98, plate) + .05 * smoothstep(.10, .0, plate)))
    md = shape.mouth_distance(p)
    nostril = np.linalg.norm((q - [.036, -.447, .592]) * [1, .6, 1.25], axis=1)
    line = np.maximum(smoothstep(.0044, .0022, md), .85 * smoothstep(.0105, .0065, nostril))
    line = np.maximum(line, .80 * smoothstep(.0062, .0030, eye))
    front = smoothstep(-.20, -.28, y)
    blush = np.exp(-((q[:, 0] - .205) / .044) ** 2 - ((p[:, 2] - .555) / .028) ** 2) * front
    lips = .35 * smoothstep(.013, .002, md)
    ao = ao + (1 - ao) * .85 * smoothstep(.060, .015, eye)

    H = np.zeros((size, size), np.float32)
    H[mask] = on * (.0050 * height * smoothstep(1.0, .86, rim)) + ribs * .0040 * smoothstep(1.0, .90, plate) * plate - .0030 * smoothstep(.007, .001, md)
    P, H = textures.dilate(buf[..., :3], mask, 2), textures.dilate(H, mask, 2)
    dx = np.linalg.norm(np.roll(P, -1, 1) - np.roll(P, 1, 1), axis=2)[mask]
    dy = np.linalg.norm(np.roll(P, -1, 0) - np.roll(P, 1, 0), axis=2)[mask]
    rx, ry = np.median(dx), np.median(dy)
    gx = (np.roll(H, -1, 1) - np.roll(H, 1, 1))[mask] / np.clip(dx, rx * .5, rx * 2)
    gy = (np.roll(H, -1, 0) - np.roll(H, 1, 0))[mask] / np.clip(dy, ry * .5, ry * 2)
    nt = normalize(np.stack([-np.clip(gx, -.8, .8), -np.clip(gy, -.8, .8), np.ones_like(gx)], 1))

    def save(name, vals, fill):
        im = np.empty((size, size, 3), np.float32)
        im[:] = fill
        im[mask] = np.clip(np.stack(vals, 1) if isinstance(vals, tuple) else vals, 0, 1)
        textures.save_png(name, textures.dilate(im, mask), folder, True)

    stripes, spots, natural, back, seam = patterns(p)
    save("skin_normal", nt * .5 + .5, (.5, .5, 1))
    save("skin", (ao, shade * .5, line), (1, .5, 0))
    save("pattern_a", (stripes, spots, natural), (0, 0, 0))
    save("pattern_b", (back, seam, np.clip(blush + lips * 0, 0, 1)), (0, 0, 0))


def belly_layer(ob, co):
    """UV2: heller Bauch und Lage laengs des Koerpers; V wird beim Export gespiegelt."""
    from .textures import _loops
    vi, _ = _loops(ob.data)
    uv = np.stack([belly(co)[vi], 1 - np.clip(co[vi, 1] / shape.TIP, 0, 1)], 1)
    ob.data.uv_layers.new(name="belly").data.foreach_set("uv", uv.ravel())
    ob.data.uv_layers.active_index = 0
