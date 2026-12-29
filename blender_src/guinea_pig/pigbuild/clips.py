"""Zusaetzliche Clips des Meerschweinchens. Alle uebrigen heissen und entstehen wie beim Hamster."""
from . import animations as fox, pig_postures as pig


def _wheek_mouth(rig):
    def keys(t):
        k = fox._bump(t, .18, .32, .62, .78) + fox._bump(t, .92, 1.05, 1.38, 1.56)
        return dict(jaw=15 * k, out=.05 * k, corner=(-.004 * k, 0, .003 * k), ears=-8 * k)
    fox._mouth_clip(rig, "wheek_mouth", pig.WHEEK_SECONDS, keys, lambda t: .12 * fox._bump(t, .2, .35, 1.4, 1.6), ears=True)


def install(hamster):
    make_all = hamster.build

    def _joy_mouth(rig):
        def keys(t):
            k = fox._bump(t, .25, .45, 1.95, 2.3)
            return dict(jaw=10 * k, out=.10 * k, corner=(.004 * k, .001 * k, .008 * k), ears=-10 * k)
        fox._mouth_clip(rig, "joy_mouth", pig.JOY_SECONDS, keys, lambda t: .22 * fox._bump(t, .4, .6, 1.9, 2.2), ears=True)

    hamster._joy_mouth = _joy_mouth

    def build(rig):
        extra = [lambda r: hamster._full(r, "peek", pig.PEEK_SECONDS, pig.peek, lambda t: .6 * hamster._sniff_nose(t)),
                 lambda r: hamster._full(r, "wheek", pig.WHEEK_SECONDS, pig.wheek), _wheek_mouth,
                 lambda r: hamster._full(r, "browse", pig.BROWSE_SECONDS, pig.browse),
                 lambda r: hamster._nibble(r, "browse_mouth", pig.BROWSE_SECONDS, [(.35, .75), (1.0, 2.8)], eyes=.12)]
        for make in extra:
            make(rig)
            rig.animation_data.action = None
            for b in rig.pose.bones:
                b.rotation_quaternion, b.location, b.scale = (1, 0, 0, 0), (0, 0, 0), (1, 1, 1)
        return make_all(rig) + len(extra)

    hamster.build = build
