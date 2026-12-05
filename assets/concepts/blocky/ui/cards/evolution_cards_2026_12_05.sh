#!/usr/bin/env bash
# The 24 card evolutions' own icons (2026-12-05, docs/EVOLUTIONS.md): one Codex
# draw each on flat magenta, in the set's style, the prompt beside it
# (evolution_cards_prompts.py writes the prompts).
# Then: python -I assets/ui/glow_toy_cards/compose_icon.py <icon> legendary
cd "$(dirname "$0")" || exit 1
REFS="-i ../../../../ui/glow_toy_cards/icons_transparent/rainofarrows.png -i ../../../../ui/glow_toy_cards/icons_transparent/gravitywell.png"
one() {
	name="$1"
	[ -f "${name}_raw.png" ] && return 0
	{ cat "${name}.prompt.txt"; printf '\n\nSave the image in the current directory as %s_raw.png\n' "$name"; } \
		| timeout 900 codex exec $REFS --skip-git-repo-check > "${name}.log" 2>&1
	ls -la "${name}_raw.png"
}
export -f one
export REFS
printf '%s\n' starburstvolley sunfirephoenix eventhorizon deepfreeze steeltempest earthsplitter hemorrhage bladehalo arrowstorm deadeye spectrallegion twinturrets stormseeker orbitnova stasisfield prismcascade meteorshower warfrenzy mirrorguard guillotine spiritlegion soulreaper assassinate soulweb \
	| tr ' ' '\n' | xargs -P 4 -I{} bash -c 'one {}'
