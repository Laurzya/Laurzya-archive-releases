#!/bin/bash
# Sur le SERVEUR : met à jour l'apparence du forum (menus lisibles, formes plus rondes, menu du téléphone réparé).
# Ne touche qu'à un fichier de style : ni les membres, ni les messages, ni les réglages. Au moindre échec, l'ancien style est remis.
# Lancer avec : sudo bash laurzya-forum-style.sh        Pour revenir au style d'avant : sudo bash laurzya-forum-style.sh retour
set -uo pipefail
export LC_ALL=C.UTF-8
F=${FORUM:-/var/www/flarum}; SAUV=${SAUV:-/var/backups/laurzya-site}; U=${URL:-https://forum.laurzya.com}; S="$F/laurzya/forum.less"
SOURCE=${SOURCE:-https://raw.githubusercontent.com/Laurzya/Laurzya-archive-releases/claude/project-thread-bs5imj/site/laurzya-forum-style.less}
SHA=a5bd0313f9473bf3ff8365ccf38c27f4449b9200df463cf26667b067fa159e87
[ "$(id -u)" = 0 ] && [ -f "$S" ] || { echo "PROBLEME : à lancer sur le serveur, avec sudo"; exit 1; }
QUI=$(stat -c %U "$F/storage"); H=$(sed 's#^https\?://##; s#[:/].*##' <<< "$U"); B="$SAUV/forum-style-$(date +%Y%m%d-%H%M%S).less"; AVANT="$SAUV/forum-style-avant.less"
lire() { curl -s -m 60 --resolve "$H:443:127.0.0.1" "$U$1"; }
appliquer() {
  cat "$1" > "$S" && ( cd "$F" && runuser -u "$QUI" -- env HOME=/tmp php flarum cache:clear ) > /dev/null 2>&1 || return 1
  local p; p=$(lire / | grep -oE '/assets/forum\.css\?v=[a-z0-9]+' | head -1); [ -n "$p" ] && [ "$(lire "$p" | wc -c)" -gt 100000 ] || return 1
  CSS=$p; lire /api | grep -q '"allowSignUp"'
}
if [ "${1:-}" = retour ]; then
  [ -f "$AVANT" ] || { echo "PROBLEME : pas d'ancien style à remettre"; exit 1; }
  appliquer "$AVANT" && echo "ANCIEN STYLE REMIS" || echo "PROBLEME : préviens Claude"; exit
fi
echo "== 1/3 Sauvegarde du style actuel"
mkdir -p "$SAUV" && cp "$S" "$B" && { [ -f "$AVANT" ] || cp "$S" "$AVANT"; } || { echo "PROBLEME : sauvegarde impossible, rien n'a été changé"; exit 1; }
echo "OK      $B"
echo "== 2/3 Nouveau style"
N=$(mktemp); curl -fsSL -m 60 -o "$N" "$SOURCE" && echo "$SHA  $N" | sha256sum -c --quiet - || { echo "PROBLEME : style mal reçu, rien n'a été changé"; exit 1; }
echo "== 3/3 Contrôle"
if appliquer "$N" && lire "$CSS" | grep -q -- '--lz-tuile'; then echo "OK      le forum répond avec le nouveau style"; echo "VERIFICATION OK"
else appliquer "$B" && echo "PROBLEME : nouveau style refusé, l'ancien est remis. Copie-colle ce résultat à Claude." || echo "PROBLEME : préviens Claude, sauvegarde dans $B"; exit 1; fi
