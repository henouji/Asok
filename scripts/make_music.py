#!/usr/bin/env python3
"""Makes the game's music: art/music/*.ogg (stereo, 44.1 kHz), each a loop without a seam.

Run: python3 scripts/make_music.py [name...]     (needs numpy, ffmpeg with libvorbis, fluidsynth and the sound font below)
     python3 scripts/make_music.py --check       only looks for wrong notes, makes nothing
     python3 scripts/make_music.py -v map        also prints how loud each part is in each eighth of the track

The instruments are recordings of real ones, from the free MuseScore_General sound font (MIT licence, see
art/music/LICENSE.txt). On Debian and Ubuntu: apt install fluidsynth musescore-general-soundfont-lossless
The game is a castle under siege, so this is an orchestra with old instruments in it: strings, horns, harp, whistle, choir,
timpani and big drums. The main menu has a fanfare of its own; the other tracks share the rampart theme (a leap up from
A to D, then down by step): calm on the map, a march in one fight track, slow and dark in the middle of the boss track.

The Frozen Keep has a set of its own (frozen_*), colder: celesta, glockenspiel, high strings and choir over low brass. Its
theme turns the rampart's leap around: it falls, from B down to E.

A tune is written bar by bar: "A4:2 D5" is A4 for two beats, then D5 for one; "r" is a rest. Chords have one name a bar.
scenes/music.gd says when each track plays. TRACKS at the end sets the loudness of each.
"""
import os
import re
import struct
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor

import numpy as np

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "art", "music")
FONT = os.environ.get("SOUNDFONT", "/usr/share/sounds/sf2/MuseScore_General_Full.sf2")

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


# ---------------------------------------------------------------- the orchestra

KIT = 128
# name: (bank, program, level in dB, place from -1 left to 1 right, how much of it the hall gives back)
# The level is how loud the part is where it is loud, whatever its recording: so the balance is set here.
BAND = {
    "harp": (0, 46, -7, -0.45, 0.45), "guitar": (0, 24, -8, -0.3, 0.3), "dulcimer": (0, 15, -11, 0.4, 0.4),
    "flute": (0, 73, -4, 0.15, 0.5), "whistle": (0, 78, -5, 0.2, 0.5), "oboe": (0, 68, -4.5, 0.2, 0.5), "fiddle": (0, 40, -9, -0.35, 0.5),
    "violins": (20, 48, -3, -0.45, 0.45), "violins2": (25, 48, -7, -0.2, 0.45), "tremolo": (20, 44, -9, -0.4, 0.5),
    "high": (20, 49, -9, -0.45, 0.55), "middle": (30, 49, -10, 0.2, 0.55), "low": (40, 49, -9, 0.4, 0.5),
    "celli": (40, 48, -5, 0.4, 0.35), "celli_tune": (40, 49, -3, 0.3, 0.5), "basses": (50, 48, -8, 0.5, 0.3), "plucked": (40, 45, -9, 0.35, 0.35), "pizzicato": (0, 45, -8, 0.2, 0.4),
    "horns": (0, 60, -2, 0.3, 0.6), "horns2": (0, 60, -6, 0.45, 0.6), "trumpet": (0, 56, -5, 0.15, 0.55), "trombones": (0, 57, -5, 0.35, 0.5),
    "choir": (0, 52, -6, 0.0, 0.7), "glockenspiel": (0, 9, -13, 0.35, 0.6), "celesta": (0, 8, -8, -0.25, 0.65), "tuba": (0, 58, -6, 0.4, 0.4), "bells": (0, 14, -10, -0.2, 0.6),
    "timpani": (0, 47, -5, 0.1, 0.45), "taiko": (0, 116, -6, -0.1, 0.4),
    "snare": (KIT, 48, -12, 0.1, 0.4), "drum": (KIT, 48, -7, 0.0, 0.4), "tambourine": (KIT, 48, -19, -0.3, 0.4), "cymbal": (KIT, 48, -12, 0.0, 0.5),
}
EARLY = {"violins": 0.08, "violins2": 0.05, "tremolo": 0.04, "high": 0.12, "middle": 0.08, "low": 0.1, "celli": 0.05, "celli_tune": 0.1,
         "basses": 0.06, "choir": 0.08, "fiddle": 0.03, "trombones": 0.02}   # seconds: slow to speak, so they start before the beat
DOUBLED = {"violins": "fiddle", "celli": "plucked"}     # a section is soft at the edges: one player, or plucked strings, make its notes clear
TICKS = 960     # a beat, in the midi files


def _number(n):
    """A midi number of variable length."""
    out = [n & 127]
    while n > 127:
        n >>= 7
        out.append(n & 127 | 128)
    return bytes(reversed(out))


def loudness(x):
    """Where a mono part is loud, how loud it is to the ear (0 = full scale)."""
    f = np.fft.rfftfreq(len(x), 1 / SR) ** 2
    ear = 1.26 * 12194 ** 2 * f * f / ((f + 20.6 ** 2) * np.sqrt((f + 107.7 ** 2) * (f + 737.9 ** 2)) * (f + 12194 ** 2))
    y = np.fft.irfft(np.fft.rfft(x) * (0.35 + 0.65 * ear), len(x))      # some weight for the low ones that the ear curve ignores
    step = int(0.4 * SR)
    rms = np.sqrt(np.mean(y[:len(y) // step * step].reshape(-1, step) ** 2, axis=1))
    return np.quantile(rms[rms > rms.max() * 0.1], 0.85)


class Score:
    """The notes of a loop, part by part."""

    def __init__(self, bpm, beats, bars, seed, hall):
        self.tempo = round(60e6 / bpm)      # microseconds a beat, as midi has it
        self.beat = self.tempo / 1e6
        self.beats = beats
        self.total = bars * beats
        self.hall = hall
        self.n = int(round(self.total * self.beat * SR))
        self.notes = {}                     # part -> [(beat, midi, length, loudness 0 to 1)]
        self.swells = {}                    # part -> [(beat, 0 to 1)]
        self.rng = np.random.default_rng(seed)

    def add(self, who, beat, pitch, length, vel):
        if who in DOUBLED:
            self.add(DOUBLED[who], beat, pitch, length, vel)
        late = self.rng.normal(0, 0.007) - EARLY.get(who, 0.0)      # nobody plays like a clock
        vel = float(np.clip(vel * self.rng.uniform(0.92, 1.08), 0.05, 1.0))
        self.notes.setdefault(who, []).append((beat + late / self.beat, pitch, length, vel))

    def swell(self, who, beat, length, start, top, end):
        """Louder and softer again within a phrase, as players do."""
        if who in DOUBLED:
            self.swell(DOUBLED[who], beat, length, start, top, end)
        for k in range(int(length * 4)):
            x = k / (length * 4)
            v = start + (top - start) * np.sin(np.pi * x / 1.2) if x < 0.6 else end + (top - end) * np.cos(np.pi * (x - 0.6) / 0.8)
            self.swells.setdefault(who, []).append((beat + k / 4, v))

    def tune(self, who, bar, text, vel=0.75, up=0, hold=1.0):
        """A melody from a bar on. High notes and the first beat of a bar lean a little; the line swells over four bars."""
        notes = tune(text, self.beats)
        middle = np.mean([m for _, m, _ in notes])
        for beat, m, length in notes:
            lean = 1.0 + 0.012 * (m - middle) + (0.08 if beat % self.beats == 0 else 0.0)
            self.add(who, bar * self.beats + beat, m + up, length * hold, vel * lean)
        for b in range(0, text.count("|") + 1, 4):
            self.swell(who, (bar + b) * self.beats, 4 * self.beats, 0.78, 1.0, 0.8)

    def second(self, who, bar, text, chords, vel=0.6):
        """A second voice: under each note, the next chord note at least a third lower."""
        names = chords.split()
        for beat, m, length in tune(text, self.beats):
            self.add(who, bar * self.beats + beat, tones(names[int(beat // self.beats)], m - 9, m - 3)[-1], length, vel)

    def hold(self, who, bar, chords, lo, hi, vel=0.6):
        """Held chords that breathe. The same chord twice is one long one."""
        names = chords.split()
        b = 0
        while b < len(names):
            held = 2 if names[b:b + 2] == [names[b]] * 2 else 1
            for m in tones(names[b], lo, hi):
                self.add(who, (bar + b) * self.beats, m, held * self.beats, vel)
            self.swell(who, (bar + b) * self.beats, held * self.beats, 0.72, 1.0, 0.75)
            b += held

    def strings(self, bar, chords, vel=0.6, high=True):
        """The whole slow string section."""
        if high:
            self.hold("high", bar, chords, 62, 74, vel)
        self.hold("middle", bar, chords, 53, 62, vel)
        names = chords.split()
        for b, name in enumerate(names):
            self.add("low", (bar + b) * self.beats, root_near(name, 38), self.beats, vel)
            self.swell("low", (bar + b) * self.beats, self.beats, 0.75, 1.0, 0.8)

    def picks(self, who, bar, chords, pattern, lo, vel=0.6, step=0.5, hold=1.0):
        """Broken chords: each digit is the chord note to play, counted from the root at or above lo; "." is a rest."""
        for b, name in enumerate(chords.split()):
            root = root_near(name, lo)
            notes = tones(name, root, root + 30)
            for k, c in enumerate(pattern):
                if c != ".":
                    wave = 0.1 * np.sin(np.pi * k / len(pattern))
                    self.add(who, (bar + b) * self.beats + k * step, notes[int(c)], hold, vel * (1.12 if k == 0 else 0.88 + wave))

    def strum(self, who, bar, chords, pattern, lo, hi, vel=0.6, step=0.5, hold=1.0):
        """Whole chords, spread from low to high: x, X hard, o soft."""
        for b, name in enumerate(chords.split()):
            for k, c in enumerate(pattern):
                if c in "oxX":
                    for j, m in enumerate(tones(name, lo, hi)):
                        self.add(who, (bar + b) * self.beats + k * step + j * 0.014 / self.beat, m, hold, vel * {"o": 0.6, "x": 0.8, "X": 1.0}[c])

    def ground(self, who, bar, chords, pattern, lo, vel=0.7, step=0.5, hold=0.9):
        """1 = root, 5 = fifth, 8 = octave, "." = rest, "-" = the note before goes on."""
        for b, name in enumerate(chords.split()):
            root = root_near(name, lo)
            for m in re.finditer(r"([158])(-*)", pattern):
                hard = 1.15 if m.start() == 0 else 1.0 if m.start() * step % 1 == 0 else 0.85
                self.add(who, (bar + b) * self.beats + m.start() * step, root + {"1": 0, "5": 7, "8": 12}[m.group(1)], len(m.group(0)) * step * hold, vel * hard)

    def hits(self, who, pitch, bar, bars, line, vel=0.9, step=0.5):
        """A drum: x is a hit, X a hard one, o a soft one. A line longer than a bar goes on into the next."""
        per_bar = int(round(self.beats / step))
        for k in range(bars * per_bar):
            c = line[k % len(line)]
            if c in "oxX":
                self.add(who, bar * self.beats + k * step, pitch, 0.9 * step, vel * {"o": 0.45, "x": 0.72, "X": 1.0}[c])

    def roots(self, bar, chords, line, vel=0.8, step=0.5):
        """Timpani on the root of each chord."""
        for b, name in enumerate(chords.split()):
            self.hits("timpani", root_near(name, 41), bar + b, 1, line, vel, step)

    def roll(self, who, pitch, bar, beat, length, vel=0.8):
        """A roll that grows."""
        n = int(length * 8)
        for k in range(n):
            self.add(who, bar * self.beats + beat + k / 8, pitch, 0.12, vel * (0.25 + 0.75 * k / n))

    # ---- from notes to sound

    def _midi(self, who):
        """The part, played twice in a row: the second time starts with the first one still ringing."""
        bank, program = BAND[who][:2]
        ch = 9 if bank == KIT else 0
        events = []
        for lap in range(2):
            at = lambda beat: max(0, int(round((beat + lap * self.total) * TICKS)))
            for beat, m, length, vel in self.notes[who]:
                on = at(beat)
                off = max(on + 20, at(beat + length))
                events += [(on, 2, bytes([0x90 | ch, m, max(1, int(127 * vel))])), (off, 0, bytes([0x80 | ch, m, 0]))]
            for beat, v in self.swells.get(who, []):
                events.append((at(beat), 1, bytes([0xB0 | ch, 11, int(np.clip(127 * v, 1, 127))])))
        track = b"\x00\xff\x51\x03" + self.tempo.to_bytes(3, "big")
        if bank != KIT:
            track += bytes([0, 0xB0 | ch, 0, bank])
        track += bytes([0, 0xC0 | ch, program])
        now = 0
        for when, _, data in sorted(events, key=lambda e: e[:2]):
            track += _number(when - now) + data
            now = when
        track += _number(TICKS * 4) + b"\xff\x2f\x00"
        return b"MThd" + struct.pack(">IHHH", 6, 0, 1, TICKS) + b"MTrk" + struct.pack(">I", len(track)) + track

    def part(self, who):
        """One part as a loop, mono."""
        with tempfile.TemporaryDirectory() as d:
            mid, raw = os.path.join(d, "part.mid"), os.path.join(d, "part.raw")
            with open(mid, "wb") as f:
                f.write(self._midi(who))
            subprocess.run(["fluidsynth", "-ni", "-q", "-R", "0", "-C", "0", "-g", "0.4", "-r", str(SR), "-o", "synth.midi-bank-select=gs",
                            "-o", "synth.polyphony=512", "-T", "raw", "-O", "float", "-F", raw, FONT, mid], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            x = np.fromfile(raw, "<f4").reshape(-1, 2).mean(axis=1).astype(float)
        before = int(0.3 * SR)              # cut a little before the first beat, so that early notes are whole
        x = np.pad(x, (0, max(0, 2 * self.n - len(x))))
        loop = x[self.n - before:2 * self.n - before].copy()
        k = int(0.05 * SR)                  # and blend the cut
        w = np.linspace(0, 1, k)
        loop[-k:] = loop[-k:] * (1 - w) + x[self.n - before - k:self.n - before] * w
        return np.roll(loop, -before)

    def _hall(self):
        """The echo of a stone hall: high notes die sooner."""
        n = int(SR * self.hall * 1.3)
        t = np.arange(n) / SR
        out = []
        for ch in range(2):
            hiss = np.random.default_rng(400 + ch).normal(0, 1, n)
            f = np.fft.rfftfreq(n, 1 / SR)
            spec = np.fft.rfft(hiss)
            x = np.zeros(n)
            for lo, hi, dies in ((120, 700, 1.0), (700, 2500, 0.8), (2500, 7000, 0.45)):
                x += np.fft.irfft(spec * ((f >= lo) & (f < hi)), n) * np.exp(-6.9 * t / (self.hall * dies))
            x *= np.clip((t - 0.018) / 0.03, 0, 1)
            out.append(np.fft.rfft(x / np.sqrt(np.sum(x ** 2)), self.n))
        return out

    def mixed(self, verbose=False):
        names = list(self.notes)
        with ThreadPoolExecutor(3) as pool:
            parts = dict(zip(names, pool.map(self.part, names)))
        dry = np.zeros((2, self.n))
        wet = np.zeros((2, self.n))
        for who, x in parts.items():
            _, _, level, place, hall = BAND[who]
            x = x * 10 ** (level / 20) / loudness(x)
            if verbose:
                print("  %-12s" % who, " ".join("%6.1f" % (20 * np.log10(np.sqrt(np.mean(p ** 2)) + 1e-4)) for p in np.array_split(x, 8)))
            for ch, side in enumerate((np.cos((place + 1) * np.pi / 4), np.sin((place + 1) * np.pi / 4))):
                dry[ch] += x * side
                wet[ch] += x * (0.5 * side + 0.35) * hall
        f = np.fft.rfftfreq(self.n, 1 / SR)
        keep = 1 / np.sqrt(1 + (35 / np.maximum(f, 1e-6)) ** 6)         # no rumble
        return np.stack([np.fft.irfft((np.fft.rfft(dry[ch]) + np.fft.rfft(wet[ch]) * echo) * keep, self.n) for ch, echo in enumerate(self._hall())])


# ---------------------------------------------------------------- the tunes: (chords, melody)

THEME = ("Dm C Dm Am F C G Dm", "A4:2 D5 | C5:1.5 B4:.5 G4 | A4:2 F4 | E4:3 | F4 G4 A4 | C5:2 G4 | B4:1.5 A4:.5 G4 | A4:3")
THEME_2 = ("Dm C Dm Am F C G Dm", "A4:2 D5 | E5:1.5 D5:.5 C5 | D5:2 A4 | C5 B4 A4 | A4 C5 F5 | E5:1.5 D5:.5 C5 | D5 B4 C5 | D5:3")
HILLS = ("F C Gm Dm Bb F C Am", "C5:1.5 A4:.5 C5 | E5:2 C5 | D5:1.5 C5:.5 Bb4 | A4:3 | D5 C5 Bb4 | C5:2 A4 | G4 C5 E5 | E5:3")
STARS = ("Dm G Dm G F C Am Am", "D5 F5 A5 | B5:2 G5 | A5 F5 D5 | G5:3 | F5 A5 C6 | G5:2 E5 | C5 E5 A5 | E5:3")

BANNERS = ("G C G D Em C D G", "G4:1.5 G4:.5 D5:2 | E5 D5:.5 C5:.5 E5 C5 | D5:1.5 B4:.5 G4 B4 | A4:3 r |"
           "B4:1.5 B4:.5 E5:2 | G5 E5:.5 D5:.5 C5 E5 | D5 C5:.5 B4:.5 A4 F#4 | G4:3 r")
GARDEN = ("C G Am Em C G Am D", "E5:2 G5:2 | D5:3 B4 | C5 D5:.5 E5:.5 A5:2 | G5:3 r | E5:1.5 F#5:.5 G5 E5 | D5:1.5 B4:.5 G4 B4 | C5 B4 A4 C5 | D5:2 F#5:2")
TOYBOX = ("Em Bm C G Am G C D", "B5:2 G5:2 | F#5:3 D5 | E5:2 G5:2 | D5:4 | E5 C5 A5:2 | B5 G5 D5:2 | E5 G5 C6:2 | A5:4")

MARCH = ("Dm Dm C Dm F C G A", "D4:1.5 D4:.5 A4:2 | F4:1.5 E4:.5 D4 F4 | G4:1.5 E4:.5 G4 C5 | A4:3 r |"
         "A4:1.5 A4:.5 C5:2 | C5 B4:.5 A4:.5 G4 E4 | G4 A4:.5 B4:.5 D5 B4 | A4:1.5 B4:.5 C#5:2")
MARCH_2 = ("Dm Dm C Dm Bb C A Dm", "D4:1.5 D4:.5 A4:2 | F4:1.5 E4:.5 D4 F4 | G4:1.5 E4:.5 G4 C5 | A4:3 r |"
           "D5:1.5 D5:.5 F5 D5 | E5 D5:.5 C5:.5 E5 G4 | A4 B4:.5 C#5:.5 E5 C#5 | D5:3 r")
VOLLEY = ("Bb F C Dm Bb F Gm A", "D5:.5 F5:.5 D5:.5 Bb4:.5 F4 Bb4 | C5:.5 F5:.5 C5:.5 A4:.5 F4 A4 | E5:.5 G5:.5 E5:.5 C5:.5 G4 C5 | D5 F5:.5 E5:.5 D5:2 |"
          "F5:1.5 D5:.5 Bb4 D5 | C5:1.5 A4:.5 F4 A4 | Bb4 A4:.5 Bb4:.5 D5 G5 | E5:2 C#5:2")
WATCH = ("Dm Dm C C Bb Bb A A7", "r:2 A5:.5 F5:.5 D5 | r:4 | r:2 G5:.5 E5:.5 C5 | r:4 | r:2 F5:.5 D5:.5 Bb4 | r:4 | C#5 E5 A5:2 | G5:2 E5:2")

RIDE = ("Am Am G G Am F G Am", "A4:2 B4 C5:2 E5 | E5 D5 C5 A4:3 | G4:2 A4 B4:2 D5 | D5 C5 B4 G4:3 |"
       "A4:2 B4 C5:2 E5 | F5:2 E5 C5:2 A4 | D5 C5 B4 G4 A4 B4 | A4:5 r")
RIDE_2 = ("Am Am G G Am F G Am", "A4:2 B4 C5:2 E5 | E5 D5 C5 A4:3 | G4:2 A4 B4:2 D5 | D5 C5 B4 G4:3 |"
         "E5:2 E5 A5:2 G5 | F5 E5 F5 C5:3 | D5 E5 D5 B4:2 G4 | A4:5 r")
LOOKOUT = ("F G C Am F G Dm E", "A5:3 C6:2 A5 | B5:3 G5:3 | G5:2 E5 C5:2 E5 | A5:5 r | A5:2 G5 F5:2 C5 | G5:2 D5 B4:2 D5 | D5 E5 F5 A5:3 | G#5:3 E5:3")
GATE = ("Am C G D F C E E", "A4:6 | G4:6 | B4:6 | A4:6 | C5:6 | G4:3 E4:3 | E4:6 | G#4:3 B4:3")

DOOM = ("Dm Dm Eb Dm Dm Bb Gm A", "D4:3 F4 | A4:3 F4 | G4:3 Eb4 | D4:4 | D4:2 F4 A4 | Bb4:3 F4 | G4:2 Bb4:2 | A4:2 C#5:2")
DOOM_2 = ("Dm Dm Eb Dm Dm Bb A Dm", "D4:3 F4 | A4:3 F4 | G4:3 Eb4 | D4:4 | D5:3 A4 | Bb4:2 F4 Bb4 | A4 C#5 E5:2 | D5:4")
LAMENT = ("Dm Gm Dm A Bb F Gm A", "A4:2 D5:2 | D5 C5:.5 Bb4:.5 G4:2 | A4:2 F4:2 | E4:4 | F4 Bb4 D5:2 | C5:2 A4:2 | Bb4 A4 G4 Bb4 | A4:2 C#5:2")
STORM = ("Dm Eb Dm Eb Gm Gm A A7", "D4 r:3 | Eb4 r:3 | D4 r:3 | G4 r:3 | Bb4 r D5 r | G4 r Bb4 r | A4 r C#5 r | E5:2 C#5:2")

# the Frozen Keep
FROST = ("Em C Em Bm C G Am Bm", "B5:2 E5:2 | G5:1.5 F#5:.5 E5:2 | B5:2 E5 F#5 | D5:4 | C6:2 G5:2 | B5:1.5 A5:.5 G5:2 | E5 G5 A5 C6 | B5:4")
FROST_2 = ("Em C G D C Am Bm Em", "B5:2 E5:2 | G5:1.5 F#5:.5 E5:2 | D5:2 G5 B5 | A5:4 | G5:2 E5 G5 | A5:1.5 G5:.5 E5:2 | F#5 E5 D5 F#5 | E5:4")
AURORA = ("C D Bm Em C D Em Em", "G5:2 E5 G5 | F#5:2 D5:2 | B4 D5 F#5:2 | E5:3 r | G5:2 C6:2 | A5 F#5 D5:2 | E5 F#5 G5 B5 | B5:3 r")
SNOWFALL = ("Am Em Am Em F C B7 B7", "C6 A5 E5:2 | B5 G5 E5:2 | C6 A5 C6 E6 | B5:4 | A5:2 F5:2 | G5:2 E5:2 | D#5 F#5 A5:2 | F#5:4")

WOLVES = ("Em Em C D Em Em Am B", "E5:.5 F#5:.5 G5 B5:2 | G5:.5 A5:.5 G5:.5 F#5:.5 E5:2 | E5:.5 G5:.5 C6 G5:2 | F#5:1.5 E5:.5 D5:2 |"
          "E5:.5 F#5:.5 G5 B5:2 | B5:.5 D6:.5 B5 G5:2 | C6:.5 B5:.5 A5 E5 A5 | B5:2 D#5:2")
WOLVES_2 = ("Em Em C D Em C B Em", "E5:.5 F#5:.5 G5 B5:2 | G5:.5 A5:.5 G5:.5 F#5:.5 E5:2 | E5:.5 G5:.5 C6 G5:2 | F#5:1.5 E5:.5 D5:2 |"
            "G5:.5 A5:.5 B5 E6:2 | E6:.5 D6:.5 C6 G5:2 | F#5:.5 G5:.5 A5 B5 D#5 | E5:3 r")
HOWL = ("Em C Am B Em G D B", "E4:3 B4 | C5:3 G4 | A4:3 E4 | B4:4 | B4:3 E5 | D5:3 B4 | A4:2 F#4 A4 | B4:4")
STALK = ("Em Em F F Em Em F B", "r:2 B5:.5 G5:.5 E5 | r:4 | r:2 C6:.5 A5:.5 F5 | r:4 | r:2 G5:.5 E5:.5 B4 | r:4 | A5 F5 C5:2 | B4:2 D#5:2")

MAMMOTH = ("Bm Bm G F# Bm Em F# Bm", "B3:2 F#4 | D4:3 | D4:2 G4 | F#4:3 | B4:2 F#4 | G4:2 E4 | F#4 A#3 C#4 | B3:3")
MAMMOTH_2 = ("Bm D Em F# G D F# Bm", "F#4:2 B4 | A4:2 F#4 | G4:2 B4 | A#4:3 | B4:2 D5 | A4:2 F#4 | F#4 C#5 A#4 | B4:3")
BLIZZARD = ("Bm G D A Bm G Em F#", "F#5:2 D5 | G5:2 B5 | A5:2 F#5 | E5:3 | D6:2 B5 | B5:2 G5 | E5 G5 B5 | A#5:2 F#5")
DRIFT = ("G D Em Bm G D Em F#", "B5:2 G5 | A5:2 F#5 | G5 E5 B4 | D5:3 | D6:2 B5 | F#5:2 A5 | G5 B5 E6 | C#6:3")

DRAGON = ("Em Em F Em C Am F B", "E4:3 G4:2 | B4:3 G4:2 | A4:3 F4:2 | E4:5 | G4:3 C5:2 | A4:3 E4:2 | F4:2 A4 C5:2 | B4:3 D#4:2")
DRAGON_2 = ("Em Em F Em C D B Em", "E4:3 G4:2 | B4:3 G4:2 | A4:3 C5:2 | B4:5 | E5:3 C5:2 | D5:3 A4:2 | F#4:2 B4 D#5:2 | E5:5")
FROZEN = ("Em C Em Bm C G Am B", "B4:3 E4:2 | G4:2 F#4 E4:2 | B4:3 G4:2 | F#4:5 | C5:3 G4:2 | B4:2 A4 G4:2 | E4:2 A4 C5:2 | B4:5")
BREATH = ("Em F Em F Am Am B B7", "E4 r:4 | F4 r:4 | E4 r:4 | A4 r:4 | C5 r:2 E5 r | A4 r:2 C5 r | B4 r:2 D#5 r | F#5:3 D#5:2")

TUNES = {"FROST": (4, FROST), "FROST_2": (4, FROST_2), "AURORA": (4, AURORA), "SNOWFALL": (4, SNOWFALL),
         "WOLVES": (4, WOLVES), "WOLVES_2": (4, WOLVES_2), "HOWL": (4, HOWL), "STALK": (4, STALK),
         "MAMMOTH": (3, MAMMOTH), "MAMMOTH_2": (3, MAMMOTH_2), "BLIZZARD": (3, BLIZZARD), "DRIFT": (3, DRIFT),
         "DRAGON": (5, DRAGON), "DRAGON_2": (5, DRAGON_2), "FROZEN": (5, FROZEN), "BREATH": (5, BREATH),
         "BANNERS": (4, BANNERS), "GARDEN": (4, GARDEN), "TOYBOX": (4, TOYBOX),
         "THEME": (3, THEME), "THEME_2": (3, THEME_2), "HILLS": (3, HILLS), "STARS": (3, STARS),
         "MARCH": (4, MARCH), "MARCH_2": (4, MARCH_2), "VOLLEY": (4, VOLLEY), "WATCH": (4, WATCH),
         "RIDE": (6, RIDE), "RIDE_2": (6, RIDE_2), "LOOKOUT": (6, LOOKOUT), "GATE": (6, GATE),
         "DOOM": (4, DOOM), "DOOM_2": (4, DOOM_2), "LAMENT": (4, LAMENT), "STORM": (4, STORM)}

# drums of the orchestra kit
BIG, SNARE, TAMBOURINE, CRASH = 36, 38, 54, 57

# ---------------------------------------------------------------- the tracks


def title():
    """The main menu: a fanfare for the castle in G major, 40 bars. The only track in a major key."""
    s = Score(96, 4, 40, 5, 2.8)
    s.tune("horns", 0, BANNERS[1], 0.6)                         # horns from far away, over held strings
    s.strings(0, BANNERS[0], 0.5, high=False)
    s.picks("harp", 0, BANNERS[0], "0.2.4.2.", 43, 0.5, hold=2)
    s.roll("snare", SNARE, 7, 0, 4, 0.6)
    s.tune("horns", 8, BANNERS[1], 0.85)                        # the gates open
    s.second("horns2", 8, BANNERS[1], BANNERS[0], 0.75)
    s.tune("trumpet", 8, BANNERS[1], 0.7, 12)
    s.strings(8, BANNERS[0], 0.75)
    s.ground("basses", 8, BANNERS[0], "1---5---", 31, 0.7)
    s.roots(8, BANNERS[0], "X.....xx", 0.75)
    s.hits("snare", SNARE, 8, 8, "x..ox.x.x..oxoxo", 0.6)
    s.hits("cymbal", CRASH, 8, 8, "X" + "." * 63, 0.7)
    s.tune("violins", 16, GARDEN[1], 0.7)                       # inside the walls
    s.second("violins2", 16, GARDEN[1], GARDEN[0], 0.6)
    s.strings(16, GARDEN[0], 0.55, high=False)
    s.picks("harp", 16, GARDEN[0], "02435342", 43, 0.6, hold=2)
    s.ground("pizzicato", 16, GARDEN[0], "1...5...", 43, 0.6)
    s.tune("flute", 24, TOYBOX[1], 0.65)                        # quiet, before the banners come back
    s.picks("harp", 24, TOYBOX[0], "0.2.4.5.", 43, 0.55, hold=3)
    s.strings(24, TOYBOX[0], 0.5, high=False)
    s.roll("timpani", 50, 31, 0, 4, 0.75)
    s.roll("snare", SNARE, 31, 2, 2, 0.7)
    s.tune("horns", 32, BANNERS[1], 0.9)
    s.second("horns2", 32, BANNERS[1], BANNERS[0], 0.8)
    s.tune("violins", 32, BANNERS[1], 0.8, 12)
    s.tune("trumpet", 32, BANNERS[1], 0.6, 12)
    s.strings(32, BANNERS[0], 0.8, high=False)
    s.ground("basses", 32, BANNERS[0], "1---5---", 31, 0.75)
    s.roots(32, BANNERS[0], "X.....xx", 0.8)
    s.hits("snare", SNARE, 32, 7, "x..ox.x.x..oxoxo", 0.6)
    s.hits("cymbal", CRASH, 32, 8, "X" + "." * 63, 0.75)
    return s


def road():
    """The map: a slow walk in three, 56 bars."""
    s = Score(84, 3, 56, 1, 2.8)
    s.picks("harp", 0, THEME[0], "0.2435", 38, 0.5, hold=3)
    s.tune("oboe", 0, THEME[1], 0.55)
    s.picks("harp", 8, THEME[0], "0.2435", 38, 0.55, hold=3)
    s.strings(8, THEME[0], 0.45, high=False)
    s.tune("flute", 8, THEME[1], 0.6)
    s.picks("harp", 16, THEME_2[0], "024354", 38, 0.6, hold=3)
    s.strings(16, THEME_2[0], 0.6)
    s.tune("flute", 16, THEME_2[1], 0.65)
    s.second("oboe", 16, THEME_2[1], THEME_2[0], 0.45)
    s.picks("harp", 24, HILLS[0], "0.2.4.", 41, 0.55, hold=3)
    s.strings(24, HILLS[0], 0.6, high=False)
    s.tune("celli_tune", 24, HILLS[1], 0.7, -12)
    s.picks("guitar", 32, STARS[0], "0.2.4.", 45, 0.5, hold=3)       # night
    s.hold("middle", 32, STARS[0], 53, 65, 0.4)
    s.tune("whistle", 32, STARS[1], 0.5)
    s.picks("harp", 40, HILLS[0], "024354", 41, 0.6, hold=3)
    s.strings(40, HILLS[0], 0.65, high=False)
    s.tune("violins", 40, HILLS[1], 0.65)
    s.second("violins2", 40, HILLS[1], HILLS[0], 0.55)
    s.ground("pizzicato", 40, HILLS[0], "1.....", 41, 0.6)
    s.picks("harp", 48, THEME_2[0], "024354", 38, 0.6, hold=3)
    s.strings(48, THEME_2[0], 0.6)
    s.tune("horns", 48, THEME_2[1], 0.45, -12)
    s.tune("flute", 48, THEME_2[1], 0.6)
    return s


def march():
    """The first fight track: the castle's own march, 48 bars."""
    s = Score(112, 4, 48, 2, 2.0)
    step = "11.11.11"
    drums = "X..x..x.X..x.xxx"
    snare = "..o...x...o.x.xx"

    def foot(bar, part, vel, line=step):
        s.ground("celli", bar, part[0], line, 38, vel, hold=0.6)
        s.ground("basses", bar, part[0], "1...1...", 28, vel, hold=0.9)

    foot(0, MARCH, 0.7)
    s.tune("horns", 0, MARCH[1], 0.75)
    s.hits("taiko", 48, 0, 8, drums, 0.7)
    s.hits("snare", SNARE, 0, 8, snare, 0.5)
    foot(8, MARCH_2, 0.8)
    s.tune("horns", 8, MARCH_2[1], 0.85)
    s.second("horns2", 8, MARCH_2[1], MARCH_2[0], 0.75)
    s.strings(8, MARCH_2[0], 0.65)
    s.hits("taiko", 48, 8, 8, drums, 0.8)
    s.hits("snare", SNARE, 8, 8, snare, 0.6)
    s.roots(8, MARCH_2[0], "X.......", 0.7)
    s.hits("cymbal", CRASH, 8, 8, "X" + "." * 63, 0.7)
    foot(16, VOLLEY, 0.75, "1-5-8-5-")
    s.tune("violins", 16, VOLLEY[1], 0.8, hold=0.95)
    s.hold("middle", 16, VOLLEY[0], 53, 64, 0.65)
    s.hold("horns2", 16, VOLLEY[0], 53, 62, 0.45)
    s.hits("taiko", 48, 16, 8, "X.....x.X..x..x.", 0.7)
    s.hits("snare", SNARE, 16, 8, "..o...o...o.oooo", 0.5)
    s.ground("celli", 24, WATCH[0], "1.1.1.1.", 38, 0.55, hold=0.5)     # holding their breath
    s.hold("tremolo", 24, WATCH[0], 62, 74, 0.5)
    s.tune("oboe", 24, WATCH[1], 0.7, -12)
    s.hits("taiko", 45, 24, 6, "x.....o.x...o.o.", 0.55)
    s.roll("snare", SNARE, 30, 0, 8, 0.8)
    s.roll("timpani", 45, 30, 0, 8, 0.85)
    foot(32, MARCH, 0.8)
    s.tune("trumpet", 32, MARCH[1], 0.75, 12)
    s.tune("horns", 32, MARCH[1], 0.8)
    s.hold("middle", 32, MARCH[0], 53, 64, 0.65)
    s.hits("taiko", 48, 32, 8, drums, 0.85)
    s.hits("snare", SNARE, 32, 8, snare, 0.6)
    s.hits("cymbal", CRASH, 32, 8, "X" + "." * 63, 0.8)
    foot(40, MARCH_2, 0.85)
    s.tune("horns", 40, MARCH_2[1], 0.9)
    s.second("horns2", 40, MARCH_2[1], MARCH_2[0], 0.8)
    s.tune("violins", 40, MARCH_2[1], 0.85, 12)
    s.hold("trombones", 40, MARCH_2[0], 48, 58, 0.6)
    s.strings(40, MARCH_2[0], 0.75, high=False)
    s.hits("taiko", 48, 40, 8, drums, 0.9)
    s.hits("snare", SNARE, 40, 8, snare, 0.65)
    s.roots(40, MARCH_2[0], "X.....x.", 0.8)
    return s


def ride():
    """The second fight track: riders at the gate, in a galloping six, 72 bars. A beat here is an eighth note."""
    s = Score(270, 6, 72, 3, 2.0)
    gallop = "1.11.1"

    def horse(bar, part, vel, line=gallop):
        s.ground("celli", bar, part[0], line, 40, vel, step=1, hold=0.6)
        s.ground("basses", bar, part[0], "1.....", 28, vel, step=1, hold=2)

    def hoofs(bar, vel, taiko="X.xx.xX.xxxx", big=True):
        s.hits("taiko", 48, bar, 8, taiko, vel, step=1)
        s.hits("tambourine", TAMBOURINE, bar, 8, "x.ox.o", vel, step=1)
        if big:
            s.hits("drum", BIG, bar, 8, "X...........", vel, step=1)

    horse(0, RIDE, 0.7)
    s.tune("violins", 0, RIDE[1], 0.7, hold=0.95)
    hoofs(0, 0.6, "x..x.o", big=False)
    horse(8, RIDE_2, 0.75)
    s.tune("violins", 8, RIDE_2[1], 0.8, hold=0.95)
    s.second("violins2", 8, RIDE_2[1], RIDE_2[0], 0.7)
    s.hold("middle", 8, RIDE_2[0], 53, 64, 0.6)
    hoofs(8, 0.75)
    horse(16, LOOKOUT, 0.75)
    s.tune("whistle", 16, LOOKOUT[1], 0.75)
    s.hold("horns2", 16, LOOKOUT[0], 52, 62, 0.55)
    s.strings(16, LOOKOUT[0], 0.6, high=False)
    hoofs(16, 0.7)
    horse(24, GATE, 0.7, "1.1...")                              # the horns call across the wall
    s.tune("horns", 24, GATE[1], 0.75)
    s.hold("tremolo", 24, GATE[0], 60, 72, 0.5)
    s.hits("taiko", 45, 24, 8, "X.....x...xx", 0.7, step=1)
    horse(32, GATE, 0.8)
    s.tune("horns", 32, GATE[1], 0.85)
    s.second("trombones", 32, GATE[1], GATE[0], 0.7)
    s.strings(32, GATE[0], 0.7)
    s.picks("violins2", 32, GATE[0], "234543", 57, 0.65, step=1, hold=0.8)
    hoofs(32, 0.8)
    s.hits("cymbal", CRASH, 32, 8, "X" + "." * 47, 0.7, step=1)
    s.tune("whistle", 40, RIDE[1], 0.65, 12)                     # one rider alone
    s.strum("guitar", 40, RIDE[0], "x..o.o", 45, 64, 0.6, step=1, hold=2)
    s.hits("taiko", 45, 40, 6, "x..o..", 0.55, step=1)
    for k in range(46, 48):
        s.hits("taiko", 48, k, 1, "xxxxXX", 0.8, step=1)
    horse(48, RIDE_2, 0.8)
    s.tune("violins", 48, RIDE_2[1], 0.85, hold=0.95)
    s.tune("horns", 48, RIDE_2[1], 0.65, -12)
    s.hold("middle", 48, RIDE_2[0], 53, 64, 0.65)
    hoofs(48, 0.85)
    horse(56, LOOKOUT, 0.8)
    s.tune("violins", 56, LOOKOUT[1], 0.85)
    s.second("violins2", 56, LOOKOUT[1], LOOKOUT[0], 0.75)
    s.hold("horns", 56, LOOKOUT[0], 52, 62, 0.6)
    s.strings(56, LOOKOUT[0], 0.7, high=False)
    hoofs(56, 0.8)
    horse(64, RIDE_2, 0.85)
    s.tune("violins", 64, RIDE_2[1], 0.9, 12, hold=0.95)
    s.tune("horns", 64, RIDE_2[1], 0.85)
    s.hold("trombones", 64, RIDE_2[0], 48, 58, 0.6)
    hoofs(64, 0.95)
    s.hits("cymbal", CRASH, 64, 8, "X" + "." * 47, 0.8, step=1)
    return s


def doom():
    """The boss: a grinding low line, brass, choir and every drum there is, 56 bars."""
    s = Score(126, 4, 56, 4, 2.6)
    grind = "11811581"
    war = "X..X..X.X..X..xx"
    crash = "X" + "." * 63

    def under(bar, part, vel):
        s.ground("celli", bar, part[0], grind, 38, vel, hold=0.65)
        s.ground("basses", bar, part[0], "1.1.1.1.", 26, vel, hold=0.8)

    under(0, DOOM, 0.75)
    s.tune("trombones", 0, DOOM[1], 0.7, -12)
    s.tune("horns", 0, DOOM[1], 0.75)
    s.hits("taiko", 45, 0, 8, war, 0.8)
    s.hits("bells", 50, 0, 8, crash[:32], 0.6)
    under(8, DOOM_2, 0.85)
    s.tune("trombones", 8, DOOM_2[1], 0.8, -12)
    s.tune("horns", 8, DOOM_2[1], 0.85)
    s.hold("choir", 8, DOOM_2[0], 53, 70, 0.75)
    s.hits("taiko", 45, 8, 8, war, 0.9)
    s.roots(8, DOOM_2[0], "X...x.xx", 0.8)
    s.hits("cymbal", CRASH, 8, 8, crash, 0.8)
    s.hold("choir", 16, LAMENT[0], 50, 65, 0.6)                  # the rampart theme, under siege
    s.strings(16, LAMENT[0], 0.55, high=False)
    s.picks("harp", 16, LAMENT[0], "0.2.4.2.", 38, 0.55, hold=3)
    s.tune("oboe", 16, LAMENT[1], 0.7)
    s.hits("drum", BIG, 16, 8, "X.......x.......", 0.7)
    under(24, STORM, 0.85)
    s.picks("violins2", 24, STORM[0], "0123432101234321", 57, 0.7, step=0.25, hold=0.24)
    s.tune("trombones", 24, STORM[1], 0.9, -12)
    s.tune("horns", 24, STORM[1], 0.9)
    s.hits("taiko", 45, 24, 6, "X..x..x.", 0.85)
    s.hits("snare", SNARE, 24, 6, "..xx..xx..xx.xxx", 0.6)
    s.roll("timpani", 45, 30, 0, 8, 0.95)
    s.roll("snare", SNARE, 30, 0, 8, 0.85)
    under(32, DOOM, 0.85)
    s.tune("horns", 32, DOOM[1], 0.9)
    s.tune("trombones", 32, DOOM[1], 0.85, -12)
    s.tune("violins", 32, DOOM[1], 0.85, 12)
    s.hold("choir", 32, DOOM[0], 53, 70, 0.8)
    s.hits("taiko", 45, 32, 8, war, 0.95)
    s.roots(32, DOOM[0], "X...x.xx", 0.85)
    s.hits("cymbal", CRASH, 32, 8, crash, 0.9)
    s.tune("violins", 40, LAMENT[1], 0.8)
    s.second("violins2", 40, LAMENT[1], LAMENT[0], 0.7)
    s.strings(40, LAMENT[0], 0.7, high=False)
    s.hold("choir", 40, LAMENT[0], 50, 65, 0.65)
    s.ground("celli", 40, LAMENT[0], "1.1.5.1.", 38, 0.7, hold=0.7)
    s.hits("taiko", 45, 40, 8, "X.....x.x...x.x.", 0.75)
    under(48, DOOM_2, 0.9)
    s.tune("horns", 48, DOOM_2[1], 0.95)
    s.second("horns2", 48, DOOM_2[1], DOOM_2[0], 0.85)
    s.tune("trombones", 48, DOOM_2[1], 0.9, -12)
    s.tune("trumpet", 48, DOOM_2[1], 0.75)
    s.hold("tremolo", 48, DOOM_2[0], 62, 74, 0.75)
    s.hold("choir", 48, DOOM_2[0], 53, 70, 0.85)
    s.hits("taiko", 45, 48, 8, war, 1.0)
    s.roots(48, DOOM_2[0], "X...x.xx", 0.9)
    s.hits("cymbal", CRASH, 48, 8, crash, 0.9)
    return s


def snow():
    """The Frozen Keep's map: still air and snow, 40 bars."""
    s = Score(76, 4, 40, 11, 3.8)
    s.hold("high", 0, FROST[0], 64, 76, 0.45)
    s.hold("middle", 0, FROST[0], 53, 62, 0.4)
    s.picks("harp", 0, FROST[0], "0...2...", 40, 0.45, hold=4)
    s.tune("celesta", 0, FROST[1], 0.6)
    s.picks("harp", 8, FROST_2[0], "0.2.4.3.", 40, 0.5, hold=4)
    s.strings(8, FROST_2[0], 0.5)
    s.tune("flute", 8, FROST_2[1], 0.6)
    s.second("oboe", 8, FROST_2[1], FROST_2[0], 0.4)
    s.hold("tremolo", 16, AURORA[0], 67, 79, 0.4)               # lights over the ice
    s.strings(16, AURORA[0], 0.45, high=False)
    s.tune("celli_tune", 16, AURORA[1], 0.65, -12)
    s.picks("celesta", 16, AURORA[0], "..4.5.3.", 60, 0.35, hold=2)
    s.hold("choir", 24, SNOWFALL[0], 55, 69, 0.45)              # nobody has walked here
    s.tune("glockenspiel", 24, SNOWFALL[1], 0.5)
    s.tune("celesta", 24, SNOWFALL[1], 0.5)
    s.picks("harp", 24, SNOWFALL[0], "0.......", 40, 0.35, hold=8)
    s.picks("harp", 32, FROST_2[0], "02435342", 40, 0.55, hold=4)
    s.strings(32, FROST_2[0], 0.6, high=False)
    s.tune("violins", 32, FROST_2[1], 0.65)
    s.tune("horns2", 32, FROST_2[1], 0.4, -12)
    s.tune("celesta", 32, FROST_2[1], 0.4)
    s.ground("pizzicato", 32, FROST_2[0], "1...5...", 40, 0.5)
    return s


def wolves():
    """The Frozen Keep's first fight track: a pack on the run, 56 bars."""
    s = Score(138, 4, 56, 12, 2.4)
    run = "11.111.1"
    paws = "X..x..x...x.x..."

    def pack(bar, part, vel):
        s.ground("celli", bar, part[0], run, 40, vel, hold=0.55)
        s.ground("basses", bar, part[0], "1...1...", 28, vel, hold=0.9)

    def ice(bar, part, vel):
        s.picks("violins2", bar, part[0], "2343234323432343", 57, vel, step=0.25, hold=0.24)

    pack(0, WOLVES, 0.7)
    s.tune("violins", 0, WOLVES[1], 0.75, hold=0.95)
    s.hits("taiko", 45, 0, 8, paws, 0.65)
    pack(8, WOLVES_2, 0.8)
    s.tune("violins", 8, WOLVES_2[1], 0.8, hold=0.95)
    s.tune("glockenspiel", 8, WOLVES_2[1], 0.5)
    s.second("horns2", 8, WOLVES_2[1], WOLVES_2[0], 0.5)
    s.hold("middle", 8, WOLVES_2[0], 53, 64, 0.6)
    s.hits("taiko", 48, 8, 8, paws, 0.8)
    s.hits("snare", SNARE, 8, 8, "....x..o....x.oo", 0.5)
    pack(16, HOWL, 0.75)                                         # the pack calls
    ice(16, HOWL, 0.55)
    s.tune("horns", 16, HOWL[1], 0.8)
    s.hits("taiko", 48, 16, 8, "X.....x.X.......", 0.75)
    s.hits("cymbal", CRASH, 16, 8, "X" + "." * 63, 0.6)
    s.hold("tremolo", 24, STALK[0], 64, 76, 0.5)                 # eyes in the dark
    s.ground("pizzicato", 24, STALK[0], "1..1..1.", 40, 0.6, hold=0.5)
    s.tune("celesta", 24, STALK[1], 0.7)
    s.hits("taiko", 45, 24, 6, "x.....o.........", 0.55)
    s.roll("timpani", 47, 30, 0, 8, 0.85)
    s.roll("snare", SNARE, 31, 0, 4, 0.75)
    pack(32, HOWL, 0.85)
    ice(32, HOWL, 0.65)
    s.tune("horns", 32, HOWL[1], 0.9)
    s.second("trombones", 32, HOWL[1], HOWL[0], 0.7)
    s.hold("choir", 32, HOWL[0], 55, 69, 0.65)
    s.hits("taiko", 48, 32, 8, paws, 0.85)
    s.roots(32, HOWL[0], "X.....x.", 0.75)
    s.hits("cymbal", CRASH, 32, 8, "X" + "." * 63, 0.75)
    pack(40, WOLVES, 0.8)
    s.tune("violins", 40, WOLVES[1], 0.85, hold=0.95)
    s.tune("whistle", 40, WOLVES[1], 0.5)
    s.hold("middle", 40, WOLVES[0], 53, 64, 0.6)
    s.hits("taiko", 48, 40, 8, paws, 0.8)
    s.hits("snare", SNARE, 40, 8, "....x..o....x.oo", 0.55)
    pack(48, WOLVES_2, 0.85)
    s.tune("violins", 48, WOLVES_2[1], 0.9, hold=0.95)
    s.tune("horns", 48, WOLVES_2[1], 0.75, -12)
    s.tune("glockenspiel", 48, WOLVES_2[1], 0.55)
    s.strings(48, WOLVES_2[0], 0.7, high=False)
    s.hits("taiko", 48, 48, 8, paws, 0.9)
    s.hits("snare", SNARE, 48, 8, "....x..o....x.oo", 0.6)
    s.roots(48, WOLVES_2[0], "X.....x.", 0.8)
    s.hits("cymbal", CRASH, 48, 8, "X" + "." * 63, 0.8)
    return s


def mammoth():
    """The Frozen Keep's second fight track: something heavy comes through the snow, in three, 64 bars."""
    s = Score(126, 3, 64, 13, 2.6)
    stomp = "X...x."

    def feet(bar, part, vel, drums=True):
        s.ground("tuba", bar, part[0], "1---5-", 35, vel, hold=0.8)
        s.ground("basses", bar, part[0], "1.1.1.", 28, vel, hold=0.8)
        s.ground("celli", bar, part[0], "1.5.5.", 38, vel, hold=0.7)
        if drums:
            s.hits("taiko", 43, bar, 8, stomp, vel)
            s.hits("drum", BIG, bar, 8, "X.....", vel)

    def swirl(bar, part, vel):
        s.picks("violins2", bar, part[0], "012343210123", 59, vel, step=0.25, hold=0.24)

    feet(0, MAMMOTH, 0.7)
    s.tune("trombones", 0, MAMMOTH[1], 0.75)
    feet(8, MAMMOTH_2, 0.8)
    s.tune("horns", 8, MAMMOTH_2[1], 0.8)
    s.second("trombones", 8, MAMMOTH_2[1], MAMMOTH_2[0], 0.7)
    s.hold("middle", 8, MAMMOTH_2[0], 53, 64, 0.6)
    feet(16, BLIZZARD, 0.75)                                     # the wind gets up
    swirl(16, BLIZZARD, 0.6)
    s.tune("violins", 16, BLIZZARD[1], 0.8)
    s.hold("horns2", 16, BLIZZARD[0], 54, 64, 0.5)
    s.hits("snare", SNARE, 16, 8, "..x.xo", 0.5)
    s.hold("tremolo", 24, DRIFT[0], 62, 74, 0.45)                # and drops
    s.tune("celesta", 24, DRIFT[1], 0.7)
    s.tune("oboe", 24, DRIFT[1], 0.5, -12)
    s.ground("pizzicato", 24, DRIFT[0], "1.5.5.", 40, 0.55)
    s.hits("taiko", 43, 24, 6, "x.....", 0.55)
    s.roll("timpani", 42, 30, 0, 6, 0.85)
    feet(32, MAMMOTH, 0.85)
    s.tune("trombones", 32, MAMMOTH[1], 0.85)
    s.tune("horns", 32, MAMMOTH[1], 0.8)
    s.hold("choir", 32, MAMMOTH[0], 54, 67, 0.65)
    s.roots(32, MAMMOTH[0], "X...xx", 0.75)
    s.hits("cymbal", CRASH, 32, 8, "X" + "." * 47, 0.7)
    feet(40, MAMMOTH_2, 0.85)
    s.tune("horns", 40, MAMMOTH_2[1], 0.85)
    s.tune("violins", 40, MAMMOTH_2[1], 0.8, 12)
    s.strings(40, MAMMOTH_2[0], 0.65, high=False)
    s.hits("snare", SNARE, 40, 8, "..x.xo", 0.5)
    feet(48, BLIZZARD, 0.85)
    swirl(48, BLIZZARD, 0.7)
    s.tune("violins", 48, BLIZZARD[1], 0.9)
    s.tune("horns", 48, BLIZZARD[1], 0.7, -12)
    s.tune("glockenspiel", 48, BLIZZARD[1], 0.5)
    s.strings(48, BLIZZARD[0], 0.7, high=False)
    s.hits("snare", SNARE, 48, 8, "..x.xo", 0.6)
    s.hits("cymbal", CRASH, 48, 8, "X" + "." * 47, 0.75)
    feet(56, MAMMOTH_2, 0.95)
    s.tune("horns", 56, MAMMOTH_2[1], 0.95)
    s.tune("trumpet", 56, MAMMOTH_2[1], 0.75)
    s.second("trombones", 56, MAMMOTH_2[1], MAMMOTH_2[0], 0.85)
    s.hold("choir", 56, MAMMOTH_2[0], 54, 67, 0.75)
    s.hold("tremolo", 56, MAMMOTH_2[0], 62, 74, 0.6)
    s.roots(56, MAMMOTH_2[0], "X...xx", 0.85)
    s.hits("cymbal", CRASH, 56, 8, "X" + "." * 47, 0.85)
    return s


def dragon():
    """The Frost Dragon: a limping five, brass and choir, with the frost theme in the middle, 56 bars."""
    s = Score(150, 5, 56, 14, 3.2)
    grind = "11.11.1.8."
    war = "X..X..X.x."
    crash = "X" + "." * 79

    def under(bar, part, vel):
        s.ground("celli", bar, part[0], grind, 40, vel, hold=0.65)
        s.ground("basses", bar, part[0], "1.....1...", 28, vel, hold=1.8)
        s.ground("tuba", bar, part[0], "1-----1---", 35, vel, hold=0.7)

    under(0, DRAGON, 0.75)
    s.tune("trombones", 0, DRAGON[1], 0.75, -12)
    s.tune("horns", 0, DRAGON[1], 0.75)
    s.hits("taiko", 43, 0, 8, war, 0.8)
    s.hits("bells", 52, 0, 8, crash[:40], 0.6)
    under(8, DRAGON_2, 0.85)
    s.tune("trombones", 8, DRAGON_2[1], 0.8, -12)
    s.tune("horns", 8, DRAGON_2[1], 0.85)
    s.hold("choir", 8, DRAGON_2[0], 55, 71, 0.75)
    s.hits("taiko", 43, 8, 8, war, 0.9)
    s.roots(8, DRAGON_2[0], "X.....x.x.", 0.8)
    s.hits("cymbal", CRASH, 8, 8, crash, 0.8)
    s.hold("choir", 16, FROZEN[0], 55, 67, 0.5)                  # everything freezes
    s.hold("tremolo", 16, FROZEN[0], 67, 79, 0.45)
    s.tune("celesta", 16, FROZEN[1], 0.7, 12)
    s.tune("glockenspiel", 16, FROZEN[1], 0.45, 12)
    s.picks("harp", 16, FROZEN[0], "0..2..4.3.", 40, 0.5, hold=3)
    s.hits("drum", BIG, 16, 8, "X.........", 0.6)
    under(24, BREATH, 0.85)                                      # it draws breath
    s.picks("violins2", 24, BREATH[0], "01234321012343210123", 57, 0.7, step=0.25, hold=0.24)
    s.tune("trombones", 24, BREATH[1], 0.9, -12)
    s.tune("horns", 24, BREATH[1], 0.9)
    s.hits("taiko", 43, 24, 6, "X..x..x...", 0.85)
    s.hits("snare", SNARE, 24, 6, "..x..x.xxx", 0.55)
    s.roll("timpani", 47, 30, 0, 10, 0.95)
    s.roll("snare", SNARE, 30, 0, 10, 0.8)
    under(32, DRAGON, 0.85)
    s.tune("horns", 32, DRAGON[1], 0.9)
    s.tune("trombones", 32, DRAGON[1], 0.85, -12)
    s.tune("violins", 32, DRAGON[1], 0.85, 12)
    s.hold("choir", 32, DRAGON[0], 55, 71, 0.8)
    s.hits("taiko", 43, 32, 8, war, 0.95)
    s.roots(32, DRAGON[0], "X.....x.x.", 0.85)
    s.hits("cymbal", CRASH, 32, 8, crash, 0.9)
    s.tune("violins", 40, FROZEN[1], 0.85, 12)
    s.second("violins2", 40, FROZEN[1], FROZEN[0], 0.7)
    s.strings(40, FROZEN[0], 0.7, high=False)
    s.hold("choir", 40, FROZEN[0], 55, 67, 0.65)
    s.ground("celli", 40, FROZEN[0], "1..1..5.5.", 40, 0.7, hold=0.7)
    s.ground("basses", 40, FROZEN[0], "1-----1---", 28, 0.7)
    s.hits("taiko", 43, 40, 8, "X.....x...", 0.75)
    under(48, DRAGON_2, 0.9)
    s.tune("horns", 48, DRAGON_2[1], 0.95)
    s.second("horns2", 48, DRAGON_2[1], DRAGON_2[0], 0.85)
    s.tune("trombones", 48, DRAGON_2[1], 0.9, -12)
    s.tune("trumpet", 48, DRAGON_2[1], 0.75)
    s.hold("tremolo", 48, DRAGON_2[0], 64, 76, 0.75)
    s.hold("choir", 48, DRAGON_2[0], 55, 71, 0.85)
    s.hits("taiko", 43, 48, 8, war, 1.0)
    s.roots(48, DRAGON_2[0], "X.....x.x.", 0.9)
    s.hits("cymbal", CRASH, 48, 8, crash, 0.9)
    return s


# file: (loudness in dB of the loudest three seconds, maker). The sound effects have to stay clear on top.
TRACKS = {"menu": (-22.5, title), "map": (-24.0, road), "fight_1": (-21.5, march), "fight_2": (-21.5, ride), "boss": (-20.0, doom),
          "frozen_map": (-24.0, snow), "frozen_fight_1": (-21.5, wolves), "frozen_fight_2": (-21.5, mammoth), "frozen_boss": (-20.0, dragon)}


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
                    "-fflags", "+bitexact", "-flags:a", "+bitexact", "-c:a", "libvorbis", "-q:a", "4", path], input=s.T.astype("<f4").tobytes(), check=True)
    print("%-8s %.1f s  peak %5.1f dB  %d kB" % (name, s.shape[1] / SR, 20 * np.log10(np.abs(s).max()), os.path.getsize(path) // 1024))


def main():
    check()
    if "--check" in sys.argv:
        return
    os.makedirs(OUT, exist_ok=True)
    for name in [a for a in sys.argv[1:] if a != "-v"] or TRACKS:
        loud, make = TRACKS[name]
        write(name, loud, make().mixed("-v" in sys.argv))


if __name__ == "__main__":
    main()
