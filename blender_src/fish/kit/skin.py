"""Schuppenkleid jeder weiteren Art: Farbe, Relief, Glanz, auf Wunsch leuchtende Stellen."""
import numpy as np
from . import w

shape, tex, scales = w.shape, w.textures, w.scales
smooth, normalize = w.sdf.smoothstep, w.sdf.normalize


def noise(p):
    return .020 * np.sin(p[:, 0] * 31 + 2 * np.sin(p[:, 1] * 23)) + .016 * np.sin(p[:, 1] * 41 + p[:, 2] * 37) + .010 * np.sin(p[:, 0] * 77 + p[:, 2] * 61)


class Paint:
    """Farbschichten ueber den Punkten p (vor shape.proportions)."""
    def __init__(self, p, ground):
        self.p, self.q, self.col = p, shape.mirror(p), np.tile(np.array(ground, float), (len(p), 1))

    def add(self, color, mask):
        self.col += (np.asarray(color, float) - self.col) * np.clip(mask, 0, 1)[:, None]
        return self

    def spot(self, at, radius, soft=.3):
        """Runder Tupfen auf beiden Seiten."""
        d = np.linalg.norm((self.q - np.array(at))[:, 1:], axis=1)
        return smooth(radius * (1 + soft), radius * (1 - soft), d) * smooth(.01, .04, self.q[:, 0])


def bake(kind, name, ob, size, folder):
    co = w.mesh.get_co(ob.data)
    n = w.mesh.smooth_normals(co)
    buf, mask = tex.rasterize(ob.data, size, np.concatenate([co, n, shape.ambient_occlusion(co, n)[:, None]], 1))
    f = buf[mask]
    p, ao = f[:, :3], f[:, 6]
    q = shape.mirror(p)
    look = dict(row=.050, around=30, relief=.0042, sheen=(1., .95, .85), sheen_on=.20, edge=.24, rough=.40, blush=(.985, .45, .33), socket=(.25, .10, .06), starts=-.12)
    look.update(kind.SKIN)
    scales.ROW, scales.AROUND = look["row"], look["around"]
    height, rim, rnd = scales._scales(p)
    eye = np.linalg.norm(q - shape.EYE_C, axis=1) - shape.SOCKET_R
    on = smooth(look["starts"], look["starts"] + .17, p[:, 1]) * smooth(.50, .42, p[:, 1]) * smooth(.01, .06, eye)
    edge = smooth(.78, .98, rim)
    painted = kind.paint(p)
    glow = None
    if isinstance(painted, tuple):
        painted, glow = painted
    layer = Paint(p, (0, 0, 0))
    layer.col = painted.col * (1 + on * (.10 * (rnd - .5) + .10 * (height - .5)))[:, None]
    layer.add(look["sheen"], look["sheen_on"] * np.exp(-((rim - .68) / .13) ** 2) * on)
    layer.col = layer.col * (1 - look["edge"] * edge * on)[:, None]
    front = smooth(-.20, -.27, p[:, 1])
    layer.add(look["blush"], .42 * np.exp(-((q[:, 0] - .185) / .042) ** 2 - ((p[:, 2] - .548) / .027) ** 2) * front)
    gill = np.abs(np.linalg.norm((q - [.10, -.115, .575])[:, 1:], axis=1) - .185)
    layer.add(layer.col * .55, .55 * smooth(.012, .002, gill) * smooth(-.02, .03, q[:, 1]) * smooth(.12, .19, q[:, 0]))
    layer.add(look["socket"], smooth(.0060, .0030, eye))
    md = shape.mouth_distance(p)
    layer.add((.72, .32, .28), .45 * smooth(.0100, .002, md))
    layer.add((.10, .05, .05), smooth(.0040, .0020, md))

    H = np.zeros((size, size), np.float32)
    H[mask] = on * (look["relief"] * height * smooth(1.02, .90, rim)) - .0030 * smooth(.007, .001, md)
    P, H = tex.dilate(buf[..., :3], mask, 2), tex.dilate(H, mask, 2)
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
        return tex.dilate(im, mask)

    ao = ao + (1 - ao) * .85 * smooth(.060, .015, eye)
    rough = np.clip(look["rough"] - .10 * on * (1 - edge) + .18 * edge * on, 0, 1)
    out = {"albedo": tex.save_png(f"{name}_body_albedo", image(np.clip(layer.col, 0, 1), painted.col.mean(0)), folder),
           "normal": tex.save_png(f"{name}_body_normal", image(nt * .5 + .5, (.5, .5, 1)), folder, True),
           "orm": tex.save_png(f"{name}_body_orm", image(np.stack([ao, rough, 0 * ao], 1), (1, .4, 0)), folder, True)}
    if glow is not None:
        out["glow"] = tex.save_png(f"{name}_body_glow", image(np.clip(layer.col * glow[:, None], 0, 1), (0, 0, 0)), folder)
    return out
