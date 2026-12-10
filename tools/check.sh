#!/usr/bin/env bash
# Every gate CI runs, plus the type check CI does not, in one go:
#   tools/check.sh
# StyLua, Selene, luau-lsp (strict types), rojo build. Stops at the first
# failure. In-Roblox tests are separate: tools/studio/run_tests.luau.
set -euo pipefail
cd "$(dirname "$0")/.."
echo "== stylua"; stylua src tests
stylua --check src tests
echo "== selene"; selene src tests | tail -3
echo "== types"
rojo sourcemap default.project.json -o sourcemap.json >/dev/null
out=$(luau-lsp analyze --sourcemap=sourcemap.json --defs=globalTypes.d.luau src tests 2>&1 | grep -v "^\[INFO\]\|^\[WARN\]" || true)
if [ -n "$out" ]; then echo "$out"; exit 1; fi
echo "clean"
echo "== fonts"
# Every word on screen is in the one rounded font, Fredoka One (CLAUDE.md rule 11).
bad=$(grep -rnE "Enum\.Font\.[A-Za-z]+|Font\.(new|fromName|fromId)\(" src | grep -v "Enum\.Font\.FredokaOne" || true)
if [ -n "$bad" ]; then echo "$bad"; echo "Use Enum.Font.FredokaOne (or Chunky.font): CLAUDE.md rule 11."; exit 1; fi
echo "rounded"
echo "== currency icons"
# One coin and one diamond in the whole game, Config/ShopAssets' (CLAUDE.md rule 15).
bad=$(grep -rnEi "^\s*[A-Za-z]*(coin|gem|diamond)[A-Za-z]*\s*=\s*\"rbxassetid" src | grep -v "src/shared/Config/ShopAssets.luau" || true)
if [ -n "$bad" ]; then echo "$bad"; echo "Use ShopAssets.coin / ShopAssets.gem: CLAUDE.md rule 15."; exit 1; fi
echo "one of each"
echo "== item pictures"
# One picture per weapon and pet, asked of Util/ItemIcons by every screen
# (owner, 2026-11-19: "MAKE SURE THE ICONS ... ARE ALL THE SAME"; CLAUDE.md rule 16).
bad=$(grep -rnE "(ShopAssets|GearAssets)\.(weapons|pets)|GearAssets\.crateTiles|HatchUiAssets\.pieces\.Pet" src | grep -vE "^src/shared/(Util/ItemIcons|Config/(ShopAssets|GearAssets))\.luau:" || true)
if [ -n "$bad" ]; then echo "$bad"; echo "Ask Util/ItemIcons (ItemIcons.weapon / .pet / .of): CLAUDE.md rule 16."; exit 1; fi
echo "one each"
echo "== remotes"
# Every client-to-server remote is listened to in Net/Inbound: rate limited,
# the Debug ones in Studio only (the anti-exploit audit, docs/FIXES.md).
bad=$(grep -rnE "OnServerEvent|OnServerInvoke" src | grep -v "^src/server/Net/Inbound.luau:" || true)
if [ -n "$bad" ]; then echo "$bad"; echo "Listen through Net/Inbound: Inbound.on, or Inbound.debug for a Debug remote."; exit 1; fi
bad=$(grep -rnE "Inbound\.on\(Remotes\.Debug" src || true)
if [ -n "$bad" ]; then echo "$bad"; echo "A Debug remote is Studio's: Inbound.debug."; exit 1; fi
echo "all through Inbound"
echo "== preloads"
# PreloadAsync loads what an instance shows; handed a bare id it fetches nothing
# (measured 2026-12-05, docs/FIXES.md). Ids go through Client/Preload, which puts
# each on a label; SoundFx hands it Sound instances, and the first script stands alone.
bad=$(grep -rnE "PreloadAsync\(|\.PreloadAsync," src | grep -vE "^src/client/(Preload|Fx/SoundFx)\.luau:|^src/first/Loading\.client\.luau:" || true)
if [ -n "$bad" ]; then echo "$bad"; echo "Fetch through Client/Preload (fetch, fetchAsync, await, fetchInstances)."; exit 1; fi
echo "through Preload"
echo "== mesh detail"
# Automatic draws a rougher, shifted copy of a mesh below the top graphics quality,
# which is every phone (measured 2026-12-07, docs/FIXES.md): blocks poke into each other.
bad=$(grep -rnE "RenderFidelity\.(Automatic|Performance)" src || true)
if [ -n "$bad" ]; then echo "$bad"; echo "Meshes are made RenderFidelity.Precise (Util/MeshTemplates)."; exit 1; fi
echo "all Precise"
echo "== clips packed"
# A clip module is one packed string (Util/ClipPack): as Luau tables the folder was 6.6 MB of the
# 10.2 MB of compiled shared code every client is sent at every join (docs/PERFORMANCE.md).
bad=$(grep -L "ClipPack.unpack(" src/shared/Config/ModelClips/*.luau || true)
if [ -n "$bad" ]; then echo "$bad"; echo "Not packed: lune run tools/pack_clips.luau"; exit 1; fi
echo "all packed"
echo "== rojo build"; rojo build -o "${TMPDIR:-/tmp}/check.rbxl" | tail -1
echo "All gates pass."
