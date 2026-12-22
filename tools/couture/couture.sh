#!/bin/bash
# Refait les vêtements : simulation (1 à 4 min chacune), accessoires, maillages Godot.
# usage : PYTHON=<python avec bpy et scipy> GODOT=<godot 4.8> tools/couture/couture.sh [exomis|chiton_m|chiton_f ...]
set -e
D=$(cd "$(dirname "$0")" && pwd); P=$D/../../SISYPHUS_V9_2; T=${TMP_COUTURE:-/tmp/couture}; mkdir -p "$T"
UBC=res://assets/characters/ubc
for k in ${@:-exomis chiton_m chiton_f}; do
  [ -n "$SANS_SIMULATION" ] || ${PYTHON:-python3} "$D/drape.py" $k "$T/$k.npz" 90
  ${PYTHON:-python3} "$D/habille.py" $k "$T/$k.npz" "$T/h_$k"
  case $k in
    exomis) n=sisyphe; b=Superhero_Male_FullBody;;
    chiton_m) n=fidele_m; b=Superhero_Male_FullBody;;
    chiton_f) n=fidele_f; b=Superhero_Female_FullBody;;
  esac
  ${GODOT:-godot} --headless --path "$P" -s "$D/assemble.gd" -- "$T/h_$k" res://assets/characters/vetements $n "$UBC/$b.gltf"
done
