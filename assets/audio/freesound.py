"""Takes cut from CC0 recordings on Freesound, rendered like synth.py's.

    python -I freesound.py <out_dir> <round> <cache_dir>

Round 10 (owner, 2026-10-23): "find properly licensed sword sounds ... that
sound as close to the clip as possible". The clip's own sounds come from a
game, so it is only the measuring stick: every CC0 sword sound Freesound
found was cut into single swings and scored against each of the clip's three
blows (DTW over log-mel frames), and the closest are here. Every source was
checked as CC0 (Creative Commons Zero, public domain) on its own page, so no
credit is owed and they can ship in a commercial game. Sources are not kept
in the repo; they download into <cache_dir> by sound id.

A take is a list of layers, each (sound id, start, end, offset, gain): the
slam is a whoosh with an impact laid 0.5 s in, the clip's own timing, since
no single recording had both. Every take plays 10% quicker (resampled, so a
touch higher too), as the owner asked of the clip.
"""
import json
import os
from fractions import Fraction
import subprocess
import sys
import urllib.request

import numpy as np
from scipy.io import wavfile
from scipy.signal import resample_poly

SR = 44100
QUICK = (10, 11)  # resample ratio: 10% quicker
FF = os.environ.get("FFMPEG", "ffmpeg")

# sound id: (author, title), for credit we choose to give. All CC0, checked
# 2026-10-23 on each sound's page.
SOURCES = {
    "522701": ("julianmateo_", "Weapon, Sword, Metal sword, Swing, fast, impact"),
    "614170": ("videofueralle", "Swishes_4_strong_fast.wav"),
    "481954": ("craigsmith", "R26-31-Large Sword Whooshes.wav"),
    "782966": ("GrayEpic", "Sword Swing Connect"),
    "651500": ("darcyadam", "DCA Heavy Ground Attack.aif"),
    "667419": ("hz37", "Swish wipe HZA 16-05-2022.wav"),
    "380488": ("deleted_user_6479820", "Sword Swipes"),
    "672569": ("Teaganbear", "Swoosh Slam.wav"),
    "682143": ("HenKonen", "Metal swoosh 1.wav"),
    "547042": ("CogFireStudios", "Hit Impact Sword 3"),
    "693581": ("rottako", "drop-item-heavy1.mp3"),
    "553886": ("sukondi", "Smash Sound Effect | Smash/knock wood"),
    "531862": ("magnuswaker", "Seismic Slam"),
    "614063": ("magnuswaker", "Heavy Metal Impact 2"),
    "827570": ("AudioPapkin", "Sound Design Elements Impact SFX PS 111"),
    # Round 32, Phoenix Arrow (owner, 2026-11-13, a firebird's cry over fire,
    # after a reference short whose own audio is not used). CC0, checked
    # 2026-11-13 on each sound's page.
    "697363": ("GrayEpic", "Eagle s.mp3"),
    "583615": ("Johnnie_Holiday", "Eagle.wav"),
    "875513": ("loganzsound", "Red Tailed Hawk Cries"),
    "823066": ("Filmscore", "Hawk squawk call"),
    "260555": ("LookIMadeAThing", "Basic Fire Whoosh 2"),
    "244926": ("hnhnh", "fire-whoosh.wav"),
    "178886": ("martian", "red whoosh gladiator 04.wav"),
    "186374": ("samararaine", "Bonfire Being Lit"),
    # Round 37, the war cry (owner, 2026-12-05: the synthesised horn Battle
    # Cry and Bellow shared was "wrong"; a man's shout instead). CC0, checked
    # 2026-12-05 on each sound's page.
    "521830": ("joelcarrsound", "Middle Ages War Cry.wav"),
    "521831": ("joelcarrsound", "Middle Ages War Cry 3.wav"),
    "521832": ("joelcarrsound", "Middle Ages War Cry 2.wav"),
    "396230": ("zatar", "Elf Male Warcry.wav"),
    "866006": ("Simonus18", "Battle cry scream 01 - male screaming - before the battle, warcry"),
    "866007": ("Simonus18", "Battle cry scream 02 - male screaming - before the battle, warcry"),
    "621352": ("WelvynZPorterSamples", "Male Yelling out a War Cry 3 - WITH reverb.wav"),
    # Round 38, the same war cry made cartoony (owner, 2026-12-05: none of
    # round 37's real shouts fit; "cartoony"). CC0, checked 2026-12-05.
    "712116": ("A_kn", "Cartoon-like male attack effort vocal sfx"),
    "343950": ("Reitanna", "HYAH!.wav"),
    "149267": ("spenseriv", "Hi-ya!"),
    "249807": ("spookymodem", "Battlecry.wav"),
    "588659": ("ThePig01", "CHARGE.wav"),
    "97977": ("oldedgar", "Kung Fu Yell.aif"),
    # Round 39, the war cry with no voice (owner, 2026-12-05: "Not a voice",
    # a blast of sound). CC0, checked 2026-12-05.
    "539956": ("adharca", "war horn.wav"),
    "392180": ("kirmm", "Battle_horn_1.wav"),
    "856540": ("Artiom_Constantinov", "medieval viking horn"),
    "332468": ("alienmothballs", "Drum.wav"),
    "856173": ("brktkrgll", "Apocalyptic Cinematic Brass Braam Impact"),
    "816376": ("harrisonlace", "DSGNStngr_basic trailer boom impact"),
    "245878": ("thma", "gong hit loud close.wav"),
    "879271": ("Qvantor", "Low Gong Hit"),
}

# Rounds whose takes keep the recording's own speed (a voice sped up 10%
# sounds smaller).
NATURAL = {"37", "38", "39"}

# The slam's whoosh sits under its impact, as in the clip.
WHOOSH, IMPACT = 0.5, 1.0

ROUNDS = {
    "10": {
        "sword_swing": [
            ("a", [("522701", 0.30, 1.01, 0, 1)], "Closest to the clip's first swing: a fast metal sword swing (julianmateo_)."),
            ("b", [("614170", 0.44, 0.93, 0, 1)], "A strong, fast swish (videofueralle)."),
            ("c", [("481954", 5.89, 6.33, 0, 1)], "A large sword whoosh, deeper (craigsmith)."),
            ("d", [("782966", 0.00, 0.59, 0, 1)], "A sword swing with a bit of edge on it (GrayEpic)."),
        ],
        "sword_swing_2": [
            ("a", [("614170", 0.44, 0.93, 0, 1)], "Closest to the clip's second swing: the strong, fast swish (videofueralle)."),
            ("b", [("651500", 0.05, 0.53, 0, 1)], "The swing of a heavy attack, without its landing (darcyadam)."),
            ("c", [("667419", 0.00, 0.44, 0, 1)], "A short bright swish (hz37)."),
            ("d", [("380488", 2.43, 2.84, 0, 1)], "A sword swipe, lighter (Sword Swipes)."),
        ],
        "sword_slam": [
            ("a", [("667419", 0.00, 0.44, 0, WHOOSH), ("672569", 0.08, 0.95, 0.5, IMPACT)], "Closest to the clip's slam: the bright swish into a swoosh slam (hz37 + Teaganbear)."),
            ("b", [("667419", 0.00, 0.44, 0, WHOOSH), ("682143", 0.00, 0.82, 0.5, IMPACT)], "The bright swish into a ringing metal swoosh (hz37 + HenKonen)."),
            ("c", [("782966", 1.51, 1.99, 0, WHOOSH), ("672569", 0.08, 0.95, 0.5, IMPACT)], "An edgier swing into the swoosh slam (GrayEpic + Teaganbear)."),
            ("d", [("380488", 2.43, 2.84, 0, WHOOSH), ("672569", 0.08, 0.95, 0.5, IMPACT)], "A lighter swipe into the swoosh slam (Sword Swipes + Teaganbear)."),
            ("e", [("667419", 0.00, 0.44, 0, WHOOSH), ("547042", 0.00, 0.75, 0.5, IMPACT)], "The bright swish into a metal sword impact, more clang (hz37 + CogFireStudios)."),
        ],
    },
    # Round 11 (owner, 2026-10-23): blows 1 and 2 picked (10 C and 10 D), "i
    # dont like the 3rd ones". New slams: whooshes from the same two
    # recordings as the picked blows, so the combo is one sword, each into a
    # different kind of impact from a wider CC0 search (thud, wood, boom,
    # clang, designed).
    "11": {
        "sword_slam": [
            ("a", [("481954", 17.74, 18.10, 0, WHOOSH), ("693581", 0.04, 0.74, 0.5, IMPACT)], "Closest to the clip: the large sword whoosh into a heavy thud (craigsmith + rottako)."),
            ("b", [("380488", 1.07, 1.46, 0, WHOOSH), ("693581", 0.04, 0.74, 0.5, IMPACT)], "Blow 2's lighter swipe into the same heavy thud (Sword Swipes + rottako)."),
            ("c", [("481954", 17.74, 18.10, 0, WHOOSH), ("553886", 0.88, 1.41, 0.5, IMPACT)], "The large whoosh into a hard wooden smash (craigsmith + sukondi)."),
            ("d", [("481954", 5.89, 6.33, 0, WHOOSH), ("531862", 0.00, 1.35, 0.5, IMPACT)], "The large whoosh into a deep seismic boom, the biggest (craigsmith + magnuswaker)."),
            ("e", [("481954", 17.74, 18.10, 0, WHOOSH), ("614063", 0.00, 0.71, 0.5, IMPACT)], "The large whoosh into a heavy metal clang (craigsmith + magnuswaker)."),
            ("f", [("481954", 17.74, 18.10, 0, WHOOSH), ("827570", 0.00, 1.33, 0.5, IMPACT)], "The large whoosh into a designed game impact with a tail (craigsmith + AudioPapkin)."),
        ],
    },
    # Round 32 (owner, 2026-11-13): Phoenix Arrow, after eleven synthesised
    # takes missed, "use this for reference" (a stock firebird sound): a real
    # bird of prey's cry laid over a real fire whoosh.
    "32": {
        "fx_phoenix": [
            ("a", [("260555", 0.10, 0.95, 0, 0.8), ("697363", 0.03, 1.25, 0.05, 1.0)], "An eagle's scream over a fire roar (GrayEpic + LookIMadeAThing)."),
            ("b", [("178886", 0.45, 1.10, 0, 0.8), ("875513", 0.04, 0.55, 0.08, 1.0)], "A hawk's cry riding a fast fire whoosh (loganzsound + martian)."),
            ("c", [("244926", 0.19, 1.30, 0, 0.75), ("583615", 2.35, 2.75, 0.10, 1.0)], "A short eagle screech on a long flame (Johnnie_Holiday + hnhnh)."),
            ("d", [("186374", 1.30, 1.90, 0, 0.9), ("260555", 0.10, 0.95, 0.05, 0.6), ("823066", 30.52, 31.05, 0.15, 1.0)], "A flame catching, then a hawk's squawk over the roar (samararaine + LookIMadeAThing + Filmscore)."),
        ],
    },
    # Round 37 (owner, 2026-12-05): a real war cry for Battle Cry and Bellow.
    # Battle Cry shouts on kills, so the takes are short; a cut inside a long
    # scream fades out over its sixth number (seconds).
    "37": {
        "fx_battle_cry": [
            ("a", [("521832", 0.08, 0.70, 0, 1)], "A short, sharp shout (joelcarrsound)."),
            ("b", [("521830", 0.08, 1.16, 0, 1)], "A medieval soldier's war cry, about a second (joelcarrsound)."),
            ("c", [("521831", 0.18, 1.90, 0, 1)], "A longer medieval war cry (joelcarrsound)."),
            ("d", [("396230", 0.54, 1.56, 0, 1)], "A warrior's battle shout (zatar)."),
            ("e", [("866006", 0.26, 1.30, 0, 1)], "A short, rough battle scream (Simonus18)."),
            ("f", [("866007", 0.10, 1.40, 0, 1, 0.35)], "The start of a long battle scream, faded (Simonus18)."),
            ("g", [("621352", 0.32, 1.60, 0, 1, 0.40)], "A man yelling a war cry in a big hall, faded (WelvynZPorterSamples)."),
        ],
    },
    # Round 38 (owner, 2026-12-05): none of round 37 fit; "cartoony". Short,
    # light shouts, and round 37's sharpest one played higher (a seventh
    # number is the speed, so 1.35 is 35% quicker and higher).
    "38": {
        "fx_battle_cry": [
            ("a", [("712116", 0.36, 0.70, 0, 1)], "A cartoon hero's 'Hah!' (A_kn)."),
            ("b", [("712116", 3.30, 3.78, 0, 1)], "A longer cartoon attack shout (A_kn)."),
            ("c", [("343950", 0.02, 0.32, 0, 1)], "A quick 'HYAH!' (Reitanna)."),
            ("d", [("149267", 0.02, 1.76, 0, 1)], "A big 'Hi-ya!' (spenseriv)."),
            ("e", [("249807", 0.46, 1.68, 0, 1)], "A goofy battle cry (spookymodem)."),
            ("f", [("588659", 0.28, 1.92, 0, 1)], "Someone yelling 'CHARGE!' (ThePig01)."),
            ("g", [("97977", 0.28, 1.00, 0, 1)], "A kung fu yell (oldedgar)."),
            ("h", [("521832", 0.08, 0.70, 0, 1, 0.04, 1.35)], "Round 37's short shout, higher and quicker, like a little hero (joelcarrsound)."),
        ],
    },
    # Round 39 (owner, 2026-12-05): none of round 38 fit either; "Not a
    # voice", a blast of sound: real horns, a war drum, brass, a boom, gongs.
    # None fit; the owner then chose no war cry at all, so Battle Cry and
    # Bellow are silent and no take of rounds 37 to 39 was uploaded.
    "39": {
        "fx_battle_cry": [
            ("a", [("539956", 0.08, 1.10, 0, 1, 0.30)], "A real war horn's blast (adharca)."),
            ("b", [("392180", 0.06, 1.10, 0, 1, 0.30)], "A battle horn, brighter (kirmm)."),
            ("c", [("856540", 0.30, 1.30, 0, 1, 0.30)], "A medieval viking horn (Artiom_Constantinov)."),
            ("d", [("332468", 0.00, 0.44, 0, 1), ("539956", 0.08, 1.10, 0.03, 0.7, 0.30)], "A war drum hit with the horn over it (alienmothballs + adharca)."),
            ("e", [("856173", 0.00, 1.20, 0, 1, 0.40)], "A big cinematic brass hit (brktkrgll)."),
            ("f", [("816376", 0.00, 1.20, 0, 1, 0.35)], "A movie-trailer boom (harrisonlace)."),
            ("g", [("245878", 0.00, 1.20, 0, 1, 0.50)], "A gong struck hard (thma)."),
            ("h", [("332468", 0.00, 0.44, 0, 1), ("879271", 0.00, 1.10, 0, 0.6, 0.40)], "A war drum and a low gong together (alienmothballs + Qvantor)."),
        ],
    },
}


def preview_url(sid):
    page = urllib.request.urlopen(urllib.request.Request(f"https://freesound.org/s/{sid}/", headers={"User-Agent": "Mozilla/5.0"}), timeout=30).read().decode("utf-8", "replace")
    start = page.index("https://cdn.freesound.org/previews/")
    return page[start:page.index('"', start)].replace("-lq.", "-hq.")


def source(cache, sid):
    path = os.path.join(cache, sid + ".mp3")
    if not os.path.exists(path):
        os.makedirs(cache, exist_ok=True)
        url = preview_url(sid)
        open(path, "wb").write(urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"}), timeout=30).read())
    raw = subprocess.run([FF, "-loglevel", "error", "-i", path, "-ac", "1", "-ar", str(SR), "-f", "s16le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.int16).astype(float) / 32768


def render(cache, layers, quick=True):
    parts = []
    for sid, start, end, offset, gain, *rest in layers:
        x = source(cache, sid)[int(start * SR):int(end * SR)].copy()
        fade = int(SR * 0.004)
        x[:fade] *= np.linspace(0, 1, fade)
        tail = int(SR * (rest[0] if rest else 0.04))
        x[-tail:] *= np.linspace(1, 0, tail)
        if len(rest) > 1:
            step = Fraction(1 / rest[1]).limit_denominator(100)
            x = resample_poly(x, step.numerator, step.denominator)
        parts.append((int(offset * SR), x / (np.abs(x).max() + 1e-9) * gain))
    out = np.zeros(max(o + len(x) for o, x in parts))
    for o, x in parts:
        out[o:o + len(x)] += x
    return resample_poly(out, *QUICK) if quick else out


if __name__ == "__main__":
    out, rnd, cache = sys.argv[1], sys.argv[2], sys.argv[3]
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    from synth import LEVEL, finish  # noqa: E402

    os.makedirs(out, exist_ok=True)
    manifest_path = os.path.join(out, "manifest.json")
    manifest = json.load(open(manifest_path)) if os.path.exists(manifest_path) else {}
    for name, takes in ROUNDS[rnd].items():
        manifest[name] = []
        for letter, layers, note in takes:
            x = finish(render(cache, layers, rnd not in NATURAL), target_rms=LEVEL.get(name, 0.14))
            base = os.path.join(out, f"{name}_{letter}")
            wavfile.write(base + ".wav", SR, (np.clip(x, -1, 1) * 32767).astype(np.int16))
            subprocess.run([FF, "-y", "-loglevel", "error", "-i", base + ".wav", "-b:a", "160k", base + ".mp3"], check=True)
            manifest[name].append({"variant": letter, "file": os.path.basename(base) + ".wav", "note": note, "ms": round(len(x) / SR * 1000)})
            print(name, letter, round(len(x) / SR * 1000), "ms")
    json.dump(manifest, open(manifest_path, "w"), indent=1)
