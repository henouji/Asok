#!/usr/bin/env python3
"""Makes every sound effect of the game from recordings: art/sfx/*.wav (mono, 16 bit, 44.1 kHz).

Run: python3 scripts/make_sfx.py [name...]      (needs numpy, ffmpeg, and for the tunes what make_music.py needs)
The recordings are in scripts/sfx_sources/, all CC0 (see SOURCES.md there): dice, wood, stone, metal, fire, animals.
The tunes are played by the same orchestra as the music. Each sound is a function below that cuts, layers and filters
recordings; its LOUD is how loud its loudest moment is to the ear, so that is where to balance the mix.
scenes/sfx.gd says when each one plays.
"""
import os
import subprocess
import sys
import wave
from functools import lru_cache

import numpy as np

import make_music
from make_music import SR, Score

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "art", "sfx")
FROM = os.path.join(HERE, "sfx_sources")

# ---------------------------------------------------------------- building blocks


def band(x, lo, hi):
    """Keeps the frequencies between lo and hi, with soft edges."""
    n = len(x)
    f = np.fft.rfftfreq(n * 2, 1 / SR)
    keep = 1 / np.sqrt(1 + (f / hi) ** 6)
    if lo > 0:
        keep = keep / np.sqrt(1 + (lo / np.maximum(f, 1e-6)) ** 6)
    return np.fft.irfft(np.fft.rfft(x, n * 2) * keep)[:n]


@lru_cache(None)
def recording(name):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", os.path.join(FROM, name + ".mp3"), "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"],
                         capture_output=True, check=True).stdout
    x = np.frombuffer(raw, "<f4").astype(float)
    loud = np.nonzero(np.abs(x) > 0.04 * np.abs(x).max())[0]
    return x[max(0, loud[0] - 40):loud[-1] + 1]      # from its first sound on


def rec(name, start=0.0, dur=None, pitch=1.0, lo=0, hi=20000, out=None, fade_in=0.0):
    """A piece of a recording at peak 1. pitch 0.5 is an octave down and twice as long; dur is counted after that.
    out: seconds to fade at the end (a fifth of the piece by itself)."""
    x = recording(name)[int(start * SR):]
    if pitch != 1.0:
        x = np.interp(np.arange(0, len(x) - 1, pitch), np.arange(len(x)), x)
    if dur:
        x = x[:int(dur * SR)]
    x = band(x, lo, hi) if lo or hi < 20000 else x.copy()
    n = min(len(x), int((out if out is not None else len(x) / SR / 5) * SR))
    if n:
        x[-n:] *= np.cos(np.linspace(0, np.pi / 2, n)) ** 2
    n = int(fade_in * SR)
    if n:
        x[:n] *= np.linspace(0, 1, n)
    return x / np.abs(x).max()


def mix(*parts):
    """Adds sounds; each part is (start in seconds, gain, samples)."""
    out = np.zeros(max(int(at * SR) + len(s) for at, _, s in parts))
    for at, g, s in parts:
        i = int(at * SR)
        out[i:i + len(s)] += g * s
    return out


def warm(x, drive):
    """Presses a sound together, for weight."""
    x = x / np.abs(x).max()
    return np.tanh(x * drive) / np.tanh(drive)


def played(seconds, *parts, hall=1.4):
    """A phrase by the orchestra of make_music.py. Each part: (instrument, [(second, midi note, length, loudness)])."""
    s = Score(60, 1, int(np.ceil(seconds)) + 1, 7, hall)     # a beat is a second here
    for who, notes in parts:
        for at, m, length, vel in notes:
            s.add(who, at + make_music.EARLY.get(who, 0.0) + 0.02, m, length, vel)
    x = s.mixed().mean(axis=0)[:int(seconds * SR)]
    n = int(0.35 * seconds * SR)
    x[-n:] *= np.cos(np.linspace(0, np.pi / 2, n)) ** 2
    return x / np.abs(x).max()


# ---------------------------------------------------------------- the sounds
# Names that end in _1, _2, _3 are takes of one sound; the game picks one.


def step(k):
    """A boot on stone, with a bit of the armour."""
    return mix((0, 1, rec("footstep_concrete_00%d" % [0, 1, 3][k])), (0.01, 0.10, rec("chain-4", 0.03 * k, 0.09, lo=2000, hi=9000)))


def dice(k):
    """A real die thrown on a table, slowed down a little because this one is as big as a barrel. It touches the ground
    at 0.21 s, where the one in board3d.gd does, and lies still by 0.85 s."""
    throws = [("die-throw-1", 1.0), ("die-throw-2", 0.95), ("die-throw-3", 1.05), ("die-throw-4", 0.85), ("dice-throw-1", 0.95), ("dice-throw-3", 0.95)]
    name, pitch = throws[k]
    parts = [(0.21, 1, rec(name, pitch=pitch, dur=0.62)), (0.21, 0.35, rec("impactWood_medium_00%d" % (k % 3), dur=0.12))]
    if name in ("die-throw-1", "die-throw-4"):      # these two stop dead, so they get a bounce or two from the others
        again = [("die-throw-4", 1.05), ("die-throw-1", 0.95)][k == 3]
        parts += [(0.47 - 0.04 * (k == 3), 0.55, rec(again[0], pitch=again[1], dur=0.15)), (0.61, 0.28, rec("die-throw-3", pitch=1.1, dur=0.12))]
    return mix(*parts)


def cannon(big):
    """A real shot, darker, with the thump of the gun on the wall and the shot rolling away."""
    if not big:
        return warm(mix((0, 1, rec("gunshot-1", dur=0.4, pitch=0.8, hi=2600)), (0, 0.9, rec("impactSoft_heavy_001", dur=0.3))), 1.6)
    return warm(mix((0, 1, rec("gunshot-1", dur=0.9, pitch=0.6, hi=2200)), (0, 1.0, rec("impactSoft_heavy_003", dur=0.6, pitch=0.8)),
                    (0.03, 0.5, rec("thunder-1", 0.70, 0.95, lo=40, hi=900, out=0.6))), 2.0)


def impact(big):
    """A cannon ball hits."""
    if not big:
        return mix((0, 1, rec("impactPunch_heavy_002", dur=0.2)), (0, 0.6, rec("impactMining_001", dur=0.22, pitch=1.2)))
    return warm(mix((0, 1, rec("impactPunch_heavy_000", dur=0.45, pitch=0.85)), (0, 0.8, rec("ground_slam-1", dur=0.4)),
                    (0.03, 0.6, rec("impactMining_000", dur=0.5))), 1.5)


def arrow():
    """The bow, then the arrow in its mark."""
    return mix((0, 0.5, rec("whoosh-5", pitch=1.3)), (0.01, 0.35, rec("whip-1", dur=0.12, lo=1000, hi=7000)), (0.12, 1, rec("wood_chop-5", pitch=1.1, dur=0.12)))


def ballista():
    """The big bow: rope, frame and the bolt leaving."""
    return mix((0, 1, rec("impactPlank_medium_004", dur=0.38, pitch=0.9)), (0, 0.6, rec("lever-1", pitch=0.7, dur=0.2)), (0.02, 0.5, rec("whoosh-4", 0.05, 0.3, hi=6000)))


def magic():
    """The wizard: a run on the harp in a gust of air."""
    run = [(0.035 * k, m, 0.4, 0.8) for k, m in enumerate([69, 74, 78, 81, 86])]
    return mix((0, 1, played(0.55, ("harp", run), ("glockenspiel", run[3:]))), (0, 0.35, rec("whoosh-4", 0.03, 0.4, hi=7000, fade_in=0.05)))


def freeze():
    """Ice that closes."""
    return mix((0, 1, rec("ice-3", 0.24, 0.5, pitch=1.1)), (0.02, 0.5, rec("impactGlass_light_001", dur=0.25)), (0.10, 0.35, rec("impactGlass_light_003", dur=0.25, pitch=1.2)))


def thunder():
    return warm(mix((0, 0.5, rec("electric-1", 3.0, 0.16, lo=800, hi=9000)), (0.02, 1, rec("thunder-1", 0.60, 0.62, pitch=1.15))), 1.8)


def oil():
    """A cauldron tipped over."""
    return mix((0, 1, rec("pour-2", 0.95, 0.5, pitch=0.9, hi=5000)), (0.06, 0.7, rec("bubbles-2", dur=0.4)))


def fire():
    return mix((0, 0.9, rec("whoosh-3", 1.05, 0.55, hi=3000, fade_in=0.05)), (0, 1, rec("campfire-2", 1.0, 0.6, lo=80, pitch=1.2)))


def dragon():
    return warm(mix((0, 1, rec("roar-4", dur=0.85, pitch=0.9)), (0.12, 0.6, rec("whoosh-3", 1.05, 0.72, hi=3500, fade_in=0.1)), (0.15, 0.5, rec("campfire-2", 0.5, 0.7))), 1.4)


def shield():
    """A shield raised."""
    return mix((0, 1, rec("impactPlate_medium_001", dur=0.26)), (0, 0.45, rec("impactWood_medium_002", dur=0.2)))


def blocked():
    """A blow on the shield."""
    return mix((0, 1, rec("impactPlate_heavy_000", dur=0.38)), (0, 0.8, rec("impactMetal_heavy_001", dur=0.3)), (0, 0.6, rec("impactWood_heavy_001", dur=0.2)))


def hurt(big):
    if not big:
        return mix((0, 1, rec("impactPunch_medium_001", dur=0.22)), (0, 0.4, rec("impactMetal_medium_002", dur=0.18)))
    return warm(mix((0, 1, rec("impactPunch_heavy_003", dur=0.38)), (0, 0.6, rec("impactPlate_heavy_002", dur=0.35)), (0.02, 0.35, rec("chain-3", 0.12, 0.25, hi=8000))), 1.4)


def heal():
    return played(0.8, ("harp", [(0, 67, 0.6, 0.6), (0.08, 71, 0.6, 0.65), (0.16, 74, 0.6, 0.7), (0.24, 79, 0.6, 0.8)]), ("flute", [(0.16, 79, 0.35, 0.5)]))


def keg():
    """A keg set down."""
    return mix((0, 1, rec("impactWood_heavy_003", dur=0.2)), (0.055, 0.4, rec("impactPlank_medium_002", dur=0.14, pitch=1.2)))


def fizzle():
    """A wet fuse."""
    return rec("hiss-1", dur=0.36, lo=700, hi=8000, out=0.28)


def fuse():
    """Kegs rolled up to a cannon and the fuse lit."""
    return mix((0, 1, rec("doorOpen_1", dur=0.35, hi=1500)), (0.04, 0.8, rec("matchstick-5", dur=0.38, lo=600)))


def token():
    return mix((0, 1, rec("handleCoins2", 0.02, 0.3)), (0.05, 0.5, rec("chips-collide-1")))


def level_up():
    up = [67, 71, 74, 79]
    return played(1.05, ("harp", [(0.07 * k, m, 0.7, 0.8) for k, m in enumerate(up)]), ("horns", [(0.26, 67, 0.4, 0.75), (0.26, 74, 0.4, 0.75)]),
                  ("glockenspiel", [(0.26, 91, 0.6, 0.6)]))


def set_bonus():
    """Three of a kind."""
    return played(0.65, ("harp", [(0, 74, 0.5, 0.8), (0, 79, 0.5, 0.8), (0.1, 83, 0.5, 0.85), (0.1, 86, 0.5, 0.85)]), ("glockenspiel", [(0.1, 86, 0.4, 0.5)]))


def banner():
    """The banner's horn call, and its cloth."""
    return mix((0, 1, played(0.6, ("horns", [(0, 62, 0.12, 0.85), (0.13, 69, 0.32, 0.95)]))), (0, 0.3, rec("cloth4", dur=0.35)))


def card():
    return rec("card-shove-1", dur=0.2, pitch=1.3)


def click():
    """Wood on wood."""
    return rec("impactWood_light_002", dur=0.08, pitch=1.3)


def undo():
    return mix((0, 0.8, rec("card-place-2", 0.10, 0.15)), (0.05, 0.7, rec("impactWood_light_002", dur=0.09)))


def place():
    """A block set on the wall."""
    return mix((0, 1, rec("impactMining_003", dur=0.45)), (0, 0.8, rec("impactWood_heavy_000", dur=0.25)), (0.07, 0.35, rec("footstep_concrete_001", dur=0.1, pitch=0.8)))


def hammer():
    """Two blows on metal."""
    return mix((0, 0.9, rec("hammer-5", dur=0.22)), (0.17, 1, rec("hammer-3", dur=0.19)), (0, 0.5, rec("clang-2", dur=0.4, lo=300)), (0.17, 0.5, rec("clang-2", dur=0.4, pitch=1.06, lo=300)))


def lock():
    return mix((0, 0.7, rec("chain-2", 0.08, 0.2, hi=7000)), (0.09, 1, rec("doorClose_4", 0.02, 0.25)), (0.09, 0.4, rec("metalLatch", dur=0.2)))


def unlock():
    return mix((0, 0.8, rec("unlock-4", 0.08, 0.18)), (0.07, 1, rec("metalLatch", dur=0.22)))


def spikes():
    return mix((0, 0.8, rec("drawKnife2", 0.04, 0.2)), (0.06, 1, rec("impactMetal_heavy_003", dur=0.18)))


def wall_stop():
    return warm(mix((0, 1, rec("ground_slam-4", dur=0.3)), (0, 0.8, rec("impactSoft_heavy_000", dur=0.3)), (0.02, 0.5, rec("impactMining_002", dur=0.3))), 1.4)


def trap_break():
    """Wood splits and stones fall."""
    return mix((0, 1, rec("wood_chop-3", dur=0.24)), (0, 0.8, rec("ground_slam-2", dur=0.4)), (0.05, 0.7, rec("impactMining_004", dur=0.45, pitch=1.2)), (0.02, 0.4, rec("twig_snap-1", 0.05, 0.25, hi=8000)))


def trap_build():
    """Three knocks with a mallet."""
    return mix(*[(0.11 * k, g, rec("impactPlank_medium_00%d" % n, dur=0.16)) for k, (g, n) in enumerate([(0.8, 0), (0.85, 1), (1, 3)])],
               (0, 0.3, rec("creak3", dur=0.3)))


def bolt():
    """The Shover jamming or a gun coming free."""
    return mix((0, 0.8, rec("chain-3", 0.05, 0.28, hi=8000)), (0.18, 1, rec("impactMetal_medium_003", dur=0.15)), (0.18, 0.6, rec("impactWood_heavy_004", dur=0.15)))


def goo():
    return mix((0, 1, rec("squish-1", dur=0.3, pitch=0.8, hi=5000)), (0.06, 0.8, rec("bubbles-5", dur=0.28)))


def curse():
    """The Hexer."""
    gong = rec("clang-3", dur=0.4, pitch=0.8)[::-1]                    # backwards: it swells and stops
    return mix((0, 0.8, gong), (0.05, 1, rec("zombie-2", 0.1, 0.52, pitch=0.8, fade_in=0.08)))


def shove():
    return mix((0, 0.7, rec("whoosh-3", 1.15, 0.2, hi=2500, fade_in=0.03)), (0.09, 1, rec("impactPunch_heavy_001", dur=0.21)))


def slide():
    return rec("cloth4", dur=0.18, pitch=1.2)


def poof():
    return mix((0, 1, rec("wing_flap-2", 0.03, 0.33)), (0, 0.7, rec("impactSoft_medium_001", dur=0.25)))


def growl(k):
    return rec(["zombie-5", "zombie-3"][k], 0.04, 0.38, pitch=[0.95, 0.85][k], hi=5000, out=0.12)


def windup():
    """It breathes in for a big one."""
    return rec("roar-5", dur=0.62, pitch=0.95, out=0.15)


def stagger():
    return mix((0, 1, rec("impactPunch_heavy_004", dur=0.35)), (0.03, 0.8, rec("pig-3", 0.12, 0.45, pitch=0.6, hi=4000)))


def enemy_fall():
    return warm(mix((0, 1, rec("roar-1", dur=0.95, pitch=0.85)), (0.05, 0.9, rec("impactSoft_heavy_002", dur=0.6, pitch=0.8)), (0.08, 0.9, rec("impactMining_000", dur=0.95, pitch=0.8)),
                    (0.30, 0.5, rec("impactMining_002", dur=0.7)), (0.45, 0.3, rec("impactMining_003", dur=0.6, pitch=1.2))), 1.5)


def win():
    up = [(0, 67, 0.12, 0.8), (0.14, 67, 0.12, 0.8), (0.28, 71, 0.13, 0.85)]
    return played(1.7, ("horns", up + [(0.42, 74, 0.7, 0.95), (0.42, 67, 0.7, 0.9)]), ("trumpet", up + [(0.42, 74, 0.7, 0.9)]),
                  ("timpani", [(0.42, 43, 0.8, 0.9)]), ("cymbal", [(0.42, 57, 0.8, 0.7)]))


def victory():
    call = [(0, 67, 0.12, 0.8), (0.15, 67, 0.12, 0.8), (0.3, 67, 0.12, 0.85), (0.45, 74, 0.42, 0.95), (0.9, 72, 0.28, 0.9), (1.2, 71, 0.18, 0.9)]
    end = [(1.4, m, 1.3, 0.95) for m in (67, 71, 74)]
    roll = [(1.0 + 0.06 * k, 43, 0.1, 0.35 + 0.08 * k) for k in range(7)]
    return played(3.4, ("horns", call + end), ("trumpet", call + [(1.4, 79, 1.3, 0.95)]), ("trombones", [(1.4, 43, 1.3, 0.85), (1.4, 55, 1.3, 0.85)]),
                  ("timpani", roll + [(1.42, 43, 1.0, 1.0)]), ("cymbal", [(1.4, 57, 1.5, 0.9)]), ("snare", [(0.075 * k, 38, 0.05, 0.5) for k in range(6)]), hall=2.2)


def defeat():
    line = [(0, 67, 0.3, 0.75), (0.32, 65, 0.3, 0.72), (0.64, 63, 0.3, 0.7), (0.96, 60, 1.1, 0.75)]
    return played(2.6, ("horns", line), ("trombones", [(0.96, 48, 1.1, 0.7), (0.96, 51, 1.1, 0.6)]), ("low", [(0.96, 36, 1.2, 0.7)]),
                  ("timpani", [(0.96, 48, 0.8, 0.8), (1.5, 48, 0.8, 0.5)]), hall=2.2)


def knight_fall():
    """The knight drops, armour and all."""
    return mix((0, 0.4, rec("chain-3", 0.05, 0.3, hi=8000)), (0.26, 1, rec("impactSoft_heavy_004", dur=0.4)), (0.26, 0.9, rec("impactPlate_heavy_004", dur=0.45)),
               (0.44, 0.5, rec("metalPot2", dur=0.35)), (0.58, 0.3, rec("impactTin_medium_003", dur=0.2)))


def rest():
    """A camp fire and a harp."""
    return mix((0, 0.55, rec("campfire-1", 11.0, 1.9, lo=60, out=1.2)), (0.1, 1, played(1.9, ("harp", [(0.22 * k, m, 1.0, 0.55) for k, m in enumerate([57, 62, 65, 69, 74])]))))


# name -> (LOUD in dB, maker)
SOUNDS = {
    "click": (-25, click), "undo": (-24, undo), "card": (-21, card), "place": (-19, place),
    **{"dice_%d" % (k + 1): (-20, lambda k=k: dice(k)) for k in range(6)},
    **{"step_%d" % (k + 1): (-27, lambda k=k: step(k)) for k in range(3)},
    "slide": (-22, slide), "poof": (-17, poof),
    "cannon": (-14, lambda: cannon(False)), "cannon_big": (-10, lambda: cannon(True)),
    "impact": (-17, lambda: impact(False)), "impact_big": (-12, lambda: impact(True)),
    "arrow": (-21, arrow), "ballista": (-17, ballista), "magic": (-17, magic), "oil": (-19, oil),
    "freeze": (-18, freeze), "thunder": (-15, thunder),
    "fire": (-19, fire), "dragon": (-14, dragon), "fuse": (-20, fuse),
    "shield": (-19, shield), "blocked": (-17, blocked), "hurt": (-15, lambda: hurt(False)), "hurt_big": (-11, lambda: hurt(True)),
    "heal": (-18, heal), "keg": (-19, keg), "fizzle": (-23, fizzle), "token": (-20, token),
    "level_up": (-16, level_up), "set": (-18, set_bonus), "banner": (-17, banner), "hammer": (-18, hammer),
    "lock": (-20, lock), "unlock": (-21, unlock), "bolt": (-21, bolt),
    "spikes": (-19, spikes), "wall_stop": (-15, wall_stop), "trap_break": (-17, trap_break), "trap_build": (-19, trap_build),
    "goo": (-19, goo), "curse": (-19, curse), "shove": (-16, shove),
    "growl_1": (-20, lambda: growl(0)), "growl_2": (-20, lambda: growl(1)), "windup": (-18, windup), "stagger": (-16, stagger),
    "enemy_fall": (-10, enemy_fall), "knight_fall": (-14, knight_fall),
    "win": (-14, win), "victory": (-13, victory), "defeat": (-16, defeat), "rest": (-19, rest),
}


def loudest(x):
    """The loudest 50 ms, as the ear hears it, in dB."""
    f = np.fft.rfftfreq(len(x) * 2, 1 / SR) ** 2
    ear = 1.26 * 12194 ** 2 * f * f / ((f + 20.6 ** 2) * np.sqrt((f + 107.7 ** 2) * (f + 737.9 ** 2)) * (f + 12194 ** 2))
    y = np.fft.irfft(np.fft.rfft(x, len(x) * 2) * (0.35 + 0.65 * ear))[:len(x)]
    k = int(0.05 * SR)
    return 10 * np.log10(np.convolve(np.pad(y * y, k), np.ones(k) / k, "valid").max())


def write(name, loud, s):
    s = band(s, 35, 16000)
    n = min(int(0.01 * SR), len(s))
    s[-n:] *= np.linspace(1, 0, n)          # no click at the end
    heard = np.nonzero(np.abs(s) > np.abs(s).max() * 0.002)[0]
    s = s[:heard[-1] + 1]                   # no silence at the end
    s = s * 10 ** ((loud - loudest(s)) / 20)
    top = np.abs(s).max()
    if top > 0.9:                           # a sharp hit: rounded off, never clipped
        s = 0.9 * np.tanh(s / 0.9)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((s * 32767).astype("<i2").tobytes())
    print("%-12s %.2f s  loudest at %.2f s  peak %.2f%s" % (name, len(s) / SR, np.abs(s).argmax() / SR, np.abs(s).max(), "  (rounded from %.2f)" % top if top > 0.9 else ""))


def main():
    for name in sys.argv[1:] or SOUNDS:
        loud, make = SOUNDS[name]
        write(name, loud, make())


if __name__ == "__main__":
    main()
