"""The area cutscenes' music (owner, 2026-12-03: "Yes, new music"; 2026-12-04:
"make the music for sound auditions"): one short score per area, each scored to
its own cutscene's shots the way `story_theme.py` scores King Bloblin's.
Original, made from scratch with the Mossy Glade and boss themes' voices
(`glade_theme.py`, `boss_theme.py`); each ends on the heroes with a quote of
the title theme "Soar", like the King's.

    python -I area_cutscene_themes.py <out_dir> [area ...]

Cue times come from `Config/AreaCutscenes/<Area>.luau` once an area is ported;
before that, from DRAFT below (the holds its Claude Design brief asked for).
The music starts with the cutscene's clock, `lead` seconds before the first
frame (`UI/StoryCutscene`), and rings on into the black.

Two takes each, the same score in two voicings:
  a  Orchestral: flute and ocarina, harp, pizzicato, strings, brass, bells.
  b  Chip: the pulse lead and chip arpeggios, a triangle bass, over the same
     strings, brass and drums.

  Thornwood        "The Twang" (E minor): a tiptoeing pizzicato, the strand's
                   twang, tremolo up the shiver, a heartbeat at the web, a bell
                   for each pair of eyes opening, a stinger behind them.
  DrownedVillage   "The Bell" (D major, then D minor): a warm harp village and
                   the bell's four-note tune; the flood; the tune tolled lower
                   for each passing age; an ocarina under the moon; BONG.
  BogheartCaverns  "The Island" (A minor, F major at the lake): dripping harp,
                   glowcaps lit one bell at a time, two deep gulps, lily-pad
                   hops, a breath, and the island opening its eyes.
  WindsweptCliffs  "The Bridge" (C minor): storm ostinato, a falling plank, a
                   lightning stab, then dead silence until the Roc rises.
  FrostpeakPass    "The Sneeze" (D minor, comic): a shivering plod, "ah... ah...",
                   ACHOO and its echo, chest thumps, a gallop from the avalanche,
                   and a "bum-bum" at the end.
"""
import json
import os
import re
import sys

import numpy as np
from scipy import signal

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import glade_theme as g  # noqa: E402
import boss_theme as b  # noqa: E402

SR = g.SR
HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
LEAD = 0.9
BLACK = 0.8
TARGET_LUFS = -18.0
TAKES = {"a": "Orchestral", "b": "Chip"}

# (shot, [frame holds]) in play order, as each area's Design brief timed them
DRAFT = {
    "DrownedVillage": [
        ("LongAgo", [2.0]), ("Crab", [0.9, 1.1]), ("Flood", [1.0, 1.0]), ("Rising", [0.9, 1.0]),
        ("Fall", [0.9, 1.1]), ("Sunk", [1.6]), ("Years", [0.8, 0.8, 1.2]), ("Now", [2.0]),
        ("Shore", [1.4]), ("Ripples", [1.4]), ("StepBack", [1.0]), ("Zombies", [0.9, 1.1]),
        ("Bulge", [1.2]), ("Burst", [0.8, 1.4]), ("Bong", [1.6]), ("Ready", [2.0]),
    ],
    "BogheartCaverns": [
        ("Crack", [1.8]), ("Climb", [1.0, 1.2]), ("Dark", [1.6]), ("Glowcaps", [1.0, 1.4]),
        ("Gulp", [1.0, 1.0]), ("Again", [1.4]), ("Lake", [2.2]), ("Hop", [0.8, 1.0]),
        ("Breath", [1.6]), ("Pearl", [1.2]), ("Shift", [1.0]), ("Eyes", [1.4]),
        ("Rise", [1.0, 1.2]), ("Slide", [0.8, 0.9]), ("Swallow", [1.6]), ("Brace", [2.0]),
    ],
    "WindsweptCliffs": [
        ("Storm", [2.4]), ("Cross", [1.1, 1.1]), ("Wind", [1.0, 1.0]), ("Plank", [1.6]),
        ("Flash", [1.0, 0.6]), ("Gone", [1.4]), ("Still", [1.8]), ("Part", [1.4]),
        ("Rise", [1.0, 1.4]), ("Eye", [1.8]), ("Screech", [1.6]), ("Throw", [0.9, 1.0]),
        ("Soar", [1.8]), ("Up", [2.2]),
    ],
    "FrostpeakPass": [
        ("Trudge", [2.4]), ("Twitch", [0.9, 1.1]), ("Achoo", [1.0]), ("Echo", [1.8]),
        ("Mound", [1.6]), ("Eyes", [1.2]), ("Stand", [1.0, 1.4]), ("Roar", [1.0, 1.6]),
        ("Avalanche", [1.0, 1.4]), ("Glare", [1.8]), ("Run", [0.9, 1.0]), ("Dive", [0.9, 1.2]),
        ("Buried", [2.6]),
    ],
}
AREAS = ["Thornwood", "DrownedVillage", "BogheartCaverns", "WindsweptCliffs", "FrostpeakPass"]


def shots_of(area):
    path = os.path.join(REPO, "src", "shared", "Config", "AreaCutscenes", f"{area}.luau")
    if not os.path.exists(path):
        return DRAFT[area], "draft"
    src = open(path, encoding="utf-8").read()
    block = src[src.index("local shots"):]
    block = block[: block.index("\n}\n")]
    out = []
    for chunk in block.split('name = "')[1:]:
        out.append((chunk[: chunk.index('"')], [float(h) for h in re.findall(r"hold = ([\d.]+)", chunk)]))
    return out, "config"


def cue_times(area):
    """Each shot's start, each of its frames' starts, when the frames end and
    when the black has held (seconds on the music's clock)."""
    shots, source = shots_of(area)
    starts, frames, at = {}, {}, LEAD
    for name, holds in shots:
        starts[name] = at
        frames[name] = []
        for h in holds:
            frames[name].append(at)
            at += h
    return starts, frames, at, at + BLACK, source


class Mix:
    def __init__(self, seconds):
        self.n = int(SR * seconds)
        self.buses = {}
        self.gates = []  # (from, to): everything cut dead, tails and reverb too

    def cut(self, t0, t1):
        self.gates.append((t0, t1))

    def add(self, bus, t, x, pan=0.0):
        if bus not in self.buses:
            self.buses[bus] = np.zeros((self.n, 2))
        i = int(SR * max(0.0, t))
        if i >= self.n:
            return
        x = x[: self.n - i]
        left, right = np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4)
        self.buses[bus][i : i + len(x), 0] += x * left
        self.buses[bus][i : i + len(x), 1] += x * right


# ---------- notes and voices ----------

def M(name):
    return g.midi(name)


def N(name):
    return g.hz(g.midi(name))


class Take:
    key = "a"


def lead(f, dur, vel):
    if Take.key == "a":
        return g.flute(f, dur, vel)
    return g.pulse(f, dur, vel, duty=0.25, gate=0.92)


def lead2(f, dur, vel):
    if Take.key == "a":
        return g.ocarina(f, dur, vel)
    return g.pulse(f, dur, vel, duty=0.5, gate=0.92)


def pluck(m, vel):
    if Take.key == "a":
        return g.harp(m, vel)
    return g.pulse(g.hz(m), 0.16, vel, duty=0.125, gate=0.9)


def bass(f, dur, vel):
    if Take.key == "a":
        return g.pizz(f, dur, vel)
    return g.triangle(f, max(dur, 0.12), vel)


def tremolo(f, dur, vel, rate=11.0):
    x = g.strings(f, dur, vel)
    t = np.arange(len(x)) / SR
    return x * (0.62 + 0.38 * np.sin(2 * np.pi * rate * t))


def twang(f, vel):
    """A thick strand plucked: a low string whose pitch wobbles as it shivers."""
    t = g.t_of(1.8)
    fm = f * (1 + 0.035 * np.exp(-t / 0.45) * np.sin(2 * np.pi * 6.5 * t))
    ph = 2 * np.pi * np.cumsum(fm) / SR
    x = sum(np.exp(-(1.2 + 0.9 * k) * t) * np.sin((k + 1) * ph) / (k + 1) for k in range(6))
    x[:60] *= np.linspace(0, 1, 60)
    return vel * x / np.abs(x).max()


def gulp(vel, f0=150.0, f1=42.0, dur=0.7):
    """A deep swallow: a round tone falling into the floor."""
    t = g.t_of(dur)
    f = f1 + (f0 - f1) * np.exp(-t / 0.11)
    ph = 2 * np.pi * np.cumsum(f) / SR
    x = np.sin(ph) + 0.3 * np.sin(2 * ph)
    env = np.minimum(t / 0.025, 1) * np.exp(-t / 0.28)
    return vel * x * env


def swelled(x, a=0.25, z=1.0):
    return x * np.linspace(a, z, len(x))


# ---------- gestures ----------

def pad(mix, t, dur, names, vel, bus="pad", pan=0.0, voice=None):
    for name in names:
        mix.add(bus, t, (voice or g.strings)(N(name), dur, vel), pan=pan)


def swell(mix, t, dur, names, vel, a=0.2, z=1.0, bus="pad"):
    for name in names:
        mix.add(bus, t, swelled(g.strings(N(name), dur, vel), a, z))


def line(mix, t, text, beat, voice, vel, bus="lead", pan=0.1, legato=0.95):
    """A melody: "E5:1 r:.5 G5:.5" in beats of `beat` seconds."""
    at = t
    for tok in text.split():
        name, beats = tok.split(":")
        dur = float(beats) * beat
        if name != "r":
            mix.add(bus, at, voice(N(name), dur * legato, vel), pan=pan)
        at += dur
    return at


def plucks(mix, t, names, step, vel, bus="harp", pan=-0.25):
    for i, name in enumerate(names.split()):
        if name != "r":
            mix.add(bus, t + i * step, pluck(M(name), vel), pan=pan)


def arp(mix, t, until, names, step, vel, bus="harp", pan=-0.25):
    names = names.split()
    i = 0
    while t + i * step < until - 0.02:
        name = names[i % len(names)]
        if name != "r":
            mix.add(bus, t + i * step, pluck(M(name), vel), pan=pan)
        i += 1


def walk(mix, t, until, names, step, vel):
    names = names.split()
    i = 0
    while t + i * step < until - 0.02:
        name = names[i % len(names)]
        if name != "r":
            mix.add("bass", t + i * step, bass(N(name), step * 0.9, vel))
        i += 1


def drive(mix, t, until, names, step, vel):
    """Staccato low strings in even steps (the boss theme's ostinato)."""
    names = names.split()
    i = 0
    while t + i * step < until - 0.02:
        name = names[i % len(names)]
        if name != "r":
            mix.add("low", t + i * step, b.ostinato(N(name), step, vel))
        i += 1


def gliss(mix, t, names, dur, vel, bus="harp", pan=0.2):
    names = names.split()
    for i, name in enumerate(names):
        mix.add(bus, t + i * dur / len(names), pluck(M(name), vel), pan=pan)


def hit(mix, t, vel):
    mix.add("taiko", t, g.taiko(vel))


def roll(mix, t, dur, v0, v1, step=0.07):
    k = int(dur / step)
    for i in range(k):
        mix.add("taiko", t + i * step + g.rng.uniform(0, 0.01), g.taiko(v0 + (v1 - v0) * i / max(1, k - 1)))


def crash(mix, t, vel):
    mix.add("cym", t, b.crash(vel))


def brass(mix, t, dur, names, vel, pan=0.0):
    for name in names:
        mix.add("brass", t, b.brass(N(name), dur, vel), pan=pan)


def bells(mix, t, names, vel, step=0.0, pan=0.0):
    for i, name in enumerate(names.split()):
        mix.add("bells", t + i * step, g.bell(N(name), vel), pan=pan)


def soar(mix, t, until, text, chords, vel=0.42):
    """The heroes' moment: "Soar" quoted on the lead, over held chords and a
    harp (or chip) arpeggio; `text` is two bars of four beats."""
    beat = (until - t) / 8
    line(mix, t, text, beat, lead, vel)
    for k, (root, triad) in enumerate(chords):
        t0 = t + k * 4 * beat
        pad(mix, t0, 4 * beat, triad, 0.15)
        mix.add("bass", t0, bass(N(root), 4 * beat, 0.45))
        arp(mix, t0, t0 + 4 * beat, " ".join(n.replace("3", "5").replace("4", "5") for n in triad), beat / 2, 0.2)


# ---------- the five scores ----------

def thornwood(mix, s, fr, end):
    # Edge, Creep: a low drone and a tiptoeing pizzicato in E minor
    pad(mix, 0.15, fr["Twang"][1] - 0.15, ["E2", "B2"], 0.13)
    line(mix, s["Edge"] + 0.2, "E5:1.5 D5:.5 B4:2", 0.45, lead2, 0.3)
    walk(mix, s["Creep"], s["Poke"], "E2 r B2 r G2 r B2 F#2", 0.3, 0.34)
    for tt in (1.6, 3.4, 4.6):
        mix.add("harp", tt, pluck(M("B5"), 0.14), pan=g.rng.uniform(-0.5, 0.5))
    # Cocoon: the boarlet wriggles
    plucks(mix, s["Cocoon"] + 0.25, "B5 A#5 B5 A#5 B5", 0.11, 0.2, pan=0.3)
    # Poke: a held note leaning up
    pad(mix, s["Poke"], 0.8, ["B3"], 0.12)
    pad(mix, s["Poke"] + 0.8, fr["Twang"][1] - s["Poke"] - 0.8, ["C4"], 0.12)
    # Twang: the strand, on its second frame
    tw = fr["Twang"][1]
    mix.add("fx", tw, twang(N("E2"), 0.9))
    mix.add("harp", tw, pluck(M("E3"), 0.45))
    # Shiver: tremolo strings climb with the ride, a run chasing the pulse
    for i, note in enumerate(["E3", "G3", "B3", "E4"]):
        t0 = s["Shiver"] + i * 0.45
        mix.add("pad", t0, swelled(tremolo(N(note), s["Web"] - t0, 0.1 + 0.02 * i), 0.4, 1))
    gliss(mix, s["Shiver"] + 0.1, "E4 F#4 G4 A4 B4 C5 D5 E5 F#5 G5 A5 B5 C6 D6 E6", 2.0, 0.22)
    # Web, Leg: a dark chord and a heartbeat
    pad(mix, s["Web"], s["Eyes"] - s["Web"], ["E2", "B2", "G3"], 0.16)
    for tt in np.arange(s["Web"], s["Eyes"] - 0.2, 0.62):
        mix.add("bass", tt, bass(N("E2"), 0.3, 0.42))
        mix.add("bass", tt + 0.17, bass(N("E2"), 0.25, 0.26))
    # Eyes: a bell for each pair that opens
    for k, (tt, notes) in enumerate(zip(fr["Eyes"], ["B5", "B5 D6", "B5 D6 F6"])):
        bells(mix, tt, notes, 0.26 + 0.04 * k, step=0.05)
        hit(mix, tt, 0.12 + 0.05 * k)
    pad(mix, fr["Eyes"][2], s["Grin"] - fr["Eyes"][2] + 0.2, ["E4", "F4", "Bb4"], 0.09)
    # Grin: an ominous swell
    swell(mix, s["Grin"], s["Quiet"] - s["Grin"], ["E2", "C3", "G3"], 0.2, 0.3, 1)
    hit(mix, s["Grin"], 0.15)
    # Quiet: almost nothing; Thread: one pluck, then another
    pad(mix, s["Quiet"], s["Thread"] - s["Quiet"] + 0.4, ["B5"], 0.05)
    mix.add("harp", s["Thread"] + 0.08, pluck(M("E6"), 0.3), pan=0.4)
    mix.add("harp", s["Thread"] + 0.7, pluck(M("D6"), 0.2), pan=0.4)
    # Turn: creeping up by semitones
    notes = ["E3", "F3", "F#3", "G3", "G#3"]
    step = (s["Behind"] - s["Turn"]) / len(notes)
    for i, note in enumerate(notes):
        pad(mix, s["Turn"] + i * step, step + 0.25, [note, note.replace("3", "4")], 0.08 + 0.025 * i)
    # Behind: the stinger
    hit(mix, s["Behind"], 0.9)
    crash(mix, s["Behind"], 0.45)
    brass(mix, s["Behind"], 1.4, ["E3", "F3", "Bb3"], 0.4)
    for note in ("E5", "F5"):
        mix.add("pad", s["Behind"], tremolo(N(note), s["Shriek"] - s["Behind"], 0.08))
    # Shriek: the swell, a roll under it
    brass(mix, s["Shriek"], s["Ready"] - s["Shriek"], ["E2", "B2", "E3", "G3"], 0.32)
    swell(mix, s["Shriek"], s["Ready"] - s["Shriek"], ["E3", "G3", "B3", "E4"], 0.2, 0.5, 1)
    roll(mix, s["Shriek"], s["Ready"] - s["Shriek"] - 0.1, 0.12, 0.45)
    crash(mix, s["Shriek"], 0.5)
    # Ready: the heroes, driving
    drive(mix, s["Ready"], s["Sealed"], "E2 E2 E3 E2", 0.25, 0.4)
    beat = (s["Sealed"] - s["Ready"]) / 4
    line(mix, s["Ready"], "B4:1 G5:2 F#5:.5 E5:.5", beat, lead, 0.45)
    pad(mix, s["Ready"], 2 * beat, ["E3", "G3", "B3"], 0.15)
    pad(mix, s["Ready"] + 2 * beat, 2 * beat, ["C3", "E3", "G3"], 0.15)
    hit(mix, s["Ready"], 0.4)
    # Sealed: the webs zip shut; E minor to the black
    hit(mix, s["Sealed"], 0.7)
    crash(mix, s["Sealed"], 0.4)
    brass(mix, s["Sealed"], 1.2, ["E3", "B3", "E4", "G4"], 0.38)
    line(mix, s["Sealed"], "E5:1 B4:1 E5:2", 0.3, lead, 0.42)
    pad(mix, s["Sealed"], end - s["Sealed"] + 0.4, ["E2", "B2", "E3", "G3", "B3"], 0.16)
    gliss(mix, s["Sealed"] + 0.2, "E5 G5 B5 E6 G6 B6", 0.6, 0.18)
    mix.add("bass", s["Sealed"], bass(N("E2"), 1.6, 0.5))
    bells(mix, end - 0.1, "E6", 0.14)


def village(mix, s, fr, end):
    # Long ago: a warm harp village in D major
    arp(mix, 0.3, s["Flood"], "D4 F#4 A4 F#4 G4 B4 A4 E4", 0.25, 0.2)
    pad(mix, 0.3, s["Flood"] - 0.3, ["D3", "A3", "F#4"], 0.12)
    mix.add("bass", 0.3, bass(N("D2"), 1.6, 0.4))
    mix.add("bass", s["Crab"], bass(N("G2"), 1.6, 0.4))
    line(mix, s["LongAgo"] + 0.1, "A4:1 D5:1 F#5:1.5 E5:.5", 0.45, lead, 0.34)
    # the bell's tune, rung as it swings
    bells(mix, fr["Crab"][1], "F#5 D5 E5 A4", 0.3, step=0.26)
    # Flood: D minor, slower, bubbles
    pad(mix, s["Flood"], s["Fall"] - s["Flood"], ["D3", "A3", "F4"], 0.13)
    walk(mix, s["Flood"], s["Fall"], "D2 r A2 r F2 r A2 r", 0.32, 0.3)
    for tt in np.arange(s["Flood"] + 0.2, s["Fall"], 0.37):
        mix.add("harp", tt + g.rng.uniform(0, 0.12), pluck(M(g.rng.choice(["A5", "C6", "D6", "F6"])), 0.1), pan=g.rng.uniform(-0.6, 0.6))
    swell(mix, s["Rising"], s["Fall"] - s["Rising"], ["Bb3", "D4"], 0.12, 0.3, 1)
    # Fall: the tower leans, the bell drops
    swell(mix, s["Fall"], fr["Fall"][1] - s["Fall"], ["D3", "Eb3", "A3"], 0.14, 0.3, 1)
    splash = fr["Fall"][1]
    hit(mix, splash, 0.8)
    crash(mix, splash, 0.4)
    brass(mix, splash, 0.9, ["D2", "A2", "D3", "F3"], 0.34)
    gliss(mix, splash + 0.05, "D6 A5 F5 D5 A4 F4 D4", 0.5, 0.2)
    # Sunk: under the water, the tune slow and low
    pad(mix, s["Sunk"], s["Years"] - s["Sunk"] + 0.3, ["D2", "A2", "E3"], 0.12)
    plucks(mix, s["Sunk"] + 0.1, "F#3 D3 E3 A2", 0.38, 0.28)
    # Years: the tune tolled lower for each age, a ticking under it
    for k, tt in enumerate(fr["Years"]):
        low = ["F#4 D4 E4 A3", "F4 D4 E4 A3", "F4 D4 Eb4 G3"][k]
        bells(mix, tt, low, 0.24, step=0.16)
        pad(mix, tt, 0.8, [["D3", "A3"], ["Bb2", "F3"], ["G2", "D3"]][k], 0.12)
    for tt in np.arange(s["Years"], s["Now"], 0.2):
        mix.add("perc", tt, g.wood(0.18))
    # Now: the moonlit flood, an ocarina
    pad(mix, s["Now"], s["Ripples"] - s["Now"], ["D3", "A3", "F4"], 0.12)
    line(mix, s["Now"] + 0.2, "A4:1.5 F5:.5 E5:1 D5:1 C5:1.5 D5:.5 A4:2", 0.4, lead2, 0.36)
    mix.add("bass", s["Now"], bass(N("D2"), 1.6, 0.35))
    mix.add("bass", s["Shore"], bass(N("Bb1"), 1.4, 0.35))
    # Ripples: the bell's first note far below, tremolo above
    bells(mix, s["Ripples"], "F#4", 0.3)
    for note in ("A4", "D5"):
        mix.add("pad", s["Ripples"], tremolo(N(note), s["StepBack"] - s["Ripples"], 0.07))
    arp(mix, s["Ripples"], s["StepBack"], "D5 A5 F5 A5", 0.18, 0.12)
    # StepBack: a pluck and a jolt
    mix.add("bass", s["StepBack"], bass(N("D2"), 0.4, 0.5))
    hit(mix, s["StepBack"], 0.25)
    # Zombies: a low pulse building; Bulge: rising to the burst
    drive(mix, s["Zombies"], s["Burst"], "D2 D2 D2 A1", 0.25, 0.3)
    swell(mix, s["Zombies"], s["Burst"] - s["Zombies"], ["D3", "F3"], 0.12, 0.3, 1)
    notes = ["A3", "Bb3", "B3", "C4", "C#4"]
    step = (s["Burst"] - s["Bulge"]) / len(notes)
    for i, note in enumerate(notes):
        pad(mix, s["Bulge"] + i * step, step + 0.2, [note], 0.1 + 0.02 * i)
    roll(mix, s["Bulge"], s["Burst"] - s["Bulge"], 0.1, 0.4)
    # Burst: Old Tollcrab
    hit(mix, s["Burst"], 0.9)
    crash(mix, s["Burst"], 0.5)
    brass(mix, s["Burst"], fr["Burst"][1] - s["Burst"], ["D2", "A2", "D3", "F3"], 0.38)
    line(mix, fr["Burst"][1], "F4:1 D4:1 E4:1 A3:1", 0.35, lambda f, d, v: b.brass(f, d, v), 0.36, bus="brass")
    # Bong: the bell's tune, huge
    hit(mix, s["Bong"], 1.0)
    crash(mix, s["Bong"], 0.5)
    bells(mix, s["Bong"], "D4 D5", 0.5)
    brass(mix, s["Bong"], s["Ready"] - s["Bong"], ["D2", "A2", "D3", "F3", "A3"], 0.36)
    swell(mix, s["Bong"], s["Ready"] - s["Bong"], ["D4", "F4", "A4"], 0.18, 0.5, 1)
    bells(mix, s["Bong"] + 0.4, "F5 D5 E5 A4", 0.26, step=0.22)
    # Ready: "Soar", landing in D major
    soar(mix, s["Ready"], end, "A4:1 F5:2 E5:.5 D5:.5 D5:1 Bb4:1 A4:2",
         [("Bb1", ["Bb3", "D4", "F4"]), ("A1", ["A3", "C#4", "E4"])])
    pad(mix, end, 1.0, ["D3", "A3", "D4", "F#4"], 0.16)
    mix.add("bass", end, bass(N("D2"), 1.4, 0.45))
    bells(mix, end, "D6", 0.16)


def caverns(mix, s, fr, end):
    # Crack: a green shimmer, looking down
    pad(mix, 0.2, s["Climb"] - 0.2 + 0.3, ["A3", "E4", "B4"], 0.1)
    arp(mix, s["Crack"], s["Climb"], "E6 C6 A5 E5 B5 A5", 0.22, 0.14)
    # Climb: down the root, step by step
    plucks(mix, s["Climb"], "A3 G3 F3 E3 D3 C3 B2 A2", 0.27, 0.3)
    for tt in (s["Climb"] + 0.5, s["Climb"] + 1.4):
        mix.add("harp", tt, pluck(M("A6"), 0.1), pan=0.5)
    # Dark: a drone and the crystal's one note
    pad(mix, s["Dark"], s["Glowcaps"] - s["Dark"] + 0.3, ["A1", "E2"], 0.14)
    line(mix, s["Dark"] + 0.3, "E5:3", 0.4, lead2, 0.26)
    # Glowcaps: one bell each as they light, faster on the second frame
    for i, note in enumerate("A5 C6 E6 G6".split()):
        bells(mix, s["Glowcaps"] + 0.12 + i * 0.22, note, 0.2, pan=-0.4 + i * 0.25)
    for i, note in enumerate("A5 B5 C6 E6 G6 A6 B6".split()):
        bells(mix, fr["Glowcaps"][1] + 0.05 + i * 0.15, note, 0.16, pan=-0.5 + i * 0.16)
    pad(mix, s["Glowcaps"], s["Gulp"] - s["Glowcaps"], ["A2", "E3", "C4", "G4"], 0.11)
    # Gulp: the deep swallow, the water rising
    mix.add("fx", s["Gulp"], gulp(0.9))
    hit(mix, s["Gulp"], 0.3)
    mix.add("bass", fr["Gulp"][1], bass(N("A1"), 0.8, 0.4))
    arp(mix, fr["Gulp"][1], s["Again"], "A4 E5 A5 E5", 0.16, 0.12)
    # Again: another gulp; spores pop
    mix.add("fx", s["Again"], gulp(0.8, f0=130, f1=38))
    hit(mix, s["Again"], 0.3)
    for i, note in enumerate("E6 G6 D6 A6".split()):
        mix.add("harp", s["Again"] + 0.35 + i * 0.21, pluck(M(note), 0.14), pan=g.rng.uniform(-0.6, 0.6))
    pad(mix, s["Again"], s["Lake"] - s["Again"], ["A2", "E3", "F3"], 0.12)
    # Lake: wonder, in F major
    pad(mix, s["Lake"], s["Hop"] - s["Lake"] + 0.2, ["F2", "C3", "A3", "E4"], 0.15)
    arp(mix, s["Lake"], s["Hop"], "F4 A4 C5 E5 C5 A4", 0.18, 0.18)
    line(mix, s["Lake"] + 0.15, "C5:1 F5:1 A5:1.5 G5:.5 E5:1", 0.4, lead, 0.4)
    mix.add("bass", s["Lake"], bass(N("F2"), 1.6, 0.4))
    # Hop: bouncy, a splash on the second
    for tt in fr["Hop"]:
        plucks(mix, tt, "C4 F4 A4", 0.12, 0.28)
        mix.add("bass", tt, bass(N("F2"), 0.3, 0.4))
    gliss(mix, fr["Hop"][1] + 0.4, "C6 A5 F5 C5", 0.25, 0.16)
    # Breath: the moss rises and falls
    for note in ("F2", "C3", "A3"):
        x = g.strings(N(note), s["Pearl"] - s["Breath"], 0.16)
        x *= 0.3 + 0.7 * np.sin(np.linspace(0, np.pi, len(x)))
        mix.add("pad", s["Breath"], x)
    # Pearl: golden bells
    bells(mix, s["Pearl"] + 0.1, "A5 E6 A6", 0.2, step=0.2)
    pad(mix, s["Pearl"], s["Shift"] - s["Pearl"], ["D3", "A3", "F4"], 0.11)
    # Shift: a lurch
    hit(mix, s["Shift"], 0.5)
    plucks(mix, s["Shift"], "E3 C3 A2", 0.12, 0.35)
    mix.add("bass", s["Shift"], bass(N("A1"), 0.8, 0.5))
    # Eyes: they open
    hit(mix, s["Eyes"], 0.7)
    brass(mix, s["Eyes"], 1.2, ["A2", "Bb2", "E3"], 0.36)
    bells(mix, s["Eyes"], "E6 F6", 0.2, step=0.08)
    # Rise: Grandmother Gulp, out of the lake
    roll(mix, s["Rise"], s["Slide"] - s["Rise"] - 0.1, 0.15, 0.5)
    brass(mix, s["Rise"], fr["Rise"][1] - s["Rise"], ["A2", "E3"], 0.3)
    brass(mix, fr["Rise"][1], s["Slide"] - fr["Rise"][1], ["A2", "E3", "A3", "C4"], 0.36)
    swell(mix, s["Rise"], s["Slide"] - s["Rise"], ["A3", "C4", "E4"], 0.16, 0.3, 1)
    crash(mix, fr["Rise"][1], 0.4)
    # Slide: down her side, splash
    gliss(mix, s["Slide"], "A6 G6 E6 D6 C6 A5 G5 E5 D5 C5 A4", fr["Slide"][1] - s["Slide"], 0.2)
    hit(mix, fr["Slide"][1], 0.6)
    pad(mix, s["Slide"], s["Swallow"] - s["Slide"], ["A2", "E3"], 0.12)
    # Swallow: the great GULP
    mix.add("fx", s["Swallow"], gulp(1.0, f0=170, f1=36, dur=0.9))
    hit(mix, s["Swallow"], 0.9)
    crash(mix, s["Swallow"], 0.5)
    brass(mix, s["Swallow"], s["Brace"] - s["Swallow"], ["A1", "E2", "A2", "C3", "E3"], 0.36)
    swell(mix, s["Swallow"], s["Brace"] - s["Swallow"], ["A3", "C4", "E4", "A4"], 0.18, 0.4, 1)
    # Brace: "Soar", landing in A major
    soar(mix, s["Brace"], end, "E5:1 C6:2 B5:.5 A5:.5 A5:1 F5:1 E5:2",
         [("F2", ["F3", "A3", "C4"]), ("E2", ["E3", "G#3", "B3"])])
    pad(mix, end, 1.0, ["A2", "E3", "A3", "C#4"], 0.16)
    mix.add("bass", end, bass(N("A1"), 1.4, 0.45))
    bells(mix, end, "A6", 0.15)


def cliffs(mix, s, fr, end):
    # Storm: low tremolo and far thunder
    for note in ("C2", "G2"):
        mix.add("pad", 0.2, swelled(tremolo(N(note), s["Plank"] - 0.2, 0.14), 0.3, 1))
    for tt in (0.6, 2.1):
        roll(mix, tt, 0.6, 0.06, 0.16)
    # Cross: the bridge sways, an ostinato and a low line
    drive(mix, s["Cross"], s["Flash"], "C2 C2 G2 C2 Eb2 C2 G2 C2", 0.25, 0.32)
    line(mix, s["Cross"], "C4:1 Eb4:1 D4:1 G3:1", 0.55, g.strings, 0.14, bus="pad", pan=0.0)
    # Wind: harp swirls up and down
    gliss(mix, s["Wind"], "C5 D5 Eb5 G5 Ab5 C6 Ab5 G5 Eb5 D5", 1.0, 0.16)
    gliss(mix, fr["Wind"][1], "G4 Ab4 C5 D5 Eb5 G5 C6 Eb6", 0.9, 0.16)
    brass(mix, s["Wind"], 1.6, ["C3", "G3"], 0.2)
    # Plank: a snap and a fall into the clouds
    hit(mix, s["Plank"], 0.5)
    mix.add("bass", s["Plank"], bass(N("C3"), 0.2, 0.5))
    gliss(mix, s["Plank"] + 0.15, "C6 Ab5 G5 Eb5 C5 Ab4 G4 Eb4 C4", 1.2, 0.2)
    pad(mix, s["Plank"], s["Flash"] - s["Plank"], ["C3", "G3", "Ab3"], 0.12)
    # Flash: a hush, then the lightning stab
    pad(mix, s["Flash"], fr["Flash"][1] - s["Flash"], ["G4"], 0.06)
    stab = fr["Flash"][1]
    hit(mix, stab, 0.9)
    crash(mix, stab, 0.55)
    brass(mix, stab, 0.7, ["Ab2", "C3", "Eb3", "D4"], 0.4)
    # Gone: quiet tremolo, a heartbeat
    for note in ("C3", "Eb3"):
        mix.add("pad", s["Gone"], tremolo(N(note), s["Still"] - s["Gone"], 0.08))
    for tt in np.arange(s["Gone"], s["Still"] - 0.2, 0.6):
        mix.add("bass", tt, bass(N("C2"), 0.3, 0.3))
    # Still: dead silence (the storm's tails cut) but one high thread of a note
    mix.cut(s["Still"] + 0.02, s["Still"] + 0.45)
    pad(mix, s["Still"], s["Part"] - s["Still"] + 0.3, ["G5"], 0.045)
    # Part: something rising below
    swell(mix, s["Part"], s["Rise"] - s["Part"], ["C2", "G2", "C3"], 0.18, 0.1, 1)
    roll(mix, s["Part"] + 0.3, s["Rise"] - s["Part"] - 0.35, 0.06, 0.4)
    # Rise: the Tempest Roc
    hit(mix, s["Rise"], 1.0)
    crash(mix, s["Rise"], 0.5)
    brass(mix, s["Rise"], fr["Rise"][1] - s["Rise"], ["C2", "G2", "C3", "Eb3"], 0.4)
    brass(mix, fr["Rise"][1], s["Eye"] - fr["Rise"][1] + 0.2, ["Ab2", "Eb3", "Ab3", "C4"], 0.38)
    swell(mix, fr["Rise"][1], s["Eye"] - fr["Rise"][1], ["Ab3", "C4", "Eb4", "Ab4"], 0.18, 0.4, 1)
    hit(mix, fr["Rise"][1], 0.6)
    # Eye: held breath, a glint
    pad(mix, s["Eye"], s["Screech"] - s["Eye"], ["C2", "G2"], 0.13)
    for note in ("B4", "C5"):
        mix.add("pad", s["Eye"], tremolo(N(note), s["Screech"] - s["Eye"], 0.06, rate=7))
    bells(mix, s["Eye"] + 0.6, "G6 C7", 0.14, step=0.12)
    # Screech
    hit(mix, s["Screech"], 1.0)
    crash(mix, s["Screech"], 0.55)
    brass(mix, s["Screech"], s["Throw"] - s["Screech"], ["C3", "Db3", "G3", "C4"], 0.4)
    roll(mix, s["Screech"] + 0.3, s["Throw"] - s["Screech"] - 0.35, 0.3, 0.15)
    # Throw: swept along the bridge, landing hard
    gliss(mix, s["Throw"], "C4 Eb4 G4 C5 Eb5 G5 C6 Eb6 G6", fr["Throw"][1] - s["Throw"], 0.2)
    hit(mix, fr["Throw"][1], 0.8)
    mix.add("bass", fr["Throw"][1], bass(N("C2"), 0.6, 0.5))
    # Soar: up into the storm
    drive(mix, s["Soar"], s["Up"], "C2 C2 C3 C2", 0.225, 0.36)
    line(mix, s["Soar"], "G4:1 Eb5:1 D5:1 C5:1", (s["Up"] - s["Soar"]) / 4, lambda f, d, v: b.brass(f, d, v), 0.36, bus="brass")
    pad(mix, s["Soar"], s["Up"] - s["Soar"], ["C3", "Eb3", "G3"], 0.14)
    crash(mix, s["Soar"], 0.35)
    # Up: "Soar", landing in C major
    soar(mix, s["Up"], end, "G4:1 Eb5:2 D5:.5 C5:.5 C5:1 Ab4:1 G4:2",
         [("Ab1", ["Ab3", "C4", "Eb4"]), ("G1", ["G3", "B3", "D4"])])
    pad(mix, end, 1.0, ["C3", "G3", "C4", "E4"], 0.16)
    mix.add("bass", end, bass(N("C2"), 1.4, 0.45))
    bells(mix, end, "C7", 0.14)


def frostpeak(mix, s, fr, end):
    # Trudge: a shivering plod
    for i, tt in enumerate(np.arange(s["Trudge"] - 0.6, s["Twitch"], 0.6)):
        mix.add("bass", tt, bass(N("D2" if i % 2 == 0 else "A1"), 0.4, 0.42))
    for tt in np.arange(0.4, s["Twitch"], 0.5):
        mix.add("bells", tt + g.rng.uniform(0, 0.2), g.bell(N(g.rng.choice(["D6", "F6", "A6", "E6"])), 0.08), pan=g.rng.uniform(-0.6, 0.6))
    line(mix, s["Trudge"] + 0.3, "F5:1 E5:1 D5:2", 0.42, lead2, 0.3)
    pad(mix, s["Trudge"], s["Twitch"] - s["Trudge"], ["D3", "F3", "A3"], 0.1)
    # Twitch: "ah... ah..."
    notes = "D5 E5 F5 G5 A5 Bb5 B5 C6".split()
    at = s["Twitch"]
    gap = 0.32
    for note in notes:
        if at >= s["Achoo"] - 0.08:
            break
        mix.add("lead", at, lead(N(note), 0.14, 0.32), pan=0.1)
        at += gap
        gap *= 0.84
    swell(mix, s["Twitch"], s["Achoo"] - s["Twitch"], ["A3", "C#4", "E4"], 0.12, 0.2, 1)
    # Achoo!
    hit(mix, s["Achoo"], 1.0)
    crash(mix, s["Achoo"], 0.6)
    brass(mix, s["Achoo"], 0.35, ["D3", "F#3", "A3", "D4"], 0.45)
    bells(mix, s["Achoo"], "D7", 0.2)
    # Echo: rolling up the mountain, fainter each time
    for k in range(4):
        tt = s["Echo"] + k * 0.42
        v = 0.3 * 0.62 ** k
        bells(mix, tt, "D6 A6", v, step=0.06)
        mix.add("harp", tt, pluck(M("D5"), v), pan=0.5 - 0.3 * k)
    # Mound: a hush, a crack
    for note in ("D3", "A3"):
        mix.add("pad", s["Mound"], tremolo(N(note), s["Eyes"] - s["Mound"], 0.06))
    mix.add("bass", s["Mound"] + 0.7, bass(N("D3"), 0.15, 0.4))
    # Eyes: "uh-oh"
    hit(mix, s["Eyes"], 0.5)
    line(mix, s["Eyes"], "D3:1 C#3:2", 0.35, lambda f, d, v: b.brass(f, d, v), 0.38, bus="brass")
    # Stand: up he gets, snow flying
    swell(mix, s["Stand"], s["Roar"] - s["Stand"], ["D2", "A2", "D3", "F3"], 0.18, 0.2, 1)
    brass(mix, fr["Stand"][1], s["Roar"] - fr["Stand"][1], ["D2", "A2", "D3"], 0.32)
    for i in range(7):
        mix.add("bells", s["Stand"] + 0.15 + i * 0.13, g.bell(N(g.rng.choice(["A6", "D7", "F6", "E7"])), 0.1), pan=g.rng.uniform(-0.7, 0.7))
    hit(mix, fr["Stand"][1], 0.5)
    # Roar: two thumps on his chest, then the roar
    for tt in (s["Roar"] + 0.15, s["Roar"] + 0.55):
        hit(mix, tt, 0.9)
        mix.add("bass", tt, bass(N("D2"), 0.3, 0.5))
    roar = fr["Roar"][1]
    hit(mix, roar, 1.0)
    crash(mix, roar, 0.6)
    brass(mix, roar, s["Avalanche"] - roar, ["D2", "A2", "D3", "F3", "A3"], 0.42)
    swell(mix, roar, s["Avalanche"] - roar, ["D4", "F4", "A4"], 0.2, 0.5, 1)
    # Avalanche: tumbling strings and a rumbling roll
    drive(mix, s["Avalanche"], s["Glare"], "D2 D2 D3 D2", 0.125, 0.34)
    roll(mix, s["Avalanche"], s["Glare"] - s["Avalanche"] - 0.05, 0.25, 0.7, step=0.06)
    for k, tt in enumerate(fr["Avalanche"]):
        gliss(mix, tt, "D6 C6 A5 G5 F5 E5 D5 C5 A4 G4 F4 D4", 0.9, 0.18)
    # Glare: dead still (the avalanche cut off), one plink and a sheepish "bum"
    mix.cut(s["Glare"] + 0.02, s["Glare"] + 0.58)
    bells(mix, s["Glare"] + 0.6, "A6", 0.14)
    mix.add("bass", s["Glare"] + 1.1, bass(N("A2"), 0.2, 0.35))
    mix.add("bass", s["Glare"] + 1.35, bass(N("G#2"), 0.4, 0.3))
    # Run: a gallop
    for i, tt in enumerate(np.arange(s["Run"], s["Dive"], 0.19)):
        mix.add("bass", tt, bass(N("D2" if i % 2 == 0 else "A2"), 0.15, 0.42))
        if i % 2:
            mix.add("perc", tt, g.wood(0.2))
    beat = (s["Dive"] - s["Run"]) / 8
    line(mix, s["Run"], "D5:1 F5:1 A5:1 F5:1 G5:1 Bb5:1 A5:2", beat, lead, 0.42, legato=0.7)
    roll(mix, s["Run"], s["Dive"] - s["Run"], 0.12, 0.3, step=0.09)
    # Dive: into the cave, the avalanche thunders past
    gliss(mix, s["Dive"], "D6 A5 F5 D5 A4 F4 D4", 0.4, 0.2)
    hit(mix, fr["Dive"][1], 0.9)
    crash(mix, fr["Dive"][1], 0.45)
    roll(mix, fr["Dive"][1], s["Buried"] - fr["Dive"][1] - 0.05, 0.6, 0.15, step=0.06)
    brass(mix, fr["Dive"][1], s["Buried"] - fr["Dive"][1], ["D2", "A2", "D3"], 0.34)
    # Buried: one more roar on top, then "bum-bum"
    hit(mix, s["Buried"], 0.8)
    brass(mix, s["Buried"], 1.3, ["D2", "A2", "D3", "F3", "A3"], 0.4)
    swell(mix, s["Buried"], 1.6, ["D4", "F4", "A4"], 0.16, 1, 0.2)
    mix.add("bass", end - 0.55, bass(N("A2"), 0.18, 0.5))
    mix.add("bass", end - 0.2, bass(N("D2"), 0.5, 0.55))
    brass(mix, end - 0.2, 0.25, ["D3", "A3", "D4"], 0.36)
    hit(mix, end - 0.2, 0.5)


SCORES = {"Thornwood": thornwood, "DrownedVillage": village, "BogheartCaverns": caverns,
          "WindsweptCliffs": cliffs, "FrostpeakPass": frostpeak}

BUSES = {
    # bus: (target RMS dBFS, reverb send)
    "pad": (-26, 0.35),
    "harp": (-30, 0.30),
    "bells": (-33, 0.40),
    "lead": (-24, 0.22),
    "bass": (-26, 0.10),
    "low": (-28, 0.12),
    "brass": (-25, 0.20),
    "taiko": (-25, 0.18),
    "cym": (-34, 0.25),
    "perc": (-33, 0.10),
    "fx": (-25, 0.15),
}
TRIMS = {"b": {"lead": -5, "harp": -3, "bass": -1}}  # the chip voices are hotter


def render(area, take, out_dir):
    Take.key = take
    g.rng = np.random.default_rng(20261204)
    starts, frames, ends, total, source = cue_times(area)
    mix = Mix(total + 2.0)
    SCORES[area](mix, starts, frames, ends)
    n = mix.n
    ir = g.reverb_ir()
    dry = np.zeros((n, 2))
    send = np.zeros((n, 2))
    for bus, x in mix.buses.items():
        target, rev = BUSES[bus]
        target += TRIMS.get(take, {}).get(bus, 0)
        x *= 10 ** ((target - g.rms_db(x)) / 20)
        dry += x
        send += rev * x
    wet = np.stack([signal.fftconvolve(send[:, c], ir[:, c])[:n] for c in range(2)], axis=1)
    music = g.tone(dry + 0.55 * wet)
    for t0, t1 in mix.gates:
        a, z, ramp = int(SR * t0), int(SR * t1), int(SR * 0.03)
        music[a - ramp : a] *= np.linspace(1, 0, ramp)[:, None]
        music[a:z] = 0
        music[z : z + ramp] *= np.linspace(0, 1, ramp)[:, None]
    # fade the tail out by the end of the file
    tail = int(SR * 1.2)
    music[-tail:] *= np.linspace(1, 0, tail)[:, None] ** 2
    path = os.path.join(out_dir, f"{area}_{take}.wav")
    gain_db = 0.0
    for _ in range(4):
        y = g.limiter(music * 10 ** (gain_db / 20))
        g.write_wav(path, y)
        i, tp = g.lufs(path)
        if abs(i - TARGET_LUFS) < 0.3:
            break
        gain_db += TARGET_LUFS - i
    g.encode(path, y)
    return {"area": area, "take": take, "voicing": TAKES[take], "seconds": round(n / SR, 2), "lufs": i,
            "true_peak_db": tp, "cues_from": source, "cues": {k: round(v, 2) for k, v in starts.items()},
            "frames": {k: [round(t, 2) for t in v] for k, v in frames.items()},
            "lead": LEAD, "frames_end": round(ends, 2)}


def main():
    out_dir = sys.argv[1]
    areas = sys.argv[2:] or AREAS
    os.makedirs(out_dir, exist_ok=True)
    path = os.path.join(out_dir, "manifest.json")
    manifest = json.load(open(path)) if os.path.exists(path) else []
    for area in areas:
        for take in TAKES:
            info = render(area, take, out_dir)
            manifest = [m for m in manifest if not (m["area"] == area and m["take"] == take)] + [info]
            print(area, take, info["seconds"], "s", info["lufs"], "LUFS", info["cues_from"])
    manifest.sort(key=lambda m: (AREAS.index(m["area"]), m["take"]))
    json.dump(manifest, open(path, "w"), indent=1)


if __name__ == "__main__":
    main()
