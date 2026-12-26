"""Skelett des Hamsters: Knochennamen wie beim Fuchs, aber kurze Beine, runder Rumpf und nur ein Stummelschwanz."""
from . import rig

BODY = {
    "hips": ((0, .235, .310), (0, .115, .325)), "spine": ((0, .115, .325), (0, .015, .340)),
    "chest": ((0, .015, .340), (0, -.050, .420)), "ribcage": ((0, .06, .32), (0, -.01, .32)),
    "neck": ((0, -.050, .420), (0, -.10, .52)),
}
LEGS = {
    "front_upper_leg": ((.120, -.070, .270), (.130, -.095, .165)), "front_lower_leg": ((.130, -.095, .165), (.132, -.150, .065)),
    "front_paw": ((.132, -.150, .065), (.133, -.225, .030)),
    "hind_upper_leg": ((.165, .205, .230), (.178, .120, .150)), "hind_lower_leg": ((.178, .120, .150), (.182, .180, .065)),
    "hind_paw": ((.182, .180, .065), (.182, .060, .030)),
}


def install():
    fox_table = rig.bone_table

    def bone_table():
        table = fox_table()
        for name, (head, tail) in BODY.items():
            table[name] = (head, tail, *table[name][2:])
        for s, x in (("L", 1), ("R", -1)):
            for name, ends in LEGS.items():
                key = f"{name}_{s}"
                table[key] = (*((x * p[0], p[1], p[2]) for p in ends), *table[key][2:])
        return table

    rig.bone_table = bone_table
