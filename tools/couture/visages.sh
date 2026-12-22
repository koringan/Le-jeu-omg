#!/bin/bash
# Refait les têtes des Fidèles après une modification de scripts/follower_looks.gd.
# usage : GODOT=<godot 4.8> tools/couture/visages.sh
D=$(cd "$(dirname "$0")" && pwd)
${GODOT:-godot} --headless --path "$D/../../SISYPHUS_V9_2" -s "$D/visages.gd"
