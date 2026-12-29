"""Gespaltene Zunge: schmal, flach, vorn zwei kurze Spitzen. Beim Zuengeln schiebt sie sich als Ganzes heraus."""
import bmesh
import numpy as np
from . import mouth
from .mesh import _finish
from .sdf import smoothstep

LENGTH, WIDTH, THICK, FORK = .215, .0125, .0042, .66
START = np.array([0, -.140, .5445])
_ts = np.linspace(0, 1, 5)
mouth.TONGUE[:] = [tuple(START + [0, -LENGTH * t, 0]) for t in _ts]


def build():
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    ring = 10

    def tube(ts, side):
        rows = []
        for t in ts:
            f = np.clip((t - FORK) / (1 - FORK), 0, 1)
            wide = WIDTH * (1 - .15 * smoothstep(0, FORK, t))
            half = wide if side == 0 else wide * (.52 - .46 * f ** 1.3)
            x = 0. if side == 0 else side * (wide * .48 + .024 * f ** 1.4)
            c = START + [x, -LENGTH * t, .006 * f ** 2]
            thick = THICK * (1 - .75 * f) * (.6 + .4 * smoothstep(0, .1, t))
            rows.append([bm.verts.new(c + [np.cos(a) * half, 0, np.sin(a) * thick]) for a in np.linspace(0, 2 * np.pi, ring, endpoint=False)])
        for i in range(len(rows) - 1):
            for j in range(ring):
                k = (j + 1) % ring
                f = bm.faces.new((rows[i][j], rows[i][k], rows[i + 1][k], rows[i + 1][j]))
                for l, (r, q) in zip(f.loops, ((i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j))):
                    l[uv].uv = (q / ring, .25 + .5 * ts[r])
        for row in (rows[0], rows[-1]):
            for l in bm.faces.new(row).loops:
                l[uv].uv = (.25, .5)

    tube(np.linspace(0, FORK + .03, 10), 0)
    for side in (1, -1):
        tube(np.linspace(FORK - .02, 1, 9), side)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return _finish(bm, "arctic_fox_tongue")
