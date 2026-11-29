#!/bin/bash
# Sends prompts.py's twenty prompts to Codex, four at a time.
cd "$(dirname "$0")"
. ../../../frostpeak/codex_gen.sh
T=/c/Dev/ArcheroRoblox/assets/concepts/blocky/weapons/skins/thornwood
AREA=../../../frostpeak/boss08_rimeheart_views.png
ref() { case $1 in *bow) echo $T/boar_tusk_bow_single.png;; *staff|northern_light) echo $T/blackspine_staff_single.png;; *blade|*cleaver|glacierbreaker) echo $T/boarback_blade_single.png;; *) echo $T/burrfang_daggers.png;; esac; }
one() { gen "$1.png" "$1.txt" -i "$(ref $1)" -i "$AREA"; }
export -f one ref gen; export T AREA
ls *.txt | sed 's/\.txt$//' | xargs -P 4 -I{} bash -c 'one {}'
ls *.png | wc -l
