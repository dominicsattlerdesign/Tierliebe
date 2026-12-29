"""Platy: rundlich, sonnig orange-rot mit gelbem Gesicht und dunklen Tupfen am Schwanz; huepft beim Schwimmen."""
import numpy as np
from kit import fins, w
from kit.skin import Paint, noise, smooth
from foxbuild.sdf import chain, ellipsoid, smin

LID = (.98, .60, .13)
SKIN = dict(row=.050, around=28, sheen=(1., .93, .70), sheen_on=.24, blush=(.98, .36, .28), socket=(.36, .12, .05))


def _hop(anim, p, ph, beat):
    # Nickt froehlich im Takt
    p.shift["body"] = p.shift["body"] + np.array([0, 0, .014 * beat * np.sin(2 * ph)])
    anim.swing(p, "body", x=3.2 * beat * np.sin(2 * ph + .8))


GAIT = dict(walk=1.0, run=.44, sway=1.35, head=1.1, tail=1.15, fins=1.0, lag=.9, scull=1.1, soft=.8, hover=1.5, extra=_hop)


def trunk(q):
    d = ellipsoid(q, (0, .035, .605), (.240, .315, .300))
    d = smin(d, ellipsoid(q, (0, .02, .515), (.215, .260, .232)), .05)
    return smin(d, chain(q * [1.5, 1, 1], [(0, .20, .615), (0, .34, .622), (0, .475, .628)], [.200, .145, .105], .05), .09)


def paint(p):
    n = noise(p)
    y, z = p[:, 1] + n, p[:, 2] + n
    c = Paint(p, (1., .46, .09))
    c.add((.94, .19, .10), .95 * smooth(-.02, .16, y))
    c.add((.88, .20, .06), .55 * smooth(.76, .92, z))
    c.add((1., .82, .26), .95 * smooth(-.04, -.22, y) * smooth(.80, .66, z))
    c.add((1., .93, .74), .95 * smooth(.45, .36, z))
    for at, r in (((0, .385, .628), .052), ((0, .325, .690), .029), ((0, .325, .566), .029)):
        c.add((.12, .07, .12), c.spot(at, r, .16))
    return c


def sails():
    fan = lambda u: .30 * (1 - .10 * (2 * u - 1) ** 4)
    return [fins.tail(-52, 52, fan, width=.135, ruffle=fins.ripple(4, .03)),
            fins.dorsal(.0, .24, lambda u: .17 * np.sin(np.pi * (.22 + .62 * (1 - u))) ** .8 + .03, sweep=.10, lean=.08, ruffle=fins.ripple(3, .04)),
            fins.anal(.18, .12, lambda u: .14, sweep=.07, lean=.02)] + fins.pectorals(.205) + fins.pelvics(.16)


def fin_paint(u, v, ray):
    c = fins.ramp(v, [(0, (.95, .24, .10)), (.45, (1., .50, .12)), (.85, (1., .82, .34)), (1, (1., .93, .66))])
    return c, 1 - .30 * smooth(.2, 1., v) + .12 * ray


def _hops(rig):
    """Freude: drei kleine Luftspruenge, bei jedem wedelt der Schwanz."""
    a = w.animations
    def pose(t):
        up = sum(np.sin(np.pi * np.clip((t - s) / .55, 0, 1)) for s in (.25, .85, 1.45))
        p = a.swim(rig, a.TAU * 3 * t, .7 + .9 * up, 0, 1., a.TAU * 2 * t)
        p.shift["body"] += [0, 0, .17 * up]
        tip = np.sin(np.pi * np.clip((t - .25) / 1.75, 0, 1) * 3)
        a.swing(p, "body", y=15 * tip, x=-13 * up)
        a.pecs(p, flap=30 * up, sweep=-10 * up)
        return p
    a._clip(rig, "joy", 2.3, pose)
    a.fox._mouth_clip(rig, "joy_mouth", 2.3, lambda t: (lambda k: dict(jaw=14 * k, corner=(.004 * k, .001 * k, .007 * k)))(a.bump(t, .2, .4, 1.8, 2.1)))


CLIPS = {"_joy": _hops}
