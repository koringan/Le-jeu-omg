#!/usr/bin/env bash
# Vérifications communes aux fils et à la CI. Marche depuis un clone neuf, sans écran.
#
#   scripts/check.sh             rapide : import, démarrage, sauvegardes, et les tests modifiés sur la branche
#   scripts/check.sh --all       tout, comme la CI
#   scripts/check.sh lore rites  import, puis ces tests seulement
#
# Un test est un fichier SISYPHUS_V9_2/tests/<nom>_test.gd qui affiche <NOM>_TEST_OK à la fin.
# Il est pris automatiquement : rien à ajouter ici ni dans la CI.
# Sortie : 0 si tout passe, 1 si un contrôle échoue, 2 si le script n'a pas pu travailler.
set -uo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
PROJECT=$ROOT/SISYPHUS_V9_2
GODOT_VERSION=${GODOT_VERSION:-4.8}
# Le script lui-même est relancé par xargs pour chaque test : ces valeurs passent par l'environnement.
export SISYPHUS_CHECK_LOGS=${SISYPHUS_CHECK_LOGS:-$(mktemp -d "${TMPDIR:-/tmp}/sisyphus-check.XXXXXX")}
LOGS=$SISYPHUS_CHECK_LOGS
mkdir -p "$LOGS"

ESSENTIAL="save_roundtrip save_migration legacy_saves corrupt_save progression"
# Mesure un temps réel : lancé seul, après les autres.
ALONE="frame_cost"
# En secondes. Un test arrêté par une erreur de script ne se ferme pas seul.
export TEST_LIMIT=${TEST_LIMIT:-400}

fatal() { echo "check.sh : $*" >&2; exit 2; }

find_godot() {
  local want="$GODOT_VERSION.stable" dir
  if [ -n "${GODOT:-}" ]; then
    [ -x "$GODOT" ] || command -v "$GODOT" >/dev/null || fatal "GODOT=$GODOT est introuvable"
    return
  fi
  if command -v godot >/dev/null && [[ $(godot --version 2>/dev/null) == "$want"* ]]; then
    GODOT=$(command -v godot); return
  fi
  dir=${XDG_CACHE_HOME:-$HOME/.cache}/sisyphus-godot/$GODOT_VERSION
  GODOT=$dir/Godot_v$GODOT_VERSION-stable_linux.x86_64
  [ -x "$GODOT" ] && return
  [ "$(uname -s)-$(uname -m)" = Linux-x86_64 ] || fatal "Godot $GODOT_VERSION absent : donne son chemin avec GODOT=..."
  echo "Téléchargement de Godot $GODOT_VERSION..."
  mkdir -p "$dir"
  curl -fsSL --retry 4 -o "$dir/godot.zip" \
    "https://github.com/godotengine/godot-builds/releases/download/$GODOT_VERSION-stable/Godot_v$GODOT_VERSION-stable_linux.x86_64.zip" \
    && unzip -qo "$dir/godot.zip" -d "$dir" && rm "$dir/godot.zip" && chmod +x "$GODOT" \
    || fatal "téléchargement de Godot impossible"
}

# Lance Godot avec un dossier de données vide : user:// est celui des vraies parties,
# et des tests simultanés s'y marcheraient dessus.
sandboxed() { # <nom> <secondes> <arguments de godot...>
  local name=$1 limit=$2 home=$LOGS/home-$1; shift 2
  mkdir -p "$home"
  XDG_DATA_HOME=$home APPDATA=$home timeout "$limit" "$GODOT" --headless --path "$PROJECT" "$@" \
    > "$LOGS/$name.log" 2>&1 < /dev/null
}

# <nom> <code de sortie> <marque attendue> <motif d'erreur> <début>
verdict() {
  local name=$1 code=$2 marker=$3 errors=$4 took=$((SECONDS - $5)) why=""
  if grep -qE "$errors" "$LOGS/$name.log"; then why="erreurs dans le journal"
  elif [ "$code" = 124 ]; then why="trop long"
  elif [ "$code" != 0 ]; then why="code de sortie $code"
  elif [ -n "$marker" ] && ! grep -qF "$marker" "$LOGS/$name.log"; then why="$marker absent"
  fi
  if [ -z "$why" ]; then echo "ok      $name (${took} s)"; return 0; fi
  echo "ÉCHEC   $name (${took} s) : $why"
  echo "$name" >> "$LOGS/failed"
  return 1
}

STRICT='SCRIPT ERROR|Parse Error|ERROR:'

run_test() {
  local name=$1 marker errors=$STRICT start=$SECONDS code
  marker=$(tr '[:lower:]' '[:upper:]' <<< "$name")_TEST_OK
  if [ "$name" = save_roundtrip ]; then
    # Ce test abîme exprès une sauvegarde : le moteur affiche « Parse JSON failed ».
    marker=SAVE_ROUNDTRIP_OK errors='SCRIPT ERROR|Parse Error'
  fi
  sandboxed "$name" "$TEST_LIMIT" --fixed-fps 60 -s "res://tests/${name}_test.gd"
  code=$?
  verdict "$name" "$code" "$marker" "$errors" "$start"
}

if [ "${1:-}" = --one ]; then run_test "$2"; exit 0; fi

run_many() { # <nombre à la fois> <noms...>
  local jobs=$1; shift
  [ $# -gt 0 ] || return 0
  printf '%s\n' "$@" | xargs -P "$jobs" -I{} bash "${BASH_SOURCE[0]}" --one {}
}

all_tests() { (cd "$PROJECT/tests" && ls ./*_test.gd) | sed 's|^\./||; s|_test\.gd$||'; }

# Tests touchés depuis main, modifications non validées comprises.
changed_tests() {
  local base
  base=$(git -C "$ROOT" merge-base HEAD origin/main 2>/dev/null) || base=HEAD
  { git -C "$ROOT" diff --name-only --diff-filter=d "$base"
    git -C "$ROOT" ls-files --others --exclude-standard; } \
    | sed -n 's|^SISYPHUS_V9_2/tests/\(.*\)_test\.gd$|\1|p'
}

case "${1:-}" in
  "") tests="$ESSENTIAL $(changed_tests)" ;;
  --all) tests=$(all_tests) ;;
  -*) fatal "option inconnue : $1" ;;
  *) tests=$* ;;
esac
tests=$(tr ' ' '\n' <<< "$tests" | sed '/^$/d' | sort -u)
for name in $tests; do
  [ -f "$PROJECT/tests/${name}_test.gd" ] || fatal "pas de test tests/${name}_test.gd"
done

find_godot
export GODOT
echo "Journaux : $LOGS"

start=$SECONDS
sandboxed import 600 --editor --quit
if verdict import $? "" "$STRICT" "$start"; then
  start=$SECONDS
  sandboxed demarrage 300 --quit-after 120
  verdict demarrage $? "Zone atteinte" "$STRICT" "$start"
  together=() last=()
  for name in $tests; do
    if [[ " $ALONE " == *" $name "* ]]; then last+=("$name"); else together+=("$name"); fi
  done
  run_many "${JOBS:-$(nproc 2>/dev/null || echo 2)}" ${together[@]+"${together[@]}"}
  run_many 1 ${last[@]+"${last[@]}"}
fi

if [ ! -s "$LOGS/failed" ]; then
  echo "TOUT PASSE en $SECONDS s"
  exit 0
fi
while read -r name; do
  echo; echo "--- $name : fin du journal"
  grep -E "$STRICT" "$LOGS/$name.log" | head -n 10
  tail -n 15 "$LOGS/$name.log"
done < "$LOGS/failed"
echo; echo "ÉCHECS : $(sort "$LOGS/failed" | tr '\n' ' ')"
exit 1
