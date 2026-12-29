"""Erzeugt alle Toene und die Musik rechnerisch nach game/audio (nur numpy noetig):  python tools/make_sounds.py"""
import os
import wave

import numpy as np

SR = 32000
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "game", "audio")
rng = np.random.default_rng(4)
t_ = lambda s: np.arange(int(s * SR)) / SR
hz = lambda note: 440 * 2 ** ((note - 69) / 12)


def save(name, x, peak):
    x = np.asarray(x) / np.abs(x).max() * peak
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as f:
        f.setnchannels(1), f.setsampwidth(2), f.setframerate(SR)
        f.writeframes((x * 32767).astype("<i2").tobytes())


def band(x, lo, hi):
    """Weicher Bandpass ueber das Spektrum."""
    f = np.fft.rfftfreq(len(x), 1 / SR)
    return np.fft.irfft(np.fft.rfft(x) * np.exp(-(f / hi) ** 4) * (1 - np.exp(-(f / lo) ** 4)), len(x))


def noise(s, lo, hi):
    x = band(rng.normal(size=int(s * SR)), lo, hi)
    return x / x.std()


def env(t, attack, decay):
    return np.clip(t / attack, 0, 1) * np.exp(-np.maximum(t - attack, 0) / decay)


def fade(x, s=.01):
    n = int(s * SR)
    x[-n:] *= np.linspace(1, 0, n)
    return x


def mix(length, parts):
    out = np.zeros(int(length * SR))
    for at, x in parts:
        i = int(at * SR)
        x = x[:max(len(out) - i, 0)]
        out[i:i + len(x)] += x
    return fade(out)


def bell(freq, s=.8, soft=1.):
    """Spieluhr: Grundton mit schnell verklingenden Obertoenen."""
    t = t_(s)
    return sum(a * np.sin(2 * np.pi * freq * k * t) * env(t, .004, s * d) for k, a, d in ((1, 1, .3), (2, .25 * soft, .16), (3.98, .12 * soft, .06)))


def gliss(freqs, s, breath=.0):
    """Stimme: Tonhoehe folgt den Stuetzstellen."""
    t = t_(s)
    f = np.interp(t, np.linspace(0, s, len(freqs)), freqs)
    ph = 2 * np.pi * np.cumsum(f) / SR
    x = np.sin(ph) + .28 * np.sin(2 * ph) + .08 * np.sin(3 * ph)
    return (x + breath * noise(s, 1500, 5000)) * np.sin(np.pi * np.clip(t / s, 0, 1)) ** .6


def effects():
    t = t_(.09)
    save("tap", np.sin(2 * np.pi * (520 + 260 * t / .09) * t) * env(t, .004, .022), .35)
    save("coin", mix(.6, [(0, bell(hz(88), .4)), (.07, bell(hz(93), .5))]), .35)
    save("buy", mix(1.1, [(i * .09, bell(hz(n), .7)) for i, n in enumerate((79, 83, 86, 91))]), .4)
    save("level", mix(2., [(i * .13, bell(hz(n), 1.2)) for i, n in enumerate((72, 76, 79, 84, 88, 91))]), .45)
    save("sparkle", mix(.5, [(i * .045, bell(hz(n), .35, .4)) for i, n in enumerate((96, 100, 103))]), .16)
    t = t_(.35)
    save("no", np.sin(2 * np.pi * 330 * 2 ** (-t * 1.2) * t) * env(t, .02, .09), .25)
    # Koerner fallen in den Napf
    save("pour_food", mix(.9, [(at, noise(.05, 900 * k, 3200 * k) * env(t_(.05), .001, .009) * v) for at, k, v in zip(np.sort(rng.uniform(0, .7, 38)), rng.uniform(.7, 1.3, 38), rng.uniform(.3, 1, 38))]), .4)
    drops = [(at, np.sin(2 * np.pi * np.cumsum(f * (1 + 3 * t_(.06))) / SR) * env(t_(.06), .004, .016) * v) for at, f, v in zip(np.sort(rng.uniform(0, 1.0, 46)), rng.uniform(450, 1300, 46), rng.uniform(.2, .8, 46))]
    save("pour_water", mix(1.2, drops + [(0, noise(1.1, 500, 1800) * np.sin(np.pi * t_(1.1) / 1.1) * .06)]), .35)
    # Ein Bissen (2 s): zuschnappen, dann kauen
    save("munch", mix(1.7, [(at, noise(.12, 500, 2600) * env(t_(.12), .006, .028) * v + 0) for at, v in ((.32, 1), (.62, .6), (.90, .75), (1.16, .5), (1.42, .4))]), .32)
    # Ein drink_lap: vier Zungenschlaege zwischen 0,06 und 1,12 s
    lap = lambda: mix(.16, [(0, noise(.05, 900, 3000) * env(t_(.05), .003, .01) * .35), (.02, np.sin(2 * np.pi * np.cumsum(520 + 4200 * t_(.09)) / SR) * env(t_(.09), .006, .024))])
    save("lap", mix(1.3, [(.06 + .265 * (i + .5), lap() * v) for i, v in enumerate((1, .85, .95, .8))]), .3)
    s = .26
    save("brush", noise(s, 1600, 6500) * np.sin(np.pi * t_(s) / s) ** 1.5, .14)
    save("pet", noise(.3, 300, 1500) * np.sin(np.pi * t_(.3) / .3) ** 1.5, .12)
    save("foam", mix(.5, [(at, np.sin(2 * np.pi * f * t_(.03) * (1 + 6 * t_(.03))) * env(t_(.03), .002, .006)) for at, f in zip(np.sort(rng.uniform(0, .42, 20)), rng.uniform(900, 2600, 20))]), .2)
    t = t_(.22)
    save("bounce", np.sin(2 * np.pi * np.cumsum(150 + 170 * np.exp(-t / .03)) / SR) * env(t, .003, .05), .4)
    save("place", mix(.3, [(0, np.sin(2 * np.pi * np.cumsum(90 + 90 * np.exp(-t / .03)) / SR) * env(t, .003, .05)), (0, noise(.05, 300, 1500) * env(t_(.05), .002, .012) * .3)]), .45)
    # Stimme des Fuchses: kleine, helle Laute
    save("voice_happy_1", mix(.5, [(0, gliss((700, 1050, 980), .14)), (.19, gliss((820, 1250, 1050), .2))]), .24)
    save("voice_happy_2", gliss((640, 980, 1180, 900), .32), .22)
    save("voice_happy_3", mix(.6, [(i * .13, gliss((900, 1200, 850), .11) * v) for i, v in enumerate((.7, 1, .8))]), .22)
    save("voice_sad", gliss((900, 960, 760, 600), .75, .03), .18)
    save("voice_yawn", gliss((420, 640, 700, 520, 380), 1.3, .12), .16)
    s = 3.2
    save("breath", mix(s, [(.1, noise(1.2, 250, 900) * np.sin(np.pi * t_(1.2) / 1.2) ** 2 * .7), (1.5, noise(1.5, 180, 650) * np.sin(np.pi * t_(1.5) / 1.5) ** 2)]), .10)


def hamster():
    # Hamster: sehr hohe, winzige Laute, Schnuppern, Nagen, Putzen, Laufrad und frische Einstreu
    save("squeak_happy_1", mix(.34, [(0, gliss((2300, 3000, 2700), .07)), (.11, gliss((2600, 3400, 3000), .10))]), .13)
    save("squeak_happy_2", gliss((2200, 3100, 3300, 2500), .17), .12)
    save("squeak_happy_3", mix(.42, [(i * .09, gliss((2700, 3300, 2600), .06) * v) for i, v in enumerate((.7, 1, .9, .7))]), .12)
    save("squeak_sad", gliss((2500, 2600, 2100, 1700), .42, .02), .10)
    save("squeak_yawn", gliss((1300, 2000, 2100, 1500), .7, .10), .10)
    save("sniff", mix(2.7, [(.35 + i / 6, noise(.07, 2200, 7000) * np.sin(np.pi * t_(.07) / .07) ** 1.5 * v) for i, v in enumerate(rng.uniform(.5, 1, 13))]), .10)
    save("gnaw", mix(2.7, [(a + i / 8, noise(.05, 1200, 4200) * env(t_(.05), .002, .011) * v) for a, n in ((.45, 7), (1.62, 7)) for i, v in enumerate(rng.uniform(.5, 1, n))]), .20)
    save("groom", mix(3.7, [(1.05 + i * .575, noise(.36, 1000, 4500) * np.sin(np.pi * t_(.36) / .36) ** 1.5) for i in range(4)]), .08)
    save("wheel", mix(.42, [(i * .105, noise(.05, 500, 2200) * env(t_(.05), .003, .012) * v) for i, v in enumerate((1, .6, .85, .55))] + [(0, noise(.42, 180, 700) * .10)]), .13)
    save("pour_bedding", mix(1.5, [(i * .22, noise(.42, 900, 5200) * np.sin(np.pi * t_(.42) / .42) ** 1.3 * v) for i, v in enumerate((.6, 1, .8, 1, .6))]), .17)


def guinea_pig():
    # Meerschweinchen: langes, ansteigendes Quieken nach Futter, zufriedenes Gluckern, leises Heurascheln
    def wheek(f, s, v=1.):
        return gliss((f, f * 1.25, f * 1.9, f * 2.05), s, .03) * v
    def chutt(f, v=1.):
        return gliss((f, f * 1.18, f * .92), .075) * v
    save("wheek_happy_1", mix(.75, [(i * .105, chutt(520 + 40 * (i % 3), v)) for i, v in enumerate((.7, 1, .9, 1, .8, .6))]), .17)
    save("wheek_happy_2", mix(.62, [(0, wheek(900, .22)), (.27, wheek(980, .27, .9))]), .13)
    save("wheek_happy_3", mix(.70, [(0, chutt(560)), (.10, chutt(620)), (.20, chutt(600)), (.33, wheek(950, .30))]), .14)
    save("wheek_sad", mix(1.35, [(0, wheek(820, .55)), (.68, wheek(860, .60))]), .14)
    save("wheek_yawn", gliss((620, 900, 940, 560), .75, .10), .10)
    save("wheek_call", mix(1.55, [(.18, wheek(900, .48)), (.90, wheek(940, .55))]), .15)
    save("hay", mix(2.8, [(.30 + i * .16, noise(.17, 1800, 8000) * np.sin(np.pi * t_(.17) / .17) ** 1.4 * v) for i, v in enumerate((.5, .9, 1, .6))] + [(1.1 + i / 5, noise(.06, 900, 3600) * env(t_(.06), .003, .014) * v) for i, v in enumerate(rng.uniform(.5, 1, 8))]), .13)


def cat():
    # Katze: helles Maunzen eines Kaetzchens, tiefes Schnurren, Krallen auf Sisal
    def meow(f, s, v=1., top=1.55):
        t = t_(s)
        k = np.interp(t, np.linspace(0, s, 6), (1, 1.25, top, top * .97, 1.2, .92))
        ph = 2 * np.pi * np.cumsum(f * k * (1 + .012 * np.sin(2 * np.pi * 6.5 * t))) / SR
        mouth = np.sin(np.pi * np.clip(t / s, 0, 1)) ** .8                     # Der Mund geht auf: mehr Obertoene
        x = np.sin(ph) + (.15 + .50 * mouth) * np.sin(2 * ph) + .32 * mouth * np.sin(3 * ph) + .12 * mouth * np.sin(4 * ph)
        return (x + .04 * noise(s, 1500, 5000)) * np.sin(np.pi * np.clip(t / s, 0, 1)) ** .55 * v
    def brr(f, s, v=1.):
        t = t_(s)
        return gliss((f, f * 1.3, f * 1.5), s, .04) * (.55 + .45 * np.sin(2 * np.pi * 26 * t)) * v
    save("meow_happy_1", mix(.55, [(0, brr(520, .20)), (.21, meow(620, .30))]), .17)
    save("meow_happy_2", meow(680, .34, top=1.4), .16)
    save("meow_happy_3", mix(.62, [(0, brr(480, .18, .8)), (.24, brr(560, .24))]), .17)
    save("meow_sad", mix(1.3, [(0, meow(600, .95, top=1.35))]), .16)
    save("meow_yawn", meow(520, .85, top=1.25), .09)
    save("meow_call", mix(1.3, [(.22, meow(610, .70))]), .18)
    s = 3.6
    t = t_(s)
    puff = np.clip(np.sin(2 * np.pi * 25 * t), 0, 1) ** 1.6                    # 25 Stoesse je Sekunde, im Ein- und Ausatmen
    breath = .35 + .65 * np.abs(np.sin(np.pi * t / 1.2)) ** .7
    save("purr", (noise(s, 60, 420) * 1.2 + .5 * np.sin(2 * np.pi * 75 * t)) * puff * breath * np.clip(t / .4, 0, 1) * np.clip((s - t) / .5, 0, 1), .20)
    save("scratch", mix(3.6, [(.62 + i * .295, noise(.20, 1400, 5200) * (1 + .7 * np.sin(2 * np.pi * 70 * t_(.20))) * np.sin(np.pi * t_(.20) / .20) ** 1.2 * v) for i, v in enumerate(rng.uniform(.6, 1, 8))]), .13)


def dog():
    # Australian Shepherd: runde, freundliche Wuffs aus der Brust, leises Fiepen, Hecheln
    def wuff(f, s=.15, v=1.):
        t = t_(s)
        k = np.interp(t, np.linspace(0, s, 5), (.85, 1.5, 1.3, .95, .7))
        ph = 2 * np.pi * np.cumsum(f * k) / SR
        x = sum(a * np.sin(n * ph) for n, a in ((1, 1), (2, .75), (3, .5), (4, .28), (5, .16)))
        return (x + .22 * noise(s, 500, 2600)) * env(t, .012, s * .34) * v
    def whine(freqs, s, v=1.):
        return gliss(freqs, s, .02) * v
    save("woof_happy_1", mix(.42, [(0, wuff(300)), (.20, wuff(330, .16, .9))]), .26)
    save("woof_happy_2", mix(.40, [(0, whine((620, 880, 760), .16, .45)), (.17, wuff(320, .17))]), .24)
    save("woof_happy_3", wuff(290, .20), .26)
    save("woof_sad", mix(1.1, [(0, whine((900, 1050, 800), .45)), (.55, whine((860, 960, 640), .5, .8))]), .13)
    save("woof_yawn", gliss((380, 620, 700, 480, 300), 1.2, .14), .13)
    # Passt zum Clip bark (.32, .80, 1.22)
    save("woof_call", mix(1.6, [(.36, wuff(300, .17)), (.84, wuff(315, .17, .95)), (1.26, wuff(290, .19))]), .28)
    save("pant", mix(3.9, [(.35 + i * .3125, noise(.17, 700, 3200) * np.sin(np.pi * t_(.17) / .17) ** 1.3 * (1 if i % 2 else .7)) for i in range(11)]), .07)


def pony():
    # Pony: helles, weiches Wiehern, das zitternd abfaellt; Schnauben, Hufe im Gras
    def neigh(f, s, shake=.07, rate=11., v=1.):
        t = t_(s)
        g = np.interp(t, np.linspace(0, s, len(f)), f) * (1 + shake * np.sin(2 * np.pi * rate * t) * np.clip(t / (s * .3), 0, 1))
        ph = 2 * np.pi * np.cumsum(g) / SR
        x = sum(a * np.sin(n * ph) for n, a in ((1, 1), (2, .62), (3, .40), (4, .20), (5, .10)))
        return (x + .10 * noise(s, 900, 3600)) * np.sin(np.pi * np.clip(t / s, 0, 1)) ** .6 * (1 - .22 * np.sin(2 * np.pi * rate * t) ** 2) * v
    def puff(s, v=1.):
        t = t_(s)
        return noise(s, 180, 1500) * np.sin(np.pi * t / s) ** .7 * (.62 + .38 * np.sin(2 * np.pi * 27 * t)) * v
    save("neigh_happy_1", neigh((520, 760, 690, 560), .55, .06, 12), .20)
    save("neigh_happy_2", mix(.60, [(0, neigh((420, 560, 500), .22, .03, 9, .8)), (.24, neigh((560, 800, 620), .34, .06, 12))]), .20)
    save("neigh_happy_3", mix(.62, [(i * .15, neigh((330, 420, 350), .15, .03, 9, .9 - .1 * i)) for i in range(4)]), .18)
    save("neigh_sad", mix(1.2, [(0, neigh((560, 620, 430), .55, .03, 7)), (.60, neigh((470, 510, 340), .55, .03, 6, .8))]), .15)
    save("neigh_yawn", mix(1.3, [(0, puff(1.2, .5)), (0, neigh((230, 380, 420, 260), 1.2, .01, 5, .5))]), .12)
    # Passt zum Clip whinny (Maul offen ab .45)
    save("neigh_call", mix(2.2, [(.42, neigh((480, 900, 980, 860, 640, 470, 400), 1.55, .085, 10.5))]), .22)
    save("snort", mix(1.0, [(.38, puff(.42)), (.40, noise(.30, 60, 240) * env(t_(.30), .02, .10) * .5)]), .17)
    save("hoof", mix(.16, [(0, noise(.08, 90, 520) * env(t_(.08), .002, .022)), (.004, np.sin(2 * np.pi * 95 * t_(.10)) * env(t_(.10), .003, .024) * .7)]), .13)


def goldfish():
    # Goldfisch: blubbernde, runde Laute; dazu Blasen, Tropfen und das Wischen auf der Scheibe
    def blub(f0, f1, s, v=1.):
        t = t_(s)
        return np.sin(2 * np.pi * np.cumsum(f0 + (f1 - f0) * (t / s) ** 1.6) / SR) * np.sin(np.pi * t / s) ** .7 * v
    save("blub_happy_1", mix(.42, [(0, blub(420, 900, .09)), (.13, blub(520, 1150, .10)), (.27, blub(640, 1400, .11))]), .22)
    save("blub_happy_2", mix(.34, [(0, blub(500, 1200, .12)), (.16, blub(700, 1500, .13))]), .22)
    save("blub_happy_3", mix(.6, [(i * .1, blub(f, f * 2, .085)) for i, f in enumerate((430, 540, 480, 620, 720))]), .20)
    save("blub_sad", mix(.8, [(0, blub(560, 330, .30)), (.36, blub(440, 240, .38))]), .20)
    save("blub_yawn", mix(1.1, [(0, blub(260, 640, .5)), (.5, blub(620, 220, .55))]), .18)
    save("bubbles", mix(2.2, [(.5 + i * .4 + rng.uniform(0, .1) + j * .07, blub(rng.uniform(500, 900), rng.uniform(1300, 2200), .06, rng.uniform(.5, 1))) for i in range(4) for j in range(3)]), .17)
    save("drip", mix(.22, [(0, blub(900, 2300, .05)), (.05, blub(1300, 2700, .07, .4))]), .14)
    save("wipe", noise(.34, 700, 2600) * np.sin(np.pi * t_(.34) / .34) ** 1.4 * (1 + .5 * np.sin(2 * np.pi * 21 * t_(.34))), .12)
    save("pour_gravel", mix(1.4, [(rng.uniform(0, 1.15), noise(.03, 1500, 6500) * env(t_(.03), .001, .007) * rng.uniform(.3, 1)) for _ in range(120)]), .2)


def snake():
    # Schlange: ein ganz weiches, leises Zischeln mit kleinem Summen, nie bedrohlich
    def tss(s, v=1., lo=2600, hi=7000):
        t = t_(s)
        return noise(s, lo, hi) * np.sin(np.pi * np.clip(t / s, 0, 1)) ** 1.6 * v
    def hum(f0, f1, s, v=.5):
        t = t_(s)
        return np.sin(2 * np.pi * np.cumsum(f0 + (f1 - f0) * (.5 - .5 * np.cos(np.pi * t / s))) / SR) * np.sin(np.pi * t / s) ** .8 * v
    save("hiss_happy_1", mix(.55, [(0, tss(.20, .5)), (.10, hum(520, 760, .20)), (.30, tss(.18, .4)), (.32, hum(640, 880, .18))]), .10)
    save("hiss_happy_2", mix(.42, [(0, tss(.34, .45)), (.05, hum(480, 820, .30))]), .10)
    save("hiss_happy_3", mix(.62, [(i * .16, hum(f, f * 1.22, .15)) for i, f in enumerate((500, 600, 700))] + [(i * .16, tss(.13, .35)) for i in range(3)]), .10)
    save("hiss_sad", mix(.95, [(0, tss(.8, .35, 2000, 5000)), (.08, hum(560, 380, .7))]), .09)
    save("hiss_yawn", mix(1.1, [(0, tss(1., .5, 900, 3800)), (.1, hum(300, 430, .8, .3))]), .08)


def music_sleep():
    """Schlafmusik: ruhige Spieluhr mit weichem Teppich, 16 Takte, nahtlos wiederholbar."""
    beat = 60 / 76
    chords = [(48, 64, 67, 71), (45, 60, 64, 67), (41, 60, 64, 69), (43, 59, 62, 67),
              (48, 64, 67, 71), (40, 59, 62, 67), (41, 57, 60, 64), (43, 60, 62, 67)] * 2
    tune = {0: [(0, 79), (1.5, 76), (2, 74)], 1: [(0, 72), (2, 76)], 2: [(0, 77), (1, 76), (2, 72)], 3: [(0, 74)],
            4: [(0, 79), (1.5, 83), (2, 84)], 5: [(0, 83), (2, 79)], 6: [(0, 81), (1, 79), (2, 76)], 7: [(0, 74), (2, 71)],
            8: [(0, 76), (1, 79), (2, 84)], 9: [(0, 83), (1.5, 81), (2, 79)], 10: [(0, 77), (2, 81)], 11: [(0, 79)],
            12: [(0, 84), (1, 83), (2, 79)], 13: [(0, 76), (2, 74)], 14: [(0, 72), (1, 76), (2, 77)], 15: [(0, 74), (1.5, 72)]}
    n = int(round(16 * 3 * beat * SR))
    out = np.zeros(n)

    def put(at, x, v):
        i = (int(at * beat * SR) + np.arange(len(x))) % n     # Ausklang laeuft in den Anfang hinein
        np.add.at(out, i, x * v)
    for bar, ch in enumerate(chords):
        s = 3.6 * beat
        t = t_(s)
        swell = np.clip(t / .7, 0, 1) * np.clip((s - t) / .8, 0, 1)
        for note in ch:
            f = hz(note)
            put(bar * 3, sum(np.sin(2 * np.pi * f * d * t + p) for d, p in ((.9985, 0), (1.0015, 1))) * swell, .045 if note > 50 else .09)
        for i, k in enumerate((1, 2, 3, 2, 1, 2)):
            put(bar * 3 + i * .5, bell(hz(ch[k]), 1.1, .5), .075 if i else .1)
        for at, note in tune[bar]:
            put(bar * 3 + at, bell(hz(note), 2.2, .8), .26)
    save("music_sleep", out, .5)


def pluck(freq, s, bright=.5):
    """Gezupfte Saite (Ukulele, Zupfbass): viele Obertoene, die hohen verklingen zuerst."""
    t = t_(s)
    return fade(sum(bright ** (k - 1) / k ** .5 * np.sin(2 * np.pi * freq * k * t + k) * env(t, .003, s * .38 / k ** .7) for k in range(1, 8) if freq * k < 12000))


def marimba(freq, s=.7):
    t = t_(s)
    return fade(np.sin(2 * np.pi * freq * t) * env(t, .003, .17) + .30 * np.sin(2 * np.pi * freq * 3.93 * t) * env(t, .002, .035) + .10 * np.sin(2 * np.pi * freq * 9.2 * t) * env(t, .001, .012))


def whistle(freq, s):
    t = t_(s)
    f = freq * (1 - .03 * np.exp(-t / .03) + .006 * np.sin(2 * np.pi * 5.2 * t) * np.clip((t - .18) / .2, 0, 1))
    ph = 2 * np.pi * np.cumsum(f) / SR
    return (np.sin(ph) + .10 * np.sin(2 * ph) + .015 * noise(s, 2000, 6000)) * np.clip(t / .04, 0, 1) * np.clip((s - t) / .07, 0, 1)


def music():
    """Froehliches Spielstueck: huepfender Takt, Form A A' B A', 32 Takte, nahtlos wiederholbar."""
    beat, swing = 60 / 112, .62
    C, Am, F, G, Em, Dm = (48, 60, 64, 67), (45, 60, 64, 69), (41, 60, 65, 69), (43, 59, 62, 67), (40, 59, 64, 67), (50, 62, 65, 69)
    # Akkorde je Takt, halbtaktig (erste Haelfte, zweite Haelfte)
    a = [(C, C), (Am, Am), (F, F), (G, G), (C, C), (Am, Am), (Dm, G)]
    chords = a + [(C, G)] + a + [(C, C)] + [(F, F), (G, G), (Em, Em), (Am, Am), (F, F), (G, G), (C, C), (Dm, G)] + a + [(C, G)]
    # Melodie: (Schlag, Ton) je Takt
    ta = [[(0, 76), (.5, 79), (1, 81), (2, 79), (3, 76)], [(0, 72), (.5, 76), (1.5, 81), (3, 76)], [(0, 77), (.5, 81), (1, 84), (2, 81), (3, 77)],
          [(0, 79), (1.5, 74), (2, 71), (3, 74)], [(0, 76), (.5, 79), (1, 81), (2, 79), (3, 84)], [(0, 84), (.5, 83), (1, 81), (2.5, 76), (3, 81)],
          [(0, 77), (.5, 76), (1, 74), (2, 74), (2.5, 77), (3, 83)]]
    open_end, end = [[(0, 84), (1, 79), (2, 74), (3, 74)]], [[(0, 84), (.5, 79), (1, 76), (2, 72)]]
    tb = [[(0, 1.5, 81), (1.5, .5, 84), (2, 1.8, 81)], [(0, 1.5, 79), (1.5, .5, 83), (2, 1.8, 86)], [(0, 1.5, 83), (1.5, .5, 79), (2, 1.8, 76)], [(0, 1, 84), (1, 1, 83), (2, 1.8, 81)],
          [(0, 1, 77), (1, 1, 81), (2, 1.8, 84)], [(0, 1.5, 86), (1.5, .5, 83), (2, 1.8, 79)], [(0, 1, 88), (1, 1, 84), (2, 1.8, 79)], [(0, 1, 77), (1, 1, 81), (2, 1, 83), (3, .9, 79)]]
    tune = ta + open_end + ta + end + [[]] * 8 + ta + end
    n = int(round(32 * 4 * beat * SR))
    out = np.zeros(n)

    def put(at, x, v):
        whole, part = divmod(at + 1e-9, 1)
        part = part / .5 * swing if part < .5 else swing + (part - .5) / .5 * (1 - swing)
        i = (int((whole + part) * beat * SR) + np.arange(len(x))) % n
        np.add.at(out, i, x * v)
    thump = np.sin(2 * np.pi * np.cumsum(62 + 80 * np.exp(-t_(.2) / .02)) / SR) * env(t_(.2), .003, .06)
    for bar, halves in enumerate(chords):
        part, at = bar // 8, bar * 4
        for h, ch in enumerate(halves):
            low = ch[0]
            fifth = low - 5 if low > 45 else low + 7
            put(at + h * 2, pluck(hz(low), .8, .62), .22)
            put(at + h * 2 + 1.5, pluck(hz(fifth if h else low), .4, .62), .12)
            # Ukulele auf den leichten Zeiten, Saite fuer Saite angeschlagen
            for off, v in ((1, .15), (1.5, .09)):
                for j, note in enumerate(ch[1:]):
                    put(at + h * 2 + off + j * .012, pluck(hz(note + 12 if j == 0 else note), .45, .55), v)
            put(at + h * 2, thump, .20)
            put(at + h * 2 + 1, noise(.05, 900, 2600) * env(t_(.05), .001, .012), .05 if part != 2 else .025)
        for k in range(8):
            put(at + k * .5, noise(.06, 4500, 9000) * env(t_(.06), .008, .014), (.028 if k % 2 else .048) * (.6 if part in (0, 2) else 1))
        for b, note in tune[bar]:
            put(at + b, marimba(hz(note)), .34)
            if part in (1, 3) and b in (0, 1, 2):
                put(at + b, bell(hz(note + 12), .9, .4), .05)
        if part == 2:
            for b, s, note in tb[bar - 16]:
                put(at + b, whistle(hz(note), s * beat), .17)
            for k, j in enumerate((1, 2, 3, 2, 1, 2, 3, 2)):
                put(at + k * .5, marimba(hz(halves[k // 4][j] + 12), .4), .07)
        if part == 3 and bar % 2:
            for k, j in ((3, 1), (3.5, 2)):       # kleine Antwort auf die Melodie
                put(at + k, bell(hz(halves[1][j] + 24), .6, .3), .05)
    save("music", out, .65)


def parrot():
    """Papagei: helle, runde Rufe mit Triller; dazu Fluegelschlag, Gloeckchen und Seilknarren."""
    def call(f, s, trill=0., v=1.):
        t = t_(s)
        g = np.interp(t, np.linspace(0, s, len(f)), f) * (1 + trill * np.sin(2 * np.pi * 34 * t))
        ph = 2 * np.pi * np.cumsum(g) / SR
        x = np.sin(ph + .5 * np.sin(ph)) + .30 * np.sin(2 * ph) + .16 * np.sin(3 * ph)
        return v * x * np.sin(np.pi * np.clip(t / s, 0, 1)) ** .5
    save("chirp_happy_1", mix(.52, [(0, call((1500, 2300, 2050), .12)), (.17, call((1800, 2700, 2300), .13)), (.35, call((2000, 3000, 2500), .14, .03))]), .17)
    save("chirp_happy_2", mix(.60, [(0, call((1700, 2500, 1900), .16, .05)), (.22, call((2100, 1700, 2600), .30, .05))]), .17)
    save("chirp_happy_3", mix(.62, [(i * .11, call((1900 + i * 120, 2700 + i * 90, 2200), .09, 0, .7 + .1 * i)) for i in range(5)]), .16)
    save("chirp_sad", mix(.9, [(0, call((1900, 1700, 1350), .34)), (.42, call((1650, 1450, 1100), .40))]), .14)
    save("chirp_yawn", mix(1.0, [(0, call((1000, 1500, 1650, 1200, 900), .95) + .10 * noise(.95, 1200, 4000))]), .12)
    # Passt zu den Toenen im Clip chirp (.30, .56, .86, 1.36)
    save("chirp_song_1", mix(1.9, [(.30, call((1800, 2500, 2100), .18)), (.56, call((2100, 2900, 2400), .20)), (.86, call((2400, 2000, 2700), .40, .06)), (1.36, call((2300, 3100, 1900), .34, .03))]), .16)
    save("chirp_song_2", mix(1.9, [(.30, call((2300, 1800), .16)), (.56, call((2500, 2000), .18)), (.86, call((1700, 2600, 2300, 2800), .42, .05)), (1.36, call((2800, 2200, 2500), .36, .04))]), .16)
    # Passt zu talk (.35, .75, 1.15, 1.80, 2.10); die Pause vorn laesst der Clip selbst
    save("chirp_hello", mix(.95, [(0, call((950, 1250, 1150), .22)), (.40, call((1150, 1500, 1000), .42, .012))]), .19)
    save("chirp_whistle", mix(1.25, [(0, whistled(1400, 2300, .34)), (.42, whistled(1250, 1900, .20)), (.64, whistled(1900, 1050, .55))]), .17)
    save("flutter", mix(.40, [(i * .11, noise(.10, 250, 1700) * env(t_(.10), .025, .03) * v) for i, v in enumerate((1, .8, .55))]), .12)
    save("jingle", mix(1.2, [(at, bell(f, .8, 1.4) * v) for at, f, v in ((0, 2100, 1), (.10, 2350, .7), (.27, 2100, .8), (.41, 2600, .45), (.60, 2100, .4))]), .17)
    save("rattle", mix(.55, [(rng.uniform(0, .42), noise(.03, 900, 3800) * env(t_(.03), .001, .008) * rng.uniform(.4, 1)) for _ in range(12)]), .13)
    save("creak", mix(.7, [(0, band(np.sign(np.sin(2 * np.pi * np.cumsum(np.linspace(38, 62, int(.6 * SR))) / SR)) * np.sin(np.pi * t_(.6) / .6), 300, 1300))]), .05)
    save("spray", noise(.30, 2500, 9000) * env(t_(.30), .02, .08), .09)


def whistled(f0, f1, s):
    t = t_(s)
    f = f0 + (f1 - f0) * (.5 - .5 * np.cos(np.pi * t / s))
    ph = 2 * np.pi * np.cumsum(f) / SR
    return (np.sin(ph) + .06 * np.sin(2 * ph) + .02 * noise(s, 1500, 6000)) * np.sin(np.pi * t / s) ** .5


os.makedirs(OUT, exist_ok=True)
effects()
music_sleep()
music()
hamster()  # zuletzt, damit der Zufall fuer Musik und Fuchs gleich bleibt
goldfish()
parrot()
guinea_pig()
cat()
dog()
pony()
snake()
