#!/bin/bash
# gen <out.png> <prompt file> [-i reference]...: one Codex picture, skipped if it is already there.
# Codex's sandbox cannot always write into a worktree: the picture is then copied from
# ~/.codex/generated_images, where its log says it was saved (docs/PIPELINES.md, 8).
gen() {
  local out=$1 prompt=$2; shift 2
  [ -f "$out" ] && return 0
  local log; log=$(mktemp)
  timeout 900 codex exec "$@" --skip-git-repo-check < "$prompt" > "$log" 2>&1
  if [ ! -f "$out" ]; then
    local src; src=$(grep -o '[A-Za-z]:[^ "]*generated_images[^ "]*\.png\|/[^ "]*generated_images[^ "]*\.png' "$log" | tail -1)
    [ -n "$src" ] && cp "$(cygpath -u "$src" 2>/dev/null || echo "$src")" "$out"
  fi
  if [ -f "$out" ]; then echo "== $out"; rm -f "$log"; else echo "FAILED $out ($log)"; tail -3 "$log"; fi
}
