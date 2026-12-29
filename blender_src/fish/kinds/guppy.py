"""Guppy: klein, bunt, lebhaft. Schlanker Koerper, riesiger bunter Faecherschwanz, schneller Schwanzschlag."""
import numpy as np
from kit import fins, w
from kit.skin import Paint, noise, smooth
from foxbuild.sdf import chain, ellipsoid, smin

LID = (.38, .70, .74)
SKIN = dict(row=.045, around=30, sheen=(.75, 1., .98), sheen_on=.34, blush=(1., .55, .50), socket=(.10, .20, .24))
GAIT = dict(walk=.72, run=.34, sway=1.25, head=.7, tail=1.05, fins=1.15, lag=1.1, scull=1.2, hover=1.3)


def trunk(q):
    d = ellipsoid(q, (0, .05, .600), (.205, .330, .228))
    d = smin(d, ellipsoid(q, (0, .02, .540), (.178, .235, .195)), .05)
    return smin(d, chain(q * [1.45, 1, 1], [(0, .20, .612), (0, .36, .622), (0, .475, .628)], [.150, .108, .080], .05), .10)


def paint(p):
    n = noise(p)
    y, z = p[:, 1] + n, p[:, 2] + n
    c = Paint(p, (.46, .80, .82))
    c.add((.20, .56, .74), .85 * smooth(.62, .80, z))
    c.add((.98, .95, .86), smooth(.53, .43, z))
    c.add((.99, .88, .66), .7 * smooth(-.18, -.34, y) * smooth(.72, .58, z))
    c.add((.42, .30, .76), .9 * smooth(.06, .22, y) * smooth(.52, .62, z))
    c.add((.98, .42, .30), .95 * smooth(.24, .38, y))
    for at, r, col in (((0, .10, .600), .046, (1., .56, .16)), ((0, .215, .650), .036, (.10, .16, .36)), ((0, .20, .555), .030, (1., .80, .22)),
                       ((0, .325, .600), .030, (1., .86, .30))):
        c.add(col, .95 * c.spot(at, r))
    return c


def sails():
    fan = lambda u: .60 * (1 - .10 * (2 * u - 1) ** 4)
    out = [fins.tail(-58, 58, fan, width=.13, ruffle=fins.ripple(5, .05), bow=.035),
           fins.dorsal(.03, .16, lambda u: .19 + .07 * u, sweep=.16, lean=.22, ruffle=fins.ripple(3, .05)),
           fins.anal(.24, .08, lambda u: .13, sweep=.06)]
    return out + fins.pectorals(.215) + fins.pelvics(.15)


def fin_paint(u, v, ray):
    c = fins.ramp(v, [(0, (.99, .46, .28)), (.30, (1., .66, .18)), (.55, (.98, .36, .50)), (.80, (.46, .30, .82)), (1, (.30, .66, .92))])
    for a, b, r in ((.18, .42, .045), (.38, .60, .050), (.55, .38, .040), (.70, .64, .052), (.86, .45, .044), (.28, .78, .040), (.52, .80, .046), (.80, .84, .040)):
        c = c + (np.array([.13, .12, .34]) - c) * (.85 * smooth(r * 1.25, r * .75, np.hypot((u - a) * 1.6, v - b)))[..., None]
    return c, 1 - .30 * smooth(.2, 1., v) + .12 * ray


def _dance(rig):
    """Balztanz: S-Form, zittern, einmal um die Hochachse schwingen."""
    a = w.animations
    def pose(t):
        on = a.bump(t, .1, .5, 1.9, 2.5)
        p = a.swim(rig, a.TAU * 3.4 * t, .7 + .9 * on, 0, 1., a.TAU * 2.4 * t)
        a.swing(p, "body", z=26 * on * np.sin(a.TAU * .8 * t), y=20 * on * np.sin(a.TAU * .8 * t + 1.2), x=-8 * on)
        p.shift["body"] += [.10 * on * np.sin(a.TAU * .8 * t), 0, .05 * on * np.sin(a.TAU * 1.6 * t)]
        a.swing(p, "dorsal", x=-16 * on)
        a.pecs(p, sweep=-24 * on, flap=14 * on * np.sin(a.TAU * 5 * t))
        return p
    a._clip(rig, "joy", 2.6, pose)
    a.fox._mouth_clip(rig, "joy_mouth", 2.6, lambda t: (lambda k: dict(jaw=12 * k, corner=(.004 * k, .001 * k, .007 * k)))(a.bump(t, .3, .6, 2.1, 2.5)))


CLIPS = {"_joy": _dance}
