// Each section plays one cutscene: its chosen take through Web Audio, and its
// frames swapped in on the music's own clock (black before the first frame
// and after the last, as in the game).
let ctx = null;
const buffers = {};
let playing = null; // { key, take, src, startedAt, offset, duration }

const byKey = Object.fromEntries(AREAS.map((a) => [a.key, a]));

function context() {
  if (!ctx) ctx = new (window.AudioContext || window.webkitAudioContext)();
  return ctx;
}

async function buffer(key, take) {
  const id = key + "_" + take;
  if (buffers[id]) return buffers[id];
  for (const ext of ["ogg", "mp3"]) {
    try {
      const bytes = await fetch("audio/" + id + "." + ext).then((r) => {
        if (!r.ok) throw new Error(r.status);
        return r.arrayBuffer();
      });
      buffers[id] = await context().decodeAudioData(bytes);
      return buffers[id];
    } catch (e) {}
  }
  note("This take would not load here. Try opening the page in Chrome or Edge.");
  throw new Error("no audio");
}

function takeOf(key) {
  const input = document.querySelector(`input[name="take-${key}"]:checked`);
  return input ? input.value : "a";
}

function position() {
  if (!playing) return 0;
  return Math.max(0, context().currentTime - playing.startedAt + playing.offset);
}

function stop(keepFrame) {
  if (!playing) return;
  try { playing.src.stop(); } catch (e) {}
  const key = playing.key;
  document.querySelector(`[data-play="${key}"]`).classList.remove("playing");
  playing = null;
  if (!keepFrame) show(key, 0);
}

async function play(key, offset) {
  const c = context();
  if (c.state === "suspended") await c.resume();
  // preload this cutscene's frames so the swaps are instant
  byKey[key].frames.forEach((f) => { const im = new Image(); im.src = f.src; });
  const take = takeOf(key);
  const b = await buffer(key, take);
  stop(true);
  const src = c.createBufferSource();
  src.buffer = b;
  src.connect(c.destination);
  const at = c.currentTime + 0.03;
  offset = Math.min(Math.max(0, offset), b.duration - 0.05);
  src.start(at, offset);
  playing = { key, take, src, startedAt: at, offset, duration: b.duration };
  src.onended = () => {
    if (playing && playing.src === src) stop(false);
  };
  document.querySelector(`[data-play="${key}"]`).classList.add("playing");
}

function show(key, t) {
  const a = byKey[key];
  const stage = document.getElementById("stage-" + key);
  const img = document.getElementById("img-" + key);
  const cap = document.getElementById("cap-" + key);
  let frame = a.frames[0];
  for (const f of a.frames) if (t >= f.t) frame = f;
  const black = playing && playing.key === key && (t < a.frames[0].t || t >= a.end);
  stage.classList.toggle("black", !!black);
  if (!img.src.endsWith(frame.src)) img.src = frame.src;
  cap.textContent = black ? "black" : frame.shot;
  document.getElementById("time-" + key).textContent = t.toFixed(1) + " s";
  document.getElementById("head-" + key).style.width = (t / a.seconds) * 100 + "%";
}

function tick() {
  if (playing) show(playing.key, position());
  requestAnimationFrame(tick);
}
requestAnimationFrame(tick);

document.addEventListener("click", (e) => {
  const button = e.target.closest("[data-play]");
  if (button) {
    const key = button.dataset.play;
    if (playing && playing.key === key) stop(false);
    else play(key, 0).catch(() => {});
    return;
  }
  const seek = e.target.closest("[data-seek]");
  if (seek) {
    const key = seek.dataset.seek;
    const r = seek.getBoundingClientRect();
    const t = ((e.clientX - r.left) / r.width) * byKey[key].seconds;
    play(key, t).catch(() => {});
  }
});

// switching takes mid-play carries on from the same moment
document.addEventListener("change", (e) => {
  const m = e.target.name && e.target.name.match(/^take-(.+)$/);
  if (m && playing && playing.key === m[1]) play(m[1], position()).catch(() => {});
});

// ---- picks and notes: the page's database (COLLECTION/<area>), so Claude
// reads them back; Copy my picks is the fallback.
let db = null;
const saving = {};

function note(text) {
  const el = document.getElementById("saved");
  el.hidden = false;
  el.textContent = text;
}

function state(key) {
  const chosen = document.querySelector(`input[name="pick-${key}"]:checked`);
  return { pick: chosen ? chosen.value : "", note: document.getElementById("note-" + key).value.trim() };
}

function summary() {
  const parts = AREAS.map((a) => {
    const s = state(a.key);
    return s.pick ? a.name + " " + s.pick : null;
  }).filter(Boolean);
  document.getElementById("summary").textContent = parts.length ? "Picked: " + parts.join(", ") : "No picks yet.";
  try { localStorage.setItem(COLLECTION, JSON.stringify(Object.fromEntries(AREAS.map((a) => [a.key, state(a.key)])))); } catch (e) {}
}

async function save(key) {
  summary();
  if (!db) return;
  const s = state(key);
  saving[key] = s;
  try {
    await db.doc(COLLECTION + "/" + key).set({ area: byKey[key].name, pick: s.pick, note: s.note });
    note("Saved. I'll read your picks and notes from here.");
  } catch (err) {
    note("Couldn't save here; use Copy my picks and paste them to me.");
  }
}

function restore(key, body) {
  if (!body) return;
  if (typeof body.pick === "string" && body.pick) {
    const input = document.querySelector(`input[name="pick-${key}"][value="${body.pick}"]`);
    if (input) input.checked = true;
  }
  const area = document.getElementById("note-" + key);
  if (typeof body.note === "string" && !area.value) area.value = body.note;
}

document.addEventListener("change", (e) => {
  const m = e.target.name && e.target.name.match(/^pick-(.+)$/);
  if (m) save(m[1]);
});
AREAS.forEach((a) => {
  const area = document.getElementById("note-" + a.key);
  area.addEventListener("change", () => save(a.key));
});

document.getElementById("copy").addEventListener("click", async () => {
  const lines = AREAS.map((a) => {
    const s = state(a.key);
    return a.name + ": " + (s.pick || "no pick") + (s.note ? " (" + s.note + ")" : "");
  });
  const text = "Cutscene music picks\n" + lines.join("\n");
  const button = document.getElementById("copy");
  try {
    await navigator.clipboard.writeText(text);
    button.textContent = "Copied";
  } catch (err) {
    document.getElementById("summary").textContent = lines.join(" · ");
    button.textContent = "Copy the line above";
  }
  setTimeout(() => (button.textContent = "Copy my picks"), 1800);
});

try {
  const local = JSON.parse(localStorage.getItem(COLLECTION) || "{}");
  AREAS.forEach((a) => restore(a.key, local[a.key]));
} catch (e) {}
summary();

(async () => {
  try {
    db = window.claude && window.claude.use ? await window.claude.use("db") : null;
  } catch (e) {
    db = null;
  }
  if (!db) return;
  let loaded = false;
  for (const a of AREAS) {
    try {
      const snap = await db.doc(COLLECTION + "/" + a.key).get();
      if (snap && snap.exists) {
        restore(a.key, snap.data());
        loaded = true;
      }
    } catch (e) {}
  }
  summary();
  if (loaded) note("Your saved picks are loaded.");
})();
