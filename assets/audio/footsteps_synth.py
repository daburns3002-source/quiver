"""Round 36's footsteps: one set for each area's floor (owner, 2026-11-29:
"i do want footstep noises for each area as well"), played by `Fx/Footsteps`
on every stride of the local player in place of Roblox's own.

    python -I footsteps_synth.py <out_dir>

For each floor and take a/b/c it writes the take's three steps
(`<floor>_step_<1..3>_<take>.wav/.mp3`: what the sprite carries, played in
turn at random so a run never repeats one sound) and a short walk of them at
the game's pace (`steps_<floor>_<take>`: what the picks page plays), and adds
`steps_<floor>` to the folder's manifest.json.

Made from scratch with numpy and scipy; no recording is used.
"""
import json
import os
import subprocess
import sys

import numpy as np
from scipy import signal
from scipy.io import wavfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import synth as s  # noqa: E402
import water_step_synth as water  # noqa: E402

SR = s.SR
FF = os.environ.get("FFMPEG", "ffmpeg")
# A step every stride: `Fx/Footsteps`' STRIDE over `Balance.Player.moveSpeed`.
PACE = 2.6 / 13.5


def n_of(seconds):
    return int(SR * seconds)


def norm(x):
    return x / (np.abs(x).max() + 1e-9)


def band(x, lo, hi):
    return signal.sosfilt(signal.butter(2, [lo, hi], btype="band", fs=SR, output="sos"), x)


def air(r, seconds, lo, hi, attack=0.004, decay=6.0):
    """A band of noise that falls away: a rustle, a scuff, a puff."""
    n = n_of(seconds)
    return norm(band(r.standard_normal(n), lo, hi)) * s.env_ad(n, attack, decay)


def grains(r, seconds, lo, hi, rate, attack=0.003, decay=5.0):
    """Sparse ticks through a band: leaves, grit, snow giving way."""
    n = n_of(seconds)
    x = (r.random(n) < rate / SR) * r.standard_normal(n) + 0.02 * r.standard_normal(n)
    return norm(band(x, lo, hi)) * s.env_ad(n, attack, decay)


def knock(seconds, f0, f1, decay=9.0):
    """The foot's weight: a low tone dropping f0 to f1."""
    n = n_of(seconds)
    f = np.geomspace(f0, f1, n)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * s.env_ad(n, 0.003, decay)


def glide(r, seconds, f0, f1, q=2.5, attack=0.005, decay=6.0):
    """Wet noise through a band that slides: a squelch."""
    n = n_of(seconds)
    return norm(s.sweep_filter(r.standard_normal(n), f0, f1, q=q)) * s.env_ad(n, attack, decay)


def bubble(seconds, f, rise=2.0):
    n = n_of(seconds)
    t = np.arange(n) / SR
    freq = f * (1 + rise * t / seconds)
    return np.sin(2 * np.pi * np.cumsum(freq) / SR) * np.exp(-t * 70)


def squeak(r, seconds, f, wobble=90):
    """Cold snow creaking under the foot: a narrow, rough band."""
    n = n_of(seconds)
    t = np.arange(n) / SR
    x = norm(band(r.standard_normal(n), f * 0.9, f * 1.15))
    return x * (0.6 + 0.4 * np.sin(2 * np.pi * wobble * t)) * s.env_ad(n, 0.012, 5)


def pat(r, j, seconds=0.05):
    """The footfall itself, light: a short, soft puff with no low thud."""
    return air(r, seconds, 350 * j, 1500 * j, attack=0.006, decay=9)


# floor: [(take's note, make(r, j, k)), ...]; `r` is the step's own random
# source, `j` its pitch and `k` its length, each a little off 1. The first
# set had a low knock under every step and read heavy (owner, 2026-11-29:
# "they need to be lighter"): these are shorter, softer at the front and
# carry almost nothing under 250 Hz.
def grass_a(r, j, k):
    return s.mix((air(r, 0.09 * k, 900 * j, 3800, attack=0.01, decay=7), 0.8), (pat(r, j), 0.35))


def grass_b(r, j, k):
    return air(r, 0.07 * k, 1600 * j, 5500, attack=0.012, decay=8)


def grass_c(r, j, k):
    return s.mix((pat(r, j, 0.06 * k), 0.9), (air(r, 0.06, 1500, 4500, attack=0.01, decay=8), 0.3))


def leaf_a(r, j, k):
    return s.mix(
        (grains(r, 0.1 * k, 1700 * j, 6000, 2600, attack=0.006, decay=6), 0.9),
        (air(r, 0.08, 1500, 5500, attack=0.008, decay=7), 0.3),
    )


def leaf_b(r, j, k):
    tick = grains(r, 0.02, 3000 * j, 6500, 6000, decay=10)
    return s.mix((leaf_a(r, j, k), 0.85), (s.at(tick, 0.015 + 0.02 * r.random()), 0.5))


def leaf_c(r, j, k):
    return s.mix((grains(r, 0.1 * k, 1100 * j, 4000, 3000, decay=6), 0.8), (pat(r, j), 0.3))


def water_a(r, j, k):
    drops = [(s.at(bubble(0.035, f), 0.02 + 0.035 * i), 0.3) for i, f in enumerate(r.uniform(700, 1100, 2))]
    return s.mix((air(r, 0.14 * k, 1500 * j, 7000, attack=0.004, decay=9), 0.7), *drops)


def water_b(r, j, k):
    drops = [(s.at(bubble(0.035, f), 0.035 * i), 0.7) for i, f in enumerate(r.uniform(800, 1400, 3))]
    return s.mix((air(r, 0.1 * k, 3000, 8000, attack=0.01, decay=8), 0.25), *drops)


def water_c(r, j, k):
    """The set made on 2026-11-05, cut short and softened."""
    x = water.take(1 + int(r.integers(0, 3)))[: n_of(0.24 * k)]
    return s.lowpass(x, 5000) * np.exp(-np.arange(len(x)) / SR * 9)


def bog_a(r, j, k):
    return glide(r, 0.1 * k, 1400 * j, 500 * j, attack=0.008, decay=7)


def bog_b(r, j, k):
    return s.mix((glide(r, 0.09 * k, 500 * j, 1500 * j, attack=0.025, decay=5), 0.8), (s.at(bubble(0.03, 700 * j), 0.07), 0.25))


def bog_c(r, j, k):
    return s.mix((bubble(0.04, 520 * j, 1.5), 0.7), (glide(r, 0.07 * k, 1000 * j, 500 * j, decay=8), 0.5))


def stone_a(r, j, k):
    return s.mix((air(r, 0.03, 1800 * j, 5500, attack=0.002, decay=10), 0.8), (knock(0.035, 520 * j, 380 * j, 13), 0.35))


def stone_b(r, j, k):
    return grains(r, 0.08 * k, 1500 * j, 6000, 4000, attack=0.005, decay=7)


def stone_c(r, j, k):
    return s.mix((air(r, 0.04, 700 * j, 2500, attack=0.003, decay=10), 0.9), (knock(0.04, 420 * j, 300 * j, 13), 0.3))


def snow_a(r, j, k):
    return grains(r, 0.11 * k, 900 * j, 4000, 2600, attack=0.008, decay=6)


def snow_b(r, j, k):
    return s.mix((snow_a(r, j, k), 0.8), (s.at(squeak(r, 0.08 * k, 2300 * j), 0.01), 0.4))


def snow_c(r, j, k):
    return s.mix((air(r, 0.11 * k, 350 * j, 1500, attack=0.012, decay=7), 1.0), (grains(r, 0.08, 1000, 3000, 1200, decay=7), 0.3))


FLOORS = {
    "grass": [("a soft brush of grass", grass_a), ("a lighter swish, barely there", grass_b), ("a soft pat on moss", grass_c)],
    "leaf": [("a light rustle of dry leaves", leaf_a), ("a rustle and a tiny twig tick", leaf_b), ("softer leaf litter", leaf_c)],
    "water": [("a light splish", water_a), ("two or three droplets: plip", water_b), ("the set made on 5 November, cut short and softened", water_c)],
    "bog": [("a small wet squish", bog_a), ("a soft, sticky pull", bog_b), ("a light plip in mud", bog_c)],
    "stone": [("a light tap on rock", stone_a), ("a soft scuff of grit", stone_b), ("a softer, rounder tap", stone_c)],
    "snow": [("a light, crisp crunch", snow_a), ("a soft squeak of cold snow", snow_b), ("a soft press into powder", snow_c)],
}

# The walk the picks page plays is this far under full level, near what the
# steps are to the game's other sounds (`Config/Sounds`' volumes).
WALK_PEAK = 0.4


def write(base, x, peak=0.89):
    x = s.finish(np.array(x, dtype=float))
    x = x * (peak / max(np.abs(x).max(), 1e-9))
    wavfile.write(base + ".wav", SR, (np.clip(x, -1, 1) * 32767).astype(np.int16))
    subprocess.run([FF, "-y", "-loglevel", "error", "-i", base + ".wav", "-b:a", "160k", base + ".mp3"], check=True)
    return x


def main():
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    path = os.path.join(out, "manifest.json")
    manifest = json.load(open(path)) if os.path.exists(path) else {}
    for index, (floor, takes) in enumerate(FLOORS.items()):
        manifest[f"steps_{floor}"] = []
        for letter, (note, make) in zip("abc", takes):
            steps = []
            for i in (1, 2, 3):
                r = np.random.default_rng(3600 + 100 * index + 10 * "abc".index(letter) + i)
                x = make(r, r.uniform(0.92, 1.08), r.uniform(0.9, 1.1))
                steps.append(write(os.path.join(out, f"{floor}_step_{i}_{letter}"), x))
            # the walk the page plays: six strides, the three steps twice
            walk = np.zeros(n_of(PACE * 5) + max(len(x) for x in steps))
            for stride in range(6):
                x = steps[stride % 3]
                walk[n_of(PACE * stride) : n_of(PACE * stride) + len(x)] += x
            walk = write(os.path.join(out, f"steps_{floor}_{letter}"), walk, WALK_PEAK)
            manifest[f"steps_{floor}"].append({
                "variant": letter,
                "file": f"steps_{floor}_{letter}.wav",
                "note": note,
                "ms": round(len(walk) / SR * 1000),
            })
        print(floor, [round(len(x) / SR * 1000) for x in steps])
    json.dump(manifest, open(path, "w"), indent=1)


if __name__ == "__main__":
    main()
