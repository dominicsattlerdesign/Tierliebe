"""Skelettmasse: Knochennamen wie bei Fuchs und Hamster, aber ein langer, niedriger Rumpf ohne Schwanz."""
BODY = {
    "hips": ((0, .330, .300), (0, .190, .325)), "spine": ((0, .190, .325), (0, .060, .345)),
    "chest": ((0, .060, .345), (0, -.045, .425)), "ribcage": ((0, .12, .32), (0, .04, .32)),
    "neck": ((0, -.045, .425), (0, -.10, .52)),
}
LEGS = {
    "front_upper_leg": ((.125, -.060, .270), (.135, -.085, .165)), "front_lower_leg": ((.135, -.085, .165), (.137, -.145, .065)),
    "front_paw": ((.137, -.145, .065), (.138, -.220, .030)),
    "hind_upper_leg": ((.170, .320, .230), (.188, .235, .150)), "hind_lower_leg": ((.188, .235, .150), (.196, .300, .065)),
    "hind_paw": ((.196, .300, .065), (.196, .180, .030)),
}


def install(skeleton):
    skeleton.BODY, skeleton.LEGS = BODY, LEGS
    skeleton.install()
