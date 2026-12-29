"""Wie eine Art schwimmt: dieselben Haltungen und Uebergaenge wie beim Goldfisch, aber eigene Welle, eigener Takt.

GAIT: walk/run = Sekunden je Schlag; sway, head, tail, fins = Ausschlag von Koerper, Kopf, Schwanzstiel, Schwanzflosse;
lag = wie weit die Welle nach hinten verzoegert ankommt; scull = Rudern der Brustflossen; soft = Nachwehen von
Ruecken-, After- und Bauchflossen; hover = Auf und Ab in Ruhe.
"""
import numpy as np
from . import w

GOLDFISH = dict(walk=1.2, run=.5, sway=1., head=1., tail=1., fins=1., lag=1., scull=1., soft=1., hover=1.)
now = dict(GOLDFISH)
Pose = w.posing.Pose


def use(anim, gait):
    now.update(gait)
    g = now

    def swim(rig, ph, beat, fold=0., scull=0., scull_ph=0.):
        p = Pose(rig)
        wave = lambda lag, k: beat * k * np.sin(ph - lag * g["lag"])
        swing = anim.swing
        p.shift["body"] = np.array([.010 * g["sway"] * beat * np.sin(ph + .4), 0, 0])
        swing(p, "body", z=wave(-.4, 2.6 * g["sway"]), y=wave(.3, 2.2 * g["sway"]))
        swing(p, "head", z=wave(-.9, 3.4 * g["head"]))
        for bone, lag, k in (("tail_01", .55, 8 * g["tail"]), ("tail_02", 1.25, 12 * g["tail"]),
                             ("fin_01", 1.95, 13 * g["fins"]), ("fin_02", 2.75, 15 * g["fins"]), ("fin_03", 3.6, 17 * g["fins"])):
            swing(p, bone, z=wave(lag, k))
        swing(p, "dorsal", y=wave(1.4, 6. * g["soft"]), x=5 * fold)
        swing(p, "anal", y=wave(1.8, 7. * g["soft"]))
        s = scull * g["scull"]
        anim.pecs(p, sweep=26 * fold + 11 * s * np.sin(scull_ph + 1.2), flap=15 * s * np.sin(scull_ph) + 6 * fold,
                  lag=13 * s * np.sin(scull_ph - 1.1), twist=8 * s * np.cos(scull_ph))
        for b, side in anim.SIDES:
            k = wave(1.2 + .3 * side, 5. * g["soft"]) + 3 * s * np.sin(scull_ph + side)
            swing(p, f"pelvic_01_{b}", x=9 * fold + .5 * k, y=side * k)
            swing(p, f"pelvic_02_{b}", x=6 * fold, y=side * 1.2 * wave(2.0 + .3 * side, 6. * g["soft"]))
        if "extra" in g:
            g["extra"](anim, p, ph, beat)
        return p

    anim.swim = swim
    anim.WALK_SECONDS, anim.RUN_SECONDS = g["walk"], g["run"]
    looks = dict(anim.LOOKS)
    looks["walk"] = (1 / g["walk"],) + looks["walk"][1:]
    looks["run"] = (1 / g["run"],) + looks["run"][1:]
    anim.LOOKS = looks
    hover = anim._hover
    anim._hover = lambda rig, name, seconds, beats, sculls, beat, scull, bob, **k: hover(
        rig, name, seconds, beats, sculls, beat, scull, bob * g["hover"], **k)
    if "extra_bones" in g:
        anim.BODY = anim.BODY + g["extra_bones"]
