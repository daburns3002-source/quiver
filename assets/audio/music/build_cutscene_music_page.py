"""Builds the area cutscenes' music audition page: each cutscene's frames play
in time with its music, in either take, so the score can be judged against
its pictures. Picks and notes save to the published page's database
(collection `cutscene_music`, one doc per area).

    python -I build_cutscene_music_page.py <render_dir> <out_dir>

<render_dir> is what `area_cutscene_themes.py` wrote (manifest.json and the
takes); the frames are each area's Claude Design bands
(`assets/concepts/blocky/ui/story/areas_raw/design/<area>/`, from
`areas.py bands`). Writes <out_dir>/index.html with frames/ and audio/ beside
it, to publish as one artifact.
"""
import html
import json
import os
import shutil
import sys

from PIL import Image

RENDER, OUT = sys.argv[1], sys.argv[2]
HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
BANDS = os.path.join(REPO, "assets", "concepts", "blocky", "ui", "story", "areas_raw", "design")
COLLECTION = "cutscene_music"
AREAS = {
    # key: (band folder, scene, boss, what the score does)
    "Thornwood": ("thornwood", "The Twang", "The Broodmother",
                  "E minor. A pizzicato tiptoe into the wood, the strand's twang, tremolo strings riding the shiver, "
                  "a heartbeat at the web, a bell for each pair of eyes, a stinger when she is behind them."),
    "DrownedVillage": ("village", "The Bell", "Old Tollcrab",
                       "Warm harp in D major for the village long ago and the bell's own four-note tune; D minor as "
                       "the water rises; the tune tolled lower for each passing age; an ocarina under the moon; BONG."),
    "BogheartCaverns": ("caverns", "The Island", "Grandmother Gulp",
                        "A minor. Harp drips down the root, a bell for each glowcap as it lights, two deep gulps, a "
                        "flute over the lake in F major, lily-pad hops, a breath, and the island opening its eyes."),
    "WindsweptCliffs": ("cliffs", "The Bridge", "The Tempest Roc",
                        "C minor. A swaying storm ostinato, a plank falling away, a lightning stab, then dead "
                        "silence when the wind stops, until the Roc rises beside the bridge."),
    "FrostpeakPass": ("frostpeak", "The Sneeze", "Rimeheart",
                      "D minor, the funny one. A shivering plod, \"ah... ah...\", ACHOO and its echo up the mountain, "
                      "two chest thumps and the roar, a gallop from the avalanche, and a \"bum-bum\" at the end."),
}
NAMES = {"Thornwood": "Thornwood", "DrownedVillage": "Drowned Village", "BogheartCaverns": "Bogheart Caverns",
         "WindsweptCliffs": "Windswept Cliffs", "FrostpeakPass": "Frostpeak Pass"}

manifest = json.load(open(os.path.join(RENDER, "manifest.json")))
os.makedirs(os.path.join(OUT, "frames"), exist_ok=True)
os.makedirs(os.path.join(OUT, "audio"), exist_ok=True)

data = []
for key, (folder, scene, boss, blurb) in AREAS.items():
    takes = {m["take"]: m for m in manifest if m["area"] == key}
    if not takes:
        continue
    m = takes["a"]
    starts = sorted((t, shot) for shot, ts in m["frames"].items() for t in ts)
    bands = sorted(f for f in os.listdir(os.path.join(BANDS, folder)) if f.endswith(".jpg"))
    assert len(bands) == len(starts), (key, len(bands), len(starts))
    os.makedirs(os.path.join(OUT, "frames", folder), exist_ok=True)
    frames = []
    for (t, shot), band in zip(starts, bands):
        dest = f"frames/{folder}/{band}"
        Image.open(os.path.join(BANDS, folder, band)).convert("RGB").resize((640, 360), Image.LANCZOS).save(
            os.path.join(OUT, dest), quality=72)
        frames.append({"t": t, "src": dest, "shot": shot})
    for take in takes:
        for ext in ("ogg", "mp3"):
            shutil.copy(os.path.join(RENDER, f"{key}_{take}.{ext}"), os.path.join(OUT, "audio", f"{key}_{take}.{ext}"))
    data.append({"key": key, "name": NAMES[key], "scene": scene, "boss": boss, "blurb": blurb, "frames": frames,
                 "end": m["frames_end"], "seconds": m["seconds"]})

css = open(os.path.join(HERE, "..", "page.css"), encoding="utf-8").read()
sections = []
for a in data:
    k = a["key"]
    sections.append(f"""<section class="cut" data-area="{k}">
  <header><h2>{html.escape(a['name'])}: {html.escape(a['scene'])}</h2><p>{html.escape(a['boss'])} · {a['end']:.1f} s of pictures. {html.escape(a['blurb'])}</p></header>
  <div class="stage" id="stage-{k}"><img alt="" id="img-{k}" src="{a['frames'][0]['src']}"><span class="cap" id="cap-{k}">{html.escape(a['frames'][0]['shot'])}</span></div>
  <div class="ctl">
    <button class="play" type="button" data-play="{k}" aria-label="Play {html.escape(a['name'])} with its music"><span class="tri"></span></button>
    <div class="seg" role="radiogroup" aria-label="Take">
      <label><input type="radio" name="take-{k}" value="a" checked><span>A · Orchestral</span></label>
      <label><input type="radio" name="take-{k}" value="b"><span>B · Chip</span></label>
    </div>
    <span class="ms" id="time-{k}">0.0 s</span>
  </div>
  <div class="bar seek" data-seek="{k}" aria-hidden="true"><i id="head-{k}"></i></div>
  <div class="verdict">
    <span class="label">Your pick</span>
    <label class="pick"><input type="radio" name="pick-{k}" value="A"><span>A</span></label>
    <label class="pick"><input type="radio" name="pick-{k}" value="B"><span>B</span></label>
    <label class="pick"><input type="radio" name="pick-{k}" value="Redo"><span>Neither, redo</span></label>
  </div>
  <label class="note" for="note-{k}">Notes for this one (optional)</label>
  <textarea id="note-{k}" rows="2" placeholder="e.g. louder BONG, slower at the start"></textarea>
</section>""")

page = f"""<title>Area Cutscene Music</title>
<meta name="claude:viewport-fit-sides" content="cover">
<link rel="preconnect" href="https://fonts.googleapis.com"><link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Luckiest+Guy&family=Fredoka:wght@400;500;600&display=swap">
<style>{css}
/* Layout: one column, a cutscene per section; its frames play in a 16:9 stage in time with the chosen take. */
:root {{ --stage: #07070b; --cap-bg: rgba(7, 7, 11, .72); --cap-fg: #f3f4fb; }}
.cut {{ background: var(--panel); border: 1px solid var(--line); border-radius: 16px; padding: 16px; gap: 12px; }}
.stage {{ position: relative; aspect-ratio: 16 / 9; max-width: 100%; background: var(--stage); border-radius: 10px; overflow: hidden; }}
.stage img {{ width: 100%; height: 100%; object-fit: cover; display: block; image-rendering: pixelated; }}
.stage.black img {{ visibility: hidden; }}
.cap {{ position: absolute; left: 10px; bottom: 10px; background: var(--cap-bg); color: var(--cap-fg); font-weight: 600; font-size: 13px; padding: 3px 9px; border-radius: 999px; letter-spacing: .04em; text-transform: uppercase; }}
.ctl {{ display: flex; gap: 12px; align-items: center; flex-wrap: wrap; }}
.seg {{ display: inline-flex; border: 1px solid var(--line); border-radius: 999px; padding: 3px; gap: 3px; }}
.seg input {{ position: absolute; opacity: 0; pointer-events: none; }}
.seg span {{ display: block; padding: 6px 12px; border-radius: 999px; font-weight: 600; font-size: 14px; cursor: pointer; }}
.seg input:checked + span {{ background: var(--accent); color: var(--accent-ink); }}
.seg input:focus-visible + span {{ outline: 3px solid var(--fg); outline-offset: 1px; }}
.bar {{ height: 8px; border-radius: 4px; background: var(--line); overflow: hidden; cursor: pointer; }}
.bar i {{ display: block; height: 100%; width: 0; background: var(--wave); }}
.verdict {{ display: flex; gap: 8px; align-items: center; flex-wrap: wrap; }}
.verdict .label, .note {{ font-weight: 600; font-size: 14px; color: var(--muted); }}
.verdict .label {{ margin-right: 4px; }}
textarea {{ font: 400 15px var(--body); color: var(--fg); background: var(--bg); border: 1px solid var(--line); border-radius: 10px; padding: 8px 10px; resize: vertical; width: 100%; box-sizing: border-box; }}
textarea:focus-visible {{ outline: 3px solid var(--accent); outline-offset: 1px; }}
.play.playing .tri {{ width: 14px; height: 18px; border: 0; margin: 0; border-left: 5px solid var(--accent-ink); border-right: 5px solid var(--accent-ink); }}
</style>
<main class="wrap">
  <header class="top-head">
    <h1>Area Cutscene Music</h1>
    <p class="intro">Music for the five new area cutscenes, each scored to its own shots like King Bloblin's. Press play to hear it with the cutscene's frames in time. The camera moves and effects are in the Design clips, so these are only the still frames. Every score comes in two takes: A is orchestral, like the King's, and B is the game's chip sound. Switch takes while it plays to compare them. Pick one for each area, or ask for a redo. Once all five are picked they go up as one sound file, which is 1 of your 14 audio uploads.</p>
    <p class="saved" id="saved" hidden></p>
  </header>
  {"".join(sections)}
  <footer class="picks">
    <p id="summary">No picks yet.</p>
    <button type="button" id="copy">Copy my picks</button>
  </footer>
</main>
<script>const AREAS = {json.dumps(data).replace("<", "\\u003c")}; const COLLECTION = {json.dumps(COLLECTION)};</script>
<script>{open(os.path.join(HERE, "cutscene_music_page.js"), encoding="utf-8").read()}</script>"""
open(os.path.join(OUT, "index.html"), "w", encoding="utf-8").write(page)
print(os.path.join(OUT, "index.html"), len(page) // 1024, "KB,", sum(len(a["frames"]) for a in data), "frames")
