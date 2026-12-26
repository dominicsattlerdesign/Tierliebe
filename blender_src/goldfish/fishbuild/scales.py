"""Schuppenkleid: Farbe, Relief und Glanz des Koerpers."""
import numpy as np
from . import shape, textures
from .mesh import get_co, smooth_normals
from .sdf import normalize, smoothstep

DEEP, ORANGE, GOLD, WHITE, DARK, BLUSH = (np.array(c) for c in (
    [.860, .185, .020], [.985, .345, .030], [1., .500, .150], [1., .965, .915], [.150, .070, .050], [.985, .450, .330]))
ROW, AROUND = .050, 30                                                       # Reihenabstand in Metern, Schuppen je Ring


def _scales(p):
    """Dachziegel: vordere Schuppen liegen ueber den hinteren. Liefert (Hoehe 0..1, Naehe zum Rand 0..1, Zufall)."""
    phi = np.arctan2(p[:, 0], p[:, 2] - .60) / (2 * np.pi) * AROUND
    row = p[:, 1] / ROW
    height, rim, rnd = np.zeros(len(p)), np.zeros(len(p)), np.zeros(len(p))
    free = np.ones(len(p), bool)
    first = np.floor(row).astype(int)
    for back in (2, 1, 0, -1):                                               # von vorn nach hinten
        r = first - back
        x = phi - .5 * (r % 2)
        col = np.round(x)
        dx, dy = (x - col), row - r
        dist = np.sqrt((dx / .60) ** 2 + (np.maximum(dy, 0) / 1.62) ** 2)
        hit = free & (dist < 1) & (dy > -.2)
        height[hit] = np.clip(dy[hit] / 1.62, 0, 1)
        rim[hit] = dist[hit]
        rnd[hit] = np.modf(np.abs(np.sin(col[hit] * 12.99 + r[hit] * 78.23)) * 4375.85)[0]
        free &= ~hit
    return height, rim, rnd


def _paint(p):
    q = shape.mirror(p)
    noise = .020 * np.sin(p[:, 0] * 31 + 2 * np.sin(p[:, 1] * 23)) + .016 * np.sin(p[:, 1] * 41 + p[:, 2] * 37) + .010 * np.sin(p[:, 0] * 77 + p[:, 2] * 61)
    z = p[:, 2] + noise
    col = GOLD + (ORANGE - GOLD) * smoothstep(.40, .56, z)[:, None]
    col = col + (DEEP - col) * (.75 * smoothstep(.72, .90, z))[:, None]
    belly = smoothstep(.455, .385, z + .10 * smoothstep(.10, .40, p[:, 1]))
    # Weisser Sattel hinter der Rueckenflosse, links tiefer als rechts, und eine helle Schnauze
    saddle = np.exp(-((p[:, 1] - .245 + .6 * noise) / .085) ** 4) * smoothstep(.50 - .07 * np.sign(p[:, 0]), .58, z)
    muzzle = smoothstep(.125, .050, np.linalg.norm((q - [0, -.40, .535]) * [1, .8, 1.15], axis=1) + .5 * noise)
    white = np.clip(np.maximum(np.maximum(belly, saddle), .80 * muzzle), 0, 1)
    return col + (WHITE - col) * white[:, None]


def bake(ob, size, folder):
    co = get_co(ob.data)
    n = smooth_normals(co)
    buf, mask = textures.rasterize(ob.data, size, np.concatenate([co, n, shape.ambient_occlusion(co, n)[:, None]], 1))
    f = buf[mask]
    p, ao = f[:, :3], f[:, 6]
    q = shape.mirror(p)
    height, rim, rnd = _scales(p)
    eye = np.linalg.norm(q - shape.EYE_C, axis=1) - shape.SOCKET_R
    # Gesicht glatt, ab dem Kiemendeckel Schuppen
    on = smoothstep(-.12, .05, p[:, 1]) * smoothstep(.50, .42, p[:, 1]) * smoothstep(.01, .06, eye)
    edge = smoothstep(.78, .98, rim)
    col = _paint(p)
    col = col * (1 + on * (.10 * (rnd - .5) + .10 * (height - .5)))[:, None]
    shine = np.exp(-((rim - .68) / .13) ** 2) * on
    col = col + (np.array([1., .86, .62]) - col) * (.20 * shine)[:, None]
    col = col * (1 - .27 * edge * on)[:, None]

    def blend(c, m):
        nonlocal col
        col = col + (np.asarray(c) - col) * np.clip(m, 0, 1)[:, None]

    front = smoothstep(-.20, -.27, p[:, 1])
    blend(BLUSH, .42 * np.exp(-((q[:, 0] - .185) / .042) ** 2 - ((p[:, 2] - .548) / .027) ** 2) * front)
    gill = np.abs(np.linalg.norm((q - [.10, -.115, .575])[:, 1:], axis=1) - .185)
    blend(DEEP * .82, .38 * smoothstep(.012, .002, gill) * smoothstep(-.02, .03, q[:, 1]) * smoothstep(.12, .19, q[:, 0]))
    blend([.470, .130, .030], smoothstep(.0060, .0030, eye))                     # Augenhoehle; den Strich macht der Lidrand
    md = shape.mouth_distance(p)
    blend([.80, .36, .26], .5 * smoothstep(.0100, .002, md))
    blend(DARK, smoothstep(.0040, .0020, md))

    H = np.zeros((size, size), np.float32)
    H[mask] = on * (.0042 * height * smoothstep(1.02, .90, rim)) - .0030 * smoothstep(.007, .001, md)
    P, H = textures.dilate(buf[..., :3], mask, 2), textures.dilate(H, mask, 2)
    dx = np.linalg.norm(np.roll(P, -1, 1) - np.roll(P, 1, 1), axis=2)[mask]
    dy = np.linalg.norm(np.roll(P, -1, 0) - np.roll(P, 1, 0), axis=2)[mask]
    rx, ry = np.median(dx), np.median(dy)
    gx = (np.roll(H, -1, 1) - np.roll(H, 1, 1))[mask] / np.clip(dx, rx * .5, rx * 2)
    gy = (np.roll(H, -1, 0) - np.roll(H, 1, 0))[mask] / np.clip(dy, ry * .5, ry * 2)
    nt = normalize(np.stack([-np.clip(gx, -.8, .8), -np.clip(gy, -.8, .8), np.ones_like(gx)], 1))

    def image(vals, fill):
        im = np.empty((size, size, 3), np.float32)
        im[:] = fill
        im[mask] = vals
        return textures.dilate(im, mask)

    ao = ao + (1 - ao) * .85 * smoothstep(.060, .015, eye)
    rough = np.clip(.40 - .10 * on * (1 - edge) + .18 * edge * on, 0, 1)
    return {"albedo": textures.save_png("goldfish_body_albedo", image(col, ORANGE), folder),
            "normal": textures.save_png("goldfish_body_normal", image(nt * .5 + .5, (.5, .5, 1)), folder, True),
            "orm": textures.save_png("goldfish_body_orm", image(np.stack([ao, rough, 0 * ao], 1), (1, .4, 0)), folder, True)}
