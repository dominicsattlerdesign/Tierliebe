"""Augen der Schlange: gross und rund wie beim Fuchs, die Pupille nur ein wenig hochkant, damit nichts gruselig wirkt."""
import numpy as np
from .sdf import smoothstep
from . import textures as fox

# Iris oben und unten, dazu der helle Kranz um die Pupille
EYES = {
    "amber": ((.480, .240, .060), (.990, .720, .230), (.99, .86, .42)),
    "green": ((.120, .300, .190), (.600, .820, .420), (.82, .86, .46)),
    "blue": ((.070, .215, .450), (.330, .660, .950), (.60, .84, .98)),
    "brown": ((.170, .085, .055), (.640, .370, .200), (.80, .54, .30)),
}


def texture(folder, color, name, size=512):
    y, x = np.mgrid[0:size, 0:size]
    x, y = (x + .5) / size - .5, (y + .5) / size - .5
    a, th = np.degrees(np.hypot(x, y) * 2 * np.pi), np.arctan2(y, x)
    up = np.sin(th) * np.clip(a / 45, 0, 1)
    rng = np.random.default_rng(3)
    fib = sum(rng.uniform(.3, 1) * np.sin(th * k + rng.uniform(0, 6.3)) for k in (17, 29, 41, 58, 73, 97)) / 6
    iris_r, pupil_r = 74., 33.
    slim = np.degrees(np.hypot(x * 1.22, y * .94) * 2 * np.pi)
    top, low, ring = (np.array(c) for c in EYES[color])
    iris = top + (low - top) * smoothstep(.40, -1., up)[..., None]
    glow = smoothstep(58, 36, a)[..., None]
    iris = iris + (ring - iris) * .30 * glow * smoothstep(.5, -.7, up)[..., None]
    iris = iris * (1 + .15 * fib * smoothstep(pupil_r, pupil_r + 14, a))[..., None] * (1 - .78 * smoothstep(iris_r - 22, iris_r, a))[..., None]
    m = smoothstep(pupil_r + 8, pupil_r - 5, slim)[..., None]
    col = iris * (1 - m) + np.array([.026, .018, .020]) * m
    m = smoothstep(iris_r - 3, iris_r + 4, a)[..., None]
    col = col * (1 - m) + np.array([.58, .54, .51]) * m
    col = col * (1 - .35 * smoothstep(22, 62, np.sin(th) * a))[..., None]
    return fox.save_png(name, col, folder)


def textures(folder, looks):
    """Bernstein gehoert ins Modell, die anderen liegen einzeln daneben."""
    for color in EYES:
        if color != "amber":
            texture(looks, color, "eyes_" + color)
    return texture(folder, "amber", "snake_eye_albedo")
