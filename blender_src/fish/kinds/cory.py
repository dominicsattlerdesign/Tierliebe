"""Panzerwels: flacher Bauch, runder Ruecken, zwei Reihen Panzerplatten, Barteln; steht und wuehlt auf dem Boden."""
import bmesh
import numpy as np
from kit import fins, w
from kit.skin import Paint, noise, smooth
from foxbuild.sdf import chain, ellipsoid, smax, smin, normalize

LID = (.90, .70, .55)
SKIN = dict(row=.066, around=14, relief=.0060, sheen=(1., .95, .80), sheen_on=.30, edge=.30, blush=(.98, .52, .46), socket=(.20, .12, .10), starts=-.10)
SIDES = (("L", 1), ("R", -1))
BARBELS = [("1", (.036, -.398, .532), (.075, -.445, .470), (.092, -.462, .405)), ("2", (.058, -.372, .528), (.128, -.390, .470), (.168, -.380, .408))]
_head = w.shape.d_head
FLOOR = .392


def head(q):
    return smax(_head(q), FLOOR - q[:, 2], .06)


def trunk(q):
    d = ellipsoid(q, (0, .05, .585), (.236, .340, .235))
    d = smin(d, ellipsoid(q, (0, .00, .690), (.170, .225, .172)), .07)
    d = smin(d, chain(q * [1.4, 1, 1], [(0, .20, .560), (0, .36, .600), (0, .475, .628)], [.165, .112, .075], .05), .10)
    return smax(d, FLOOR - q[:, 2], .06)


def bones():
    out = {}
    for s, x in SIDES:
        for n, a, b, c in BARBELS:
            m = lambda v: (x * v[0], v[1], v[2])
            out[f"barbel_{n}a_{s}"] = (m(a), m(b), "head", False)
            out[f"barbel_{n}b_{s}"] = (m(b), m(c), f"barbel_{n}a_{s}", False)
    return out


BARBEL_BONES = [f"barbel_{n}{k}_{s}" for n in "12" for k in "ab" for s in "LR"]


def _feel(anim, p, ph, beat):
    for i, bone in enumerate(BARBEL_BONES):
        side = 1 if bone.endswith("L") else -1
        k = 1.6 if "b_" in bone else 1.
        anim.swing(p, bone, x=5 * k * np.sin(ph + i), y=side * 4 * k * np.sin(ph + .7 * i))


GAIT = dict(walk=.95, run=.42, sway=.9, head=.8, tail=1.1, fins=.95, lag=1., scull=.55, soft=.7, hover=.25, extra=_feel, extra_bones=BARBEL_BONES)


def paint(p):
    n = noise(p)
    y, z = p[:, 1] + n, p[:, 2] + n
    c = Paint(p, (.95, .80, .64))
    c.add((.62, .47, .42), .80 * smooth(.62, .82, z))
    c.add((1., .94, .86), smooth(.53, .42, z))
    for at, r in (((0, .02, .665), .040), ((0, .12, .635), .046), ((0, .225, .640), .040), ((0, .325, .632), .034), ((0, .07, .560), .028), ((0, .175, .555), .032),
                  ((0, .28, .570), .026), ((0, -.09, .760), .028), ((0, .415, .628), .028), ((0, -.06, .610), .024)):
        c.add((.30, .20, .24), .88 * c.spot(at, r, .22))
    c.add((.32, .22, .25), .7 * smooth(.055, .03, np.hypot(p[:, 0], (p[:, 1] + .17))) * smooth(.78, .84, z))
    return c


def sails():
    fork = lambda u: .30 * (1 - .32 * np.exp(-((u - .5) / .22) ** 2))
    return [fins.tail(-50, 50, fork, width=.10, ruffle=fins.ripple(3, .03)),
            fins.dorsal(-.02, .20, lambda u: .27 * (1 - .72 * u), sweep=.09, lean=.02),
            fins.anal(.24, .08, lambda u: .11, sweep=.06, lean=.0)] + \
        fins.pectorals(.235, low=-34, high=8, at=(-.02, .455), out=.175, root=.06) + fins.pelvics(.15, low=-26, high=6, at=.12)


def fin_paint(u, v, ray):
    c = fins.ramp(v, [(0, (.94, .76, .60)), (.6, (.98, .88, .76)), (1, (1., .95, .88))])
    rows = sum(np.exp(-((v - a) / .035) ** 2) for a in (.30, .52, .74))
    c = c + (np.array([.34, .24, .28]) - c) * np.clip(.75 * rows * (.35 + .65 * ray), 0, 1)[..., None]
    return c, .96 - .34 * smooth(.15, 1., v) + .14 * ray


def extras():
    """Barteln: vier weiche Roehrchen am Maul."""
    bm = bmesh.new()
    owner = {b: [] for b in BARBEL_BONES}
    ring, rows, count = 7, 9, 0
    for s, x in SIDES:
        for n, a, b, c in BARBELS:
            a, b, c = (np.array([x * v[0], v[1], v[2]]) for v in (a, b, c))
            t = np.linspace(0, 1, rows)[:, None]
            top = 2 * b - (a + c) / 2
            pts = (1 - t) ** 2 * a + 2 * t * (1 - t) * top + t ** 2 * c
            tan = normalize(np.gradient(pts, axis=0))
            loops = []
            for q, d, k in zip(pts, tan, t[:, 0]):
                e = normalize(np.cross(d, [0, 1., 0]))
                f = np.cross(d, e)
                r = .0125 * (1 - .62 * k)
                loops.append([bm.verts.new(q + r * (np.cos(o) * e + np.sin(o) * f)) for o in np.linspace(0, 2 * np.pi, ring, endpoint=False)])
                far = float(smooth(.3, .7, np.array(k)))
                for bone in owner:
                    owner[bone] += [far if bone == f"barbel_{n}b_{s}" else 1 - far if bone == f"barbel_{n}a_{s}" else 0.] * ring
            for r0, r1 in zip(loops[:-1], loops[1:]):
                for j in range(ring):
                    bm.faces.new((r0[j], r0[(j + 1) % ring], r1[(j + 1) % ring], r1[j]))
            bm.faces.new(loops[-1])
    return [(w.mesh._finish(bm, "cory_barbels"), {k: np.array(v) for k, v in owner.items()}, (.93, .66, .55))]


def _dig(rig):
    """Gruendelt: Schnauze in den Kies, Barteln tasten, der Schwanz wippt oben."""
    a = w.animations
    def pose(t):
        on = a.bump(t, .1, .6, 2.6, 3.2)
        k = np.sin(a.TAU * 3 * t) * on
        p = a.swim(rig, a.TAU * 1.6 * t, .4 + .5 * on, 0, 1., a.TAU * 1.4 * t)
        p.shift["body"] += [.02 * np.sin(a.TAU * .7 * t) * on, -.03 * on + .012 * k, -.02 * on]
        a.swing(p, "body", x=21 * on + 3 * k, z=9 * on * np.sin(a.TAU * .7 * t))
        for i, bone in enumerate(BARBEL_BONES):
            a.swing(p, bone, x=-24 * on + 16 * on * np.sin(a.TAU * 3.5 * t + i))
        return p
    a._clip(rig, "dig", 3.4, pose)
    a.fox._mouth_clip(rig, "dig_mouth", 3.4, lambda t: (lambda k: dict(jaw=8 * k * (.5 - .5 * np.cos(a.TAU * 3 * t)), corner=(-.006 * k, 0, 0)))(a.bump(t, .4, .7, 2.5, 2.9)))


def _wiggle(rig):
    """Freude: wackelt mit dem ganzen Koerper und huepft vom Boden ab."""
    a = w.animations
    def pose(t):
        on = a.bump(t, .1, .35, 1.7, 2.1)
        up = np.sin(np.pi * np.clip((t - .6) / .8, 0, 1))
        p = a.swim(rig, a.TAU * 3.2 * t, .6 + 1.2 * on, 0, .8, a.TAU * 2 * t)
        p.shift["body"] += [0, 0, .22 * up]
        a.swing(p, "body", y=11 * on * np.sin(a.TAU * 1.6 * t), x=-15 * up)
        a.pecs(p, flap=26 * up)
        return p
    a._clip(rig, "joy", 2.2, pose)
    a.fox._mouth_clip(rig, "joy_mouth", 2.2, lambda t: (lambda k: dict(jaw=11 * k, corner=(.004 * k, .001 * k, .007 * k)))(a.bump(t, .2, .4, 1.7, 2.0)))


CLIPS = {"_joy": _wiggle}
MORE_CLIPS = [_dig]
