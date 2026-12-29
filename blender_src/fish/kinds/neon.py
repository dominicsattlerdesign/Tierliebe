"""Neonfisch: winzig und schlank, leuchtend blauer Streifen, rote hintere Haelfte, flinke kleine Zuckungen."""
import numpy as np
from kit import fins, w
from kit.skin import Paint, noise, smooth
from foxbuild.sdf import chain, ellipsoid, smin

LID = (.12, .42, .62)
SKIN = dict(row=.042, around=30, sheen=(.75, 1., 1.), sheen_on=.22, blush=(1., .55, .55), socket=(.04, .14, .24), rough=.34)
GAIT = dict(walk=.82, run=.30, sway=.7, head=.45, tail=.75, fins=.75, lag=1., scull=1.5, soft=.7, hover=.6)


def trunk(q):
    d = ellipsoid(q, (0, .06, .600), (.186, .345, .208))
    d = smin(d, ellipsoid(q, (0, .02, .545), (.160, .235, .175)), .05)
    return smin(d, chain(q * [1.5, 1, 1], [(0, .22, .610), (0, .36, .620), (0, .475, .628)], [.130, .088, .062], .05), .10)


def _stripe(p):
    line = .640 + .030 * smooth(-.2, .1, p[:, 1]) - .035 * smooth(.15, .40, p[:, 1])
    half = (.036 * smooth(.46, .30, p[:, 1]) + .010) * smooth(-.235, -.06, p[:, 1])
    q = np.abs(p[:, 0])
    return smooth(half + .010, half - .006, np.abs(p[:, 2] - line)) * smooth(-.235, -.12, p[:, 1]) * smooth(.45, .39, p[:, 1]) * smooth(.03, .07, q)


def paint(p):
    n = .5 * noise(p)
    y, z = p[:, 1] + n, p[:, 2] + n
    c = Paint(p, (.86, .93, .95))
    c.add((.16, .42, .50), .95 * smooth(.64, .74, z))
    c.add((.99, .93, .88), .8 * smooth(-.2, -.36, y) * smooth(.62, .52, z))
    red = smooth(-.01, .10, y) * smooth(.655, .615, z)
    c.add((.96, .10, .12), red)
    stripe = _stripe(p)
    c.add((.05, .86, 1.), stripe)
    return c, np.clip(.95 * stripe + .28 * red, 0, 1)


def sails():
    fork = lambda u: .30 * (1 - .48 * np.exp(-((u - .5) / .20) ** 2))
    return [fins.tail(-46, 46, fork, width=.085, ruffle=fins.ripple(3, .03)),
            fins.dorsal(.03, .12, lambda u: .17 * (1 - .45 * u), sweep=.11, lean=.03),
            fins.anal(.13, .16, lambda u: .13 * (1 - .4 * u), sweep=.07, lean=.0)] + fins.pectorals(.165) + fins.pelvics(.13)


def fin_paint(u, v, ray):
    c = fins.ramp(v, [(0, (.96, .30, .28)), (.35, (.98, .62, .58)), (1, (.92, .98, 1.))])
    return c, .82 - .34 * smooth(.1, .9, v) + .16 * ray


def _zip(rig):
    """Freude: zwei blitzschnelle Zickzack-Huepfer."""
    a = w.animations
    def pose(t):
        one, two = a.bump(t, .15, .35, .55, .8), a.bump(t, .85, 1.05, 1.25, 1.5)
        p = a.swim(rig, a.TAU * 4 * t, .5 + 1.3 * (one + two), .6 * (one + two), 1., a.TAU * 3 * t)
        p.shift["body"] += [.17 * one - .17 * two, -.06 * (one + two), .09 * (one + two)]
        a.swing(p, "body", z=34 * one - 34 * two, y=-16 * one + 16 * two)
        return p
    a._clip(rig, "joy", 1.8, pose)
    a.fox._mouth_clip(rig, "joy_mouth", 1.8, lambda t: (lambda k: dict(jaw=11 * k, corner=(.004 * k, .001 * k, .007 * k)))(a.bump(t, .1, .3, 1.4, 1.7)))


CLIPS = {"_joy": _zip}
