"""Kachelbare Strukturtexturen: Holzmaserung, Stoffgewebe, Plueschflausch. Neutral hell, die Farbe kommt vom Modell."""
import os

import bpy
import numpy as np


def _noise(n, fx, fy, seed, octaves=4):
    """Kachelbares Rauschen aus gefilterten Frequenzen; fx, fy = Wellen je Kachel."""
    rng = np.random.default_rng(seed)
    kx, ky = np.meshgrid(np.fft.fftfreq(n) * n, np.fft.fftfreq(n) * n)
    amp = sum(.55 ** o * np.exp(-((kx / fx / 2 ** o) ** 2 + (ky / fy / 2 ** o) ** 2)) for o in range(octaves))
    amp[0, 0] = 0
    v = np.fft.ifft2(np.fft.fft2(rng.normal(size=(n, n))) * amp).real
    return v / v.std()


def _save(path, rgb):
    h, w = rgb.shape[:2]
    img = bpy.data.images.new("t", w, h)
    img.colorspace_settings.name = "Non-Color"
    img.pixels.foreach_set(np.dstack([np.clip(rgb, 0, 1), np.ones((h, w))]).astype(np.float32).ravel())
    img.filepath_raw, img.file_format = path, "PNG"
    img.save()


def _normal(height, strength):
    dx = np.roll(height, -1, 1) - np.roll(height, 1, 1)
    dy = np.roll(height, -1, 0) - np.roll(height, 1, 0)
    n = np.dstack([-dx * strength, -dy * strength, np.ones_like(height)])
    return n / np.linalg.norm(n, axis=2, keepdims=True) * .5 + .5


def write(folder, n=512):
    os.makedirs(folder, exist_ok=True)
    gray = lambda v: np.dstack([v] * 3)
    y, x = np.mgrid[0:n, 0:n] / n
    # Holz: ruhige, breite Maserung laengs U, wie gemalt
    warp = _noise(n, 1.2, 2.5, 1) * .035
    rings = np.sin(2 * np.pi * (6 * (y + warp)) + 1.2 * np.sin(2 * np.pi * (2 * y + warp * 3)))
    wood = .93 + .05 * np.tanh(rings * 1.4) + .012 * _noise(n, 3, 60, 2)
    _save(os.path.join(folder, "wood.png"), gray(wood))
    # Stoff: weiches Leinengewebe
    k = 40
    a, b = np.sin(2 * np.pi * k * x), np.sin(2 * np.pi * k * y)
    over = (np.sin(np.pi * k * x) * np.sin(np.pi * k * y)) > 0
    h = np.where(over, np.abs(a), np.abs(b)) + .25 * _noise(n, 20, 20, 3)
    _save(os.path.join(folder, "fabric.png"), gray(.93 + .03 * h - .03 + .015 * _noise(n, 5, 5, 4)))
    _save(os.path.join(folder, "fabric_normal.png"), _normal(h, .55))
    # Pluesch: kurze, wirre Flausen
    h = _noise(n, 42, 42, 5, 2)
    _save(os.path.join(folder, "plush.png"), gray(.93 + .035 * h))
    _save(os.path.join(folder, "plush_normal.png"), _normal(h, .35))
