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


def music():
    """Ruhige Spieluhr mit weichem Teppich, 16 Takte, nahtlos wiederholbar."""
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
    save("music", out, .5)


os.makedirs(OUT, exist_ok=True)
effects()
music()
