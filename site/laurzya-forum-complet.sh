#!/bin/bash
# Sur le SERVEUR : finit le forum en une fois.
#  - le système utilisé (Linux, Windows 11, macOS, iOS...) est affiché à côté de chaque message, sans que le membre puisse le cacher ;
#    seul le nom du système est gardé (ni navigateur, ni modèle d'appareil, ni adresse IP, ni pays), et rien pour l'administrateur
#  - case facultative « Système » sur le profil de chaque membre
#  - page des règles en français, anglais et espagnol, avec son lien
#  - émojis et coloration du code servis par notre serveur, sans service extérieur
# Au moindre échec, tout est remis comme avant. Peut être relancé sans risque. Le forum reste « en construction ».
# Lancer avec : sudo bash laurzya-forum-complet.sh        Pour retirer l'affichage du système : sudo bash laurzya-forum-complet.sh retour
set -uo pipefail
export LC_ALL=C.UTF-8
F=${FORUM:-/var/www/flarum}; SAUV=${SAUV:-/var/backups/laurzya-site}; U=${URL:-https://forum.laurzya.com}
[ "$(id -u)" = 0 ] && [ -f "$F/config.php" ] && [ -f "$F/extend.php" ] || { echo "PROBLEME : à lancer sur le serveur, avec sudo"; exit 1; }
QUI=$(stat -c %U "$F/storage"); GRP=$(stat -c %G "$F/storage"); D=$(date +%Y%m%d-%H%M%S); B="$SAUV/forum-avant-complet-$D"
BASE=$(php -r '$c = require $argv[1]; echo $c["database"]["database"];' "$F/config.php")
LIGNE="    ...require __DIR__.'/laurzya/reglages.php',"
PAQUET=${PAQUET:-https://raw.githubusercontent.com/Laurzya/Laurzya-archive-releases/claude/project-thread-bs5imj/site/laurzya-forum-complet.tar.gz}
SHA=40b4f09e73b6b443c09be0784f44cc04b575d3d4e829963eaa675f4cb1aafa02
www() { ( cd "$F" && runuser -u "$QUI" -- env HOME=/tmp COMPOSER_HOME=/tmp/composer-www COMPOSER_NO_INTERACTION=1 "$@" ); }
H=$(sed 's#^https\?://##; s#[:/].*##' <<< "$U")
marche() { local p c; for p in / /all /api; do c=$(curl -s -m 40 -o /dev/null -w '%{http_code}' --resolve "$H:443:127.0.0.1" "$U$p"); [ "$c" = 200 ] || { echo "        $p répond $c"; return 1; }; done; }
recharger() { local s; s=$(systemctl list-units --plain --no-legend 'php*-fpm.service' 2>/dev/null | awk 'NR==1{print $1}'); [ -z "$s" ] || systemctl reload "$s"; }

PRE=$(php -r '$c = require $argv[1]; echo $c["database"]["prefix"] ?? "";' "$F/config.php")
actif() { mariadb "$BASE" -N -e "select \`value\` from \`${PRE}settings\` where \`key\`='extensions_enabled'" | grep -q "\"$1\""; }
activer() { actif "$1" || www php flarum extension:enable "$1" >> "$B/journal" 2>&1; actif "$1"; }

if [ "${1:-}" = retour ]; then
  for e in datlechin-posted-on fof-masquerade; do actif $e && www php flarum extension:disable $e; done
  www php flarum cache:clear > /dev/null; recharger
  marche && echo "AFFICHAGE DU SYSTEME RETIRE" || echo "PROBLEME : préviens Claude"; exit
fi

echo "== 1/5 Sauvegarde"
marche || { echo "PROBLEME : le forum ne répond déjà pas bien, rien n'a été changé"; exit 1; }
mkdir -p "$SAUV" && mkdir -m 700 "$B" && mariadb-dump --single-transaction "$BASE" > "$B/base.sql" && cp -a "$F/composer.json" "$F/composer.lock" "$F/extend.php" "$F/vendor" "$B/" || { echo "PROBLEME : sauvegarde impossible, rien n'a été changé"; exit 1; }
echo "OK      $B"
curl -fsSL -m 180 -o "$B/paquet.tar.gz" "$PAQUET" && echo "$SHA  $B/paquet.tar.gz" | sha256sum -c --quiet - || { echo "PROBLEME : fichiers de Laurzya mal reçus, rien n'a été changé"; exit 1; }
trap '' INT HUP TERM
retour() {
  echo "PROBLEME : $1. Je remets le forum d'avant."
  # Les tables créées par Masquerade restent (vides) : on garde la note qui dit qu'elles existent, pour pouvoir relancer
  mariadb-dump --no-create-info --insert-ignore --where="extension='fof-masquerade'" "$BASE" "${PRE}migrations" > "$B/tables.sql" 2>/dev/null
  mv "$F/vendor" "$B/vendor-rate" && mv "$B/vendor" "$F/vendor" && cp -a "$B/composer.json" "$B/composer.lock" "$B/extend.php" "$F/" && mariadb "$BASE" < "$B/base.sql" && mariadb "$BASE" < "$B/tables.sql"
  www php flarum cache:clear > /dev/null 2>&1; recharger
  marche && echo "OK      le forum remarche comme avant" || echo "PROBLEME : préviens Claude, sauvegarde dans $B"; exit 1
}

echo "== 2/5 Plugins (1 minute environ)"
www composer require "datlechin/flarum-posted-on:^2.0" "fof/masquerade:^3.1" --prefer-dist --no-progress > "$B/journal" 2>&1 || { tail -8 "$B/journal"; retour "téléchargement impossible"; }
echo "OK      plugins téléchargés"

echo "== 3/5 Émojis, coloration du code et réglages"
tar xzf "$B/paquet.tar.gz" -C "$F" --no-same-owner laurzya && tar xzf "$B/paquet.tar.gz" -C "$F/public" --no-same-owner assets/emoji-laurzya assets/code-laurzya || retour "fichiers mal installés"
chown -R "$QUI:$GRP" "$F/laurzya" "$F/public/assets/emoji-laurzya" "$F/public/assets/code-laurzya"; chmod -R u=rwX,g=rX,o=rX "$F/laurzya" "$F/public/assets/emoji-laurzya" "$F/public/assets/code-laurzya"
if ! grep -qxF "$LIGNE" "$F/extend.php"; then
  [ "$(grep -cE '^return \[' "$F/extend.php")" = 1 ] || retour "fichier extend.php inattendu"
  L="$LIGNE" awk '{print} /^return \[/ {print ENVIRON["L"]}' "$B/extend.php" > "$B/extend.nouveau" && cat "$B/extend.nouveau" > "$F/extend.php"
fi
php -l "$F/extend.php" > /dev/null || retour "réglages refusés"
activer datlechin-posted-on && activer fof-masquerade && www php flarum migrate >> "$B/journal" 2>&1 && www php flarum cache:clear >> "$B/journal" 2>&1 || { tail -8 "$B/journal"; retour "activation impossible"; }
echo "OK      plugins activés, réglages de Laurzya en place"

echo "== 4/5 Case du profil et page des règles"
www php "$F/laurzya/installer.php" "$F" > "$B/installer" 2>&1 || { tail -8 "$B/installer"; retour "case ou règles impossibles"; }
cat "$B/installer"
www php flarum cache:clear >> "$B/journal" 2>&1 || retour "cache impossible à vider"
recharger

echo "== 5/5 Contrôle"
sleep 1; marche || retour "le forum ne répond plus bien"
echo "OK      le forum répond"
voir() { [ "$(curl -s -m 40 -o /dev/null -w '%{http_code}' --resolve "$H:443:127.0.0.1" "$U$1")" = 200 ] || retour "$1 ne s'ouvre pas"; }
voir "$(grep -oE '/p/[0-9]+-regles-du-forum' "$B/installer" | head -1)"; echo "OK      la page des règles s'ouvre"
voir /assets/emoji-laurzya/72x72/1f600.png; voir /assets/code-laurzya/loader.min.js; echo "OK      émojis et coloration du code servis par le serveur"
echo "VERIFICATION OK"
