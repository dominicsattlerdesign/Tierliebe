"""Posen berechnen: Vorwaertskinematik und Zwei-Knochen-IK in reinem numpy.

Welt = Blender-Koordinaten des Rigs (Fuchs schaut nach -Y, Z oben), Winkel in Grad.
Positive X-Drehung senkt die Nase bzw. hebt das Hinterteil.
"""
import numpy as np
from mathutils import Euler, Matrix

LEGS = {k: (f"{k}_upper_leg_", f"{k}_lower_leg_", f"{k}_paw_") for k in ("front", "hind")}


def rot(x=0., y=0., z=0.):
    return np.array(Euler(np.radians([x, y, z])).to_matrix())


class Pose:
    """Lokale Drehung je Knochen plus Verschiebung einzelner Knochen (Weltachsen des Elternknochens)."""

    def __init__(self, rig):
        self.rest = {b.name: np.array(b.matrix_local) for b in rig.data.bones}
        self.parent = {b.name: b.parent.name if b.parent else None for b in rig.data.bones}
        self.local = {}
        self.shift = {}

    def turn(self, bone, x=0., y=0., z=0.):
        self.local[bone] = rot(x, y, z)

    def world(self, bone):
        """(Drehung gegen die Ruhepose, Position des Knochenkopfs)"""
        m, p = self.rest[bone], self.parent[bone]
        r, o = m[:3, :3], m[:3, 3] + self.shift.get(bone, 0)
        d = r @ self.local.get(bone, np.eye(3)) @ r.T
        if p is None:
            return d, o
        dp, op = self.world(p)
        return dp @ d, op + dp @ (o - self.rest[p][:3, 3])

    def orient(self, bone, d):
        """Knochen so drehen, dass seine Weltdrehung gegen die Ruhepose genau d ist."""
        r = self.rest[bone][:3, :3]
        self.local[bone] = r.T @ self.world(self.parent[bone])[0].T @ d @ r

    def leg(self, kind, side, ankle, bend, paw=0., yaw=0.):
        """Knoechel an Weltposition setzen; bend: +1 Knie nach vorn, -1 Knie (Ellbogen) nach hinten."""
        up, low, foot = (n + side for n in LEGS[kind])
        a, b, c = (self.rest[n][:3, 3] for n in (up, low, foot))
        hip = self.world(up)[1]
        l1, l2 = np.linalg.norm(b - a), np.linalg.norm(c - b)
        v = np.asarray(ankle, float) - hip
        dist = np.clip(np.linalg.norm(v), abs(l1 - l2) + 1e-3, l1 + l2 - 1e-4)
        v /= np.linalg.norm(v)
        # quer zum Bein in seiner Schwingebene: schlaegt auch nicht um, wenn das Bein fast waagerecht steht
        pole = -bend * np.cross(rot(z=yaw) @ np.array([1., 0, 0]), v)
        pole -= v * (pole @ v)
        pole /= np.linalg.norm(pole)
        cos = np.clip((l1 ** 2 + dist ** 2 - l2 ** 2) / (2 * l1 * dist), -1, 1)
        knee = l1 * (v * cos + pole * np.sqrt(1 - cos ** 2))
        self.orient(up, _align(b - a, knee))
        self.orient(low, _align(c - b, v * dist - knee))
        self.orient(foot, rot(z=yaw) @ rot(x=paw))

    def tail(self, headings, heights):
        """Schwanz am Boden entlang legen. headings: Richtung je Glied in Grad (0 = nach hinten,
        90 = zur linken Koerperseite), heights: Hoehe des Endes je Glied."""
        for i, (h, z) in enumerate(zip(headings, heights)):
            bone = f"tail_{i + 1:02d}"
            start = self.world(bone)[1]
            a, b = self.rest[bone][:3, 3], self._tail_end(i)
            length = np.linalg.norm(b - a)
            up = np.clip((z - start[2]) / length, -.85, .85)
            # erst zur Seite drehen, dann neigen: so verdreht sich das Fell nicht um die Laengsachse
            r = b - a
            tilt = np.degrees(np.arcsin(up) - np.arctan2(r[2], r[1]))
            self.orient(bone, rot(z=-h) @ rot(x=tilt))

    def _tail_end(self, i):
        nxt = f"tail_{i + 2:02d}"
        if nxt in self.rest:
            return self.rest[nxt][:3, 3]
        m = self.rest[f"tail_{i + 1:02d}"]
        return m[:3, 3] + m[:3, 1] * np.linalg.norm(m[:3, 3] - self.rest[f"tail_{i:02d}"][:3, 3])

    def apply(self, rig):
        for b in rig.pose.bones:
            r = self.rest[b.name][:3, :3]
            b.rotation_mode = "QUATERNION"
            q = Matrix(self.local.get(b.name, np.eye(3))).to_quaternion()
            b.rotation_quaternion = -q if q.dot(b.rotation_quaternion) < 0 else q
            b.location = r.T @ self.shift.get(b.name, np.zeros(3))


def _align(a, b):
    """Kuerzeste Drehung von Richtung a nach b."""
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b)
    v, c = np.cross(a, b), a @ b
    k = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + k + k @ k / (1 + c)
