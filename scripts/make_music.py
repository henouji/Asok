#!/usr/bin/env python3
"""Makes the game's music from code: art/music/*.ogg (stereo, 44.1 kHz), each a loop without a seam.

Run: python3 scripts/make_music.py [name...]     (needs numpy, and ffmpeg with libvorbis)
     python3 scripts/make_music.py --check       only looks for wrong notes, makes nothing
The game is a wooden toy castle under siege, so the band is small and old: lute, recorder, fiddle, horn, low strings,
choir and hand drums. The tracks share one tune, the rampart theme (a leap up from A to D, then down by step): calm on
the map, a march in one fight track, and slow and dark in the middle of the boss track.

A tune is written bar by bar: "A4:2 D5" is A4 for two beats, then D5 for one; "r" is a rest. Chords have one name a bar.
scenes/music.gd says when each track plays. TRACKS at the end sets the loudness of each.
"""
import os
import re
import subprocess
import sys
from functools import lru_cache

import numpy as np

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "art", "music")

# ---------------------------------------------------------------- notes and chords

STEP = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
KINDS = {"": (0, 4, 7), "m": (0, 3, 7), "7": (0, 4, 7, 10)}


def midi(name):
    """"C#5" -> 73"""
    return STEP[name[0]] + name.count("#") - name[1:].count("b") + 12 * (int(name[-1]) + 1)


def chord(name):
    """"Gm" -> (7, (0, 3, 7)): the root's pitch class and the steps above it."""
    root, kind = re.fullmatch(r"([A-G][#b]?)(m|7)?", name).groups()
    return midi(root + "0") % 12, KINDS[kind or ""]


def tones(name, lo, hi):
    """The notes of a chord between two midi notes."""
    root, steps = chord(name)
    return [m for m in range(lo, hi + 1) if (m - root) % 12 in steps]


def root_near(name, lo):
    """The chord's root, at or just above lo."""
    return lo + (chord(name)[0] - lo) % 12


def tune(text, beats):
    """Notes as (beat, midi, length in beats). Every bar has to add up."""
    notes = []
    for b, bar in enumerate(text.split("|")):
        at = 0.0
        for word in bar.split():
            name, _, length = word.partition(":")
            length = float(length or 1)
            if name != "r":
                notes.append((b * beats + at, midi(name), length))
            at += length
        assert abs(at - beats) < 1e-6, "bar %d has %g beats: %s" % (b + 1, at, bar)
    return notes


# ---------------------------------------------------------------- instruments: each gives one mono note at level 1


def _band(x, lo, hi):
    """Keeps the frequencies between lo and hi, with soft edges."""
    f = np.fft.rfftfreq(len(x) * 2, 1 / SR)
    keep = 1 / np.sqrt((1 + (f / hi) ** 6) * (1 + (lo / np.maximum(f, 1e-6)) ** 6))
    return np.fft.irfft(np.fft.rfft(x, len(x) * 2) * keep)[:len(x)]


def _noise(n, seed):
    return np.random.default_rng(seed).uniform(-1, 1, n)


def _hz(m):
    return 440.0 * 2 ** ((m - 69) / 12)


def _env(n, attack, release):
    t = np.arange(n) / SR
    return np.minimum(np.minimum(t / attack, 1), np.maximum((n / SR - t) / release, 0).clip(0, 1))


@lru_cache(None)
def lute(m, dur, take):
    """A gut string, plucked near the bridge. It rings on past its length."""
    f = _hz(m)
    n = int(SR * min(dur + 0.5, 2.6))
    t = np.arange(n) / SR
    ring = 0.9 * (220 / f) ** 0.45
    pluck = 0.21 + 0.03 * take
    s = np.zeros(n)
    for k in range(1, int(min(28, 9000 / f)) + 1):
        s += np.sin(np.pi * k * pluck) / k ** 1.15 * np.sin(2 * np.pi * f * k * np.sqrt(1 + 0.00006 * k * k) * t) * np.exp(-t / ring * (1 + 0.32 * (k - 1)))
    s += 0.10 * _band(_noise(n, m + take), 300, 2500) * np.exp(-t / 0.008)
    return s * np.minimum(t / 0.0015, 1) * np.minimum((n / SR - t) / 0.12, 1)


def _vibrato(n, f, rate, depth, late):
    t = np.arange(n) / SR
    return 2 * np.pi * np.cumsum(f * (1 + depth * np.sin(2 * np.pi * rate * t) * np.clip((t - late) / 0.35, 0, 1))) / SR


@lru_cache(None)
def recorder(m, dur, take):
    f = _hz(m)
    n = int(SR * (dur + 0.07))
    t = np.arange(n) / SR
    ph = _vibrato(n, f, 4.9 + 0.2 * take, 0.004, 0.25) - 0.12 * np.exp(-t / 0.03)   # a small scoop into the note
    s = np.sin(ph) + 0.13 * np.sin(2 * ph) + 0.16 * np.sin(3 * ph) + 0.03 * np.sin(5 * ph)
    s += _band(_noise(n, m * 7 + take), f * 0.8, f * 3.5) * (0.05 + 0.25 * np.exp(-t / 0.03))
    return s * _env(n, 0.035, 0.09)


@lru_cache(None)
def fiddle(m, dur, take):
    f = _hz(m)
    n = int(SR * (dur + 0.08))
    t = np.arange(n) / SR
    ph = _vibrato(n, f, 5.6 + 0.2 * take, 0.005, 0.18)
    s = np.zeros(n)
    for k in range(1, int(min(20, 8000 / f)) + 1):
        h = k * f
        body = 1 + 0.9 * np.exp(-((h - 480) / 160) ** 2) + 0.8 * np.exp(-((h - 1200) / 350) ** 2) + 0.5 * np.exp(-((h - 2600) / 600) ** 2)
        s += body / k ** 1.25 / (1 + (h / 4200) ** 2) * np.sin(k * ph + k * k * 0.7)
    s += 0.07 * _band(_noise(n, m * 3 + take), 1500, 6000) * np.exp(-t / 0.05)      # the bow's bite
    return 0.6 * s * _env(n, 0.03, 0.09) * (0.8 + 0.2 * np.exp(-t / 0.15))


@lru_cache(None)
def horn(m, dur, take):
    f = _hz(m)
    n = int(SR * (dur + 0.08))
    t = np.arange(n) / SR
    ph = _vibrato(n, f, 5.0, 0.0025, 0.35)
    s = np.zeros(n)
    for k in range(1, int(min(16, 6000 / f)) + 1):
        bloom = 1 - np.exp(-t / (0.012 + 0.009 * k))       # the high ones speak later: that makes it brass
        s += bloom / k ** 0.7 / (1 + (k * f / 1100) ** 2.4) * np.sin(k * ph + 0.4 * k)
    return 0.8 * s * _env(n, 0.02, 0.1) * (0.82 + 0.18 * np.exp(-t / 0.2))


@lru_cache(None)
def strings(m, dur, take):
    """A few players at once, bowed slowly."""
    f = _hz(m)
    n = int(SR * (dur + 0.45))
    t = np.arange(n) / SR
    s = np.zeros(n)
    for j, cents in enumerate((-9, -3, 4, 10)):
        ph = 2 * np.pi * f * 2 ** (cents / 1200) * t + j * 1.9 + take
        for k in range(1, int(min(14, 4000 / f)) + 1):
            s += np.sin(k * ph + j * k) / k / (1 + (k * f / 1300) ** 2)
    return 0.35 * s * _env(n, min(0.35, 0.4 * dur), 0.45)


@lru_cache(None)
def bass(m, dur, take):
    """Low strings, bowed short and hard."""
    f = _hz(m)
    n = int(SR * (dur + 0.06))
    t = np.arange(n) / SR
    s = np.zeros(n)
    for j, cents in enumerate((-5, 5)):
        ph = 2 * np.pi * f * 2 ** (cents / 1200) * t + j
        for k in range(1, 19):
            s += np.sin(k * ph + j * k) / k ** 0.9 / (1 + (k * f / 900) ** 2) * np.exp(-t * 0.5 * k)
    s += 0.12 * _band(_noise(n, m + 31 * take), 500, 2500) * np.exp(-t / 0.02)
    return 0.7 * s * _env(n, 0.012, 0.06) * (0.55 + 0.45 * np.exp(-t / 0.12))


@lru_cache(None)
def choir(m, dur, take):
    """Low voices on "oh"."""
    f = _hz(m)
    n = int(SR * (dur + 0.5))
    s = np.zeros(n)
    for j, (cents, rate) in enumerate(((-8, 4.6), (1, 5.1), (9, 5.5))):
        ph = _vibrato(n, f * 2 ** (cents / 1200), rate, 0.004, 0.0) + 2 * j
        for k in range(1, int(3500 / f) + 1):
            h = k * f
            vowel = np.exp(-((h - 430) / 130) ** 2) + 0.55 * np.exp(-((h - 800) / 150) ** 2) + 0.12 * np.exp(-((h - 2500) / 350) ** 2) + 0.04
            s += vowel / k ** 0.35 * np.sin(k * ph + j * k)
    return 0.45 * s * _env(n, min(0.25, 0.4 * dur), 0.5)


@lru_cache(None)
def bell(m, dur, take):
    """A toy glockenspiel."""
    f = _hz(m)
    n = int(SR * 1.6)
    t = np.arange(n) / SR
    s = sum(g * np.sin(2 * np.pi * f * k * t) * np.exp(-t / tau) for k, g, tau in ((1, 1, 0.5), (2.76, 0.3, 0.16), (5.4, 0.1, 0.06)))
    return s * np.minimum(t / 0.002, 1) * np.minimum((1.6 - t) / 0.2, 1)


@lru_cache(None)
def drum(kind, _dur, take):
    """boom: a war drum. low and high: a hand drum in its middle and on its edge. stick: wood. jingle: a tambourine."""
    if kind == "jingle":
        n = int(SR * 0.16)
        t = np.arange(n) / SR
        s = sum(np.sin(2 * np.pi * f * (1 + 0.01 * take) * t + f) for f in (5130, 6210, 7480, 8890)) * 0.12
        return (s + 0.6 * _band(_noise(n, take), 5000, 11000)) * np.exp(-t / 0.035) * np.minimum(t / 0.004, 1)
    f0, f1, ring, skin, lo, hi, dur = {
        "boom": (105, 56, 0.26, 0.45, 80, 900, 0.9), "low": (150, 88, 0.13, 0.35, 150, 1800, 0.45),
        "high": (330, 255, 0.05, 0.6, 500, 4500, 0.2), "stick": (1150, 1080, 0.018, 0.5, 900, 6000, 0.09)}[kind]
    n = int(SR * dur)
    t = np.arange(n) / SR
    ph = 2 * np.pi * np.cumsum(f1 + (f0 - f1) * np.exp(-t / 0.03)) * (1 + 0.012 * (take - 1)) / SR
    s = np.sin(ph) + 0.3 * np.sin(1.59 * ph) * np.exp(-t / (ring * 0.5))
    s = s * np.exp(-t / ring) + skin * _band(_noise(n, 91 + take), lo, hi) * np.exp(-t / (ring * 0.3))
    return s * np.minimum(t / 0.0015, 1) * np.minimum((dur - t) / 0.02, 1)


# ---------------------------------------------------------------- the score

# name: (instrument, gain, place from -1 left to 1 right, how much of it the hall gives back)
BAND = {
    "lute": (lute, 0.42, -0.25, 0.22), "lute2": (lute, 0.40, 0.40, 0.25), "recorder": (recorder, 0.21, 0.18, 0.35),
    "fiddle": (fiddle, 0.21, -0.35, 0.30), "horn": (horn, 0.30, 0.30, 0.38), "strings": (strings, 0.15, 0.0, 0.40),
    "bass": (bass, 0.30, 0.08, 0.15), "choir": (choir, 0.13, 0.0, 0.50), "bell": (bell, 0.19, 0.45, 0.45),
    "drum": (drum, 0.80, -0.05, 0.18),
}


class Score:
    """Notes on a loop. Whatever rings past the end comes back at the start, so the loop has no seam."""

    def __init__(self, bpm, beats, bars, seed):
        self.beat = 60.0 / bpm
        self.beats = beats
        self.n = int(round(bars * beats * self.beat * SR))
        self.dry = np.zeros((2, self.n))
        self.wet = np.zeros((2, self.n))
        self.rng = np.random.default_rng(seed)

    def add(self, who, beat, pitch, length, vel=1.0):
        make, gain, place, hall = BAND[who]
        s = make(pitch, round(length * self.beat, 3), int(self.rng.integers(3)))
        late = self.rng.normal(0, 0.004)                        # nobody plays like a clock
        i = int((beat * self.beat + late) * SR) % self.n
        s = s * gain * vel * self.rng.uniform(0.9, 1.08)
        at = (i + np.arange(len(s))) % self.n
        for ch, side in enumerate((np.cos((place + 1) * np.pi / 4), np.sin((place + 1) * np.pi / 4))):
            self.dry[ch][at] += s * side
            self.wet[ch][at] += s * side * hall

    def tune(self, who, bar, text, vel=1.0, up=0):
        """A melody from a bar on; the first beat of a bar leans a little."""
        for beat, m, length in tune(text, self.beats):
            self.add(who, bar * self.beats + beat, m + up, length * 0.94, vel * (1.08 if beat % self.beats == 0 else 0.96))

    def second(self, who, bar, text, chords, vel=0.6):
        """A second voice: under each note, the next chord note at least a third lower."""
        names = chords.split()
        for beat, m, length in tune(text, self.beats):
            under = tones(names[int(beat // self.beats)], m - 9, m - 3)[-1]
            self.add(who, bar * self.beats + beat, under, length * 0.94, vel)

    def pad(self, who, bar, chords, lo=50, hi=65, vel=1.0):
        """Held chords. The same chord twice is one long one."""
        names = chords.split()
        b = 0
        while b < len(names):
            held = 1
            while b + held < len(names) and names[b + held] == names[b] and held < 2:
                held += 1
            for m in tones(names[b], lo, hi):
                self.add(who, (bar + b) * self.beats, m, held * self.beats * 0.97, vel)
            b += held

    def picks(self, who, bar, chords, pattern, lo, vel=1.0, step=0.5, hold=1.0):
        """Broken chords: each digit is the chord note to pluck, counted from the root at or above lo; "." is a rest."""
        for b, name in enumerate(chords.split()):
            root = root_near(name, lo)
            notes = tones(name, root, root + 30)
            for k, c in enumerate(pattern):
                if c != ".":
                    self.add(who, (bar + b) * self.beats + k * step, notes[int(c)], hold, vel * (1.1 if k == 0 else 0.9))

    def bassline(self, bar, chords, pattern, lo=36, vel=1.0, step=0.5, hold=0.9):
        """1 = root, 5 = fifth, 8 = octave, "." = rest, "-" = the note before goes on."""
        for b, name in enumerate(chords.split()):
            root = root_near(name, lo)
            for m in re.finditer(r"([158])(-*)", pattern):
                pitch = root + {"1": 0, "5": 7, "8": 12}[m.group(1)]
                self.add("bass", (bar + b) * self.beats + m.start() * step, pitch, len(m.group(0)) * step * hold, vel * (1.1 if m.start() == 0 else 0.92))

    def drums(self, bar, bars, step=0.5, vel=1.0, **lines):
        """One line a drum: x is a hit, X a hard one, o a soft one. A line longer than a bar goes on into the next."""
        for kind, line in lines.items():
            per_bar = int(round(self.beats / step))
            for k in range(bars * per_bar):
                c = line[k % len(line)]
                if c in "oxX":
                    self.add("drum", bar * self.beats + k * step, kind, 0.0, vel * {"o": 0.35, "x": 0.7, "X": 1.0}[c])

    def mixed(self, hall_seconds):
        """Dry sound plus the hall. The hall wraps around the loop as well."""
        n = int(SR * hall_seconds * 1.5)
        t = np.arange(n) / SR
        out = np.zeros((2, self.n))
        for ch in range(2):
            echo = _band(_noise(n, 400 + ch), 150, 4500) * np.exp(-t / (hall_seconds / 4)) * np.minimum(t / 0.012, 1)
            echo /= np.sqrt(np.sum(echo ** 2))
            out[ch] = self.dry[ch] + np.fft.irfft(np.fft.rfft(self.wet[ch]) * np.fft.rfft(echo, self.n), self.n)
        f = np.fft.rfftfreq(self.n, 1 / SR)
        keep = 1 / np.sqrt(1 + (32 / np.maximum(f, 1e-6)) ** 6)         # no rumble
        return np.fft.irfft(np.fft.rfft(out) * keep, self.n)


# ---------------------------------------------------------------- the tunes: (chords, melody)

THEME = ("Dm C Dm Am F C G Dm", "A4:2 D5 | C5:1.5 B4:.5 G4 | A4:2 F4 | E4:3 | F4 G4 A4 | C5:2 G4 | B4:1.5 A4:.5 G4 | A4:3")
THEME_2 = ("Dm C Dm Am F C G Dm", "A4:2 D5 | E5:1.5 D5:.5 C5 | D5:2 A4 | C5 B4 A4 | A4 C5 F5 | E5:1.5 D5:.5 C5 | D5 B4 C5 | D5:3")
HILLS = ("F C Gm Dm Bb F C Am", "C5:1.5 A4:.5 C5 | E5:2 C5 | D5:1.5 C5:.5 Bb4 | A4:3 | D5 C5 Bb4 | C5:2 A4 | G4 C5 E5 | E5:3")
STARS = ("Dm G Dm G F C Am Am", "D5 F5 A5 | B5:2 G5 | A5 F5 D5 | G5:3 | F5 A5 C6 | G5:2 E5 | C5 E5 A5 | E5:3")

MARCH = ("Dm Dm C Dm F C G A", "D4:1.5 D4:.5 A4:2 | F4:1.5 E4:.5 D4 F4 | G4:1.5 E4:.5 G4 C5 | A4:3 r |"
         "A4:1.5 A4:.5 C5:2 | C5 B4:.5 A4:.5 G4 E4 | G4 A4:.5 B4:.5 D5 B4 | A4:1.5 B4:.5 C#5:2")
MARCH_2 = ("Dm Dm C Dm Bb C A Dm", "D4:1.5 D4:.5 A4:2 | F4:1.5 E4:.5 D4 F4 | G4:1.5 E4:.5 G4 C5 | A4:3 r |"
           "D5:1.5 D5:.5 F5 D5 | E5 D5:.5 C5:.5 E5 G4 | A4 B4:.5 C#5:.5 E5 C#5 | D5:3 r")
VOLLEY = ("Bb F C Dm Bb F Gm A", "D5:.5 F5:.5 D5:.5 Bb4:.5 F4 Bb4 | C5:.5 F5:.5 C5:.5 A4:.5 F4 A4 | E5:.5 G5:.5 E5:.5 C5:.5 G4 C5 | D5 F5:.5 E5:.5 D5:2 |"
          "F5:1.5 D5:.5 Bb4 D5 | C5:1.5 A4:.5 F4 A4 | Bb4 A4:.5 Bb4:.5 D5 G5 | E5:2 C#5:2")
WATCH = ("Dm Dm C C Bb Bb A A7", "r:2 A5:.5 F5:.5 D5 | r:4 | r:2 G5:.5 E5:.5 C5 | r:4 | r:2 F5:.5 D5:.5 Bb4 | r:4 | C#5 E5 A5:2 | G5:2 E5:2")

JIG = ("Am Am G G Am F G Am", "A4:2 B4 C5:2 E5 | E5 D5 C5 A4:3 | G4:2 A4 B4:2 D5 | D5 C5 B4 G4:3 |"
       "A4:2 B4 C5:2 E5 | F5:2 E5 C5:2 A4 | D5 C5 B4 G4 A4 B4 | A4:5 r")
JIG_2 = ("Am Am G G Am F G Am", "A4:2 B4 C5:2 E5 | E5 D5 C5 A4:3 | G4:2 A4 B4:2 D5 | D5 C5 B4 G4:3 |"
         "E5:2 E5 A5:2 G5 | F5 E5 F5 C5:3 | D5 E5 D5 B4:2 G4 | A4:5 r")
LOOKOUT = ("F G C Am F G Dm E", "A5:3 C6:2 A5 | B5:3 G5:3 | G5:2 E5 C5:2 E5 | A5:5 r | A5:2 G5 F5:2 C5 | G5:2 D5 B4:2 D5 | D5 E5 F5 A5:3 | G#5:3 E5:3")
GATE = ("Am C G D F C E E", "A4:6 | G4:6 | B4:6 | A4:6 | C5:6 | G4:3 E4:3 | E4:6 | G#4:3 B4:3")

DOOM = ("Dm Dm Eb Dm Dm Bb Gm A", "D4:3 F4 | A4:3 F4 | G4:3 Eb4 | D4:4 | D4:2 F4 A4 | Bb4:3 F4 | G4:2 Bb4:2 | A4:2 C#5:2")
DOOM_2 = ("Dm Dm Eb Dm Dm Bb A Dm", "D4:3 F4 | A4:3 F4 | G4:3 Eb4 | D4:4 | D5:3 A4 | Bb4:2 F4 Bb4 | A4 C#5 E5:2 | D5:4")
LAMENT = ("Dm Gm Dm A Bb F Gm A", "A4:2 D5:2 | D5 C5:.5 Bb4:.5 G4:2 | A4:2 F4:2 | E4:4 | F4 Bb4 D5:2 | C5:2 A4:2 | Bb4 A4 G4 Bb4 | A4:2 C#5:2")
STORM = ("Dm Eb Dm Eb Gm Gm A A7", "D4 r:3 | Eb4 r:3 | D4 r:3 | G4 r:3 | Bb4 r D5 r | G4 r Bb4 r | A4 r C#5 r | E5:2 C#5:2")

TUNES = {"THEME": (3, THEME), "THEME_2": (3, THEME_2), "HILLS": (3, HILLS), "STARS": (3, STARS),
         "MARCH": (4, MARCH), "MARCH_2": (4, MARCH_2), "VOLLEY": (4, VOLLEY), "WATCH": (4, WATCH),
         "JIG": (6, JIG), "JIG_2": (6, JIG_2), "LOOKOUT": (6, LOOKOUT), "GATE": (6, GATE),
         "DOOM": (4, DOOM), "DOOM_2": (4, DOOM_2), "LAMENT": (4, LAMENT), "STORM": (4, STORM)}

# ---------------------------------------------------------------- the tracks


def road():
    """Map and menus: a slow walk in three, 56 bars."""
    s = Score(92, 3, 56, 1)

    def walk(bar, chords, vel=1.0, pattern="024354"):
        s.picks("lute", bar, chords, pattern, 40, 0.55 * vel, hold=1.6)

    walk(0, THEME[0], 0.9)                               # the lute alone
    s.tune("lute2", 0, THEME[1], 1.1)
    walk(8, THEME[0])
    s.tune("recorder", 8, THEME[1])
    s.pad("strings", 8, THEME[0], vel=0.5)
    walk(16, THEME_2[0])
    s.tune("recorder", 16, THEME_2[1])
    s.pad("strings", 16, THEME_2[0], vel=0.7)
    s.drums(16, 8, vel=0.4, low="x.....", high="..o.o.")
    walk(24, HILLS[0], pattern="023432")
    s.tune("fiddle", 24, HILLS[1], 0.85)
    s.pad("strings", 24, HILLS[0], 48, 62, 0.8)
    s.drums(24, 8, vel=0.4, low="x.....", high="..o.o.")
    walk(32, STARS[0], 0.8, "0.2.4.")                    # night: a bell over almost nothing
    s.tune("bell", 32, STARS[1])
    s.pad("strings", 32, STARS[0], 50, 65, 0.6)
    walk(40, HILLS[0], pattern="023432")
    s.tune("recorder", 40, HILLS[1], 0.95)
    s.second("fiddle", 40, HILLS[1], HILLS[0], 0.5)
    s.pad("strings", 40, HILLS[0], 48, 62, 0.8)
    s.drums(40, 8, vel=0.45, low="x...o.", high="..o.o.")
    walk(48, THEME_2[0])
    s.tune("fiddle", 48, THEME_2[1], 0.8)
    s.second("recorder", 48, THEME_2[1], THEME_2[0], 0.6)
    s.pad("strings", 48, THEME_2[0], vel=0.7)
    s.drums(48, 7, vel=0.4, low="x.....", high="..o.o.")
    return s.mixed(2.2)


def march():
    """The first fight track: a march for horn and drums, 48 bars."""
    s = Score(116, 4, 48, 2)
    beat_ = dict(low="X..xX.x.", high="..X...X.", jingle="oooooooo")
    full = dict(boom="X.......X.....x.", low="X..xX.x.", high="..X...Xx", jingle="xoxoxoxo")

    s.bassline(0, MARCH[0], "1.1.8.5.")
    s.picks("lute", 0, MARCH[0], ".2.3.2.3", 45, 0.55, hold=0.5)
    s.tune("horn", 0, MARCH[1])
    s.drums(0, 8, vel=0.8, **beat_)
    s.bassline(8, MARCH_2[0], "1.118.5.")
    s.picks("lute", 8, MARCH_2[0], ".2.3.243", 45, 0.6, hold=0.5)
    s.pad("strings", 8, MARCH_2[0], vel=0.7)
    s.tune("horn", 8, MARCH_2[1])
    s.drums(8, 8, vel=0.85, **full)
    s.bassline(16, VOLLEY[0], "1-5-8-5-")
    s.pad("strings", 16, VOLLEY[0], vel=0.7)
    s.picks("lute2", 16, VOLLEY[0], "02430243", 45, 0.5, hold=0.6)
    s.tune("fiddle", 16, VOLLEY[1], 1.1)
    s.drums(16, 8, vel=0.8, **beat_)
    s.bassline(24, WATCH[0], "1-----5-", vel=0.8)          # a breath: drums and lute, the recorder calls
    s.picks("lute", 24, WATCH[0], "02324232", 45, 0.75, hold=0.7)
    s.tune("recorder", 24, WATCH[1], 1.1)
    s.drums(24, 6, vel=0.6, low="x..x..x.", stick="..o...o.")
    s.drums(30, 2, vel=0.8, low="x.x.x.x.xxxxxxXX", boom="X.......X...X...")
    s.bassline(32, MARCH[0], "1.118.5.")
    s.picks("lute", 32, MARCH[0], ".2.3.243", 45, 0.6, hold=0.5)
    s.tune("recorder", 32, MARCH[1], 0.7, 12)
    s.tune("horn", 32, MARCH[1], 0.9)
    s.drums(32, 8, vel=0.8, **beat_)
    s.bassline(40, MARCH_2[0], "1.118.51")
    s.picks("lute", 40, MARCH_2[0], ".2.3.243", 45, 0.6, hold=0.5)
    s.pad("strings", 40, MARCH_2[0], vel=0.8)
    s.tune("horn", 40, MARCH_2[1])
    s.second("horn", 40, MARCH_2[1], MARCH_2[0], 0.55)
    s.tune("fiddle", 40, MARCH_2[1], 0.6, 12)
    s.drums(40, 8, vel=0.9, **full)
    return s.mixed(1.5)


def jig():
    """The second fight track: a quick jig for the fiddle, 80 short bars. A beat here is an eighth note."""
    s = Score(318, 6, 80, 3)
    skip = dict(low="X..x.x", high="...X..", jingle="x.ox.o")
    full = dict(boom="X...........", low="X.xx.x", high="...X.o", jingle="xooxoo")

    def bar8(bar, part, lead, vel, drums, strum=True, line="1--5-.", second=""):
        s.bassline(bar, part[0], line, step=1, vel=0.85)
        if strum:
            s.picks("lute", bar, part[0], "0.23.2", 45, 0.55, step=1, hold=1.4)
        s.tune(lead, bar, part[1], vel)
        if second:
            s.second(second, bar, part[1], part[0], 0.6)
        if drums:
            s.drums(bar, 8, step=1, vel=0.75, **drums)

    bar8(0, JIG, "fiddle", 1.0, dict(low="x..x..", jingle="o.oo.o"))
    bar8(8, JIG_2, "fiddle", 1.05, skip)
    bar8(16, LOOKOUT, "recorder", 0.95, skip)
    s.pad("strings", 16, LOOKOUT[0], vel=0.6)
    bar8(24, JIG_2, "fiddle", 1.05, full, second="recorder")
    s.pad("strings", 24, JIG_2[0], vel=0.5)
    bar8(32, GATE, "horn", 0.9, dict(low="x..o.x", stick="o.oo.o"), line="1-----")
    bar8(40, GATE, "horn", 0.95, dict(boom="X...........", low="x..x.x", jingle="o.oo.o"), line="1--1-5")
    s.picks("bell", 40, GATE[0], "2.45.4", 57, 0.55, step=1)
    s.pad("strings", 40, GATE[0], vel=0.7)
    bar8(48, JIG, "recorder", 0.95, dict(high="x..o..", jingle="o..o.."), line="1-----")
    bar8(56, JIG_2, "fiddle", 1.05, skip, second="horn")
    bar8(64, LOOKOUT, "recorder", 0.9, full, second="fiddle")
    s.pad("strings", 64, LOOKOUT[0], vel=0.7)
    bar8(72, JIG_2, "fiddle", 1.1, full, second="recorder")
    s.pad("strings", 72, JIG_2[0], vel=0.6)
    return s.mixed(1.4)


def doom():
    """The boss: low strings that never stop, war drums, horns and a choir, 56 bars."""
    s = Score(138, 4, 56, 4)
    grind = "11811581"
    war = dict(boom="X..X..X.X..X..xx", low="x.xxx.xxx.xxx.xX")
    big = dict(boom="X..X..X.X..X.XXX", low="X.xxX.xxX.xxXxxX", high="....X.......X..x", jingle="x.x.x.x.")

    def run(bar, chords, vel):
        """Sixteenth notes up and down the chord."""
        s.picks("fiddle", bar, chords, "0123432101234321", 57, vel, step=0.25, hold=0.24)

    s.bassline(0, DOOM[0], grind)
    s.drums(0, 8, vel=0.75, **war)
    s.tune("horn", 0, DOOM[1])
    s.bassline(8, DOOM_2[0], grind)
    s.drums(8, 8, vel=0.8, **big)
    s.tune("horn", 8, DOOM_2[1], 1.05)
    s.pad("choir", 8, DOOM_2[0], 48, 62, 0.8)
    s.bassline(16, LAMENT[0], "1-------", vel=0.8)          # the rampart theme, under siege
    s.pad("choir", 16, LAMENT[0], 48, 62)
    s.picks("lute", 16, LAMENT[0], "02324232", 45, 0.45, hold=0.8)
    s.tune("recorder", 16, LAMENT[1], 1.25)
    s.drums(16, 8, vel=0.7, boom="X.......x.....x.")
    s.bassline(24, STORM[0], grind, vel=1.05)
    run(24, STORM[0], 0.62)
    s.tune("horn", 24, STORM[1], 1.1)
    s.drums(24, 6, vel=0.8, boom="X.......X.......", low="..xxx.xx")
    s.drums(30, 2, vel=0.9, boom="X.X.X.X.XXXXXXXX", low="xxxxxxxxXXXXXXXX")
    s.bassline(32, DOOM[0], grind)
    s.drums(32, 8, vel=0.8, **big)
    s.tune("horn", 32, DOOM[1], 1.05)
    s.tune("fiddle", 32, DOOM[1], 0.75, 12)
    s.pad("choir", 32, DOOM[0], 48, 62, 0.9)
    s.bassline(40, LAMENT[0], "1.1.5.1.")
    s.pad("choir", 40, LAMENT[0], 48, 62)
    s.tune("fiddle", 40, LAMENT[1])
    s.second("horn", 40, LAMENT[1], LAMENT[0], 0.6)
    s.drums(40, 8, vel=0.75, boom="X.....x.X...x.x.", stick="..o...o.")
    s.bassline(48, DOOM_2[0], grind, vel=1.05)
    run(48, DOOM_2[0], 0.4)
    s.drums(48, 8, vel=0.85, **big)
    s.tune("horn", 48, DOOM_2[1], 1.1)
    s.second("horn", 48, DOOM_2[1], DOOM_2[0], 0.6)
    s.pad("choir", 48, DOOM_2[0], 48, 62, 0.9)
    return s.mixed(2.0)


# file: (loudness in dB of the loudest three seconds, maker). The sound effects have to stay clear on top.
TRACKS = {"map": (-24.0, road), "fight_1": (-21.5, march), "fight_2": (-21.5, jig), "boss": (-20.0, doom)}


def check():
    """Melody notes on a strong beat, or held, should belong to the chord. Lists those that don't."""
    odd = 0
    for name, (beats, (chords, text)) in TUNES.items():
        names = chords.split()
        bars = max(int(beat // beats) for beat, _, _ in tune(text, beats)) + 1
        assert bars <= len(names) and text.count("|") + 1 == len(names), "%s: %d chords" % (name, len(names))
        for beat, m, length in tune(text, beats):
            root, steps = chord(names[int(beat // beats)])
            at = beat % beats
            strong = at == 0 or (beats != 3 and at == beats / 2)
            if (m - root) % 12 not in steps and (strong or length >= beats / 2):
                odd += 1
                print("%s bar %d beat %g: midi %d is not in %s" % (name, beat // beats + 1, at + 1, m, names[int(beat // beats)]))
    print("%d odd notes" % odd)


def write(name, loud, s):
    level = np.sqrt(np.convolve(np.mean(s ** 2, axis=0)[::100], np.ones(1323) / 1323, "valid").max())
    s = s / level * 10 ** (loud / 20)
    s = 0.7 * np.tanh(s / 0.7)                                          # only the hardest hits touch this
    path = os.path.join(OUT, name + ".ogg")
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-", "-map_metadata", "-1",
                    "-fflags", "+bitexact", "-flags:a", "+bitexact", "-c:a", "libvorbis", "-q:a", "3", path], input=s.T.astype("<f4").tobytes(), check=True)
    print("%-8s %.1f s  peak %5.1f dB  %d kB" % (name, s.shape[1] / SR, 20 * np.log10(np.abs(s).max()), os.path.getsize(path) // 1024))


def main():
    check()
    if "--check" in sys.argv:
        return
    os.makedirs(OUT, exist_ok=True)
    for name in sys.argv[1:] or TRACKS:
        loud, make = TRACKS[name]
        write(name, loud, make())


if __name__ == "__main__":
    main()
