"""Wimpern am Oberlid: je Auge ein Faecher aus wenigen, kraeftigen Wimpern, aussen am laengsten.

Jede Wimper hat einen eigenen Knochen. Offen sitzt sie auf dem Lidrand, beim Schliessen nimmt die Lidkante sie mit.
Winkel im Lidsystem: b = Lage quer ueber das Auge (0 = aussen, 180 = innen), a = Hoehe (0 = Blickrichtung, 90 = oben).
"""
import bmesh
import numpy as np
from mathutils import Matrix, Vector
from . import shape
from .mesh import _finish, yaw
from .sdf import normalize, smoothstep

LASHES = [(42, .025), (50, .031), (59, .031), (69, .027), (80, .021)]   # (b, Laenge)
RADIUS = .0036
LID_CLOSED = -16.                                                        # Hoehe der geschlossenen Lidkante
DROOP = 35.                                                              # so weit senken sich die Wimpern zusaetzlich zum Lid


def _dir(b, a, side):
    b, a = np.radians([b, a])
    return yaw([side * np.cos(b), -np.sin(b) * np.cos(a), np.sin(b) * np.sin(a)], side * shape.EYE_YAW)


def _open_height(b):
    """Hoehe des Lidrands (Kante zwischen Augenhoehle und Kopf) an der Stelle b."""
    a = np.linspace(5, 100, 400)
    p = np.array([shape.EYE_C + (shape.SOCKET_R + .005) * _dir(b, x, 1) for x in a])
    return a[np.argmax(shape.fox(p) < 0)]


HEIGHTS = [_open_height(b) for b, _ in LASHES]


def bones():
    """(Name, Seite, Nummer, Wurzel, Ende)"""
    for s, side in (("L", 1), ("R", -1)):
        c = shape.EYE_C * [side, 1, 1]
        for i, (b, _) in enumerate(LASHES):
            n = _dir(b, HEIGHTS[i], side)
            root = c + (shape.SOCKET_R + .005) * n
            yield f"eyelash_{i + 1}_{s}", side, i, root, root + .02 * n


NAMES = [n for n, *_ in bones()]


def lid_slant(tilt, side):
    """Drehung um die Blickachse des Lids; positiv = aussen tiefer (traurig)."""
    return np.array(Matrix.Rotation(np.radians(-side * tilt), 3, Vector(_dir(90, 0, side))))


def close(k, lid_open, tilt=0.):
    """Je Knochen (Name, Verschiebung, Drehmatrix) fuer Lidschluss k = 0..1; tilt senkt die Lidkante aussen (Grad)."""
    edge = LID_CLOSED + lid_open * (1 - k)
    for name, side, i, root, _ in bones():
        a = min(HEIGHTS[i], edge)                                        # erst wenn die Lidkante vorbeikommt
        lid = (shape.EYE_R + .0022) * (1 + .045 * max(0., (k - .55) / .45))
        r = shape.SOCKET_R + .005
        r += (lid - r) * float(smoothstep(0, 14, HEIGHTS[i] - a))
        slant = lid_slant(tilt, side)
        new = shape.EYE_C * [side, 1, 1] + r * slant @ _dir(LASHES[i][0], a, side)
        move = np.diff(shape.proportions([root, new]), axis=0)[0]
        turn = Matrix.Rotation(np.radians(HEIGHTS[i] - a + DROOP * k), 3, Vector(yaw([1, 0, 0], side * shape.EYE_YAW)))
        yield name, move, slant @ np.array(turn)


def build():
    bm = bmesh.new()
    owner, ring, rows = [], 8, 9
    for name, side, i, root, _ in bones():
        b, length = LASHES[i]
        n = _dir(b, HEIGHTS[i], side)
        gaze = _dir(90, 12, side)
        out = normalize(n - gaze * (n @ gaze))                           # vom Auge weg
        sweep = normalize(out + .55 * _dir(0, 0, side))                  # Spitzen schwingen nach aussen
        t = np.linspace(0, 1, rows)[:, None]
        p0, p1, p2 = root, root + length * (.60 * gaze + .30 * out), root + length * (.62 * gaze + sweep)
        pts = (1 - t) ** 2 * p0 + 2 * t * (1 - t) * p1 + t ** 2 * p2      # waechst nach vorn und biegt sich nach oben
        tan = normalize(np.gradient(pts, axis=0))
        wide = normalize(np.cross(gaze, out))
        circle = []
        for q, d, s in zip(pts, tan, t[:, 0]):
            r = RADIUS * (1 - s ** 1.6) ** .8 + 1e-4
            flat = np.cross(d, wide)
            circle.append([bm.verts.new(q + r * (np.cos(w) * wide + .7 * np.sin(w) * flat))
                           for w in np.linspace(0, 2 * np.pi, ring, endpoint=False)])
        owner += [name] * (rows * ring)
        for r0, r1 in zip(circle[:-1], circle[1:]):
            for j in range(ring):
                bm.faces.new((r0[j], r0[(j + 1) % ring], r1[(j + 1) % ring], r1[j]))
        bm.faces.new(circle[-1])
        bm.faces.new(circle[0])
    owner = np.array(owner)
    return _finish(bm, "arctic_fox_lashes"), {k: (owner == k).astype(float) for k in NAMES}
