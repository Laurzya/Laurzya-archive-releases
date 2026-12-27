#!/bin/sh
# Dans la VM FreeBSD, avec le compte normal : refait et republie les 5 paquets .pkg sans le nom du compte dedans.
# Memes versions, memes sources : presque rien a recompiler.   sh laurzya-freebsd-refaire.sh
set -eu
B=claude/project-thread-td4uue
[ "$(id -u)" != 0 ] || { echo "A lancer avec le compte normal, pas root."; exit 1; }
for o in git gh cargo perl; do command -v $o >/dev/null || { echo "Outil manquant : $o"; exit 1; }; done
MANQUE=""
for x in mail:0.19.0 remote:3.5.0 capture:2.5.1 rootcheck:1.4.0 drive:1.4.3; do
  a=${x%%:*}; v=${x##*:}; d=""
  for c in "$HOME"/*/; do
    if [ -d "$c/.git" ] && grep -q "^name = \"laurzya-$a\"" "$c/src-tauri/Cargo.toml" 2>/dev/null; then d=${c%/}; break; fi
  done
  if [ -z "$d" ]; then d="$HOME/laurzya-$a"; echo "== $a : dossier absent, telechargement"; gh repo clone "Laurzya/laurzya-$a" "$d" -- -q; fi
  cd "$d"
  if ! grep -q "^version = \"$v\"" src-tauri/Cargo.toml; then
    git stash -q || true
    git fetch -q origin main; git checkout -q -B main FETCH_HEAD
  fi
  grep -q "^version = \"$v\"" src-tauri/Cargo.toml || { echo "PROBLEME : $a n'est pas en $v"; MANQUE="$MANQUE $a"; continue; }
  if [ $a = rootcheck ]; then s=packaging/freebsd/fabriquer-pkg.sh; else s=src-tauri/packaging/freebsd/fabriquer-pkg.sh; fi
  git fetch -q origin "$B"; git checkout -q FETCH_HEAD -- "$s"
  echo "== $a $v"
  if sh "$s" --publier; then :; else MANQUE="$MANQUE $a"; fi
done
[ -z "$MANQUE" ] && echo "LES 5 SONT PUBLIES" || echo "PROBLEME avec :$MANQUE (copie-colle ce resultat a Claude)"
