"""Haltungen und Gaenge des Ponys: Schritt, Trab und Galopp, Doesen im Stehen, Liegen mit gefalteten Beinen, Grasen.

Das Drehen auf der Stelle ist das des Fuchses; die Beine knicken aber wie beim Pferd (siehe install). "sit" heisst beim
Pony Doesen: Es setzt sich nie, sondern entlastet ein Hinterbein. So passen alle Verhalten des Spiels unveraendert.
"""
import numpy as np
from . import cat_postures as cat, posing, postures as fox
from .posing import Pose, rot
from .sdf import smoothstep

SIDES, course, arc = fox.SIDES, fox._course, fox._arc
_blend = cat._blend
TAU = 2 * np.pi


def _tail(p, x=0., wave=0., phase=0.):
    """Der Schweif haengt: x hebt ihn an der Wurzel, die Welle laeuft nach unten."""
    for i in range(1, 7):
        p.turn(f"tail_{i:02d}", x=x * (1. if i < 3 else .35), z=wave * (.5 + .22 * i) * np.sin(phase - .55 * i))


def _legs(p, move=None):
    """move(kind, Seite, x) -> (Verschiebung des Fesselgelenks, Hufneigung)."""
    for (kind, s), (ankle, _) in fox._stand(p).items():
        by, pitch = move(kind, s, 1 if s == "L" else -1) if move else (np.zeros(3), 0.)
        p.leg(kind, s, ankle + by, 1 if kind == "hind" else -1, paw=pitch)


def _settle(p, t, end, a=.12, b=.16):
    fox._plant(p, course(t, (0, 1), (a, 0), (end - b, 0), (end, 1)))
    return p


# --- Haltungen ----------------------------------------------------------------------------------------------------------
def _doze(p):
    """Doest im Stehen: Kopf auf halber Hoehe, das rechte Hinterbein ruht auf der Hufspitze."""
    p.shift["hips"] = np.array([.014, 0, -.008])
    p.turn("hips", y=-3.5)
    p.turn("chest", y=2.5)
    p.turn("neck", x=17)
    p.turn("head", x=-3)
    feet = fox._stand(p)
    feet["hind", "R"] = (feet["hind", "R"][0] + [.004, -.060, .022], 0.)
    return feet


def _fold(p, out=0.):
    """Beine unter den Bauch gefaltet; liefert Fesselgelenke und Hufneigungen."""
    feet = {}
    for s, x in SIDES:
        front, hind = p.world(f"front_upper_leg_{s}")[1], p.world(f"hind_upper_leg_{s}")[1]
        feet["front", s] = (np.array([front[0] + x * (.030 + out), front[1] + .045, .058]), x * 6.)
        feet["hind", s] = (np.array([hind[0] + x * (.045 + out), hind[1] - .115, .058]), x * 16.)
    return feet


FOLDED = {"front": 118., "hind": 12.}


def _lie(p):
    """Liegt wach, Kopf oben."""
    p.shift["hips"] = np.array([0, 0, -.272])
    p.turn("hips", x=-3)
    p.turn("neck", x=2)
    p.turn("head", x=2)
    return _fold(p)


def _sleep(p):
    """Schlaeft im Liegen, das Kinn auf dem Boden."""
    p.shift["hips"] = np.array([0, 0, -.275])
    p.turn("spine", x=2, z=5)
    p.turn("chest", x=6, z=7)
    p.orient("neck", rot(z=-24) @ rot(x=62))
    p.orient("head", rot(z=-32) @ rot(y=-6) @ rot(x=17))
    _drop(p, .052)
    return _fold(p)


POSTURES = {"stand": fox._stand, "sit": _doze, "lie": _lie, "sleep": _sleep}
LIES = {"stand": 0., "sit": 0., "lie": 1., "sleep": 1.}
TAILS = {"stand": (0., 0.), "sit": (0., 0.), "lie": (62., -30.), "sleep": (62., -30.)}


def _muzzle(p):
    d, o = p.world("head")
    from . import shape
    return o + d @ (shape.proportions([[0, -.440, .555]])[0] - p.rest["head"][:3, 3])


def _drop(p, height, bones=(("neck", 1.),)):
    """Senkt den Hals, bis die Schnauze auf dieser Hoehe ist."""
    lo, hi = -70., 80.
    start = {b: p.local.get(b, np.eye(3)).copy() for b, _ in bones}
    for _ in range(30):
        mid = (lo + hi) / 2
        for b, share in bones:
            p.local[b] = start[b] @ rot(x=mid * share)
        if _muzzle(p)[2] > height:
            lo = mid
        else:
            hi = mid


def _tail_rest(p, name):
    """Im Liegen faellt der Schweif nach hinten auf den Boden."""
    a, b = TAILS[name]
    if a:
        lie_tail(p, 1.)


def lie_tail(p, k):
    for i, (h, z) in enumerate(zip((0, -8, -20, -34, -48, -60), (.215, .105, .062, .056, .052, .046))):
        bone = f"tail_{i + 1:02d}"
        q = Pose.__new__(Pose)
        q.rest, q.parent, q.local, q.shift = p.rest, p.parent, dict(p.local), p.shift
        start, a, b = q.world(bone)[1], p.rest[bone][:3, 3], q._tail_end(i)
        v = b - a
        length = np.linalg.norm(v)
        up = np.clip((z - start[2]) / length, -.95, .85)
        q.orient(bone, rot(z=-h) @ rot(x=np.degrees(np.arcsin(up) - np.arctan2(v[2], v[1]))))
        p.local[bone] = fox._slerp(np.eye(3), q.local[bone], k) if k < 1 else q.local[bone]


def between(rig, a, b, t):
    """Zwischen zwei Haltungen. Hinlegen: erst vorn, dann hinten hinunter; Aufstehen umgekehrt."""
    pa, pb, p = Pose(rig), Pose(rig), Pose(rig)
    fa, fb = POSTURES[a](pa), POSTURES[b](pb)
    u = float(smoothstep(0, 1, t))
    down = LIES[b] - LIES[a]
    for bone in set(pa.local) | set(pb.local):
        p.local[bone] = fox._slerp(pa.local.get(bone, np.eye(3)), pb.local.get(bone, np.eye(3)), u)
    for bone in set(pa.shift) | set(pb.shift):
        p.shift[bone] = (1 - u) * pa.shift.get(bone, np.zeros(3)) + u * pb.shift.get(bone, np.zeros(3))
    if down:
        lean = np.sin(np.pi * t) ** 2 * 13                            # die Vorhand ist tiefer
        p.local["hips"] = p.local.get("hips", np.eye(3)) @ rot(x=lean)
        p.local["neck"] = p.local.get("neck", np.eye(3)) @ rot(x=-.6 * lean)
    lying = (1 - u) * LIES[a] + u * LIES[b]
    if lying > 0:
        lie_tail(p, lying)
    folded = _fold(p)
    for key in fa:
        kind, s = key
        if down:
            # der Weg: anheben, unter den Bauch ziehen
            late = (.0 if kind == "front" else .10) + (0 if s == "L" else .06)
            k = float(smoothstep(late + .12, late + .72, t if down > 0 else 1 - t))
            stand, lies = (fa, fb) if down > 0 else (fb, fa)
            # Solange der Koerper noch hoch ist, haengt der gefaltete Huf unter ihm
            goal = folded[key][0].copy()
            ankle, yaw = (1 - k) * stand[key][0] + k * goal, k * folded[key][1]
            ankle[2] = max(ankle[2] + .055 * np.sin(np.pi * k), .050)
            p.leg(kind, s, ankle, 1 if kind == "hind" else -1, paw=FOLDED[kind] * k, yaw=yaw)
        elif LIES[a]:
            p.leg(kind, s, folded[key][0], 1 if kind == "hind" else -1, paw=FOLDED[kind], yaw=folded[key][1])
        else:
            k = float(smoothstep(.15, .75, t))
            ankle = (1 - k) * fa[key][0] + k * fb[key][0] + [0, 0, .020 * np.sin(np.pi * k) * (np.linalg.norm(fb[key][0] - fa[key][0]) > .01)]
            rest = (1 - k) * (a == "sit") + k * (b == "sit")
            p.leg(kind, s, ankle, 1 if kind == "hind" else -1, paw=48 * rest if key == ("hind", "R") else 0.)
    rest = (1 - smoothstep(0, .15, t) if a == "stand" else 0) + (smoothstep(.85, 1, t) if b == "stand" else 0)
    if rest > 0:
        fox._plant(p, float(rest))
    return p


def hold(rig, name):
    p = Pose(rig)
    feet = POSTURES[name](p)
    if LIES[name]:
        lie_tail(p, 1.)
    for (kind, s), (ankle, yaw) in feet.items():
        pitch = FOLDED[kind] if LIES[name] else 48. if name == "sit" and (kind, s) == ("hind", "R") else 0.
        p.leg(kind, s, ankle, 1 if kind == "hind" else -1, paw=pitch, yaw=yaw)
    return p


# --- Gaenge -------------------------------------------------------------------------------------------------------------
class Gait:
    def __init__(self, seconds, stance, reach, lift, offset):
        self.seconds, self.stance, self.reach, self.lift, self.offset = seconds, stance, reach, lift, offset
        self.speed = 2 * reach / (stance * seconds)


WALK = Gait(29 / 30, .62, .108, {"front": .070, "hind": .055}, {("hind", "L"): 0., ("front", "L"): .24, ("hind", "R"): .5, ("front", "R"): .74})
TROT = Gait(18 / 30, .42, .138, {"front": .120, "hind": .090}, {("hind", "L"): 0., ("front", "R"): .0, ("hind", "R"): .5, ("front", "L"): .5})
GALLOP = Gait(15 / 30, .28, .165, {"front": .130, "hind": .110}, {("front", "L"): .02, ("front", "R"): .13, ("hind", "L"): .50, ("hind", "R"): .60})


def _step(u, gait):
    """Weg eines Hufs im Zyklus: (vor/zurueck -1..1, Hoehe 0..1, Neigung in Grad, + = Spitze nach unten)."""
    if u < gait.stance:
        v = u / gait.stance
        return -1 + 2 * v, 0., -5 * float(smoothstep(.12, 0, v)) + 24 * float(smoothstep(.66, 1, v))
    v = (u - gait.stance) / (1 - gait.stance)
    return 1 - 2 * float(smoothstep(0, 1, v)), float(np.sin(np.pi * v ** .85)), 24 + 44 * float(np.sin(np.pi * min(v * 1.5, 1))) - 29 * float(smoothstep(.25, 1, v))


def _gait_legs(p, gait, phase, amount=1., air=0.):
    for (kind, s), (ankle, _) in fox._stand(p).items():
        u = (phase + gait.offset[kind, s]) % 1
        y, lift, pitch = _step(u, gait)
        if air:                                                       # im Flug weiter ausgreifen als am Boden
            y += -air * np.exp(-((u - .84) / .09) ** 2) if kind == "front" else air * np.exp(-((u - gait.stance - .14) / .09) ** 2)
        p.shift[f"{kind}_upper_leg_{s}"] = amount * np.array([0, (.030 if kind == "front" else .026) * y, .008 * lift])
        bone = f"{kind}_paw_{s}"
        pitch *= amount
        toe = (fox._toe(p, bone) if pitch > 0 else fox._heel(p, bone)) - p.rest[bone][:3, 3]
        ankle += amount * np.array([0, gait.reach * y, gait.lift[kind] * lift])
        ankle += toe - rot(x=pitch) @ toe
        p.leg(kind, s, ankle, 1 if kind == "hind" else -1, paw=pitch)


def walk(rig, phase, amount=1.):
    """Schritt im Viertakt; der Kopf nickt mit."""
    p = Pose(rig)
    wave = lambda k, shift=0.: amount * np.sin(TAU * (k * phase + shift))
    p.shift["hips"] = np.array([.010 * wave(1, .20), 0, -.024 * amount + .006 * wave(2, .12)])
    p.turn("hips", x=1.2 * wave(2, .05), y=4 * wave(1, .20), z=4 * wave(1, .25))
    p.turn("spine", y=-3 * wave(1, .20), z=-4 * wave(1, .25))
    p.turn("chest", x=-.8 * wave(2, .20), y=-3 * wave(1, .10), z=-3 * wave(1, .22))
    p.turn("neck", x=5 * amount + 4.5 * wave(2, .30), z=2 * wave(1, .22))
    p.turn("head", x=-4 * amount - 3 * wave(2, .20), y=2 * wave(1, .12))
    _tail(p, x=3 * amount, wave=4.5 * amount, phase=TAU * phase)
    _gait_legs(p, WALK, phase, amount)
    if amount < .25:
        fox._plant(p, 1 - float(smoothstep(0, .25, amount)))
    return p


def trot(rig, phase):
    """Trab: Die Beine schwingen ueber Kreuz, der Koerper federt zweimal je Runde, Hals stolz aufgerichtet."""
    p = Pose(rig)
    wave = lambda k, shift=0.: np.sin(TAU * (k * phase + shift))
    p.shift["hips"] = np.array([.006 * wave(1, .1), 0, -.018 + .021 * wave(2, -.42)])
    p.turn("hips", x=1.5 * wave(2, -.30), y=2.5 * wave(1, .1), z=3 * wave(1, .2))
    p.turn("spine", z=-3 * wave(1, .2))
    p.turn("chest", x=-1.5 - 1.2 * wave(2, -.25), z=-1.5 * wave(1, .2))
    p.turn("neck", x=-5 + 2.2 * wave(2, -.20))
    p.turn("head", x=5 - 2.2 * wave(2, -.12))
    _tail(p, x=16 + 4 * wave(2, -.05), wave=6, phase=TAU * phase)
    _gait_legs(p, TROT, phase)
    return p


def gallop(rig, phase):
    """Galopp: vorn auffangen, sammeln, hinten abstossen, Flug; der Hals streckt sich mit jedem Sprung."""
    p = Pose(rig)
    wave = lambda peak, k=1: np.cos(TAU * k * (phase - peak))
    p.shift["hips"] = np.array([0, 0, -.010 + .034 * wave(.90)])
    p.turn("hips", x=1 + 8 * wave(.20))
    p.turn("spine", x=4 * wave(.42))
    p.turn("chest", x=3 * wave(.45))
    p.turn("neck", x=9 - 6 * wave(.34))
    p.orient("head", rot(x=2 + 4 * wave(.16)))
    for i in range(1, 7):
        p.turn(f"tail_{i:02d}", x=(24 if i < 3 else 9) + (3 + i) * wave(.35 + .07 * i), z=2 * wave(.4 + .08 * i))
    _gait_legs(p, GALLOP, phase, air=.42)
    return p


def _mix(rig, a, b, amount):
    p = Pose(rig)
    for bone in set(a.local) | set(b.local):
        p.local[bone] = fox._slerp(a.local.get(bone, np.eye(3)), b.local.get(bone, np.eye(3)), amount)
    for bone in set(a.shift) | set(b.shift):
        p.shift[bone] = (1 - amount) * a.shift.get(bone, np.zeros(3)) + amount * b.shift.get(bone, np.zeros(3))
    return p


# --- Fressen, Trinken, Grasen -------------------------------------------------------------------------------------------
def _reach(p, low, height, neck, lean, head, chew=0.):
    """Schnauze auf diese Hoehe senken: Vorhand etwas tiefer, dann Hals; low blendet ein. Liefert den Weg der Schnauze."""
    p.shift["hips"] = np.array([0, 0, -.010 * lean / 10]) * low
    p.turn("hips", x=.5 * lean * low)
    p.turn("chest", x=.5 * lean * low)
    q = Pose.__new__(Pose)
    q.rest, q.parent, q.local, q.shift = p.rest, p.parent, dict(p.local), dict(p.shift)
    q.turn("hips", x=.5 * lean)
    q.turn("chest", x=.5 * lean)
    q.turn("neck", x=neck)
    q.turn("head", x=head)
    _drop(q, height, (("neck", .72), ("head", .28)))
    for bone in ("neck", "head"):
        p.local[bone] = fox._slerp(np.eye(3), q.local[bone], low) @ rot(x=chew if bone == "head" else 0)


EAT_AT, DRINK_AT, GRAZE_AT, HAY_AT = .270, .235, .050, .60           # Hoehe der Schnauze ueber dem Boden


def eat(rig, clip, t):
    """Aus dem Trog: hinunter, ein Maulvoll und kauen (beliebig oft), wieder hoch."""
    p = Pose(rig)
    end = fox.EAT_SECONDS[clip]
    low, dip, chew = 1., 0., 0.
    if clip == "eat_start":
        low = float(smoothstep(0, end - .15, t))
    elif clip == "eat_stop":
        low = float(smoothstep(end - .1, 0, t))
    else:
        dip, chew = _blend(t, 0, .35, .55, .95), _blend(t, .85, 1.05, 1.75, end)
    _reach(p, low, EAT_AT + .045 - .060 * dip, 45, 6, 0, 1.2 * chew * np.sin(TAU * 2.4 * t))
    p.local["head"] = p.local["head"] @ rot(y=2.2 * chew * np.sin(TAU * 1.2 * (t - .9)))
    _tail(p, x=2 * low, wave=low * 5, phase=TAU * (t - end if clip == "eat_start" else t) / 2)
    _legs(p)
    fox._plant(p, float(1 - smoothstep(0, .12, low)))
    return p


def drink(rig, clip, t):
    """Trinken: Die Lippen am Wasser, ruhige Schlucke."""
    p = Pose(rig)
    end = fox.DRINK_SECONDS[clip]
    low, on, w, gulp = 1., 0., 0., 0.
    if clip == "drink_start":
        low = course(t, (0, 0), (end - .1, 1))
    elif clip == "drink_stop":
        low = course(t, (0, 1), (end - .1, 0))
    else:
        on, w = fox.lap(t)
        gulp = course(t, (1.06, 0), (1.22, 1), (1.39, 0))
    _reach(p, low, DRINK_AT + .018 * gulp, 45, 7, -6, .7 * on * np.sin(w))
    _tail(p, x=2 * low, wave=3 * low, phase=TAU * (t - end if clip == "drink_start" else t) / 1.4)
    _legs(p)
    fox._plant(p, float(1 - smoothstep(0, .12, low)))
    return p


GRAZE_SECONDS = 6.4


def graze(rig, t):
    """Grast: Hals tief, ein Vorderbein vor, zupft dreimal und kaut dazwischen."""
    p = Pose(rig)
    low = _blend(t, 0, 1.25, 5.25, GRAZE_SECONDS - .1)
    tug = sum(arc(t, a, a + .34) for a in (1.55, 2.85, 4.15))
    chew = _blend(t, 1.3, 1.6, 5.0, 5.3)
    _reach(p, low, GRAZE_AT, 60, 17, 10, -4 * tug + .9 * chew * np.sin(TAU * 2.2 * t))
    side = course(t, (1.2, 0), (1.6, .6), (2.2, .6), (2.8, -.6), (3.6, -.6), (4.2, .2), (5.0, 0))
    p.local["neck"] = p.local["neck"] @ rot(z=7 * side)
    p.local["head"] = p.local["head"] @ rot(z=4 * tug)
    _tail(p, x=2, wave=9 * low, phase=TAU * .55 * t)

    def move(kind, s, x):
        if kind == "front":
            on = low if s == "L" else -.6 * low
            step = arc(t, .15, .85) + arc(t, 5.35, 6.1) if s == "L" else arc(t, .4, 1.0) + arc(t, 5.5, 6.2)
            return np.array([x * .012 * low, -.085 * on, .020 * step]), 12 * step
        return np.zeros(3), 0.
    _legs(p, move)
    return _settle(p, t, GRAZE_SECONDS)


HAY_SECONDS = 5.6


def hay(rig, t):
    """Zupft Heu aus der Raufe vor sich."""
    p = Pose(rig)
    k = _blend(t, 0, .7, 4.9, HAY_SECONDS - .1)
    pull = sum(arc(t, a, a + .5) for a in (.9, 2.9))
    chew = _blend(t, 1.4, 1.6, 2.7, 2.9) + _blend(t, 3.4, 3.6, 4.8, 5.1)
    p.shift["hips"] = np.array([0, -.020 * k + .022 * pull, -.006 * k])
    p.turn("neck", x=(22 - 9 * pull) * k)
    p.turn("head", x=(-14 - 5 * pull + chew * np.sin(TAU * 2.2 * t)) * k, z=7 * pull * np.sin(TAU * 2 * t), y=2 * chew * np.sin(TAU * 1.1 * t))
    _tail(p, x=2, wave=6 * k, phase=TAU * .6 * t)
    _legs(p)
    return _settle(p, t, HAY_SECONDS)


# --- Auftritte ----------------------------------------------------------------------------------------------------------
JOY_SECONDS = 3.2


def joy(rig, t):
    """Freude: tippelt mit den Vorderhufen, ein kleiner Bocksprung, wirft den Kopf."""
    p = Pose(rig)
    prance = _blend(t, .05, .30, 1.0, 1.2)
    beat = TAU * 2.4 * t
    crouch, buck, rise = arc(t, 1.05, 1.40), arc(t, 1.36, 1.98), arc(t, 1.26, 1.62)
    toss = _blend(t, 1.95, 2.15, 2.75, 3.05) * np.sin(TAU * 1.9 * (t - 1.95))
    p.shift["hips"] = np.array([.008 * prance * np.sin(beat), .012 * crouch, -.030 * crouch + .085 * buck + .012 * prance * abs(np.sin(beat))])
    p.turn("hips", x=20 * buck - 6 * rise)
    p.turn("spine", x=4 * buck, z=2 * prance * np.sin(beat))
    p.turn("neck", x=-8 * prance - 10 * buck + 9 * toss)
    p.turn("head", x=6 * prance - 8 * buck + 11 * toss, y=5 * toss, z=3 * prance * np.sin(beat))
    _tail(p, x=22 * _blend(t, .0, .4, 2.5, 3.1), wave=12 * _blend(t, 0, .4, 2.5, 3.1), phase=TAU * 1.6 * t)

    def move(kind, s, x):
        up = max(np.sin(beat + (0 if s == "L" else np.pi)), 0.) * prance
        if kind == "front":
            hop = arc(t, 1.26, 1.60)
            return np.array([0, -.030 * up - .030 * hop, .105 * up + .085 * hop]), 30 * up + 24 * hop
        kick = arc(t, 1.42, 1.98)
        return np.array([0, .120 * kick, .035 * up * .6 + .165 * kick]), 62 * kick
    _legs(p, move)
    return _settle(p, t, JOY_SECONDS)


WHINNY_SECONDS = 2.8


def whinny(rig, t):
    """Wiehert: Kopf hoch, der ganze Hals bebt."""
    p = Pose(rig)
    k = _blend(t, 0, .45, 2.0, 2.6)
    shake = _blend(t, .45, .65, 1.75, 2.0) * np.sin(TAU * 6.5 * t)
    p.shift["hips"] = np.array([0, .010 * k, -.006 * k])
    p.turn("hips", x=-3 * k)
    p.turn("neck", x=-13 * k + 1.0 * shake)
    p.turn("head", x=-9 * k + 2.0 * shake)
    _tail(p, x=12 * k, wave=7 * k, phase=TAU * t)
    _legs(p)
    return _settle(p, t, WHINNY_SECONDS)


SNORT_SECONDS = 1.9


def snort(rig, t):
    """Schnaubt ab: Nase vor und kurz schuetteln."""
    p = Pose(rig)
    k = _blend(t, 0, .4, 1.1, 1.75)
    blow = _blend(t, .45, .52, .95, 1.10) * np.sin(TAU * 8 * t)
    p.turn("neck", x=12 * k)
    p.turn("head", x=6 * k + 1.2 * blow, y=2.2 * blow)
    _tail(p, x=3 * k, wave=5 * k, phase=TAU * .9 * t)
    _legs(p)
    return _settle(p, t, SNORT_SECONDS)


PAW_SECONDS = 2.8


def scrape(rig, t):
    """Scharrt dreimal mit dem linken Vorderhuf."""
    p = Pose(rig)
    k = _blend(t, 0, .3, 2.3, PAW_SECONDS - .1)
    p.shift["hips"] = np.array([-.018 * k, .010 * k, -.006 * k])
    p.turn("neck", x=12 * k)
    p.turn("head", x=5 * k)
    _tail(p, x=3 * k, wave=7 * k, phase=TAU * .9 * t)

    def move(kind, s, x):
        if (kind, s) != ("front", "L"):
            return np.zeros(3), 0.
        at, up = 0., 0.
        for a in (.25, .90, 1.55):
            v = np.clip((t - a) / .65, 0, 1)
            up += np.sin(np.pi * np.clip(v / .55, 0, 1)) * (0 < v < 1)
            at += (smoothstep(0, .5, v) - smoothstep(.5, 1, v)) * (0 < v < 1)
        return np.array([0, -.105 * at, .110 * up]), 34 * up
    _legs(p, move)
    return _settle(p, t, PAW_SECONDS)


PEEK_SECONDS = 4.0


def peek(rig, t):
    """Beobachtet neugierig: Hals lang, Ohren vor, schaut nach links und rechts."""
    p = Pose(rig)
    k = _blend(t, 0, .6, 3.4, PEEK_SECONDS)
    look = course(t, (.7, 0), (1.0, 1), (1.7, 1), (2.0, -1), (2.7, -1), (3.1, 0))
    p.shift["hips"] = np.array([0, -.010 * k, 0])
    p.turn("neck", x=-5 * k, y=7 * look)
    p.turn("head", x=3 * k, y=9 * look, z=5 * look)
    _tail(p, x=4 * k, wave=4 * k, phase=TAU * .7 * t)
    _legs(p)
    return _settle(p, t, PEEK_SECONDS)


SNIFF_SECONDS = 2.6


def sniff(rig, t):
    """Beschnuppert etwas auf halber Hoehe vor sich."""
    p = Pose(rig)
    k = _blend(t, 0, .55, 2.0, SNIFF_SECONDS - .05)
    _reach(p, k, .36, 40, 3, -8, 1.4 * k * np.sin(TAU * 3.6 * t))
    p.local["head"] = p.local["head"] @ rot(z=6 * k * np.sin(TAU * .8 * t))
    _tail(p, x=2 * k, wave=6 * k, phase=TAU * .8 * t)
    _legs(p)
    return _settle(p, t, SNIFF_SECONDS)


CUDDLE_SECONDS = 3.4


def cuddle(rig, t):
    """Schmiegt den Kopf an und schliesst dabei die Augen."""
    p = Pose(rig)
    k = _blend(t, 0, .6, 2.8, CUDDLE_SECONDS - .05)
    rub = k * np.sin(TAU * .85 * t)
    p.turn("neck", x=9 * k, y=3 * rub, z=4 * rub)
    p.turn("head", x=-10 * k + 2 * rub, y=4 * rub, z=15 * k * np.sin(np.pi * t / CUDDLE_SECONDS))
    _tail(p, x=3 * k, wave=6 * k, phase=TAU * .8 * t)
    _legs(p)
    return _settle(p, t, CUDDLE_SECONDS)


STRETCH_SECONDS = 4.0


def stretch(rig, t):
    """Streckt sich: Vorderbeine vor, Hals lang nach vorn unten."""
    p = Pose(rig)
    k = _blend(t, 0, 1.1, 2.5, 3.7)
    strain = _blend(t, 1.0, 1.3, 2.2, 2.6) * np.sin(TAU * 6 * t)
    p.shift["hips"] = np.array([0, .045 * k, -.012 * k])
    p.turn("hips", x=(9 + .2 * strain) * k)
    p.turn("chest", x=5 * k)
    p.turn("neck", x=(16 + .5 * strain) * k)
    p.turn("head", x=(-20 + .4 * strain) * k)
    _tail(p, x=(14 + strain) * k)
    _legs(p, lambda kind, s, x: (np.array([0, -.055 * k if kind == "front" else 0, .018 * (arc(t, .1, .7) + arc(t, 2.8, 3.5)) * (kind == "front")]), 0.))
    return _settle(p, t, STRETCH_SECONDS)


def toe(p, bone):
    m = p.rest[bone][:3, 3]
    return np.array([m[0], m[1] - .068, .004])


def heel(p, bone):
    m = p.rest[bone][:3, 3]
    return np.array([m[0], m[1] + .036, .004])


def install():
    usual = posing.Pose.leg
    if getattr(posing.Pose, "bends_like_a_horse", False):
        return
    posing.Pose.leg = lambda self, kind, side, ankle, bend, paw=0., yaw=0.: usual(self, kind, side, ankle, -bend, paw, yaw)
    posing.Pose.bends_like_a_horse = True
    fox._toe, fox._heel = toe, heel
    fox.POSTURES.update(POSTURES)
    fox.between, fox.hold = between, hold
    fox.walk, fox.run = walk, trot
    fox.WALK_SECONDS, fox.WALK_SPEED, fox.RUN_SECONDS, fox.RUN_SPEED = WALK.seconds, WALK.speed, TROT.seconds, TROT.speed
    fox.eat, fox.drink = eat, drink
    fox.EAT_SECONDS = {"eat_start": 1.4, "eat_bite": 2.0, "eat_stop": 1.2}
    fox.DRINK_SECONDS = {"drink_start": 1.4, "drink_lap": 1.4, "drink_stop": 1.2}
