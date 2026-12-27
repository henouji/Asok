#!/usr/bin/env python3
"""Makes every sound effect of the game from code: art/sfx/*.wav (mono, 16 bit, 44.1 kHz).

Run: python3 scripts/make_sfx.py            (needs numpy; the result is the same every time)
The look is a wooden toy castle, so the sounds are wood, stone, powder and small bells.
Each sound is a function below; its LEVEL is its peak, so that is where to balance the mix.
scenes/sfx.gd says when each one plays.
"""
import os
import sys
import wave

import numpy as np

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "art", "sfx")
rng = np.random.default_rng(1)

# ---------------------------------------------------------------- building blocks


def t_of(dur):
    return np.arange(int(dur * SR)) / SR


def noise(dur):
    return rng.uniform(-1, 1, int(dur * SR))


def band(x, lo, hi):
    """Keeps the frequencies between lo and hi, with soft edges."""
    n = len(x)
    f = np.fft.rfftfreq(n * 2, 1 / SR)
    keep = 1 / np.sqrt(1 + (f / hi) ** 6)
    if lo > 0:
        keep = keep / np.sqrt(1 + (lo / np.maximum(f, 1e-6)) ** 6)
    return np.fft.irfft(np.fft.rfft(x, n * 2) * keep)[:n]


def decay(n, tau, attack=0.002):
    t = np.arange(n) / SR
    return np.minimum(t / attack, 1.0) * np.exp(-t / tau)


def hump(n, peak=0.4):
    """Up and down again: a whoosh."""
    x = np.arange(n) / n
    return np.where(x < peak, x / peak, (1 - x) / (1 - peak)) ** 2


def sweep(f0, f1, dur, curve=1.0):
    """A sine that slides from f0 to f1."""
    x = np.linspace(0, 1, int(dur * SR)) ** curve
    return np.sin(2 * np.pi * np.cumsum(f0 * (f1 / f0) ** x) / SR)


def mix(*parts):
    """Adds sounds; each part is (start in seconds, gain, samples)."""
    n = max(int(at * SR) + len(s) for at, _, s in parts)
    out = np.zeros(n)
    for at, g, s in parts:
        i = int(at * SR)
        out[i:i + len(s)] += g * s
    return out


def bell(f, dur=0.6, tau=0.16):
    """A toy glockenspiel note."""
    t = t_of(dur)
    s = sum(g * np.sin(2 * np.pi * f * k * t) * np.exp(-t / (tau / d))
            for k, g, d in [(1, 1, 1), (2.76, 0.35, 2.2), (5.4, 0.15, 4)])
    return s * np.minimum(t / 0.002, 1)


def horn(f, dur):
    """A small brass horn."""
    t = t_of(dur)
    vib = 1 + 0.004 * np.sin(2 * np.pi * 5.5 * t) * np.minimum(t / 0.3, 1)
    ph = 2 * np.pi * np.cumsum(f * vib) / SR
    s = sum(np.sin(k * ph) / k ** 1.2 * np.exp(-0.05 / np.maximum(t, 1e-4) * k * 0.12) for k in range(1, 9))
    env = np.minimum(t / 0.03, 1) * np.minimum((dur - t) / 0.08, 1)
    return s * env


def knock(f, tau=0.03, dur=0.14):
    """A knock on wood."""
    t = t_of(dur)
    s = sum(g * np.sin(2 * np.pi * f * k * t) * np.exp(-t / (tau / k ** 0.5)) for k, g in [(1, 1), (2.4, 0.5), (4.1, 0.25)])
    return s * np.minimum(t / 0.001, 1) + 0.3 * band(noise(dur), 1000, 6000) * decay(len(t), 0.004, 0.0005)


def thud(f0, f1, dur, tau):
    return sweep(f0, f1, dur, 0.5) * decay(int(dur * SR), tau)


def clang(f, dur=0.4, tau=0.08):
    """Metal."""
    t = t_of(dur)
    s = sum(g * np.sin(2 * np.pi * f * k * t + k) * np.exp(-t / (tau / k ** 0.4))
            for k, g in [(1, 1), (1.51, 0.8), (2.33, 0.7), (3.18, 0.5), (4.6, 0.4), (6.2, 0.25)])
    return s * np.minimum(t / 0.001, 1)


def crackle(dur, rate):
    """Fire: random small snaps."""
    x = np.zeros(int(dur * SR))
    for at in rng.uniform(0, dur, int(dur * rate)):
        i = int(at * SR)
        s = noise(0.006) * decay(int(0.006 * SR), 0.0015, 0.0002) * rng.uniform(0.2, 1)
        x[i:i + len(s)] += s[:len(x) - i]
    return band(x, 900, 9000)


def rubble(dur, rate, lo, hi):
    """Bits of stone falling, fewer and fewer."""
    x = np.zeros(int(dur * SR))
    for at in dur * rng.uniform(0, 1, int(dur * rate)) ** 1.8:
        f = rng.uniform(lo, hi)
        s = knock(f, 0.012, 0.05) * rng.uniform(0.2, 1) * (1 - at / dur)
        i = int(at * SR)
        x[i:i + len(s)] += s[:len(x) - i]
    return x


def growl(f0, f1, dur, rough=28.0):
    """A monster's voice: a buzz with a rough edge, through a mouth-like band."""
    n = int(dur * SR)
    t = np.arange(n) / SR
    f = f0 * (f1 / f0) ** (t / dur) * (1 + 0.05 * np.sin(2 * np.pi * rough * t))
    ph = np.cumsum(f) / SR
    saw = 2 * (ph % 1) - 1
    s = saw * (0.6 + 0.4 * np.sin(2 * np.pi * rough * t)) + 0.25 * band(noise(dur), 200, 1500)
    return (band(s, 90, 900) + 0.5 * band(s, 1000, 1700)) * hump(n, 0.3) ** 0.5


# ---------------------------------------------------------------- the sounds
# name -> (LEVEL, maker). Names that end in _1, _2, _3 are takes of one sound; the game picks one.

def step(k):
    f = [150, 170, 135][k]
    return mix((0, 1, thud(f, f * 0.6, 0.1, 0.022)), (0, 0.55, band(noise(0.08), 700, 3500) * decay(int(0.08 * SR), 0.012, 0.001)),
               (0.012, 0.12, clang(2300 + 200 * k, 0.05, 0.01)))


def die_hit(hard, pitch, stone):
    """One corner of a big wooden die on the ground. A soft hit is duller, not only quieter; no two are alike."""
    d = 0.11
    t = t_of(d)
    f = pitch * rng.uniform(0.82, 1.22)      # another corner or face each time
    s = sum(g * hard ** (0.5 * k) * np.sin(2 * np.pi * f * r * t + rng.uniform(0, 6)) * np.exp(-t / tau)
            for k, (r, g, tau) in enumerate([(1, 1, 0.020), (1.83, 0.7, 0.012), (2.91, 0.55, 0.008), (4.6, 0.35, 0.005)]))
    s = s * np.minimum(t / 0.0006, 1)
    snap = band(noise(d), 1800, 3500 + 7000 * hard) * decay(len(t), 0.0025, 0.0003)
    ground = thud(210 if stone else 165, 85, d, 0.022 if stone else 0.032)
    return hard * (0.8 * s + (0.7 if stone else 0.35) * hard * snap + 0.9 * hard * ground)


# How each roll goes: (seconds, how hard) for every hit, then when the die rocks to rest and how many times.
# The first hard hit is near 0.23 s, where the die in board3d.gd first touches the ground, and all is still by 0.85 s.
ROLLS = [
    # pitch, stone, hits, (rocks from, times, first gap)
    (620, True, [(0.21, 1), (0.40, .6), (0.53, .38), (0.61, .22)], None),                             # clean bounces
    (540, False, [(0.19, .9), (0.25, .5), (0.44, .75), (0.50, .35)], (0.60, 5, 0.052)),               # tumbles, then rocks
    (700, True, [(0.23, 1), (0.29, .35), (0.35, .5), (0.42, .3), (0.47, .4), (0.55, .22)], None),     # skitters
    (500, False, [(0.24, 1), (0.52, .7), (0.68, .3), (0.75, .16)], None),                             # one high bounce
    (650, True, [(0.17, .55), (0.24, .95), (0.38, .45)], (0.47, 8, 0.062)),                           # lands on an edge and spins down
    (580, True, [(0.20, .8), (0.33, .85), (0.39, .3), (0.57, .5), (0.63, .25), (0.71, .14)], None),   # uneven
]


def dice(k):
    pitch, stone, hits, rock = ROLLS[k]
    parts = [(at + rng.uniform(-0.006, 0.006), 1, die_hit(hard, pitch, stone)) for at, hard in hits]
    if rock:
        at, times, gap = rock
        for n in range(times):
            parts.append((at, 1, die_hit(0.34 * 0.84 ** n, pitch * 1.12, stone)))
            at += gap
            gap *= 0.80
    # the die turning in the air and brushing the ground, very quiet
    parts.append((0.03, 0.10, band(noise(0.17), 500, 2200) * hump(int(0.17 * SR), 0.7)))
    parts.append((0.30, 0.05, band(noise(0.35), 700, 3000) * hump(int(0.35 * SR), 0.3)))
    return mix(*parts)


def cannon(big):
    d = 0.9 if big else 0.4
    n = int(d * SR)
    s = mix((0, 1.0, thud(150 if big else 190, 38 if big else 60, d, 0.16 if big else 0.07)),
            (0, 0.9, band(noise(d), 60, 1400) * decay(n, 0.11 if big else 0.045, 0.001)),
            (0, 0.5, band(noise(d), 1500, 7000) * decay(n, 0.02, 0.0005)))
    if big:
        s = mix((0, 1, s), (0.05, 0.5, band(noise(0.85), 40, 400) * decay(int(0.85 * SR), 0.22, 0.03)))
    return np.tanh(s * 1.8)


def impact(big):
    d = 0.5 if big else 0.22
    s = mix((0, 1, thud(210, 55, d, 0.09 if big else 0.05)),
            (0, 0.7, band(noise(d), 300, 3000) * decay(int(d * SR), 0.03 if big else 0.018, 0.0008)))
    if big:
        s = mix((0, 1, s), (0.04, 0.45, rubble(0.45, 40, 350, 1100)))
    return np.tanh(s * 1.5)


def arrow():
    n = int(0.16 * SR)
    return mix((0, 0.6, knock(420, 0.02, 0.08)), (0.01, 0.8, band(noise(0.16), 1800, 6000) * hump(n, 0.3)), (0.13, 0.9, knock(300, 0.02, 0.09)))


def ballista():
    t = t_of(0.4)
    string = np.sin(2 * np.pi * 95 * t + 3 * np.sin(2 * np.pi * 190 * t) * np.exp(-t / 0.05)) * np.exp(-t / 0.09)
    return mix((0, 1, string), (0, 0.7, knock(260, 0.03)), (0.03, 0.5, band(noise(0.3), 900, 4000) * hump(int(0.3 * SR), 0.2)))


def magic():
    s = [(0.035 * k, 0.6, bell(f, 0.4, 0.09)) for k, f in enumerate([880, 1175, 1480, 1976])]
    return mix(*s, (0, 0.5, sweep(500, 1700, 0.3) * hump(int(0.3 * SR), 0.7)))


def freeze():
    s = [(0.03 * k, 0.5, bell(f, 0.45, 0.1)) for k, f in enumerate([2637, 2093, 1760, 1397])]
    return mix(*s, (0.05, 0.5, crackle(0.35, 60)))


def thunder():
    return mix((0, 0.9, crackle(0.12, 200)), (0.02, 1.0, thud(130, 38, 0.6, 0.18)), (0.05, 0.6, rubble(0.55, 40, 80, 700)))


def oil():
    parts = [(0, 0.8, band(noise(0.5), 300, 2500) * hump(int(0.5 * SR), 0.35))]
    for at in [0.05, 0.13, 0.19, 0.27, 0.33]:
        f = rng.uniform(220, 420)
        parts.append((at, 0.6, sweep(f, f * 2.0, 0.07) * hump(int(0.07 * SR), 0.3)))
    return mix(*parts)


def fire():
    n = int(0.6 * SR)
    return mix((0, 1, band(noise(0.6), 120, 1300) * hump(n, 0.25)), (0, 0.9, crackle(0.6, 45)))


def dragon():
    return mix((0, 1, growl(170, 80, 0.85, 34)), (0.12, 0.9, band(noise(0.8), 200, 2200) * hump(int(0.8 * SR), 0.35)), (0.15, 0.6, crackle(0.7, 50)))


def shield():
    return mix((0, 0.8, knock(330, 0.035)), (0.0, 0.45, clang(620, 0.3, 0.05)))


def blocked():
    return mix((0, 1, clang(840, 0.4, 0.09)), (0, 0.8, thud(200, 110, 0.12, 0.03)))


def hurt(big):
    d = 0.4 if big else 0.22
    return np.tanh(1.4 * mix((0, 1, thud(260, 70, d, 0.08 if big else 0.045)), (0, 0.45, clang(430, 0.25, 0.04)),
                             (0, 0.5, band(noise(d), 300, 2200) * decay(int(d * SR), 0.03)),
                             (0.03, 0.5 if big else 0.3, growl(210, 130, 0.22, 20))))


def heal():
    return mix(*[(0.07 * k, 0.7, bell(f, 0.6, 0.14)) for k, f in enumerate([659, 784, 1047])])


def keg():
    return mix((0, 1, knock(230, 0.045, 0.2)), (0.055, 0.5, knock(270, 0.03)), (0, 0.5, thud(130, 80, 0.12, 0.04)))


def fizzle():
    n = int(0.35 * SR)
    return mix((0, 1, band(noise(0.35), 2500, 9000) * decay(n, 0.09, 0.01)), (0, 0.35, sweep(600, 180, 0.25) * decay(int(0.25 * SR), 0.08)))


def fuse():
    """Kegs rolling into a cannon with the fuse lit."""
    n = int(0.42 * SR)
    roll = band(noise(0.42), 80, 500) * (0.6 + 0.4 * np.sin(2 * np.pi * 21 * np.arange(n) / SR))
    return mix((0, 0.9, roll * hump(n, 0.5)), (0, 0.45, band(noise(0.42), 3000, 9000) * np.linspace(0.3, 1, n) * hump(n, 0.8)))


def token():
    return mix((0, 0.8, bell(1319, 0.3, 0.06)), (0.07, 1, bell(1760, 0.5, 0.12)))


def tune(notes, voice=bell, **kw):
    return mix(*[(at, 0.7, voice(f, **kw)) for at, f in notes])


def level_up():
    return mix((0, 1, tune([(0, 523), (0.08, 659), (0.16, 784), (0.24, 1047)], dur=0.7, tau=0.17)), (0.24, 0.25, horn(523, 0.35)))


def set_bonus():
    return tune([(0, 784), (0.0, 988), (0.1, 1175), (0.1, 1568)], dur=0.5, tau=0.12)


def banner():
    return mix((0, 0.8, horn(392, 0.14)), (0.13, 1, horn(587, 0.32)))


def card():
    n = int(0.16 * SR)
    return mix((0, 1, band(noise(0.16), 1200, 5500) * hump(n, 0.55)), (0.13, 0.5, knock(700, 0.01, 0.05)))


def click():
    return mix((0, 1, knock(620, 0.014, 0.06)), (0.0, 0.4, thud(240, 180, 0.05, 0.015)))


def undo():
    return mix((0, 0.8, knock(520, 0.02, 0.07)), (0.07, 0.8, knock(390, 0.025, 0.09)))


def place():
    return mix((0, 1, thud(170, 70, 0.22, 0.05)), (0, 0.8, knock(300, 0.03)), (0.05, 0.4, rubble(0.25, 30, 500, 1300)), (0.09, 0.4, bell(1047, 0.45, 0.11)))


def hammer():
    return mix((0, 1, clang(980, 0.35, 0.07)), (0.17, 0.8, clang(1100, 0.4, 0.08)), (0, 0.5, knock(260)))


def lock():
    return mix((0, 0.7, clang(520, 0.2, 0.03)), (0.09, 1, clang(400, 0.25, 0.045)), (0.09, 0.6, knock(210)))


def unlock():
    return mix((0, 0.7, clang(700, 0.15, 0.025)), (0.07, 0.9, clang(1050, 0.25, 0.04)))


def spikes():
    n = int(0.12 * SR)
    return mix((0, 0.7, band(noise(0.12), 2500, 8000) * hump(n, 0.7)), (0.06, 1, clang(1500, 0.22, 0.03)), (0.06, 0.5, knock(350)))


def wall_stop():
    return mix((0, 1, thud(160, 50, 0.3, 0.07)), (0, 0.6, knock(200, 0.04)), (0.03, 0.4, rubble(0.3, 30, 300, 900)))


def trap_break():
    return mix((0, 0.8, thud(180, 60, 0.25, 0.05)), (0, 0.8, band(noise(0.2), 400, 3500) * decay(int(0.2 * SR), 0.03)), (0.02, 1, rubble(0.5, 55, 300, 1300)))


def trap_build():
    return mix((0, 0.7, thud(140, 60, 0.2, 0.05)), (0, 0.9, knock(280)), (0.11, 0.9, knock(330)), (0.22, 1, knock(250, 0.05)), (0.05, 0.3, rubble(0.3, 25, 400, 900)))


def bolt():
    """The Shover jamming or a gun coming free."""
    return mix(*[(0.05 * k, 0.8, clang(600 + 60 * k, 0.12, 0.02)) for k in range(4)], (0.2, 1, knock(200, 0.04)))


def goo():
    parts = []
    for k, at in enumerate([0, 0.08, 0.15, 0.24]):
        f = [180, 240, 150, 210][k]
        parts.append((at, 0.8, sweep(f * 2, f, 0.1) * hump(int(0.1 * SR), 0.3)))
        parts.append((at, 0.35, band(noise(0.09), 400, 1600) * hump(int(0.09 * SR), 0.4)))
    return mix(*parts)


def curse():
    t = t_of(0.6)
    s = sum(np.sin(2 * np.pi * f * t * (1 - 0.12 * t)) for f in [233, 247, 349])
    return s * hump(len(t), 0.25) + 0.5 * band(noise(0.6), 200, 900) * hump(len(t), 0.4)


def shove():
    n = int(0.3 * SR)
    return mix((0, 0.8, band(noise(0.3), 200, 1500) * hump(n, 0.4)), (0.1, 1, thud(180, 70, 0.2, 0.05)))


def slide():
    n = int(0.17 * SR)
    return band(noise(0.17), 500, 2600) * hump(n, 0.3)


def poof():
    return mix((0, 0.9, band(noise(0.35), 300, 3000) * hump(int(0.35 * SR), 0.15)), (0.02, 0.6, sweep(350, 1300, 0.28) * hump(int(0.28 * SR), 0.5)))


def stagger():
    return mix((0, 1, thud(200, 60, 0.35, 0.08)), (0.02, 0.8, growl(260, 120, 0.4, 24)), (0.1, 0.35, bell(1200, 0.4, 0.1)), (0.2, 0.3, bell(1000, 0.4, 0.1)))


def enemy_fall():
    return np.tanh(1.3 * mix((0, 1, thud(180, 35, 0.9, 0.2)), (0, 0.8, growl(230, 60, 0.7, 26)),
                             (0.03, 0.7, band(noise(0.5), 100, 2000) * decay(int(0.5 * SR), 0.1)), (0.08, 1, rubble(1.0, 60, 220, 1100))))


def win():
    m = tune([(0, 392), (0.14, 523), (0.28, 659)], horn, dur=0.16)
    end = mix(*[(0, 0.5, horn(f, 0.75)) for f in [523, 659, 784]])
    return mix((0, 0.6, m), (0.42, 0.7, end), (0.42, 0.5, tune([(0, 1047), (0.09, 1319), (0.18, 1568)], dur=0.8, tau=0.22)))


def victory():
    m = tune([(0, 392), (0.15, 392), (0.3, 392), (0.45, 523), (0.9, 466), (1.2, 523)], horn, dur=0.2)
    hold = mix(*[(0, 0.5, horn(f, 1.5)) for f in [523, 659, 784, 1047]])
    return mix((0, 0.6, m), (0.45, 0.45, horn(330, 0.4)), (1.4, 0.7, hold),
               (1.4, 0.45, tune([(0.1 * k, f) for k, f in enumerate([1047, 1319, 1568, 2093, 1568, 2093])], dur=0.9, tau=0.25)))


def defeat():
    m = [(0, 0.6, horn(392, 0.3)), (0.32, 0.6, horn(349, 0.3)), (0.64, 0.6, horn(311, 0.3))]
    return mix(*m, (0.96, 0.6, horn(262, 1.0)), (0.96, 0.45, horn(156, 1.0)), (0.96, 0.6, thud(90, 45, 0.8, 0.2)))


def knight_fall():
    return mix((0.0, 0.7, growl(200, 90, 0.4, 18)), (0.28, 1, clang(380, 0.4, 0.07)), (0.28, 1, thud(150, 50, 0.3, 0.08)), (0.47, 0.5, clang(520, 0.3, 0.05)), (0.6, 0.3, clang(610, 0.2, 0.04)))


def rest():
    return mix((0, 0.8, crackle(1.5, 26) * np.linspace(1, 0.2, int(1.5 * SR))), (0.1, 0.5, tune([(0, 523), (0.22, 659), (0.44, 784), (0.7, 1047)], dur=0.8, tau=0.24)))


SOUNDS = {
    "click": (0.30, click), "undo": (0.32, undo), "card": (0.32, card), "place": (0.55, place),
    **{"dice_%d" % (k + 1): (0.55, lambda k=k: dice(k)) for k in range(len(ROLLS))},
    "step_1": (0.28, lambda: step(0)), "step_2": (0.28, lambda: step(1)), "step_3": (0.28, lambda: step(2)),
    "slide": (0.30, slide), "poof": (0.45, poof),
    "cannon": (0.62, lambda: cannon(False)), "cannon_big": (0.90, lambda: cannon(True)),
    "impact": (0.45, lambda: impact(False)), "impact_big": (0.75, lambda: impact(True)),
    "arrow": (0.45, arrow), "ballista": (0.65, ballista), "magic": (0.42, magic), "oil": (0.50, oil),
    "freeze": (0.40, freeze), "thunder": (0.70, thunder),
    "fire": (0.55, fire), "dragon": (0.80, dragon), "fuse": (0.40, fuse),
    "shield": (0.45, shield), "blocked": (0.50, blocked), "hurt": (0.55, lambda: hurt(False)), "hurt_big": (0.75, lambda: hurt(True)),
    "heal": (0.38, heal), "keg": (0.50, keg), "fizzle": (0.28, fizzle), "token": (0.36, token),
    "level_up": (0.50, level_up), "set": (0.36, set_bonus), "banner": (0.30, banner), "hammer": (0.45, hammer),
    "lock": (0.45, lock), "unlock": (0.38, unlock), "bolt": (0.42, bolt),
    "spikes": (0.45, spikes), "wall_stop": (0.65, wall_stop), "trap_break": (0.55, trap_break), "trap_build": (0.50, trap_build),
    "goo": (0.36, goo), "curse": (0.40, curse), "shove": (0.60, shove),
    "growl_1": (0.42, lambda: growl(150, 100, 0.32)), "growl_2": (0.42, lambda: growl(130, 95, 0.36, 24)),
    "windup": (0.52, lambda: growl(85, 150, 0.6, 20)), "stagger": (0.60, stagger),
    "enemy_fall": (0.85, enemy_fall), "knight_fall": (0.70, knight_fall),
    "win": (0.55, win), "victory": (0.60, victory), "defeat": (0.60, defeat), "rest": (0.42, rest),
}


def write(name, level, s):
    s = band(s, 30, 15000)
    n = min(int(0.01 * SR), len(s))
    s[-n:] *= np.linspace(1, 0, n)          # no click at the end
    loud = np.nonzero(np.abs(s) > np.abs(s).max() * 0.002)[0]
    s = s[:loud[-1] + 1]                    # no silence at the end
    s = s / np.abs(s).max() * level
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((s * 32767).astype("<i2").tobytes())
    return len(s) / SR, 20 * np.log10(np.sqrt(np.mean(s ** 2)))


def main():
    global rng
    os.makedirs(OUT, exist_ok=True)
    for name, (level, make) in SOUNDS.items():
        rng = np.random.default_rng(sum(ord(c) * (k + 1) for k, c in enumerate(name)))   # one sound's change leaves the rest alone
        dur, rms = write(name, level, make())
        if "-v" in sys.argv:
            print("%-12s %.2f s  %6.1f dB" % (name, dur, rms))


if __name__ == "__main__":
    main()
