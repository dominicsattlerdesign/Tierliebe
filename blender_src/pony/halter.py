"""Halfter fuers Pony, auf den Kopf des fertigen Modells geschnitten: Jeder Riemen ist ein Schnitt durch das Koerpernetz,
ein Stueck nach aussen geschoben. In der Ruhehaltung modelliert; LeadRope haengt es an den Kopfknochen.

    python blender_src/pony/halter.py      (nach build.py)
"""
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(ROOT, "blender_src", "props"))
import bpy  # noqa: E402
import bmesh  # noqa: E402
from propkit import kit  # noqa: E402
from propkit.kit import mat, tube  # noqa: E402

RED, GOLD = "C95F4E", "F2BC4B"
OUT = .016                                                               # so weit ueber der Haut: knapp auf dem Fell
CHIN = (0, -.445, .598)                                                  # Ring fuer den Strick (Blender: vorn = -Y)


def head_mesh():
    bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "animals", "pony", "model", "pony.glb"))
    ob = next(o for o in bpy.data.objects if o.name.startswith("pony_body"))
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bm.transform(ob.matrix_world)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    return bm


def cut_loop(source, at, normal, keep=lambda q: True):
    """Umriss des Kopfes in dieser Ebene als Punkte der Reihe nach, geglaettet und nach aussen geschoben."""
    bm = source.copy()
    res = bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=at, plane_no=normal)
    q = np.array([v.co[:] for v in res["geom_cut"] if isinstance(v, bmesh.types.BMVert) and keep(v.co)])
    n = np.array(normal, float) / np.linalg.norm(normal)
    u = np.array([1., 0, 0])
    w = np.cross(n, u)
    mid = q.mean(0)
    a = np.arctan2((q - mid) @ w, (q - mid) @ u)
    r = np.hypot((q - mid) @ w, (q - mid) @ u)
    out = []
    for k in np.linspace(-np.pi, np.pi, 40, endpoint=False):             # Aussenradius je Richtung
        near = np.abs((a - k + np.pi) % (2 * np.pi) - np.pi) < .16
        out.append(r[near].max() if near.any() else np.nan)
    out = np.array(out)
    good = ~np.isnan(out)
    out = np.interp(np.arange(40), np.arange(40)[good], out[good], period=40)
    for _ in range(3):
        out = (np.roll(out, 1) + out * 2 + np.roll(out, -1)) / 4
    return [mid + (np.cos(k) * u + np.sin(k) * w) * (v + OUT) for k, v in zip(np.linspace(-np.pi, np.pi, 40, endpoint=False), out)]


def halter():
    bm = head_mesh()
    red, gold = mat("fabric_halter", RED), mat("metal_ring", GOLD)
    nose = cut_loop(bm, (0, -.455, .75), (0, -1, .10), lambda c: c.z > .55)
    poll = cut_loop(bm, (0, -.135, .75), (0, -1, -.30), lambda c: c.z > .50 and abs(c.x) < .3)
    p = [tube([tuple(q) for q in loop], .0165, red, closed=True, n=8, k=2) for loop in (nose, poll)]
    side = cut_loop(bm, (0, -.30, .705), (0, .12, 1), lambda c: c.y < -.05)
    for s in (-1, 1):                                                    # Backenriemen: das Stueck zwischen beiden
        q = sorted((v for v in side if v[0] * s > .05 and -.455 < v[1] < -.17), key=lambda v: v[1])
        ends = [min(nose, key=lambda v: np.linalg.norm(v - q[0])), min(poll, key=lambda v: np.linalg.norm(v - q[-1]))]
        p.append(tube([tuple(v) for v in [ends[0]] + q + [ends[1]]], .0155, red, n=8, k=2))
        p += [tube([(e[0] + s * .010, e[1] + np.cos(a) * .026, e[2] + np.sin(a) * .026) for a in np.linspace(0, 2 * np.pi, 12, False)], .008, gold, closed=True, n=6, k=2) for e in ends]
    p.append(tube([(np.cos(a) * .024, CHIN[1], CHIN[2] + np.sin(a) * .024) for a in np.linspace(0, 2 * np.pi, 12, False)], .008, gold, closed=True, n=6, k=2))
    return p


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    parts = halter()
    ob = kit.join("pony_halter", parts)
    for other in list(bpy.data.objects):
        if other != ob:
            bpy.data.objects.remove(other)
    bpy.ops.export_scene.gltf(filepath=os.path.join(ROOT, "game", "models", "items", "pony_halter.glb"), export_format="GLB", export_yup=True, export_animations=False, export_vertex_color="ACTIVE", export_all_vertex_colors=False)
    print("[pony] Halfter:", sum(len(q.vertices) - 2 for q in ob.data.polygons), "Dreiecke")


main()
