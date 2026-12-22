#!/usr/bin/env bash
# Joue une suite d'actions dans le vrai jeu et range les photos dans un dossier.
#   tools/verify/joue.sh <dossier> [--save <fichier.json>] <étapes...>
#   tools/verify/joue.sh /tmp/photos touche:ESPACE tenir:Z:5 photo:montee
# Les étapes sont décrites en tête de joue.gd. Le projet doit déjà être importé (scripts/check.sh le fait).
# Rendu logiciel : juste pour regarder l'image, jamais pour mesurer des FPS.
set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
[ $# -ge 2 ] || { sed -n '2,6s/^# \{0,1\}//p' "${BASH_SOURCE[0]}" >&2; exit 2; }
mkdir -p "$1"; out=$(cd "$1" && pwd); shift

# user:// est le dossier des vraies parties : le jeu reçoit un dossier vide à la place.
data=$(mktemp -d); trap 'rm -rf "$data"' EXIT
export XDG_DATA_HOME=$data APPDATA=$data VERIFY_OUT=$out
if [ "$1" = --save ]; then
  mkdir -p "$data/Sisyphus"; cp "$2" "$data/Sisyphus/sisyphus_save.json"; shift 2
fi

cache=${XDG_CACHE_HOME:-$HOME/.cache}/sisyphus-godot
godot=${GODOT:-$(ls "$cache"/*/Godot_v*_linux.x86_64 2>/dev/null | sort -V | tail -n 1)}
[ -n "$godot" ] || godot=godot
screen=()
[ -n "${DISPLAY:-}" ] || screen=(xvfb-run -a -s "-screen 0 1600x900x24")

status=0
timeout "${LIMIT:-300}" ${screen[@]+"${screen[@]}"} "$godot" --path "$here/../../SISYPHUS_V9_2" --audio-driver Dummy \
  --fixed-fps 60 --rendering-driver "${DRIVER:-opengl3}" --resolution 1600x900 -s "$here/joue.gd" -- "$@" \
  > "$out/journal.txt" 2>&1 || status=$?
grep -E 'distance .* phase|SCRIPT ERROR|Parse Error|ERROR:|ÉTAPE' "$out/journal.txt" || true
if [ "$status" != 0 ] || ! grep -q VERIFY_OK "$out/journal.txt" || grep -qE 'SCRIPT ERROR|Parse Error' "$out/journal.txt"; then
  echo "ÉCHEC (code $status), journal : $out/journal.txt"; exit 1
fi
echo "Photos : $out"
