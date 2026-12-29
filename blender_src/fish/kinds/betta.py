"""Kampffisch: langer Koerper in Koenigsblau, riesige wallende Flossen, langsame, wuerdevolle Bewegungen."""
import numpy as np
from kit import fins, w
from kit.skin import Paint, noise, smooth
from foxbuild.sdf import chain, ellipsoid, smin

LID = (.10, .17, .58)
SKIN = dict(row=.047, around=30, sheen=(.36, .95, .98), sheen_on=.55, blush=(.95, .42, .62), socket=(.03, .04, .14), rough=.36)
GAIT = dict(walk=1.75, run=.80, sway=.8, head=.8, tail=.8, fins=.85, lag=.8, scull=.9, soft=1.5, hover=.8)


def trunk(q):
    d = ellipsoid(q, (0, .07, .605), (.212, .360, .238))
    d = smin(d, ellipsoid(q, (0, .02, .540), (.182, .245, .195)), .05)
    return smin(d, chain(q * [1.5, 1, 1], [(0, .22, .612), (0, .36, .622), (0, .475, .628)], [.165, .125, .090], .05), .10)


def paint(p):
    n = noise(p)
    y, z = p[:, 1] + n, p[:, 2] + n
    c = Paint(p, (.10, .24, .80))
    c.add((.05, .10, .46), .85 * smooth(.70, .86, z))
    c.add((.09, .56, .86), .75 * smooth(.62, .50, z) * smooth(-.18, .0, y))
    c.add((.20, .16, .62), .8 * smooth(-.12, -.30, y) * smooth(.56, .66, z))
    c.add((.62, .50, .92), .75 * smooth(-.16, -.32, y) * smooth(.60, .50, z))
    c.add((.74, .12, .50), .55 * smooth(.30, .46, y))
    return c


def sails():
    moon = lambda u: .72 * (1 - .06 * np.cos(2 * np.pi * u))
    out = [fins.tail(-84, 84, moon, width=.15, ruffle=fins.ripple(7, .07), bow=.05),
           fins.dorsal(.02, .30, lambda u: .30 + .08 * np.sin(np.pi * u), sweep=.17, lean=.24, ruffle=fins.ripple(4, .07)),
           fins.anal(.05, .33, lambda u: .27 + .13 * u, sweep=.10, lean=.22, ruffle=fins.ripple(5, .07))]
    return out + fins.pectorals(.235) + fins.pelvics(.40, low=-66, high=-44, at=.0, root=.04)


def fin_paint(u, v, ray):
    c = fins.ramp(v, [(0, (.10, .26, .86)), (.28, (.16, .34, .92)), (.52, (.52, .16, .74)), (.76, (.90, .16, .46)), (.92, (.98, .40, .50)), (1, (1., .84, .82))])
    c = c + (np.array([.30, .86, .96]) - c) * (.42 * ray * smooth(.75, .1, v))[..., None]
    return c, 1 - .22 * smooth(.3, 1., v) + .10 * ray


def _flare(rig):
    """Zeigt sich: alle Flossen aufgestellt, Kiemen abgespreizt, dreht sich stolz hin und her."""
    a = w.animations
    def pose(t):
        on = a.bump(t, .1, .8, 2.7, 3.4)
        p = a.swim(rig, a.TAU * .9 * t, .5, 0, 1 - .5 * on, a.TAU * t)
        a.swing(p, "body", z=16 * on * np.sin(a.TAU * .45 * t), x=-7 * on)
        a.swing(p, "dorsal", x=-30 * on, y=3 * on * np.sin(a.TAU * 5 * t))
        a.swing(p, "anal", x=26 * on)
        a.pecs(p, sweep=-34 * on, flap=18 * on + 6 * on * np.sin(a.TAU * 4 * t))
        for s, side in a.SIDES:
            a.swing(p, f"pelvic_01_{s}", x=-26 * on)
            p.shift[f"gill_{s}"] = np.array([side * .030 * on, -.012 * on, 0])
        for bone, k in (("fin_01", 4), ("fin_02", 6), ("fin_03", 7)):
            a.swing(p, bone, z=k * on * np.sin(a.TAU * 4 * t))
        return p
    c = a.fox._Clip(rig, "flare")
    for f in range(0, round(3.6 * a.FPS) + 1):
        c.pose(pose(f / a.FPS), f, a.BODY + ["gill_L", "gill_R"], {})
    a.fox._mouth_clip(rig, "flare_mouth", 3.6, lambda t: dict(jaw=7 * a.bump(t, .2, .8, 2.6, 3.2), corner=(.003, .0, .003)))


def _pirouette(rig):
    """Freude: eine langsame Drehung mit weit wallenden Flossen."""
    a = w.animations
    def pose(t):
        on = a.bump(t, .1, .7, 2.3, 3.1)
        u = float(w.sdf.smoothstep(.4, 2.6, t))
        p = a.swim(rig, a.TAU * 1.2 * t, .6 + .5 * on, 0, 1., a.TAU * t)
        p.shift["body"] += [0, 0, .10 * on]
        a.swing(p, "body", y=22 * on * np.sin(a.TAU * .5 * t), x=-14 * on)
        r = p.rest["body"][:3, :3]
        p.local["body"] = (r.T @ w.posing.rot(z=360 * u) @ r) @ p.local["body"]
        a.swing(p, "dorsal", x=-20 * on)
        a.pecs(p, sweep=-20 * on, flap=16 * on)
        return p
    a._clip(rig, "joy", 3.2, pose)
    a.fox._mouth_clip(rig, "joy_mouth", 3.2, lambda t: (lambda k: dict(jaw=9 * k, corner=(.004 * k, .001 * k, .007 * k)))(a.bump(t, .3, .8, 2.5, 3.0)))


CLIPS = {"_joy": _pirouette}
MORE_CLIPS = [_flare]
