"""Was nur der Australian Shepherd hat: sechs Augenfarben und die Masken, aus denen das Spiel sein Fell faerbt."""
import numpy as np
from . import shape, textures
from .mesh import get_co
from .sdf import smoothstep

# Iris oben und unten, dazu der helle Kranz um die Pupille
EYES = {
    "brown": ((.215, .110, .062), (.720, .430, .220), (.86, .60, .32)),
    "dark_brown": ((.110, .058, .040), (.400, .215, .125), (.50, .30, .18)),
    "blue": ((.070, .215, .450), (.330, .660, .950), (.60, .84, .98)),
    "light_blue": ((.280, .490, .660), (.760, .920, .990), (.92, .98, 1.)),
    "amber": ((.480, .240, .060), (.990, .720, .230), (.99, .86, .42)),
    "green": ((.120, .300, .190), (.600, .820, .420), (.82, .86, .46)),
}
SHEETS = ("merle", "marks", "coat_areas", "leg_areas")


def eye_texture(folder, size=512, color="brown"):
    y, x = np.mgrid[0:size, 0:size]
    x, y = (x + .5) / size - .5, (y + .5) / size - .5
    a, th = np.degrees(np.hypot(x, y) * 2 * np.pi), np.arctan2(y, x)
    up = np.sin(th) * np.clip(a / 45, 0, 1)
    rng = np.random.default_rng(3)
    fib = sum(rng.uniform(.3, 1) * np.sin(th * k + rng.uniform(0, 6.3)) for k in (17, 29, 41, 58, 73, 97)) / 6
    iris_r, pupil_r = 74., 33.
    top, low, ring = (np.array(c) for c in EYES[color])
    iris = top + (low - top) * smoothstep(.40, -1., up)[..., None]
    glow = smoothstep(58, 36, a)[..., None]
    iris = iris + (ring - iris) * .28 * glow * smoothstep(.5, -.7, up)[..., None]
    iris = iris * (1 + .15 * fib * smoothstep(pupil_r, pupil_r + 14, a))[..., None] * (1 - .78 * smoothstep(iris_r - 22, iris_r, a))[..., None]
    m = smoothstep(pupil_r + 8, pupil_r - 5, a)[..., None]
    col = iris * (1 - m) + np.array([.026, .018, .020]) * m
    m = smoothstep(iris_r - 3, iris_r + 4, a)[..., None]
    col = col * (1 - m) + np.array([.58, .54, .51]) * m
    col = col * (1 - .35 * smoothstep(22, 62, np.sin(th) * a))[..., None]
    return textures.save_png("aussie_eye_albedo" if color == "brown" else "eyes_" + color, col, folder)


def mask_textures(body, size, folder):
    """Vier Bilder mit je drei Masken, im selben Bild-Raum wie das Fell."""
    buf, mask = textures.rasterize(body.data, size, get_co(body.data))
    values = shape.masks(buf[mask].astype(float))
    for i, name in enumerate(SHEETS):
        img = np.zeros((size, size, 3), np.float32)
        img[mask] = values[:, 3 * i:3 * i + 3]
        textures.save_png(name, textures.dilate(img, mask), folder, True)
    return values
