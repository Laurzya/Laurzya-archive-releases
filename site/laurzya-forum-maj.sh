#!/bin/bash
# Sur le SERVEUR : met a jour le forum (Flarum, ses extensions et ses composants) pour corriger les failles connues.
#  - la nouvelle version est essayee sur une copie ; le vrai forum n'est touche que si la copie marche
#  - sauvegarde complete avant ; au moindre echec, l'ancienne version et l'ancienne base sont remises
# Peut etre relance sans risque. Lancer avec : sudo bash laurzya-forum-maj.sh
set -u
export LC_ALL=C.UTF-8
umask 027
F=${FORUM:-/var/www/flarum}; H=${HOTE:-forum.laurzya.com}; SAUV=/var/backups/laurzya-site
[ "$(id -u)" = 0 ] && [ -f "$F/config.php" ] || { echo "PROBLEME : a lancer sur le serveur, avec sudo"; exit 1; }
exec 9>/run/laurzya-forum-maj.lock; flock -n 9 || { echo "PROBLEME : une mise a jour est deja en cours"; exit 1; }
D=$(date +%Y%m%d-%H%M%S); T=$F.neuf-$D; V=$F.vieux-$D
www() { runuser -u www-data -- env HOME=/tmp COMPOSER_HOME="$T/.composer" COMPOSER_NO_INTERACTION=1 "$@"; }
flarum() { ( cd "$F" && runuser -u www-data -- php flarum "$@" ); }
version() { python3 -I -c 'import json,sys;print(next(p["version"] for p in json.load(open(sys.argv[1]+"/vendor/composer/installed.json"))["packages"] if p["name"]=="flarum/core"))' "$1"; }
# Accueil, liste, API et fichiers de la page. $1 = adresse du forum, le reste = options de curl
sain() {
  local u=$1 p c a; shift
  for p in / /all /api; do
    c=$(curl -s -m 40 -o "$P" -w '%{http_code}' "$@" "$u$p"); [ "$c" = 200 ] && [ -s "$P" ] || { echo "        $p repond $c"; return 1; }
    [ "$p" = / ] || continue
    for a in $(grep -oE "$u/assets/forum[^\"' ]*\.(js|css)[^\"' ]*" "$P" | sort -u); do
      c=$(curl -s -m 40 -o /dev/null -w '%{http_code}' "$@" "$a"); [ "$c" = 200 ] || { echo "        ${a##*/} repond $c"; return 1; }; done
  done
}
vrai() { sain "https://$H" --resolve "$H:443:127.0.0.1" ${CURL_ESSAI:-}; }
extensions() { mariadb -N "$1" -e "select value from \`${PRE}settings\` where \`key\`='extensions_enabled'" | python3 -I -c 'import json,sys;print(*sorted(json.load(sys.stdin)))'; }
lire() { php -r '$c = require $argv[1]; echo $c["database"][$argv[2]] ?? "";' "$F/config.php" "$1"; }

echo "== 1/5 Telechargement a part"
[ "$(df --output=avail -m "$F" | tail -1)" -gt 3000 ] || { echo "PROBLEME : moins de 3 Go libres, rien n'a ete change"; exit 1; }
AV=$(version "$F")
BASE=$(lire database); PRE=$(lire prefix); ESSAI=laurzya_essai_forum; P=$(mktemp); SRV=
fin() { [ -z "$SRV" ] || kill -- "-$SRV" 2>/dev/null; mariadb -e "DROP DATABASE IF EXISTS $ESSAI; DROP USER IF EXISTS $ESSAI@localhost" 2>/dev/null; rm -rf "$T" "$T.log" "$P"; }
trap fin EXIT
vrai || { echo "PROBLEME : le forum ne repond deja pas bien, rien n'a ete change"; exit 1; }
cp -a "$F" "$T" && chown -R www-data:www-data "$T" && chmod 750 "$T" || { echo "PROBLEME : copie impossible, rien n'a ete change"; exit 1; }
( cd "$T" && www composer update --with-all-dependencies --prefer-dist --no-dev --no-progress --no-scripts -q ) > "$T.log" 2>&1 || { tail -15 "$T.log"; echo "PROBLEME : telechargement impossible, rien n'a ete change"; exit 1; }
AP=$(version "$T"); [ -n "$AP" ] || { echo "PROBLEME : version illisible, rien n'a ete change"; exit 1; }
echo "OK      Flarum $AV -> $AP"

echo "== 2/5 Sauvegarde"
install -d -m 700 "$SAUV"; S="$SAUV/forum-avant-maj-$D.sql"
mariadb-dump --single-transaction --add-drop-table "$BASE" > "$S" && tail -1 "$S" | grep -q 'Dump completed' || { rm -f "$S"; echo "PROBLEME : sauvegarde impossible, rien n'a ete change"; exit 1; }
chmod 600 "$S"; echo "OK      $S"

echo "== 3/5 Essai sur une copie du forum"
stop() { echo "PROBLEME : $1. Le vrai forum n'a pas ete touche."; exit 1; }
MDP=$(openssl rand -hex 24); PORT=8199
mariadb -e "DROP DATABASE IF EXISTS $ESSAI; CREATE DATABASE $ESSAI CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci; CREATE OR REPLACE USER $ESSAI@localhost IDENTIFIED BY '$MDP'; GRANT ALL ON $ESSAI.* TO $ESSAI@localhost" && mariadb "$ESSAI" < "$S" || stop "copie de la base impossible"
MDP=$MDP php -r '$f=$argv[1]; $c=require $f; $c["database"]["database"]=$argv[2]; $c["database"]["username"]=$argv[2]; $c["database"]["password"]=getenv("MDP"); $c["database"]["host"]="localhost"; $c["url"]="http://127.0.0.1:".$argv[3]; file_put_contents($f, "<?php return ".var_export($c, true).";");' "$T/config.php" "$ESSAI" "$PORT" || stop "reglage de la copie impossible"
grep -q "$ESSAI" "$T/config.php" && ! grep -qF "'database' => '$BASE'" "$T/config.php" || stop "la copie n'est pas bien separee"
( cd "$T" && www php flarum migrate && www php flarum cache:clear && www php flarum assets:publish ) > "$T.log" 2>&1 || { tail -12 "$T.log"; stop "la nouvelle version refuse de demarrer"; }
setsid runuser -u www-data -- env PHP_CLI_SERVER_WORKERS=4 php -S "127.0.0.1:$PORT" -t "$T/public" > /dev/null 2>&1 9>&- & SRV=$!
sleep 2; sain "http://127.0.0.1:$PORT" --noproxy 127.0.0.1 || stop "la copie ne repond pas bien"
E1=$(extensions "$BASE"); E2=$(extensions "$ESSAI"); [ "$E1" = "$E2" ] || { echo "        avant : $E1"; echo "        apres : $E2"; stop "des extensions ont change d'etat"; }
kill -- "-$SRV" 2>/dev/null; SRV=
echo "OK      la copie marche avec Flarum $AP, $(wc -w <<< "$E1") extensions actives"

retour() {
  echo "PROBLEME : $1. Je remets l'ancienne version."
  if [ -d "$V/vendor" ]; then rm -rf "$F/vendor"; mv "$V/vendor" "$F/vendor"; cp -a "$V/composer.json" "$V/composer.lock" "$F/"; rm -rf "$V"; fi
  # Les tables ajoutees par la mise a jour sont retirees, puis la base d'avant est remise
  { echo "SET FOREIGN_KEY_CHECKS=0;"; mariadb -N -e "select concat('DROP TABLE IF EXISTS \`',table_name,'\`;') from information_schema.tables where table_schema='$BASE' and table_type='BASE TABLE'"; cat "$S"; } | mariadb "$BASE" || echo "PROBLEME : base non remise, garde $S et previens Claude"
  flarum cache:clear >/dev/null 2>&1; flarum assets:publish >/dev/null 2>&1; systemctl reload "$FPM" 2>/dev/null
  vrai && echo "OK      l'ancien forum remarche" || echo "PROBLEME : le forum ne repond pas, previens Claude"
  exit 1
}
FPM=$(systemctl list-units --plain --no-legend 'php*-fpm.service' 2>/dev/null | awk 'NR==1{print $1}')

echo "== 4/5 Mise en place"
trap '' INT HUP TERM   # une coupure de la connexion ne doit pas l'arreter au milieu
mkdir -m 750 "$V" && cp -a "$F/composer.json" "$F/composer.lock" "$V/" && mv "$F/vendor" "$V/vendor" && mv "$T/vendor" "$F/vendor" && cp "$T/composer.json" "$T/composer.lock" "$F/" || retour "mise en place impossible"
chown www-data:www-data "$F/composer.json" "$F/composer.lock"
systemctl reload "$FPM" 2>/dev/null
flarum migrate > "$T.log" 2>&1 || { tail -8 "$T.log"; retour "la base n'a pas pu etre mise a jour"; }
flarum cache:clear >> "$T.log" 2>&1 && flarum assets:publish >> "$T.log" 2>&1 || { tail -8 "$T.log"; retour "les fichiers du forum n'ont pas pu etre refaits"; }
# Le mot de passe de la base est dans ce fichier : lisible seulement par le forum
chown www-data:www-data "$F/config.php"; chmod 640 "$F/config.php"

echo "== 5/5 Controle"
vrai || { sleep 5; vrai; } || retour "le forum ne repond pas bien"
echo "OK      Flarum $(version "$F"), le forum repond"
X=$(cd "$F" && COMPOSER_ALLOW_SUPERUSER=1 COMPOSER_HOME="$T/.composer" timeout 60 composer audit --locked --no-dev --no-interaction --no-plugins --format=json 2>/dev/null | python3 -I -c 'import json,sys;d=json.load(sys.stdin)["advisories"];print(len(d), *sorted(d))' 2>/dev/null)
case "$X" in 0*) echo "OK      aucune faille connue" ;; "") echo "INFO    failles connues non verifiees" ;; *) echo "A VOIR  reste : $X" ;; esac
rm -rf "$V"
echo "MISE A JOUR DU FORUM TERMINEE"
