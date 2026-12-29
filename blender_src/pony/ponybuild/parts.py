"""Was nur das Pony hat: vier glatte Hufe und zwei Nuestern."""
import bmesh
import numpy as np
from . import pony_shape as own, shape
from .mesh import _finish, get_co

SIDES = (("L", 1), ("R", -1))


def build_hooves():
    """Kleine Glocken, unten breiter, vorn schraeg. Gibt das Mesh und die Gewichte je Hufknochen zurueck."""
    bm = bmesh.new()
    owner, ring = [], 24
    rows = [(.000, .046), (.004, .0505), (.016, .0500), (.032, .0470), (.046, .0435), (.052, .040), (.054, .030)]
    for kind in ("front", "hind"):
        for s, x in SIDES:
            middle, circles = own.hoof(x, kind), []
            for z, r in rows:
                slope = -.010 * (1 - z / .054)                        # die Zehe steht vor
                circles.append([bm.verts.new(middle + [r * np.cos(a), r * 1.06 * np.sin(a) + slope, z])
                                for a in np.linspace(0, 2 * np.pi, ring, endpoint=False)])
            for a, b in zip(circles[:-1], circles[1:]):
                for j in range(ring):
                    bm.faces.new((a[j], a[(j + 1) % ring], b[(j + 1) % ring], b[j]))
            bm.faces.new(circles[0])
            bm.faces.new(circles[-1])
            owner += [f"{kind}_paw_{s}"] * (ring * len(rows))
    owner = np.array(owner)
    return _finish(bm, "arctic_fox_hooves"), {k: (owner == k).astype(float) for k in sorted(set(owner))}


def build_nostrils():
    """Zwei weiche, dunkle Mulden seitlich vorn an der Schnauze."""
    bm = bmesh.new()
    for x in (1, -1):
        at = own.NOSTRIL * [x, 1, 1]
        for _ in range(60):                                           # auf die Oberflaeche ziehen
            at = at + [0, np.clip(shape.fox(at[None])[0] * .8, -.02, .02), 0]
        for v in bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=10, radius=1)["verts"]:
            c = np.array(v.co) * [.0088, .0040, .0118]
            a = np.radians(28 * x)                                    # oben zueinander geneigt
            c = np.array([c[0] * np.cos(a) - c[2] * np.sin(a), c[1], c[0] * np.sin(a) + c[2] * np.cos(a)])
            b = np.radians(52 * x)                                    # nach aussen gewandt
            v.co = at + [c[0] * np.cos(b) - c[1] * np.sin(b), c[0] * np.sin(b) + c[1] * np.cos(b) - .0004, c[2]]
    return _finish(bm, "arctic_fox_nose")
