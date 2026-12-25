"""Kleine SDF-Werkzeugkiste (nur numpy). Alle Funktionen: (N,3)-Punkte -> (N,)-Distanz."""
import numpy as np


def ellipsoid(p, c, r):
    q = p - np.asarray(c, float)
    r = np.asarray(r, float)
    k0 = np.linalg.norm(q / r, axis=1)
    k1 = np.linalg.norm(q / (r * r), axis=1)
    return k0 * (k0 - 1.0) / np.maximum(k1, 1e-9)


def segment_param(p, a, b):
    a, b = np.asarray(a, float), np.asarray(b, float)
    ab = b - a
    t = np.clip(((p - a) @ ab) / (ab @ ab), 0.0, 1.0)
    return t, np.linalg.norm(p - (a + t[:, None] * ab), axis=1)


def cone(p, a, b, ra, rb):
    """Kapsel mit linear veraenderlichem Radius."""
    t, d = segment_param(p, a, b)
    return d - (ra + (rb - ra) * t)


def chain(p, pts, radii, k):
    d = cone(p, pts[0], pts[1], radii[0], radii[1])
    for i in range(1, len(pts) - 1):
        d = smin(d, cone(p, pts[i], pts[i + 1], radii[i], radii[i + 1]), k)
    return d


def smin(a, b, k):
    h = np.maximum(k - np.abs(a - b), 0.0) / k
    return np.minimum(a, b) - h * h * k * 0.25


def smax(a, b, k):
    return -smin(-a, -b, k)


def gradient(f, p, e=1e-3):
    g = np.empty_like(p)
    for i in range(3):
        o = np.zeros(3)
        o[i] = e
        g[:, i] = (f(p + o) - f(p - o)) / (2 * e)
    return g


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def normalize(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)
