"""Was nur die Katze hat: gruene Augen mit ovaler Pupille und Schnurrhaare."""
import bmesh
import numpy as np
from . import mesh, shape, textures
from .sdf import normalize, smoothstep


# Iris oben und unten, dazu der Kranz um die Pupille
EYES = {
    "green": ((.110, .330, .250), (.640, .880, .460), (.80, .78, .32)),
    "blue": ((.090, .260, .470), (.480, .800, .960), (.72, .90, .96)),
    "amber": ((.480, .240, .060), (.990, .740, .240), (.99, .86, .42)),
    "brown": ((.200, .095, .050), (.660, .390, .200), (.82, .58, .30)),
}


def eye_texture(folder, size=1024, color="green"):
    y, x = np.mgrid[0:size, 0:size]
    x, y = (x + .5) / size - .5, (y + .5) / size - .5
    a, th = np.degrees(np.hypot(x, y) * 2 * np.pi), np.arctan2(y, x)
    up = np.sin(th) * np.clip(a / 45, 0, 1)
    rng = np.random.default_rng(3)
    fib = sum(rng.uniform(.3, 1) * np.sin(th * k + rng.uniform(0, 6.3)) for k in (17, 29, 41, 58, 73, 97)) / 6
    iris_r = 74.
    top, low = np.array(EYES[color][0]), np.array(EYES[color][1])
    iris = top + (low - top) * smoothstep(.45, -1., up)[..., None]
    glow = smoothstep(60, 34, a)[..., None]                              # heller, goldener Kranz um die Pupille
    iris = iris + (np.array(EYES[color][2]) - iris) * .30 * glow * smoothstep(.5, -.7, up)[..., None]
    iris = iris * (1 + .16 * fib * smoothstep(30, 46, a))[..., None] * (1 - .80 * smoothstep(iris_r - 22, iris_r, a))[..., None]
    oval = np.degrees(np.hypot(x * 1.32, y) * 2 * np.pi)                 # Pupille hochoval, aber gross
    m = smoothstep(42, 33, oval)[..., None]
    col = iris * (1 - m) + np.array([.022, .020, .022]) * m
    m = smoothstep(iris_r - 3, iris_r + 4, a)[..., None]
    col = col * (1 - m) + np.array([.55, .55, .50]) * m
    col = col * (1 - .35 * smoothstep(22, 62, np.sin(th) * a))[..., None]
    return textures.save_png("cat_eye_albedo" if color == "green" else "eyes_" + color, col, folder)


def whiskers():
    """Je Seite vier feine, geschwungene Schnurrhaare auf den Schnurrhaarkissen, dazu zwei ueber jedem Auge."""
    bm = bmesh.new()
    hairs = [((.066, -.392, .580), 14, .165), ((.070, -.388, .568), 4, .185), ((.068, -.388, .556), -7, .175), ((.062, -.388, .546), -18, .140),
             ((.105, -.330, .770), 62, .085), ((.125, -.322, .766), 50, .075)]
    for side in (1, -1):
        for root, rise, length in hairs:
            r = np.radians(rise)
            way = normalize(np.array([np.cos(r), -.30 if rise < 30 else -.55, np.sin(r)]))
            t = np.linspace(0, 1, 9)[:, None]
            pts = np.array(root) - .012 * way + length * (t * way + t ** 2 * np.array([.02, .22, -.16 if rise < 30 else -.10]))
            pts = pts * [side, 1, 1]
            tan = normalize(np.gradient(pts, axis=0))
            a = normalize(np.cross(tan, [0, 1., .2]))
            b = np.cross(tan, a)
            rows = [[bm.verts.new(q + .0021 * (1 - .85 * s) * (np.cos(w) * u + np.sin(w) * v)) for w in np.linspace(0, 2 * np.pi, 5, endpoint=False)]
                    for q, u, v, s in zip(pts, a, b, t[:, 0])]
            for r0, r1 in zip(rows[:-1], rows[1:]):
                for j in range(5):
                    bm.faces.new((r0[j], r0[(j + 1) % 5], r1[(j + 1) % 5], r1[j]))
            bm.faces.new(rows[-1])
    return mesh._finish(bm, "arctic_fox_whiskers")
