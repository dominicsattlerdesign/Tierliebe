"""Form des Ponys: runder Ponykoerper auf stabilen Beinen, lange Schnauze, Stehohren, dichte Maehne und Schweif.

Gerechnet wird in den Koordinaten des Fuchses, damit Mund, Augen und Lider seiner Werkstatt passen. proportions() macht
daraus zuletzt das Pony: Beine und Hals laenger, Schnauze gestreckt. install() tauscht nur im Speicher aus, was anders ist.
Das Fell hat hier keine Farbe: masks() sagt, wo Flecken, Maehne und Abzeichen liegen, gefaerbt wird im Spiel.
"""
import numpy as np
from .sdf import *

EYE_C, EYE_R, SOCKET_R = np.array([.128, -.283, .700]), .080, .0835
EYE_YAW, GAZE_YAW = 26.0, 19.0
MOUTH = np.array([[0, .5475], [0, .5470], [.012, .5462], [.024, .5470], [.036, .5505], [.046, .5565], [.051, .5620]])
NOSTRIL = np.array([.053, -.420, .606])
NOSE_C = np.array([.060, -.447, .610])                               # davor, damit nur ein kleiner Fleck dunkel und kahl wird
BOUNDS = ((-.40, -.52, -.04), (.40, .74, 1.12))
EAR_A, EAR_B = np.array([.112, -.095, .868]), np.array([.150, -.112, 1.045])
EAR_LONG = np.linalg.norm(EAR_B - EAR_A)
LEG_LONGER, NECK_LONGER, HEAD_FORWARD, SNOUT_LONGER, HEAD_SCALE = .105, .035, .045, .62, 1.06

TAIL = [(0, .425, .385), (0, .480, .400), (0, .525, .365), (0, .545, .295), (0, .550, .215), (0, .552, .145), (0, .556, .085)]
TAIL_R = [.030, .042, .058, .068, .070, .058, .018]
# Maehne: Straehnen vom Kamm zur Seite, je (Wurzel, Mitte, Spitze, Dicke); Schopf zuletzt
LOCKS = [((.012, -.030, .860), (.135, .040, .800), (.205, .035, .655), .052),
         ((.012, .035, .800), (.130, .085, .720), (.190, .070, .575), .052),
         ((.012, .070, .720), (.125, .105, .630), (.178, .085, .490), .050),
         ((.012, .085, .630), (.118, .115, .545), (.165, .095, .425), .046),
         ((.012, .090, .540), (.105, .120, .465), (.145, .110, .385), .038)]
FORELOCK = [((.0, -.120, .905), (.012, -.270, .905), (.020, -.372, .800), .044),
            ((.030, -.110, .900), (.070, -.235, .905), (.092, -.335, .838), .036)]
LID = (.73, .70, .65)
FUR = {"body": .017, "belly": .022, "head": .013, "ear": .016, "leg": .013, "feather": .060, "mane": .080, "tail": .095}


def proportions(p):
    """Letzter Schritt fuer alle Teile und Knochen: Beine und Hals strecken, Kopf vor, Schnauze lang."""
    p = np.array(p, float)
    out = p.copy()
    eye = np.linalg.norm(np.abs(p) * [1, 0, 0] + p * [0, 1, 1] - EYE_C, axis=1) - SOCKET_R     # die Augen bleiben rund
    snout = smoothstep(.030, .075, eye) * smoothstep(.80, .70, p[:, 2]) * smoothstep(.40, .47, p[:, 2])
    out[:, 1] += .075 * np.tanh(np.minimum(p[:, 1] + .300, 0) / .075) * SNOUT_LONGER * snout      # vorn bleibt die Nase stumpf
    head = smoothstep(.40, .55, p[:, 2]) * smoothstep(.34, .16, p[:, 1])
    pivot = np.array([0, -.10, .50])
    out += (out - pivot) * (HEAD_SCALE - 1) * head[:, None]
    out[:, 1] -= HEAD_FORWARD * head
    out[:, 2] += NECK_LONGER * head + LEG_LONGER * np.clip((p[:, 2] - .050) / .150, 0, 1)
    return out


def install_rig(rig):
    """Beine wie beim Pferd: vorn knickt das Knie nach vorn, hinten das Sprunggelenk nach hinten."""
    usual = rig.bone_table

    def bone_table():
        b = usual()
        b["hips"] = ((0, .310, .345), (0, .180, .355), "root", True)
        b["spine"] = ((0, .180, .355), (0, .050, .362), "hips", True)
        b["chest"] = ((0, .050, .362), (0, -.040, .420), "spine", True)
        b["ribcage"] = ((0, .080, .330), (0, -.010, .330), "chest", True)
        b["neck"] = ((0, -.040, .420), (0, -.100, .520), "chest", True)
        for s, x in (("L", 1), ("R", -1)):
            m = lambda v: (x * v[0], v[1], v[2])
            b[f"front_upper_leg_{s}"] = (m((.092, .005, .330)), m((.094, -.012, .158)), "chest", True)
            b[f"front_lower_leg_{s}"] = (m((.094, -.012, .158)), m((.095, .002, .068)), f"front_upper_leg_{s}", True)
            b[f"front_paw_{s}"] = (m((.095, .002, .068)), m((.095, -.034, .012)), f"front_lower_leg_{s}", True)
            b[f"hind_upper_leg_{s}"] = (m((.096, .300, .330)), m((.099, .338, .165)), "hips", True)
            b[f"hind_lower_leg_{s}"] = (m((.099, .338, .165)), m((.098, .318, .068)), f"hind_upper_leg_{s}", True)
            b[f"hind_paw_{s}"] = (m((.098, .318, .068)), m((.098, .282, .012)), f"hind_lower_leg_{s}", True)
        return b
    rig.bone_table = bone_table


def hoof(s, kind):
    """Mitte des Hufs am Boden."""
    return np.array([s * (.095 if kind == "front" else .098), -.012 if kind == "front" else .304, 0])


def install(shape):
    mirror, fox_keys = shape.mirror, shape.shape_keys

    def ear_frame():
        up = normalize(EAR_B - EAR_A)
        front = normalize(np.array([.45, -1.0, .10]))
        side = normalize(np.cross(up, front))
        return side, np.cross(side, up), up

    def d_ear_cup(l):
        return cone(l, (0, 0, .020), (0, 0, .125), .044, .016)

    def d_ear(q):
        l = shape.ear_local(q)
        leaf = smin(cone(l, (0, 0, -.030), (0, 0, .070), .047, .053), cone(l, (0, 0, .070), (0, 0, EAR_LONG - .012), .053, .013), .03)
        outer = smax(leaf, np.abs(l[:, 1]) - .034, .022)
        return smax(outer, -smax(d_ear_cup(l), -l[:, 1] + .002, .018), .012)

    def d_mane(q):
        d = chain(q, [(0, -.075, .895), (0, .030, .850), (0, .085, .740), (0, .098, .620), (0, .105, .500), (0, .120, .440)],
                  [.040, .056, .062, .058, .048, .020], .05)
        for a, b, c, r in LOCKS:
            d = smin(d, chain(q, [a, b, c], [r, r * .98, .010], .05), .022)
        return d

    def d_forelock(q):
        d = np.full(len(q), 1e3)
        for a, b, c, r in FORELOCK:
            d = smin(d, chain(q, [a, b, c], [r, r * .90, .008], .05), .020)
        return d

    def d_hair(q):
        return smin(d_mane(q), d_forelock(q), .02)

    def d_tail(p):
        q = mirror(p)
        d = chain(q, TAIL, TAIL_R, .05)
        for x, out, end in ((.052, .020, .105), (.030, .050, .075), (.024, -.022, .090)):    # Straehnen
            d = smin(d, chain(q, [(x * .4, .505, .360), (x, .545 + out * .6, .255), (x * 1.15, .552 + out, .165), (x * .8, .560 + out * 1.4, end)],
                              [.026, .040, .036, .006], .04), .016)
        return d

    def d_head(q):
        d = ellipsoid(q, (0, -.140, .700), (.232, .212, .214))
        d = smin(d, ellipsoid(q, (.098, -.160, .612), (.122, .150, .104)), .06)              # runde Ganaschen
        d = smin(d, cone(q, (0, -.250, .690), (0, -.345, .612), .104, .066), .07)            # Nasenruecken
        muzzle = ellipsoid(q, (.016, -.366, .588), (.076, .070, .064))
        muzzle = smin(muzzle, ellipsoid(q, (.038, -.392, .594), (.052, .042, .050)), .03)    # breite, stumpfe Nase
        muzzle = smin(muzzle, ellipsoid(q, (0, -.350, .530), (.050, .062, .028)), .012)      # Kinn
        return smin(d, muzzle, .055)

    def d_neck(q):
        return cone(q, (0, .010, .420), (0, -.055, .600), .128, .138)

    def d_torso(q):
        d = ellipsoid(q, (0, .140, .320), (.186, .235, .150))
        d = smin(d, ellipsoid(q, (0, .005, .345), (.170, .152, .150)), .08)                  # Brust
        d = smin(d, ellipsoid(q, (0, .290, .342), (.180, .154, .148)), .07)                  # runde Kruppe
        return smin(d, ellipsoid(q, (.075, .315, .285), (.088, .112, .108)), .05)            # Oberschenkel

    def _leg(q, x, y, y_top, y_mid, r):
        d = chain(q, [(x, y_top, .30), (x, y_mid, .165), (x, y, .085)], [r * 1.45, r, r * .88], .04)
        d = smin(d, ellipsoid(q, (x, y - .004, .068), (.050, .050, .034)), .03)              # Behang am Kronrand
        return smax(d, .034 - q[:, 2], .010)                                                 # darunter sitzt der Huf

    def d_leg_front(q):
        return _leg(q, .095, .000, .000, -.008, .056)

    def d_leg_hind(q):
        return _leg(q, .098, .316, .300, .332, .058)

    def fox_solid(p):
        q = mirror(p)
        body = smin(d_torso(q), d_leg_front(q), .05)
        body = smin(body, d_leg_hind(q), .05)
        body = smin(body, d_tail(p), .030)
        body = smin(body, d_neck(q), .07)
        head = smin(d_head(q), d_ear(q), .025)
        return smin(smin(body, head, .05), d_hair(q), .014)

    def region_weights(p):
        q = mirror(p)
        ds = {"head": d_head(q), "ear": d_ear(q) - .002, "torso": np.minimum(d_torso(q), d_neck(q)), "tail": d_tail(p) - .004,
              "front": d_leg_front(q), "hind": d_leg_hind(q) + .010, "mane": d_hair(q) - .006}
        w = {k: np.exp(-np.maximum(v + (.004 if k in ("mane", "tail") else 0), 0) / .007) + 1e-9 for k, v in ds.items()}
        s = sum(w.values())
        return {k: v / s for k, v in w.items()}

    def lock_along(q):
        """0 an der Wurzel, 1 an der Spitze der naechsten Straehne; dazu ihre Richtung."""
        best, along, way = np.full(len(q), 1e9), np.zeros(len(q)), np.tile([0, .2, -1.], (len(q), 1))
        for a, b, c, r in LOCKS + FORELOCK:
            for k, (u, v) in enumerate(((a, b), (b, c))):
                t, d = segment_param(q, u, v)
                m = d < best
                best[m], along[m] = d[m], (k + t[m]) / 2
                way[m] = normalize(np.array(v) - np.array(u))
        return along, way

    def fur_length(p, n):
        q, w = mirror(p), shape.region_weights(p)
        along, _ = lock_along(q)
        body = FUR["belly"] + (FUR["body"] - FUR["belly"]) * smoothstep(.20, .30, p[:, 2])
        feather = smoothstep(.125, .080, p[:, 2]) * (.45 + .55 * smoothstep(-.02, .02, p[:, 1] - np.where(p[:, 1] > .16, .316, .0)))
        leg = FUR["leg"] + (FUR["feather"] - FUR["leg"]) * feather
        l = (w["head"] * FUR["head"] + w["ear"] * FUR["ear"] + w["torso"] * body + (w["front"] + w["hind"]) * leg
             + w["mane"] * FUR["mane"] * (.45 + .75 * along) + w["tail"] * FUR["tail"] * (.4 + .8 * smoothstep(.40, .20, p[:, 2])))
        eye, muzzle, nose = shape._face_masks(q)
        l *= .30 + .70 * smoothstep(.012, .060, eye)
        l *= np.where(w["mane"] > .5, 1, .40 + .60 * smoothstep(-.005, .06, muzzle))
        l = np.maximum(l, .0032)
        l *= smoothstep(.028, .040, nose)
        l *= smoothstep(.033, .042, p[:, 2])
        return l * smoothstep(.004, .010, eye)

    def comb(p, n):
        q, w = mirror(p), shape.region_weights(p)
        sgn = np.where(p[:, 0] >= 0, 1., -1.)
        head = normalize(q - np.array([0, -.46, .60])) + [0, .5, -.1]
        _, lock = lock_along(q)
        leg = np.tile([0, .15, -1.], (len(p), 1))
        leg[:, 0] += 1.6 * (q[:, 0] - .096) / .05 * smoothstep(.11, .07, p[:, 2])
        torso = np.tile(normalize(np.array([0, .85, -.45])), (len(p), 1))
        up = np.tile(shape.ear_frame()[2], (len(p), 1))
        pts, best, tail = np.array(TAIL), np.full(len(p), 1e9), np.zeros_like(p)
        for a, b in zip(pts[:-1], pts[1:]):
            _, d = segment_param(p, a, b)
            m = d < best
            best[m], tail[m] = d[m], normalize(b - a)
        v = (w["head"][:, None] * normalize(head) + w["ear"][:, None] * up + w["torso"][:, None] * torso
             + (w["front"] + w["hind"])[:, None] * leg + 1.4 * w["mane"][:, None] * lock)
        v[:, 0] *= sgn
        v += w["tail"][:, None] * tail
        v -= n * np.sum(v * n, 1, keepdims=True)
        lift = .16 * w["mane"] + .16 * w["tail"] + .25 * smoothstep(.11, .07, p[:, 2]) * (w["front"] + w["hind"])
        return normalize(v) * (1 - lift)[:, None]

    def shape_keys(p):
        low, high = fox_keys(p), fox_keys(p - [.012, 0, .050] * np.where(p[:, :1] >= 0, [1, 1, 1], [-1, 1, 1]))
        return {k: (high if k.startswith("brow") else low)[k] for k in low}

    for name, value in globals().items():
        if name.isupper():
            setattr(shape, name, value)
    shape.proportions = proportions
    for f in (ear_frame, d_ear_cup, d_ear, d_tail, d_head, d_torso, d_leg_front, d_leg_hind, d_hair, fox_solid, region_weights, fur_length, comb, shape_keys):
        setattr(shape, f.__name__, f)
    shape.masks = lambda p: masks(shape, p)


# --- Fellmasken -------------------------------------------------------------------------------------------------------
SEED = 58.5                                                             # welche Schecken entstehen
_VOLUME = np.random.default_rng(41).random((64, 64, 64)).astype(np.float32)


def _noise(p, scale, move=0.):
    """Weiches Rauschen, ungefaehr -1 bis 1."""
    p = p * scale + 17.3 + move
    i = np.floor(p).astype(np.int32)
    f = p - i
    f = f * f * (3 - 2 * f)
    r = 0
    for c in np.ndindex(2, 2, 2):
        w = np.prod([np.abs(1 - c[k] - f[:, k]) for k in range(3)], 0)
        r = r + w * _VOLUME[tuple((i[:, k] + c[k]) % 64 for k in range(3))]
    return 2 * r - 1


def _dapples(p, cells=13.):
    """Apfelung: helle runde Tupfen dicht an dicht."""
    rng = np.random.default_rng(8)
    shift = rng.random((24, 24, 24, 3))
    g = p * cells + 40
    base, best = np.floor(g).astype(int), np.full(len(p), 9.)
    for o in np.ndindex(3, 3, 3):
        c = base + np.array(o) - 1
        w = c % 24
        best = np.minimum(best, np.linalg.norm(c + .15 + .7 * shift[w[:, 0], w[:, 1], w[:, 2]] - g, axis=1))
    return smoothstep(.46, .26, best)


def masks(shape, p):
    """Je Punkt zwoelf Masken: Schecken, Apfelung, -; -, dunkle Beine, Rosa; Maehne, Schweif, Stern; Blesse, Struempfe, -."""
    q, w = shape.mirror(p), shape.region_weights(p)
    x, y, z = q.T
    wob = .010 * _noise(p, 24, 3) + .006 * _noise(p, 58, 5)
    none = np.zeros(len(p))
    mane, tail = smoothstep(.35, .65, w["mane"]), smoothstep(.35, .65, w["tail"])
    # Schecken: grosse Platten mit klarem, leicht zackigem Rand
    field = _noise(p, 5.2, SEED) + .25 * _noise(p, 13., 2.) + .10 * _noise(p, 40., 6.)
    # Der Bauch bleibt hell, sonst entstehen dort Streifen
    body = smoothstep(-.02, .06, field + .16 - .9 * smoothstep(.27, .20, z) * w["torso"])
    cap = smoothstep(.02, .0, .690 - z + .10 * _noise(p, 9., 4.) * .3) * w["head"]              # Kopf oben dunkel, Schnauze hell
    patch = np.where(w["head"] + w["ear"] > .5, np.maximum(cap, w["ear"]), body) * smoothstep(.150, .185, z + wob)
    dapple = _dapples(p) * smoothstep(.20, .30, z) * (1 - w["head"] - w["ear"])
    legs = np.clip(w["front"] + w["hind"], 0, 1)
    points = np.maximum(smoothstep(.235, .150, z + wob) * legs, smoothstep(.70, 1.0, (z - .90) / .17) * w["ear"])
    points = np.maximum(points, .75 * smoothstep(.030, -.005, ellipsoid(q, (0, -.41, .572), (.080, .060, .058)) + wob) * w["head"])
    l = shape.ear_local(q)
    inner = w["ear"] * smoothstep(.004, -.012, shape.d_ear_cup(l)) * smoothstep(.0, .010, l[:, 1])
    soft = smoothstep(.022, -.012, ellipsoid(q, (0, -.430, .562), (.078, .050, .050)) + .5 * wob) * w["head"]
    front = smoothstep(-.17, -.24, y) * (1 - mane)
    star = smoothstep(.034, .024, np.abs(x) * 1.15 + np.abs(z - .737) * .75 + .4 * wob) * front
    blaze = smoothstep(.034, .022, x - .012 * smoothstep(.70, .60, z) + .7 * wob) * front * smoothstep(.86, .83, z + wob) * smoothstep(.560, .580, z)
    socks = smoothstep(.150, .128, z + wob) * legs
    return np.stack([patch, dapple, none, none, points, np.maximum(.75 * inner, .55 * soft), mane, tail, star, blaze, socks, none], 1)
