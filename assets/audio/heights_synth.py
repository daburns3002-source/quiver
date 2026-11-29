"""Round 36: the Heights' own sounds. Areas 5 (the Windswept Cliffs) and 6
(Frostpeak Pass) shipped on stand-ins borrowed from earlier areas
(docs/WINDSWEPT-CLIFFS.md, docs/FROSTPEAK-PASS.md, "Sounds"); this gives
every enemy, both bosses' moves, the two areas' own rules (an edge fall, a
Wind Tunnel gust, an ice patch, the chill, an icicle) and the sixteen pets a
sound of their own.

    python -I heights_synth.py <out_dir>

Three takes each, from scratch with synth.py's, pet_synth.py's and
attack_synth.py's tools, in round 35's manner: the Cliffs airy (wind, wings,
feathers, thunder), Frostpeak brittle and heavy (snow crunch, cracking ice,
glassy shards); the Legendaries and Mythics carry a small sparkle. Each
starts on the moment it plays over (`Config/EnemySounds`, `Config/PetSounds`):
the Rocling's bolt lands 0.6 s into its take, as `Combat/PetCombat` lands
it; a Wind Tunnel's gust peaks 1.5 s in, its `Balance.WindGust.warn`.
Written as WAV and MP3 at round 17's peak, with a manifest build_page.py
reads (page "36").
"""
import json
import os
import subprocess
import sys

import numpy as np
from scipy.io import wavfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import synth as s  # noqa: E402
from attack_synth import SHELL, clack, creak, darts, growl, inhale, n_of, norm, rumble, skitter, splash, squeak  # noqa: E402
from pet_synth import burst, crackle, glimmer, snap, soft, swish, then, thump, voice, zap  # noqa: E402

SR = s.SR
FF = os.environ.get("FFMPEG", "ffmpeg")
# the Rocling's bolt lands this long after its mark (`PetAttacks.Rocling`)
BOLT_LANDS = 0.6
# a Wind Tunnel gust pushes this long after its streaks start (`Balance.WindGust.warn`)
GUST_LANDS = 1.5
# the Mini Mammoth's stomp, this long into its take (`PetSounds.MiniMammoth` cues it early)
STOMP_LANDS = 0.24


def shape(x, peak=0.5, power=2.0):
    """A swell: rises until `peak` of the way through, then falls away."""
    t = np.linspace(0, 1, len(x))
    return x * np.where(t < peak, (t / peak) ** power, ((1 - t) / (1 - peak)) ** power)


def wind(seconds, f0, f1, q=1.2, peak=0.4, power=1.5):
    """A gust: a band of air gliding f0 to f1 that swells and dies."""
    return shape(norm(s.sweep_filter(s.noise(seconds), f0, f1, q=q)), peak, power)


def screech(seconds=0.4, f0=2600, f1=1700, rough=70, air=0.5):
    """A bird of prey's cry: a harsh falling tone, rattled, with breath in it."""
    t = s.t_of(seconds)
    cry = s.chirp(seconds, f0, f1, wave="square") * (0.6 + 0.4 * np.sign(np.sin(2 * np.pi * rough * t)))
    lo, hi = min(f0, f1), max(f0, f1)
    cry = s.bandpass(cry, lo * 0.7, min(hi * 2.2, 9000))
    hiss = s.bandpass(s.noise(seconds), lo, min(hi * 2, 9000))
    return (norm(cry) + air * norm(hiss)) * s.env_ad(len(t), 0.02, 3.5)


def bleat(seconds=0.35, f=420, wobble=11):
    """A goat's 'meh-eh-eh': a nasal tone with a fast wobble."""
    t = s.t_of(seconds)
    x = s.chirp(seconds, f * 1.08, f * 0.92, wave="square") * (0.55 + 0.45 * np.sin(2 * np.pi * wobble * t))
    return norm(s.bandpass(x, 700, 2600)) * s.env_ad(len(t), 0.03, 2.5)


def flap(n=3, every=0.3, lo=120, hi=700):
    """Wing beats: soft low whumps of air."""
    return s.mix(*[(s.at(burst(0.22, lo=lo, hi=hi, decay=5, attack=0.04), i * every), 1.0) for i in range(n)])


def thunder(seconds=0.6, crack=0.6, low=180, seed=3):
    """A crack of lightning and the short roll under it."""
    r = np.random.default_rng(seed)
    n = n_of(seconds)
    wobble = np.interp(np.arange(n), np.linspace(0, n, 12), 0.5 + 0.5 * r.random(12))
    roll = norm(s.lowpass(s.noise(seconds), low)) * wobble * s.env_ad(n, 0.01, 3.5)
    # each layer levelled first: an unlevelled crack buries the roll under it
    return s.mix((norm(burst(0.06, lo=1200, hi=7000, decay=7, attack=0.001)), crack * 0.6), (roll, 1.0),
                 (norm(burst(0.25, lo=300, hi=2500, decay=6, attack=0.002)), 0.45))


def hooves(n=5, every=0.11, f=170, seed=4):
    r = np.random.default_rng(seed)
    return s.mix(*[(s.at(s.mix((thump(0.06, f * (0.9 + 0.2 * r.random()), decay=14), 1.0), (burst(0.015, lo=1500, decay=9), 0.35)),
                         i * every * (0.9 + 0.2 * r.random())), 0.8) for i in range(n)])


def tinks(n=6, seconds=0.3, lo=2500, hi=6000, seed=6, ring=0.08):
    """Shards of ice: short glassy pings scattered over `seconds`."""
    r = np.random.default_rng(seed)
    return s.mix(*[(s.at(s.tone(f, ring, 22, s.GLASS), d), 0.5) for f, d in zip(r.uniform(lo, hi, n), np.sort(r.uniform(0, seconds, n)))])


def shatter(seconds=0.3, n=7, seed=7):
    return s.mix((norm(burst(seconds, lo=2500, hi=8000, decay=6, attack=0.001)), 0.45), (tinks(n, seconds * 0.6, seed=seed), 1.0))


def ice_crack(seconds=0.4, rate=250, seed=8, lo=1800, hi=7500):
    """Ice splitting: `rate` sharp ticks a second through a brittle band."""
    r = np.random.default_rng(seed)
    n = n_of(seconds)
    ticks = (r.random(n) < rate / SR) * r.standard_normal(n)
    return norm(s.bandpass(ticks, lo, hi)) * s.env_ad(n, 0.002, 3)


def crunch(seconds=0.25, lo=500, hi=3000, rate=900, seed=9, decay=5):
    """Snow giving way: a dense, soft crackle."""
    r = np.random.default_rng(seed)
    n = n_of(seconds)
    grains = (r.random(n) < rate / SR) * r.standard_normal(n)
    return norm(s.bandpass(grains + 0.02 * r.standard_normal(n), lo, hi)) * s.env_ad(n, 0.005, decay)


def roar(seconds=0.9, f=85, rough=30, bright=1200, breath=0.4):
    """A big animal's roar: a rough low voice that rises and falls."""
    t = s.t_of(seconds)
    pitch = f * (1 + 0.3 * np.sin(np.pi * t / seconds))
    x = np.tanh(4 * np.sin(2 * np.pi * np.cumsum(pitch) / SR)) * (1 + 0.6 * np.sin(2 * np.pi * rough * t))
    x = norm(s.lowpass(x, bright)) + breath * norm(s.bandpass(s.noise(seconds), 300, 1800))
    return shape(x, 0.25, 1.2)


def whistle(seconds=0.2, f0=2600, f1=3400, vib=0.0):
    return voice(seconds, f0, f1, vibrato=vib, rate=30, attack=0.015, decay=3)


def trumpet(seconds=0.3, f0=300, f1=520):
    """A little elephant toot."""
    t = s.t_of(seconds)
    x = s.chirp(seconds, f0, f1, wave="square") * (1 + 0.3 * np.sin(2 * np.pi * 40 * t))
    return norm(s.bandpass(x, 500, 3000)) * s.env_ad(len(t), 0.03, 2.5)


def bark(seconds=0.14, f=380):
    """A seal pup's 'arf'."""
    t = s.t_of(seconds)
    x = s.chirp(seconds, f * 1.3, f * 0.8, wave="square") * (1 + 0.5 * np.sin(2 * np.pi * 55 * t))
    return norm(s.bandpass(x, 400, 2200)) * s.env_ad(len(t), 0.01, 4)


def skid(seconds=0.3):
    """Something sliding on ice: a thin, bright 'shhhk'."""
    return s.whoosh(seconds, 6000, 2500, q=2.5, attack=0.02, decay=3)


def rolling(seconds, low=220, rate=500, seed=38, peak=0.75):
    """A snowball rolling: a low rumble with snow grinding in it, growing."""
    return s.mix((shape(norm(s.lowpass(s.noise(seconds), low)), peak, 1.3), 1.0), (shape(crunch(seconds, 400, 2500, rate, seed, 0), peak, 1.3), 0.5))


# sound: [(make, note), ...] three takes each
SOUNDS = {
    # ================= the Windswept Cliffs (area 5) =================
    # Harpy: its cry as the ring is marked, 0.7 s before the dive
    "enemy_harpy_screech": [
        (lambda: soft(screech(0.38, 2700, 1800, 75), 6500), "a harsh falling screech"),
        (lambda: soft(then(screech(0.16, 2400, 2900, 60, 0.3), screech(0.28, 2900, 1700, 80), 0.13, 0.7, 1.0), 6500), "a two-part 'ki-yaa'"),
        (lambda: soft(s.mix((screech(0.3, 3200, 2200, 90, 0.7), 0.8), (flap(2, 0.14, 150, 900), 0.5)), 6000), "a thinner shriek over two wing beats"),
    ],
    # Harpy: the dive landing on its ring
    "enemy_harpy_dive": [
        (lambda: soft(then(swish(0.1, 3000, 700), s.mix((thump(0.1, 130), 0.9), (burst(0.04, lo=2000, decay=8), 0.5)), 0.07, 0.7, 1.0)), "a swoop into a talon strike"),
        (lambda: soft(s.mix((s.whoosh(0.18, 2500, 500, q=1.2, attack=0.01, decay=4), 0.8), (s.at(snap(), 0.1), 0.7), (s.at(thump(0.08, 150), 0.1), 0.6))), "a rush of wings and a snap"),
        (lambda: soft(then(burst(0.08, lo=400, hi=2500, decay=4, attack=0.03), s.mix((thump(0.12, 110), 1.0), (crackle(0.08, 0.9), 0.3)), 0.07)), "a feathery whump"),
    ],
    # Gust Shaman: its one fast gust leaving the crook
    "enemy_shaman_gust": [
        (lambda: soft(wind(0.35, 500, 2600, 1.3, 0.25), 5000), "a quick rising gust"),
        (lambda: soft(s.mix((wind(0.3, 900, 3000, 1.6, 0.2), 0.8), (voice(0.25, 500, 900, attack=0.03, decay=4), 0.2)), 5000), "a gust with a hollow whistle in it"),
        (lambda: soft(then(s.tone(330, 0.1, 14, s.WARM), wind(0.32, 400, 2000, 1.1, 0.3), 0.03, 0.4, 1.0), 4500), "a knock of the staff, then the wind let go"),
    ],
    # Cliff Goat: pawing the ground, 0.6 s before it charges
    "enemy_goat_bleat": [
        (lambda: soft(then(bleat(0.32, 430, 11), s.mix(*[(s.at(crunch(0.08, 300, 1500, 1500, 11 + i), i * 0.12), 0.6) for i in range(2)]), 0.3, 0.9, 0.8), 4500), "a bleat, then two scrapes of a hoof"),
        (lambda: soft(s.mix((bleat(0.4, 380, 9), 0.9), (s.at(thump(0.06, 160), 0.25), 0.5), (s.at(thump(0.06, 160), 0.4), 0.5)), 4500), "a longer 'meeeh' over a stamping hoof"),
        (lambda: soft(then(burst(0.1, lo=300, hi=1400, decay=5, attack=0.02), bleat(0.25, 480, 13), 0.1, 0.6, 0.9), 4500), "a snort and a short angry bleat"),
    ],
    # Cliff Goat: the charge down its lane
    "enemy_goat_charge": [
        (lambda: soft(s.mix((hooves(6, 0.09, 170, 4), 1.0), (s.whoosh(0.55, 300, 1200, q=1.2, attack=0.1, decay=3), 0.35)), 3500), "galloping hooves with a rush of air"),
        (lambda: soft(s.mix((hooves(5, 0.11, 140, 5), 1.0), (s.at(bleat(0.2, 500, 14), 0.05), 0.35)), 3500), "heavier hooves and a battle bleat"),
        (lambda: soft(s.mix((hooves(8, 0.065, 200, 6), 0.9), (rumble(0.5, 220, 3), 0.5)), 3000), "a fast clatter over a low rumble"),
    ],
    # Storm Roc: the fan of five feathers it drops as it climbs
    "enemy_storm_roc_feathers": [
        (lambda: soft(darts(5, 0.035, 1800, 5000, 0.45), 6500), "five feathers whipping out"),
        (lambda: soft(s.mix((burst(0.12, lo=500, hi=3000, decay=5, attack=0.01), 0.6), (s.at(darts(5, 0.03, 2500, 6000, 0.4), 0.03), 1.0), (s.at(zap(0.1, 2200, 900), 0.02), 0.2)), 6500), "a wing snap, a fan of feathers, a spark"),
        (lambda: soft(s.mix(*[(s.at(then(burst(0.015, lo=3000, decay=8), swish(0.07, 1500, 4000), 0.005, 0.4, 0.6), i * 0.04), 1.0) for i in range(5)]), 6000), "five quills flicked one after another"),
    ],
    # ---- the Tempest Roc ----
    # its scream as the storm begins and it climbs out of reach (1.2 s)
    "boss_roc_scream": [
        (lambda: s.room(s.mix((screech(0.9, 1500, 900, 45, 0.5), 0.9), (roar(0.9, 140, 38, 1600, 0.3), 0.5)), 0.2, 0.2), "a huge storm-bird scream"),
        (lambda: s.room(s.mix((then(screech(0.35, 1300, 1700, 40, 0.4), screech(0.7, 1700, 800, 50, 0.5), 0.3, 0.7, 1.0), 0.9), (s.at(thunder(0.7, 0.3, 160, 21), 0.35), 0.45)), 0.2, 0.2), "a rising then falling cry with thunder under it"),
        (lambda: s.room(s.mix((screech(1.0, 1900, 1000, 55, 0.7), 0.8), (flap(3, 0.3, 100, 600), 0.6), (wind(1.0, 300, 1500, 1.2, 0.5), 0.4)), 0.2, 0.2), "a long shriek as its wings beat it upward"),
    ],
    # Dive Line: it crosses the room down its lane
    "boss_roc_dive": [
        (lambda: soft(s.mix((wind(0.9, 400, 2200, 1.2, 0.6, 2.0), 1.0), (voice(0.9, 500, 250, attack=0.4, decay=2), 0.15)), 5000), "a long dive rush that swells as it passes"),
        (lambda: soft(s.mix((wind(0.8, 2500, 500, 1.4, 0.35), 0.9), (flap(1, 0.1, 100, 700), 0.6), (s.at(screech(0.3, 1700, 1100, 50, 0.4), 0.05), 0.35)), 5000), "a wing clap, a cry, and the air tearing"),
        (lambda: soft(s.mix((s.whoosh(0.7, 300, 3000, q=1.0, attack=0.25, decay=3), 1.0), (rumble(0.7, 200, 2), 0.5)), 4500), "a heavy whoosh with weight behind it"),
    ],
    # Wing Gust: 1.2 s of wings beating everyone in the cone away
    "boss_roc_gust": [
        (lambda: soft(s.mix((flap(3, 0.36, 90, 600), 1.0), (wind(1.2, 400, 1800, 1.1, 0.5), 0.7)), 4500), "three great wing beats driving a wind"),
        (lambda: soft(s.mix((flap(4, 0.27, 110, 800), 0.9), (s.mix(*[(s.at(wind(0.3, 600, 2400, 1.3, 0.3), i * 0.27 + 0.05), 0.6) for i in range(4)]), 1.0)), 5000), "four beats, a gust off each"),
        (lambda: soft(s.mix((wind(1.2, 300, 2600, 1.0, 0.35, 1.2), 1.0), (flap(2, 0.5, 80, 500), 0.8), (voice(1.1, 400, 700, attack=0.3, decay=2, vibrato=0.1, rate=6), 0.12)), 5000), "a howling blast with two slow beats"),
    ],
    # Talon Swipe: the arc landing
    "boss_roc_swipe": [
        (lambda: soft(s.mix((swish(0.16, 600, 3500), 0.9), (s.at(s.mix(*[(s.at(burst(0.03, lo=2500, decay=8), i * 0.025), 0.5) for i in range(3)]), 0.08), 0.8)), 6000), "a rake of three talons"),
        (lambda: soft(then(s.whoosh(0.2, 400, 2500, q=1.2, attack=0.02, decay=4), s.mix((thump(0.1, 120), 0.8), (s.tone(1400, 0.08, 16, ((1, 1.0), (2.3, 0.4))), 0.3)), 0.1)), "a heavy swipe that lands with a ring of claw"),
        (lambda: soft(s.mix((swish(0.2, 2500, 500), 0.8), (s.at(zap(0.1, 2000, 700), 0.06), 0.3), (s.at(burst(0.05, lo=1500, decay=7), 0.08), 0.6)), 6000), "a slashing arc with a spark off the wingtip"),
    ],
    # Lightning: each bolt striking its ring (five in a line 0.35 s apart, a ring of six, three chasers)
    "boss_roc_thunder": [
        (lambda: thunder(0.6, 0.7, 180, 3), "a sharp crack and a short roll"),
        (lambda: s.mix((zap(0.08, 3000, 400), 0.4), (s.at(thunder(0.5, 0.5, 220, 5), 0.02), 1.0)), "a zap straight into the boom"),
        (lambda: s.mix((thunder(0.45, 0.9, 140, 7), 1.0), (thump(0.2, 60, decay=6), 0.6)), "a hard, close strike with a thud"),
    ],
    # ---- the Cliffs' own rules ----
    # pushed over an edge: plays as you are put back on the floor
    "fx_edge_fall": [
        (lambda: then(voice(0.28, 1400, 500, attack=0.01, decay=1.5), soft(s.mix((burst(0.3, hi=1800, decay=5, attack=0.02), 0.8), (thump(0.12, 110), 0.7))), 0.26, 0.35, 1.0), "a falling whistle, then a poof of cloud and a bump"),
        (lambda: soft(s.mix((wind(0.35, 2500, 500, 1.3, 0.3), 0.8), (s.at(thump(0.14, 95), 0.3), 0.9), (s.at(burst(0.25, hi=1500, decay=5, attack=0.02), 0.3), 0.6))), "air rushing past, a soft landing"),
        (lambda: then(s.mix((voice(0.12, 900, 1300, wave="tri", decay=4), 0.3), (s.at(voice(0.22, 1300, 400, wave="tri", attack=0.01, decay=2), 0.1), 0.3)),
                      soft(s.mix((thump(0.1, 130), 0.8), (s.arp([523, 392], 0.07, 0.25, s.WARM, decay=8), 0.3), (burst(0.2, hi=1600, decay=6, attack=0.01), 0.6))), 0.3), "a cartoon 'whoop' down and a bonk"),
    ],
    # a Wind Tunnel gust: streaks for 1.5 s, then the push
    "fx_wind_tunnel": [
        (lambda: soft(wind(2.1, 300, 1800, 1.1, GUST_LANDS / 2.1, 2.2), 4500), "wind building for a second and a half, then the blast"),
        (lambda: soft(s.mix((wind(2.1, 400, 2400, 1.2, GUST_LANDS / 2.1, 2.5), 1.0), (shape(voice(2.1, 500, 900, attack=0.5, decay=0.5, vibrato=0.15, rate=5), GUST_LANDS / 2.1, 2.5), 0.15)), 5000), "a whistling gale that peaks as it pushes"),
        (lambda: soft(s.mix((wind(GUST_LANDS, 250, 900, 1.0, 0.9, 1.5), 0.6), (s.at(wind(0.7, 500, 3000, 1.2, 0.2, 1.5), GUST_LANDS - 0.1), 1.0)), 5000), "a low rising moan, then one hard gust"),
    ],
    # ---- the Cliffs' pets ----
    # Alarm Whistle, every 3 s
    "pet_whistle_marmot": [
        (lambda: whistle(0.2, 2500, 3500), "one sharp rising whistle"),
        (lambda: then(whistle(0.08, 2800, 3000), whistle(0.16, 3000, 3900), 0.1, 0.8, 1.0), "a 'pip-PWEET'"),
        (lambda: s.mix((whistle(0.22, 3300, 2600, 0.25), 0.9), (squeak(2200, 0.05), 0.3)), "a trilled alarm call"),
    ],
    # Pebble Drop, every 2.5 s
    "pet_cliff_puffin": [
        (lambda: soft(then(voice(0.09, 500, 380, wave="square", decay=5) * 0.5, s.mix((swish(0.1, 2500, 800), 0.4), (s.at(clack(900), 0.1), 0.9)), 0.1), 5000), "a croak, a drop, a pebble's clack"),
        (lambda: soft(then(flap(2, 0.08, 300, 1500), then(voice(0.12, 1800, 700, decay=3), clack(1100), 0.12, 0.25, 0.9), 0.14, 0.5, 1.0), 5000), "two flaps up, a whistle down, tok"),
        (lambda: soft(s.mix((clack(800), 0.9), (thump(0.08, 190), 0.7), (s.at(clack(1200), 0.07), 0.5), (s.at(skitter(3, 0.04, 1500, 12), 0.12), 0.4)), 5000), "a pebble bonking off a head and bouncing away"),
    ],
    # Wool Wall, every 12 s
    "pet_woolly_alpaca": [
        (lambda: soft(s.mix((burst(0.3, hi=1200, decay=4, attack=0.04), 0.8), (s.tone(294, 0.35, 5, s.WARM), 0.35)), 2500), "a soft woolly 'poof' with a warm hum"),
        (lambda: soft(then(voice(0.14, 420, 520, wave="tri", attack=0.03, decay=3, vibrato=0.2, rate=14), burst(0.28, hi=1500, decay=4, attack=0.05), 0.1, 0.5, 0.8), 3000), "a hum from the alpaca, then the wool puffing out"),
        (lambda: soft(s.mix(*[(s.at(burst(0.12, hi=1400, decay=5, attack=0.02), i * 0.07), 0.6) for i in range(3)], (s.at(s.arp([392, 494], 0.08, 0.3, s.WARM, decay=6), 0.1), 0.35)), 3000), "three fluffy puffs and two soft notes"),
    ],
    # Updraft, every 4 s
    "pet_gale_glider": [
        (lambda: soft(wind(0.4, 600, 3200, 1.4, 0.45), 5500), "a gliding swoop"),
        (lambda: soft(s.mix((wind(0.35, 2800, 800, 1.4, 0.3), 0.8), (s.at(wind(0.3, 500, 2500, 1.2, 0.5), 0.2), 0.8)), 5500), "a swoop down and the updraft lifting"),
        (lambda: soft(s.mix((squeak(2600, 0.05), 0.3), (s.at(wind(0.38, 700, 3500, 1.6, 0.4), 0.04), 0.9), (s.at(voice(0.3, 500, 1100, attack=0.05, decay=3), 0.08), 0.15)), 5500), "a chirp and a whistling glide"),
    ],
    # Flag Spin, every 3 s
    "pet_flagtail_panda": [
        (lambda: soft(s.mix((wind(0.3, 500, 1800, 1.3, 0.4), 0.7), (s.at(s.mix(*[(s.at(burst(0.035, lo=800, hi=4000, decay=7), i * 0.07), 0.7) for i in range(3)]), 0.12), 1.0)), 5000), "a tail whirl and three flags snapping out"),
        (lambda: soft(s.mix(*[(s.at(then(swish(0.07, 900, 2600), burst(0.03, lo=1000, hi=4500, decay=7), 0.05, 0.6, 0.8), i * 0.09), 1.0) for i in range(3)]), 5000), "three flutter-snaps of cloth"),
        (lambda: soft(s.mix((s.whoosh(0.35, 400, 2200, q=1.5, attack=0.05, decay=3), 0.7), (s.at(s.arp([784, 880, 988], 0.07, 0.2, s.WARM, decay=9), 0.1), 0.35), (s.at(darts(3, 0.07, 1200, 3500, 0.4), 0.1), 0.8)), 5000), "a spin with three little flag notes"),
    ],
    # Glide (Legendary), every 4 s
    "pet_gale_wilf": [
        (lambda: s.mix((soft(wind(0.42, 500, 3000, 1.3, 0.4), 5500), 0.9), (s.at(glimmer([1319, 1568, 1976]), 0.12), 0.3)), "a long glide with a glint"),
        (lambda: s.mix((soft(voice(0.2, 520, 780, attack=0.03, decay=3, vibrato=0.08, rate=7)), 0.45), (s.at(soft(wind(0.38, 800, 3200, 1.5, 0.35), 5500), 0.1), 0.8), (s.at(glimmer([1568, 1976]), 0.2), 0.3)), "a yip, then wings spread and the swoop"),
        (lambda: s.mix((soft(flap(2, 0.1, 250, 1400)), 0.6), (s.at(soft(swish(0.25, 600, 3500), 6000), 0.15), 0.9), (s.at(glimmer([1175, 1568, 1760]), 0.2), 0.3)), "two feathery flaps and a fast pass"),
    ],
    # Little Thunder (Legendary), every 5 s: the mark, and the bolt 0.6 s later
    "pet_rocling": [
        (lambda: s.mix((squeak(2000, 0.08), 0.4), (s.at(crackle(0.4, 0.97), 0.1), 0.25), (s.at(thunder(0.4, 0.8, 220, 9), BOLT_LANDS), 0.9), (s.at(glimmer([1319, 1760]), BOLT_LANDS + 0.02), 0.25)), "a cheep, a crackle, and a little thunderclap"),
        (lambda: s.mix((zap(0.12, 900, 2200), 0.3), (s.at(s.mix((zap(0.1, 2600, 500), 0.5), (thump(0.15, 90), 0.8), (burst(0.15, lo=800, hi=5000, decay=6), 0.5)), BOLT_LANDS), 1.0), (s.at(glimmer([1568, 1976]), BOLT_LANDS + 0.02), 0.25)), "a rising spark, then the bolt lands"),
        (lambda: s.mix((screech(0.14, 2800, 2200, 80, 0.3), 0.35), (s.at(thunder(0.35, 1.0, 260, 11), BOLT_LANDS), 0.9), (s.at(s.arp([1175, 1568], 0.05, 0.25, s.BELL, decay=8), BOLT_LANDS + 0.04), 0.3)), "a tiny screech and a crisp crack"),
    ],
    # Tailwind (Mythic), every 3 s
    "pet_zephyr_whale": [
        (lambda: s.mix((voice(0.55, 180, 300, attack=0.1, decay=2.5, vibrato=0.08, rate=5), 0.35), (s.at(soft(wind(0.55, 300, 2200, 1.1, 0.4), 5000), 0.05), 0.8), (s.at(glimmer([1047, 1319, 1568, 2093], 0.05), 0.15), 0.35)), "a whale-song note and a broad gust, sparkling"),
        (lambda: s.mix((soft(wind(0.6, 400, 2800, 1.2, 0.35), 5000), 0.8), (s.at(s.arp([523, 659, 784, 1047], 0.07, 0.5, s.GLASS, decay=5), 0.08), 0.4), (soft(thump(0.2, 70, decay=6)), 0.5)), "a tail sweep, a wave of wind, glassy chimes"),
        (lambda: s.mix((voice(0.3, 260, 200, attack=0.05, decay=3), 0.3), (s.at(voice(0.4, 200, 420, attack=0.08, decay=2.5, vibrato=0.1, rate=6), 0.15), 0.3), (s.at(soft(wind(0.5, 500, 2500, 1.2, 0.4), 5000), 0.12), 0.8), (s.at(glimmer([1568, 2093, 2637]), 0.3), 0.35)), "a two-note call swelling into wind"),
    ],
    # ================= Frostpeak Pass (area 6) =================
    # Snow Sprite: one snowflake lobbed, every 2.4 s
    "enemy_sprite_shot": [
        (lambda: s.mix((s.tone(2400, 0.12, 16, s.GLASS), 0.5), (s.at(soft(burst(0.12, lo=1500, hi=6000, decay=6), 6500), 0.01), 0.6)), "an icy 'tink' and a puff"),
        (lambda: s.mix((voice(0.1, 1800, 3200, decay=6), 0.35), (s.at(tinks(3, 0.06, 3000, 5000, 13, 0.06), 0.03), 0.8)), "a rising chime that scatters"),
        (lambda: soft(then(burst(0.04, lo=3000, decay=7), s.mix((swish(0.1, 2500, 5000), 0.6), (s.tone(1760, 0.1, 14, s.GLASS), 0.4)), 0.02), 7000), "a frosty 'fft' with a glassy tail"),
    ],
    # Yeti: the big snowball leaving its hands (0.7 s in the air)
    "enemy_yeti_lob": [
        (lambda: soft(then(growl(0.2, 110, 4), s.whoosh(0.35, 300, 1500, q=1.2, attack=0.05, decay=3), 0.15, 0.7, 0.9)), "a grunt and a heavy heave"),
        (lambda: soft(s.mix((voice(0.18, 170, 240, wave="tri", attack=0.03, decay=3), 0.6), (s.at(wind(0.4, 400, 1600, 1.2, 0.3), 0.12), 0.9), (crunch(0.1, 500, 2500, 1200, 14), 0.4))), "a snowy scrape, a 'hup', the ball away"),
        (lambda: soft(then(burst(0.12, lo=200, hi=1000, decay=4, attack=0.04), s.whoosh(0.4, 250, 1100, q=1.0, attack=0.08, decay=3), 0.1, 0.6, 1.0), 3000), "a huff and a slow, big whoosh"),
    ],
    # the snowball landing and bursting (also its swat up close, and Rimeheart's ball at the wall)
    "enemy_yeti_burst": [
        (lambda: soft(s.mix((thump(0.16, 85, decay=8), 0.9), (crunch(0.3, 400, 3000, 1400, 15), 0.7)), 4500), "a snowball bursting: thud and crunch"),
        (lambda: soft(s.mix((burst(0.3, lo=200, hi=2200, decay=5, attack=0.005), 0.8), (thump(0.12, 100), 0.7), (s.at(crunch(0.2, 800, 4000, 700, 16, 4), 0.05), 0.4)), 4500), "a soft 'fwump' with snow falling after"),
        (lambda: soft(s.mix((thump(0.2, 70, decay=7), 0.9), (burst(0.15, lo=600, hi=3500, decay=7), 0.5), (s.at(tinks(3, 0.1, 2500, 4500, 17, 0.05), 0.04), 0.3)), 5000), "a heavier splat with a few icy bits"),
    ],
    # Frost Golem: the stomp landing (its ring turns to ice)
    "enemy_golem_stomp": [
        (lambda: soft(s.mix((thump(0.25, 60, decay=6), 1.0), (clack(350), 0.5), (s.at(ice_crack(0.3, 260, 18), 0.03), 0.5)), 5500), "a stone stomp and ice cracking out from it"),
        (lambda: soft(s.mix((thump(0.22, 70, decay=7), 1.0), (rumble(0.35, 200, 4), 0.6), (s.at(tinks(5, 0.2, 2200, 5000, 19), 0.05), 0.45)), 5500), "a thud, a rumble, shards of ice"),
        (lambda: soft(then(s.tone(150, 0.12, 12, SHELL), s.mix((thump(0.24, 55, decay=6), 1.0), (shatter(0.25, 5, 20), 0.4)), 0.02, 0.5, 1.0), 6000), "a rocky knock and a frozen crash"),
    ],
    # Glacier Golem (elite): its bigger stomp
    "enemy_glacier_stomp": [
        (lambda: soft(s.mix((thump(0.4, 45, decay=5), 1.0), (rumble(0.7, 180, 3), 0.8), (s.at(ice_crack(0.55, 320, 22), 0.04), 0.5), (s.at(shatter(0.3, 8, 23), 0.08), 0.4)), 6000), "a huge stomp, the ground rumbling, ice bursting"),
        (lambda: soft(s.mix((thump(0.35, 50, decay=5), 1.0), (s.tone(98, 0.6, 5, SHELL), 0.5), (s.at(tinks(9, 0.4, 2000, 5500, 24), 0.06), 0.5), (rumble(0.5, 250, 4), 0.5)), 6000), "a deep boom that rings, crystals scattering"),
        (lambda: soft(then(thump(0.2, 80, decay=8), s.mix((thump(0.4, 42, decay=4), 1.0), (shatter(0.4, 10, 25), 0.5), (rumble(0.6, 160, 3), 0.7)), 0.08, 0.6, 1.0), 6000), "a double boom and a big shatter"),
    ],
    # Glacier Golem: eight ice shards flying out as the stomp lands
    "enemy_glacier_shards": [
        (lambda: s.mix((soft(darts(8, 0.02, 2500, 6000, 0.35), 7000), 1.0), (tinks(6, 0.2, 3000, 6000, 26, 0.06), 0.5)), "eight shards zipping out, tinkling"),
        (lambda: s.mix((norm(burst(0.1, lo=2000, hi=7000, decay=6, attack=0.001)), 0.5), (s.at(tinks(8, 0.25, 2500, 5500, 27, 0.07), 0.02), 0.8)), "a crisp burst of ice splinters"),
        (lambda: soft(s.mix((s.whoosh(0.25, 2000, 6000, q=1.5, attack=0.005, decay=4), 0.8), (s.arp([2093, 2637, 3136, 3951], 0.03, 0.15, s.GLASS, decay=14), 0.5)), 7500), "a spray outward with four glassy notes"),
    ],
    # ---- Frostpeak's own rules ----
    # a patch of ice forming on the floor (a stomp's ring, Rimeheart's pound)
    "fx_ice_patch": [
        (lambda: s.mix((ice_crack(0.5, 420, 28), 0.9), (s.at(soft(norm(s.whoosh(0.4, 3000, 6000, q=2, attack=0.1, decay=3)), 7500), 0.03), 0.5)), "ice creeping out across the floor, crackling"),
        (lambda: s.mix((ice_crack(0.35, 400, 29), 0.8), (s.at(s.arp([1568, 1976, 2637], 0.06, 0.3, s.GLASS, decay=7), 0.08), 0.35)), "a quick freeze with three glassy notes"),
        (lambda: s.mix((soft(voice(0.4, 900, 2600, attack=0.05, decay=3), 6000), 0.2), (ice_crack(0.45, 150, 30, 2500), 0.8), (s.at(tinks(4, 0.2, 3000, 5000, 31), 0.2), 0.4)), "a rising frosty squeal and slow cracks"),
    ],
    # the chill landing on you: 30% slower for 2 s
    "fx_chill": [
        (lambda: s.mix((s.arp([2093, 1760, 1397, 1175], 0.05, 0.3, s.GLASS, decay=8), 0.5), (soft(burst(0.3, lo=2500, decay=4, attack=0.03), 8000), 0.3)), "four glassy notes falling, a cold breath"),
        (lambda: s.mix((voice(0.35, 1800, 700, attack=0.01, decay=3, vibrato=0.3, rate=22), 0.35), (s.at(tinks(4, 0.2, 2500, 4500, 32), 0.03), 0.5)), "a shivering slide down"),
        (lambda: s.mix((s.tone(1319, 0.4, 6, s.GLASS), 0.4), (s.at(s.tone(988, 0.35, 6, s.GLASS), 0.09), 0.4), (soft(s.whoosh(0.35, 6000, 2500, q=2, attack=0.02, decay=4), 8000), 0.3)), "two cold bell notes and a frosty hiss"),
    ],
    # an icicle landing on its ring: an Icefall room's (three every 6 s) and Rimeheart's (fourteen)
    "fx_icicle": [
        (lambda: s.mix((thump(0.12, 120), 0.9), (shatter(0.3, 8, 33), 0.9)), "an icicle hitting the floor and shattering"),
        (lambda: s.mix((s.tone(1100, 0.1, 14, s.GLASS), 0.5), (norm(burst(0.06, lo=1500, hi=7000, decay=7, attack=0.001)), 0.5), (s.at(tinks(6, 0.25, 2500, 6000, 34), 0.03), 0.7), (thump(0.1, 140), 0.7)), "a glassy crack and bits skittering away"),
        (lambda: s.mix((thump(0.18, 80, decay=8), 0.9), (ice_crack(0.2, 500, 35), 0.6), (s.at(shatter(0.2, 4, 36), 0.02), 0.5)), "a heavier spike driving in"),
    ],
    # ---- Rimeheart, the Yeti King ----
    # his roar: below half health, and before every Icefall (0.9 s)
    "boss_rime_roar": [
        (lambda: s.room(roar(0.95, 80, 28, 1100, 0.45), 0.2, 0.2), "a deep yeti roar"),
        (lambda: s.room(s.mix((roar(0.9, 65, 24, 900, 0.3), 1.0), (s.at(roar(0.6, 130, 40, 1500, 0.5), 0.12), 0.5)), 0.2, 0.2), "a two-voiced bellow"),
        (lambda: s.room(s.mix((roar(1.0, 95, 33, 1300, 0.5), 1.0), (s.at(ice_crack(0.6, 120, 37), 0.25), 0.25), (rumble(0.9, 150, 2), 0.5)), 0.2, 0.2), "a roar that shakes ice loose"),
    ],
    # Snowball Roll: the ball bowled down its lane, growing
    "boss_rime_roll": [
        (lambda: soft(rolling(1.3, 220, 500, 38), 3500), "a rumble that grows as the ball does"),
        (lambda: soft(s.mix(*[(s.at(thump(0.14, 70 - 3 * i, decay=8), 0.14 * i), 0.5 + 0.06 * i) for i in range(9)], (wind(1.3, 250, 900, 1.0, 0.8, 1.5), 0.6)), 3000), "tumbling thuds, heavier each turn"),
        (lambda: soft(s.mix((wind(1.2, 150, 500, 0.8, 0.8, 1.3), 1.0), (shape(crunch(1.2, 600, 3500, 900, 39, 0), 0.8, 2.0), 0.6), (s.at(thump(0.25, 55, decay=6), 1.0), 0.6)), 4000), "snow grinding along, ending in a thump"),
    ],
    # Ground Pound: both fists down, the ring turned to ice
    "boss_rime_pound": [
        (lambda: soft(s.mix((thump(0.5, 40, decay=4), 1.0), (rumble(0.9, 170, 2.5), 0.8), (s.at(ice_crack(0.7, 300, 40), 0.05), 0.45), (s.at(shatter(0.35, 9, 41), 0.06), 0.35)), 6000), "both fists down: a boom, and ice racing outward"),
        (lambda: soft(then(thump(0.25, 60, decay=7), s.mix((thump(0.5, 38, decay=4), 1.0), (s.tone(82, 0.8, 4, SHELL), 0.5), (ice_crack(0.6, 380, 42), 0.4)), 0.06, 0.7, 1.0), 6000), "a double slam that rings in the ground"),
        (lambda: soft(s.mix((thump(0.45, 45, decay=4), 1.0), (burst(0.4, lo=150, hi=1800, decay=4, attack=0.005), 0.6), (s.at(tinks(10, 0.6, 1800, 5000, 43, 0.1), 0.08), 0.45), (rumble(1.0, 140, 2), 0.7)), 6000), "a crater thud with crystals ringing after"),
    ],
    # Ice Fist: the backhand landing (and a chill)
    "boss_rime_fist": [
        (lambda: soft(then(s.whoosh(0.2, 300, 1800, q=1.2, attack=0.03, decay=4), s.mix((thump(0.16, 80, decay=8), 1.0), (shatter(0.18, 4, 44), 0.4)), 0.12), 6000), "a backhand whoosh and an icy smack"),
        (lambda: soft(s.mix((swish(0.22, 400, 2200), 0.8), (s.at(thump(0.14, 95), 0.1), 0.9), (s.at(s.arp([1760, 1397], 0.05, 0.2, s.GLASS, decay=10), 0.11), 0.35), (s.at(crunch(0.15, 800, 4000, 900, 45), 0.1), 0.4)), 6000), "a swing that lands cold: thud, two frozen notes"),
        (lambda: soft(then(growl(0.15, 100, 4), s.mix((burst(0.1, lo=300, hi=2500, decay=6), 0.7), (thump(0.18, 70, decay=7), 1.0), (ice_crack(0.2, 400, 46), 0.4)), 0.12, 0.5, 1.0), 6000), "a grunt and a crunching blow"),
    ],
    # Icefall: his arms go up and the icicles break loose overhead
    "boss_rime_icefall": [
        (lambda: s.mix((soft(rumble(1.2, 200, 2), 2500), 0.8), (ice_crack(1.2, 90, 47, 2200), 0.6), (s.at(tinks(8, 0.9, 2500, 5500, 48, 0.1), 0.2), 0.35)), "the roof groaning and ice cracking loose overhead"),
        (lambda: s.mix((soft(creak(1.0, 200, 700), 3000), 0.6), (s.at(ice_crack(0.8, 160, 49), 0.3), 0.6), (s.at(s.arp([3136, 2637, 2093, 1760, 1397], 0.12, 0.3, s.GLASS, decay=8), 0.4), 0.3)), "a long creak, then splitting ice and falling chimes"),
        (lambda: s.mix((soft(wind(1.2, 300, 1500, 1.1, 0.5), 4000), 0.6), (shape(ice_crack(1.2, 240, 50), 0.6, 1.0), 0.7), (soft(thump(0.3, 50, decay=5)), 0.5)), "a cold wind rising with a storm of cracks"),
    ],
    # ---- Frostpeak's pets ----
    # Snowball Skip, every 3 s: a snowball that skips on to two more
    "pet_snow_stoat": [
        (lambda: soft(then(squeak(2800, 0.05), s.mix((swish(0.1, 1200, 3500), 0.6), (s.at(crunch(0.1, 600, 3500, 1200, 51), 0.08), 0.7)), 0.06, 0.4, 1.0), 6000), "a squeak and a snowball's 'fwip-puff'"),
        (lambda: soft(s.mix(*[(s.at(s.mix((thump(0.06, 200 + 40 * i), 0.7), (crunch(0.07, 700, 3500, 1200, 52 + i), 0.6)), d), g) for i, (d, g) in enumerate(((0.05, 1.0), (0.2, 0.7), (0.32, 0.45)))], (swish(0.08, 1500, 3500), 0.4)), 6000), "a throw and three skips, each softer"),
        (lambda: soft(then(skitter(3, 0.03, 2600, 55), s.mix((burst(0.05, lo=1200, hi=4500, decay=7), 0.6), (thump(0.08, 180), 0.6)), 0.09, 0.4, 1.0), 6000), "a chitter and a packed-snow pop"),
    ],
    # Ice Slick, every 4 s
    "pet_floe_pup": [
        (lambda: soft(then(bark(0.12, 400), s.mix((burst(0.05, lo=500, hi=3000, decay=7), 0.8), (thump(0.1, 150), 0.6), (s.at(skid(0.2), 0.03), 0.4)), 0.12, 0.6, 1.0), 6000), "an 'arf', a flipper slap, ice sliding out"),
        (lambda: soft(s.mix((burst(0.04, lo=600, hi=3500, decay=7), 0.8), (s.at(burst(0.04, lo=600, hi=3500, decay=7), 0.09), 0.8), (s.at(skid(0.25), 0.1), 0.5), (s.at(s.tone(1568, 0.15, 12, s.GLASS), 0.12), 0.25)), 6500), "two wet slaps and a glassy slick"),
        (lambda: soft(then(then(bark(0.09, 450), bark(0.1, 380), 0.1), s.mix((splash(0.12, 3000, 56), 0.5), (ice_crack(0.2, 300, 57), 0.6)), 0.2, 0.6, 1.0), 6500), "'arf-arf' and a splash that freezes"),
    ],
    # Packed Snow, every 10 s
    "pet_snowbud": [
        (lambda: soft(s.mix(*[(s.at(s.mix((thump(0.07, 170), 0.8), (crunch(0.08, 500, 2500, 1500, 58 + i), 0.6)), i * 0.11), 1.0) for i in range(2)], (s.at(s.arp([659, 784], 0.08, 0.3, s.WARM, decay=6), 0.2), 0.35)), 4500), "pat-pat on packed snow, two warm notes"),
        (lambda: soft(s.mix((crunch(0.25, 400, 2500, 1300, 60, 4), 0.8), (thump(0.1, 140), 0.5), (s.at(s.tone(523, 0.3, 6, s.WARM), 0.08), 0.35)), 4500), "snow pressed down firm, a steady hum"),
        (lambda: soft(s.mix((voice(0.08, 700, 900, wave="tri", decay=5), 0.3), (s.at(thump(0.08, 160), 0.08), 0.8), (s.at(crunch(0.15, 600, 3000, 1400, 61), 0.08), 0.6), (s.at(glimmer([784, 988]), 0.15), 0.3)), 4500), "a little 'hm!', a pat, a twinkle"),
    ],
    # Tusk Jab, every 2 s: small, it plays often
    "pet_tuskling": [
        (lambda: soft(then(voice(0.06, 260, 200, wave="tri", decay=5), s.mix((clack(700), 0.8), (thump(0.08, 140), 0.7)), 0.05, 0.5, 1.0), 4500), "a grunt and a tusk 'tok'"),
        (lambda: soft(s.mix((swish(0.06, 800, 2200), 0.5), (s.at(s.tone(520, 0.07, 18, SHELL), 0.04), 0.7), (s.at(thump(0.08, 120), 0.04), 0.7)), 4500), "a quick jab that knocks like ivory"),
        (lambda: soft(then(bark(0.07, 300), s.mix((burst(0.03, lo=1500, decay=8), 0.6), (s.tone(700, 0.05, 20, s.WARM), 0.5)), 0.06, 0.5, 1.0), 4500), "an 'oof' and a sharp poke"),
    ],
    # Trunk Vacuum, every 5 s: pulls enemies together and stomps. The stomp
    # lands STOMP_LANDS into each take, so its cue is that much before the piece.
    "pet_mini_mammoth": [
        (lambda: soft(s.mix((trumpet(0.2, 320, 520), 0.5), (s.at(inhale(0.22, 400, 2000), 0.02), 0.6), (s.at(thump(0.2, 70, decay=7), STOMP_LANDS), 1.0)), 4500), "a toot, a trunk-suck, a stomp"),
        (lambda: soft(s.mix((inhale(0.24, 300, 2400), 0.7), (s.at(s.mix((thump(0.22, 65, decay=6), 1.0), (crunch(0.2, 400, 2500, 1000, 62), 0.5)), STOMP_LANDS), 1.0)), 4500), "a whooshing pull and a snowy thud"),
        (lambda: soft(s.mix((trumpet(0.14, 380, 600), 0.5), (s.at(s.whoosh(0.2, 2000, 400, q=1.3, attack=0.02, decay=3), 0.05), 0.7), (s.at(thump(0.18, 80, decay=7), STOMP_LANDS), 1.0)), 4500), "a short trumpet, enemies yanked in, bump"),
    ],
    # Snow Skid (Legendary), every 4 s
    "pet_frost_wilf": [
        (lambda: s.mix((soft(skid(0.4), 7500), 0.8), (s.at(soft(crunch(0.25, 800, 4000, 700, 63, 3)), 0.1), 0.4), (s.at(glimmer([1319, 1568, 1976]), 0.15), 0.3)), "a skid round on the ice, glinting"),
        (lambda: s.mix((soft(voice(0.18, 500, 760, attack=0.03, decay=3, vibrato=0.08, rate=7)), 0.45), (s.at(soft(skid(0.35), 7500), 0.1), 0.8), (s.at(glimmer([1568, 1976]), 0.22), 0.3)), "a yip and a sliding lap"),
        (lambda: s.mix((soft(s.whoosh(0.4, 1500, 5000, q=1.6, attack=0.05, decay=3), 7500), 0.7), (s.at(tinks(5, 0.3, 2500, 5000, 64, 0.06), 0.05), 0.4), (s.at(glimmer([1175, 1568, 1760]), 0.18), 0.3)), "a frosty swirl with ice ticking off it"),
    ],
    # Little Avalanche (Legendary), every 5 s
    "pet_rimeling": [
        (lambda: s.mix((soft(s.mix(*[(s.at(thump(0.09, 150 - 12 * i, decay=10), 0.09 * i), 0.6 + 0.08 * i) for i in range(5)], (wind(0.5, 300, 1200, 1.1, 0.7), 0.5))), 1.0), (s.at(glimmer([1175, 1568]), 0.1), 0.3)), "a little snowball tumbling, growing"),
        (lambda: s.mix((soft(then(roar(0.2, 220, 45, 2000, 0.3), rolling(0.45, 400, 700, 65, 0.7), 0.15, 0.4, 1.0)), 1.0), (s.at(glimmer([1319, 1760]), 0.2), 0.3)), "a tiny roar and a rolling rumble"),
        (lambda: s.mix((soft(s.mix((swish(0.12, 600, 1800), 0.5), (s.at(crunch(0.4, 400, 2500, 900, 66, 2), 0.08), 0.8), (s.at(thump(0.14, 90), 0.1), 0.7))), 1.0), (s.at(s.arp([784, 988, 1175], 0.05, 0.3, s.BELL, decay=7), 0.12), 0.3)), "a heave, snow crunching along, a jingle"),
    ],
    # Aurora Veil (Mythic), every 4 s: a curtain of northern light across the room
    "pet_aurora_drake": [
        (lambda: s.mix((voice(0.6, 660, 990, attack=0.15, decay=2, vibrato=0.2, rate=7), 0.25), (soft(s.whoosh(0.6, 800, 4000, q=1.4, attack=0.2, decay=3), 6500), 0.5), (s.at(s.arp([1047, 1319, 1568, 2093, 2637], 0.07, 0.4, s.GLASS, decay=6), 0.1), 0.45)), "a curtain of light sweeping over, chiming"),
        (lambda: s.mix((s.arp([523, 784, 1047, 1319, 1568], 0.08, 0.6, s.GLASS, decay=4), 0.4), (soft(wind(0.65, 600, 3500, 1.3, 0.5), 6500), 0.5), (s.at(glimmer([2093, 2637, 3136], 0.05), 0.3), 0.35)), "a rising glass chord with wind and sparkles"),
        (lambda: s.mix((voice(0.7, 440, 660, attack=0.2, decay=2, vibrato=0.15, rate=5), 0.2), (voice(0.7, 554, 831, attack=0.2, decay=2, vibrato=0.15, rate=6), 0.2), (s.at(soft(s.whoosh(0.5, 3000, 800, q=1.5, attack=0.1, decay=3), 6500), 0.1), 0.45), (s.at(glimmer([1319, 1760, 2217, 2637], 0.06), 0.15), 0.4)), "a shimmering two-note hum with a sweep"),
    ],
}


def main():
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    manifest = {}
    for name, takes in SOUNDS.items():
        manifest[name] = []
        for letter, (fn, note) in zip("abc", takes):
            base = os.path.join(out, f"{name}_{letter}")
            x = s.finish(fn())
            x = x * (0.89 / max(np.abs(x).max(), 1e-9))
            wavfile.write(base + ".wav", SR, (np.clip(x, -1, 1) * 32767).astype(np.int16))
            subprocess.run([FF, "-y", "-loglevel", "error", "-i", base + ".wav", "-b:a", "160k", base + ".mp3"], check=True)
            manifest[name].append({"variant": letter, "file": os.path.basename(base) + ".wav", "note": note, "ms": round(len(x) / SR * 1000)})
        print(name, [m["ms"] for m in manifest[name]])
    json.dump(manifest, open(os.path.join(out, "manifest.json"), "w"), indent=1)


if __name__ == "__main__":
    main()
