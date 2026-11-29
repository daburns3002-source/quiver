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


# floor: (the area, [(take's note, make(r, j, k)), ...]); `r` is the step's own
# random source, `j` its pitch and `k` its length, each a little off 1.
def grass_a(r, j, k):
    return s.mix((air(r, 0.13 * k, 700 * j, 3200 * j, attack=0.008), 0.8), (knock(0.09, 150 * j, 95 * j, 10), 0.4))


def grass_b(r, j, k):
    return s.mix((grains(r, 0.12 * k, 1500 * j, 6000, 2200), 0.7), (air(r, 0.1, 1200 * j, 4500, attack=0.01, decay=7), 0.6))


def grass_c(r, j, k):
    return s.mix((knock(0.11, 230 * j, 130 * j), 0.6), (air(r, 0.1 * k, 400 * j, 1800, attack=0.005, decay=8), 0.8))


def leaf_a(r, j, k):
    return s.mix(
        (grains(r, 0.15 * k, 1800 * j, 7000, 3200, decay=4), 1.0),
        (air(r, 0.12, 1800, 7000), 0.25),
        (knock(0.07, 150 * j, 100, 12), 0.2),
    )


def leaf_b(r, j, k):
    twig = s.mix((grains(r, 0.03, 2500 * j, 6000, 6000, decay=10), 0.7), (knock(0.03, 900 * j, 500 * j, 12), 0.4))
    return s.mix((leaf_a(r, j, k), 0.85), (s.at(twig, 0.02 + 0.02 * r.random()), 0.8))


def leaf_c(r, j, k):
    return s.mix((grains(r, 0.14 * k, 900 * j, 3500, 3500), 0.9), (knock(0.1, 210 * j, 125), 0.35))


def water_b(r, j, k):
    drops = [(s.at(bubble(0.04, f), 0.03 + 0.04 * i), 0.3) for i, f in enumerate(r.uniform(500, 800, 2))]
    return s.mix((air(r, 0.2 * k, 1200 * j, 7000, attack=0.003, decay=9), 0.8), *drops)


def water_c(r, j, k):
    drops = [(s.at(bubble(0.06, f, 1.6), 0.04 + 0.06 * i), 0.35) for i, f in enumerate(r.uniform(300, 450, 3))]
    return s.mix(
        (air(r, 0.32 * k, 300 * j, 2400, attack=0.006), 0.9),
        (s.at(air(r, 0.25, 2500, 8000, attack=0.02, decay=7), 0.01), 0.25),
        *drops,
    )


def bog_a(r, j, k):
    return s.mix((glide(r, 0.16 * k, 1100 * j, 280 * j), 0.9), (knock(0.08, 110 * j, 70, 10), 0.4))


def bog_b(r, j, k):
    return s.mix((glide(r, 0.14 * k, 300 * j, 1200 * j, attack=0.03, decay=4), 0.9), (s.at(bubble(0.04, 420 * j), 0.1 * k), 0.35))


def bog_c(r, j, k):
    return s.mix(
        (knock(0.1, 200 * j, 110 * j), 0.6),
        (glide(r, 0.1 * k, 800 * j, 300 * j), 0.7),
        (s.at(bubble(0.05, 380 * j), 0.06), 0.4),
    )


def tap(r, j):
    return air(r, 0.035, 1500 * j, 5000, attack=0.001, decay=9)


def stone_a(r, j, k):
    return s.mix((tap(r, j), 0.9), (knock(0.07, 320 * j, 200 * j, 12), 0.55))


def stone_b(r, j, k):
    return s.mix((grains(r, 0.13 * k, 1200 * j, 5500, 5000), 0.9), (knock(0.05, 260 * j, 170, 12), 0.3))


def stone_c(r, j, k):
    return s.mix((knock(0.1, 290 * j, 175 * j, 10), 0.6), (grains(r, 0.08, 900, 3500, 3000, decay=7), 0.5), (tap(r, j), 0.4))


def snow_a(r, j, k):
    return s.mix((grains(r, 0.17 * k, 500 * j, 3200, 2500, attack=0.006, decay=4), 1.0), (knock(0.08, 140, 90), 0.2))


def snow_b(r, j, k):
    return s.mix((snow_a(r, j, k), 0.9), (s.at(squeak(r, 0.12 * k, 2100 * j), 0.015), 0.5))


def snow_c(r, j, k):
    return s.mix((air(r, 0.16 * k, 150 * j, 900, attack=0.01), 1.0), (grains(r, 0.12, 700, 2500, 700), 0.45))


FLOORS = {
    "grass": [("a soft swish and a padded thud", grass_a), ("a lighter, drier brush of grass, no thud", grass_b), ("a heavier padded step, moss underfoot", grass_c)],
    "leaf": [("dry leaves crunching", leaf_a), ("leaves and a small twig snapping", leaf_b), ("softer leaf litter over a thud", leaf_c)],
    "water": [("the three takes made on 2026-11-05: a slap, spray and bubbles", None), ("a lighter, quicker splish", water_b), ("a deeper, longer slosh", water_c)],
    "bog": [("a wet squelch", bog_a), ("a sticky pull, the foot coming out of mud", bog_b), ("a muddy plop with a bubble", bog_c)],
    "stone": [("a hard boot tap on rock", stone_a), ("a gritty scuff of gravel", stone_b), ("a duller, heavier step with a little grit", stone_c)],
    "snow": [("a crisp crunch of packed snow", snow_a), ("a colder, squeakier crunch", snow_b), ("a deep, muffled step into powder", snow_c)],
}


def write(base, x):
    x = s.finish(np.array(x, dtype=float))
    x = x * (0.89 / max(np.abs(x).max(), 1e-9))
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
                x = make(r, r.uniform(0.92, 1.08), r.uniform(0.9, 1.1)) if make else water.take(i)
                steps.append(write(os.path.join(out, f"{floor}_step_{i}_{letter}"), x))
            # the walk the page plays: six strides, the three steps twice
            walk = np.zeros(n_of(PACE * 5) + max(len(x) for x in steps))
            for stride in range(6):
                x = steps[stride % 3]
                walk[n_of(PACE * stride) : n_of(PACE * stride) + len(x)] += x
            walk = write(os.path.join(out, f"steps_{floor}_{letter}"), walk)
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
