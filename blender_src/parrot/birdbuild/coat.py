"""Federkleid des Koerpers: Farbe, Relief und Schatten."""
import numpy as np
from . import shape, textures
from .mesh import get_co, smooth_normals
from .sdf import normalize, smoothstep

RED, DEEP, WARM, WHITE, BLUE, BLUSH = (np.array(c) for c in (
    [.930, .125, .065], [.790, .060, .045], [.985, .330, .120], [.995, .955, .900], [.100, .380, .840], [.990, .560, .470]))


def _tiles(row, turn, count):
    """Dachziegel laengs row; vordere Federn liegen ueber den hinteren. Liefert (laengs 0..1, Rand 0..1, quer, Zufall)."""
    phi = turn * count
    n = len(row)
    along, rim, across, rnd, free = np.zeros(n), np.zeros(n), np.zeros(n), np.zeros(n), np.ones(n, bool)
    first = np.floor(row).astype(int)
    for back in (2, 1, 0, -1):
        r = first - back
        x = phi - .5 * (r % 2)
        col = np.round(x)
        dx, dy = x - col, row - r
        dist = np.sqrt((np.abs(dx) / .62) ** 2.2 + (np.maximum(dy, 0) / 1.85) ** 2.2)
        hit = free & (dist < 1) & (dy > -.2)
        along[hit], rim[hit], across[hit] = np.clip(dy[hit] / 1.85, 0, 1), dist[hit], dx[hit]
        rnd[hit] = np.modf(np.abs(np.sin((col[hit] % count) * 12.99 + r[hit] * 78.23)) * 4375.85)[0]
        free &= ~hit
    return along, rim, across, rnd


def _feathers(p):
    """Am Kopf laufen die Reihen vom Schnabel weg, am Rumpf vom Hals nach unten."""
    d = p - (shape.HEAD_C + [0, .02, -.02])
    r = np.linalg.norm(d, axis=1)
    face = normalize(np.array([0, -.93, -.36]))
    polar = np.arccos(np.clip(d @ face / np.maximum(r, 1e-6), -1, 1))
    side = np.cross(face, [1., 0, 0])
    head = _tiles(polar / .128, np.arctan2(d[:, 0], d @ side) / (2 * np.pi), 30)
    body = _tiles((.50 - p[:, 2] + .30 * p[:, 1]) / .040, np.arctan2(p[:, 0], -(p[:, 1] - .02)) / (2 * np.pi), 26)
    on_head = p[:, 2] - .35 * (p[:, 1] + .04) > .425
    return [np.where(on_head, a, b) for a, b in zip(head, body)], on_head


def bake(ob, size, folder):
    co = get_co(ob.data)
    n = smooth_normals(co)
    buf, mask = textures.rasterize(ob.data, size, np.concatenate([co, n, shape.ambient_occlusion(co, n)[:, None]], 1))
    f = buf[mask]
    p, ao = f[:, :3], f[:, 6]
    q = shape.mirror(p)
    (along, rim, across, rnd), _ = _feathers(p)
    noise = .012 * np.sin(p[:, 0] * 33 + 2 * np.sin(p[:, 1] * 21)) + .010 * np.sin(p[:, 2] * 41 + p[:, 1] * 37)
    eye = np.linalg.norm(q - shape.EYE_C, axis=1) - shape.SOCKET_R

    col = np.repeat(RED[None], len(p), 0)

    def blend(c, m):
        nonlocal col
        col = col + (np.asarray(c) - col) * np.clip(m, 0, 1)[:, None]

    blend(WARM, .60 * smoothstep(-.05, -.17, p[:, 1]) * smoothstep(.44, .34, p[:, 2] + noise))   # Brust und Bauch waermer
    blend(WARM, .45 * smoothstep(.17, .10, p[:, 2]))
    blend(DEEP, .55 * smoothstep(.02, .12, p[:, 1]) * smoothstep(.62, .80, p[:, 2] + noise))
    blend(BLUE, smoothstep(.105, .155, p[:, 1] + .8 * noise) * smoothstep(.37, .32, p[:, 2] + noise))  # blauer Buerzel
    # Helles Gesichtsfeld um das Auge, weich ausgefranst, wie bei jungen Aras
    patch = np.linalg.norm((q - [.158, -.312, .628]) / [.128, .150, .132], axis=1) + 1.6 * noise + .05 * (rim - .5)
    white = smoothstep(1.03, .90, patch) * smoothstep(-.10, -.18, p[:, 1])
    on = 1 - .82 * white
    blend(WHITE, white)
    # Drei zarte Federstriche unter dem Auge
    lines = np.zeros(len(p))
    for k in range(3):
        rr = np.linalg.norm((q - shape.EYE_C) * [1, .6, 1], axis=1)
        dash = .5 + .5 * np.cos(np.arctan2(q[:, 0] - shape.EYE_C[0], shape.EYE_C[2] - q[:, 2]) * 26 + k * 1.7)
        lines = np.maximum(lines, np.exp(-((rr - (.124 + .017 * k)) / .0032) ** 2) * smoothstep(.35, .75, dash))
    blend(RED, .62 * lines * white * smoothstep(.640, .600, q[:, 2]))
    blend(BLUSH, .60 * np.exp(-((q[:, 0] - .190) / .046) ** 2 - ((p[:, 2] - .548) / .030) ** 2) * smoothstep(-.18, -.26, p[:, 1]))

    edge = smoothstep(.74, .97, rim)
    barb = .5 + .5 * np.sin(2 * np.pi * (9 * along - 3.2 * np.abs(across)))
    col = col * (1 + on * (.07 * (rnd - .5) + .07 * (along - .55)))[:, None]
    col = col * (1 - on * .022 * barb)[:, None]
    col = col + (np.minimum(col * 1.18 + .05, 1) - col) * (.32 * on * np.exp(-((rim - .74) / .16) ** 2))[:, None]
    col = col * (1 - .13 * edge * on)[:, None]
    blend([.330, .200, .175], .55 * smoothstep(.0085, .004, eye))

    H = np.zeros((size, size), np.float32)
    H[mask] = on * (.0030 * along * smoothstep(1.05, .70, rim) + .00012 * barb)
    P, H = textures.dilate(buf[..., :3], mask, 2), textures.dilate(H, mask, 2)
    dx = np.linalg.norm(np.roll(P, -1, 1) - np.roll(P, 1, 1), axis=2)[mask]
    dy = np.linalg.norm(np.roll(P, -1, 0) - np.roll(P, 1, 0), axis=2)[mask]
    rx, ry = np.median(dx), np.median(dy)
    gx = (np.roll(H, -1, 1) - np.roll(H, 1, 1))[mask] / np.clip(dx, rx * .5, rx * 2)
    gy = (np.roll(H, -1, 0) - np.roll(H, 1, 0))[mask] / np.clip(dy, ry * .5, ry * 2)
    nt = normalize(np.stack([-np.clip(gx, -.7, .7), -np.clip(gy, -.7, .7), np.ones_like(gx)], 1))

    def image(vals, fill):
        im = np.empty((size, size, 3), np.float32)
        im[:] = fill
        im[mask] = vals
        return textures.dilate(im, mask)

    ao = ao + (1 - ao) * .85 * smoothstep(.060, .015, eye)
    rough = np.clip(.74 + .12 * edge * on, 0, 1)
    return {"albedo": textures.save_png("parrot_body_albedo", image(col, RED), folder),
            "normal": textures.save_png("parrot_body_normal", image(nt * .5 + .5, (.5, .5, 1)), folder, True),
            "orm": textures.save_png("parrot_body_orm", image(np.stack([ao, rough, 0 * ao], 1), (1, .75, 0)), folder, True)}
