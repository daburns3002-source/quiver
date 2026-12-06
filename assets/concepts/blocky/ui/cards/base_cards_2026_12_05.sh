#!/usr/bin/env bash
# The card icons still in the old flat style, redrawn in the set's voxel style
# (2026-12-05): one Codex draw each on flat magenta, the prompt beside it
# (base_cards_prompts.py writes the prompts). Style from two of the set's voxel
# icons, subject from the card's old icon.
# Then: python -I assets/ui/glow_toy_cards/compose_icon.py <icon> <rarity>
cd "$(dirname "$0")" || exit 1
TILES=../../../../ui/glow_toy_cards
one() {
	name="$1"; old="$2"
	[ -f "${name}_raw.png" ] && return 0
	{ cat "${name}.prompt.txt"; printf '

Save the image in the current directory as %s_raw.png
' "$name"; } 		| timeout 900 codex exec -i "$TILES/icons_transparent/rainofarrows.png" -i "$TILES/icons_transparent/gravitywell.png" -i "$TILES/$old" --skip-git-repo-check > "${name}.log" 2>&1
	ls -la "${name}_raw.png"
}
export -f one
export TILES
python -I -c "
import importlib.util, pathlib
spec = importlib.util.spec_from_file_location('p', 'base_cards_prompts.py')
m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
for icon, _r, old, _n, _w in m.CARDS: print(icon, old)
" | xargs -P 4 -n 2 bash -c 'one "$0" "$1"'
