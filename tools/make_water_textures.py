"""Kachelbare Texturen fuers Aquarium nach game/aquarium (numpy und Pillow noetig):  python tools/make_water_textures.py

gravel.png: R = Farbwahl je Steinchen, G = Woelbung, B = Schatten zwischen hoeher liegenden Nachbarn; caustics.png: Lichtnetz.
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


def heap(count, seed, radius, SIZE=1024):
    """Viele uebereinander liegende runde Steinchen von oben: Farbwahl, Helligkeit der Woelbung, Schatten daneben; nahtlos."""
    rng = np.random.default_rng(seed)
    top = np.full((SIZE, SIZE), -9.)
    pick, dome = np.zeros((SIZE, SIZE)), np.zeros((SIZE, SIZE))
    y, x = np.mgrid[0:SIZE, 0:SIZE] / SIZE
    for i in range(count):
        cy, cx, turn = rng.uniform(), rng.uniform(), rng.uniform(0, np.pi)
        a = radius * rng.uniform(.75, 1.25)
        b = a * rng.uniform(.68, .95)
        dy, dx = (y - cy + .5) % 1 - .5, (x - cx + .5) % 1 - .5
        u, v = (dx * np.cos(turn) + dy * np.sin(turn)) / a, (dy * np.cos(turn) - dx * np.sin(turn)) / b
        r = (np.abs(u) ** 2.3 + np.abs(v) ** 2.3)
        up = np.sqrt(np.clip(1 - r, 0, 1))
        z = np.where(r < 1, rng.uniform(0, .75) + up, -9)
        near = z > top
        top, pick, dome = np.where(near, z, top), np.where(near, (rng.integers(4) + .5) / 4, pick), np.where(near, np.clip(.75 * up ** 1.6 + .25 * (1 - dy / a * .9 - dx / a * .5) * up ** .5, 0, 1), dome)
    low = top.copy()
    # Weicher Schatten: So viel hoeher liegt die Umgebung
    spec = np.fft.rfft2(np.clip(low, 0, 3))
    fy, fx = np.fft.fftfreq(SIZE)[:, None], np.fft.rfftfreq(SIZE)[None, :]
    around = np.fft.irfft2(spec * np.exp(-2 * (np.pi * 16) ** 2 * (fy ** 2 + fx ** 2)), (SIZE, SIZE))
    return pick, dome, np.clip(1 - np.clip(around - top + .10, 0, 2) * 1.0, 0, 1)


save("gravel.png", *heap(1700, 1, .034))
a, b, _ = cells(7, 5, 1.)
c, d, _ = cells(5, 8, 1.)
net = lambda p, q: np.exp(-((q - p) / .16) ** 1.3)
save("caustics.png", net(a, b), net(c, d), net(a, b) * .6 + net(c, d) * .4)
