"""Kachelbare Texturen fuers Aquarium nach game/aquarium (numpy und Pillow noetig):  python tools/make_water_textures.py

gravel.png: R = Farbwahl je Steinchen, G = Woelbung, B = Nachbar (Schatten in den Fugen); caustics.png: Lichtnetz.
"""
import os

import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "game", "aquarium")
SIZE = 512


def cells(count, seed, jitter=.8):
    """Abstand zum naechsten und zweitnaechsten Punkt eines verrauschten Gitters und dessen Nummer; nahtlos."""
    rng = np.random.default_rng(seed)
    pts = (np.stack(np.meshgrid(np.arange(count), np.arange(count), indexing="ij"), -1) + .5 + jitter * (rng.uniform(size=(count, count, 2)) - .5)) / count
    pick = rng.uniform(size=(count, count))
    y, x = (np.mgrid[0:SIZE, 0:SIZE] + .5) / SIZE
    at = np.stack([y, x], -1)
    base = np.floor(at * count).astype(int)
    first, second, chosen = np.full((SIZE, SIZE), 9.), np.full((SIZE, SIZE), 9.), np.zeros((SIZE, SIZE))
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            c = base + [dy, dx]
            w = c % count
            p = pts[w[..., 0], w[..., 1]] + (c - w) / count
            d = np.linalg.norm(at - p, axis=-1) * count
            near = d < first
            second = np.where(near, first, np.minimum(second, d))
            chosen = np.where(near, pick[w[..., 0], w[..., 1]], chosen)
            first = np.minimum(first, d)
    return first, second, chosen


def save(name, *layers):
    im = np.stack([np.clip(l, 0, 1) for l in layers], -1)
    Image.fromarray((im * 255).astype(np.uint8)).save(os.path.join(OUT, name))


a, b, pick = cells(22, 1)
gap = np.clip((b - a) / .30, 0, 1)
save("gravel.png", pick, np.sqrt(np.clip(1 - (a / .85) ** 2, 0, 1)), gap)
a, b, _ = cells(7, 5, 1.)
c, d, _ = cells(5, 8, 1.)
net = lambda p, q: np.exp(-((q - p) / .16) ** 1.3)
save("caustics.png", net(a, b), net(c, d), net(a, b) * .6 + net(c, d) * .4)
