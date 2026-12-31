#!/bin/bash
# Sur le PORTABLE, sans sudo : garde ici une copie des sauvegardes du serveur (forum, site, reglages).
#   laurzya-sauvegarde installer <utilisateur@adresse>  premiere copie, essai de restauration, puis copie chaque jour toute seule
#   laurzya-sauvegarde copier      copie maintenant (la base chaque fois, les fichiers une fois par semaine)
#   laurzya-sauvegarde essai       essaie de restaurer la derniere sauvegarde, a part, sur le serveur
#   laurzya-sauvegarde etat        dit de quand date la derniere copie
# Le serveur ne connait pas ce portable et ne peut donc pas effacer ces copies.
set -u
export LC_ALL=C.UTF-8
umask 077
ICI=${LAURZYA_COPIES:-${HOME:?}/Sauvegardes-Laurzya}; R=/var/backups/laurzya; MOI=$HOME/.local/bin/laurzya-sauvegarde
CONF=$HOME/.config/laurzya-sauvegarde; UNITES=$HOME/.config/systemd/user
[ "$(id -u)" != 0 ] || { echo "PROBLEME : a lancer sans sudo, sur le portable"; exit 1; }
non() { echo "PROBLEME : $1"; exit 1; }
serveur() { ssh -o BatchMode=yes -o ConnectTimeout=15 -o ServerAliveInterval=20 -o ServerAliveCountMax=6 "$(cat "$CONF")" "$@"; }
dernier() { serveur "sudo -n ls -1 $R" | grep -E "^$1-[0-9]{8}-[0-9]{4}\.$2$" | sort | tail -1; }
# $1 = nom du fichier : copie, compare l'empreinte, puis seulement donne son vrai nom
prendre() {
  local e; [ -s "$ICI/$1" ] && return 0
  serveur "sudo -n cat $R/$1" > "$ICI/en-cours.part" && e=$(serveur "sudo -n sha256sum $R/$1" | cut -d' ' -f1) && [ ${#e} = 64 ] &&
    [ "$(sha256sum "$ICI/en-cours.part" | cut -d' ' -f1)" = "$e" ] && gzip -t < "$ICI/en-cours.part" && mv "$ICI/en-cours.part" "$ICI/$1" && echo "OK      $1 ($(du -h "$ICI/$1" | cut -f1))"
}
garder() { ls -1 "$ICI" | grep -E "^$1-[0-9]{8}-[0-9]{4}\." | sort | head -n -"$2" | while read -r f; do rm -f "${ICI:?}/${f:?}"; done; }

copier() {
  local b f
  [ -s "$CONF" ] || non "pas encore installe"
  mkdir -p "$ICI" && exec 9>"$ICI/.verrou" && flock -n 9 || non "une copie est deja en cours"
  [ "$(df --output=avail -m "$ICI" | tail -1)" -gt 3000 ] || non "moins de 3 Go libres sur ce portable"
  serveur true || non "le serveur ne repond pas (Tailscale allume ?)"
  b=$(dernier flarum-db 'sql\.gz'); f=$(dernier flarum-fichiers 'tar\.gz'); [ -n "$b" ] && [ -n "$f" ] || non "aucune sauvegarde lisible sur le serveur"
  prendre "$b" || non "copie de la base ratee"
  [ -n "${TOUT:-}" ] || [ -z "$(find "$ICI" -name 'flarum-fichiers-*.tar.gz' -mtime -6 | head -1)" ] && { prendre "$f" || non "copie des fichiers ratee"; }
  garder flarum-db 60; garder flarum-fichiers 3
  touch "$ICI/.derniere"; echo "OK      copies a jour dans $ICI"
}

essai() {
  local b f
  b=$(dernier flarum-db 'sql\.gz'); f=$(dernier flarum-fichiers 'tar\.gz'); [ -s "$ICI/$b" ] && [ -s "$ICI/$f" ] || non "lance d'abord la copie"
  [ "$(serveur "sudo -n sha256sum $R/$b $R/$f" | cut -d' ' -f1 | sort)" = "$(sha256sum "$ICI/$b" "$ICI/$f" | cut -d' ' -f1 | sort)" ] || non "la copie du portable est differente"
  serveur "sudo -n bash -s -- $R/$b $R/$f" <<'SERVEUR'
set -u; export LC_ALL=C.UTF-8; umask 027
DB=$1; FI=$2; E=laurzya_essai_restauration; PORT=8198; SRV=
T=$(mktemp -d /var/www/essai-restauration-XXXXXX) || exit 1
fin() { [ -z "$SRV" ] || kill -- "-$SRV" 2>/dev/null; mariadb -e "DROP DATABASE IF EXISTS $E; DROP USER IF EXISTS $E@localhost" </dev/null 2>/dev/null; rm -rf "${T:?}"; }
trap fin EXIT
non() { echo "PROBLEME : restauration impossible : $1. Le vrai forum n'a pas ete touche."; exit 1; }
www() { runuser -u www-data -- env HOME=/tmp COMPOSER_HOME="$T/.composer" COMPOSER_NO_INTERACTION=1 "$@"; }
[ "$(df --output=avail -m /var/www | tail -1)" -gt 3000 ] || non "moins de 3 Go libres"
tar xzf "$FI" -C "$T" </dev/null || non "archive illisible"
F=$T/var/www/flarum; S=$T/var/www/laurzya
[ -f "$F/config.php" ] && [ -f "$F/composer.lock" ] && [ -f "$S/index.html" ] && [ -s "$T/etc/caddy/Caddyfile" ] || non "il manque des fichiers"
echo "OK      site : $(find "$S" -maxdepth 1 -name '*.html' | wc -l) pages, $(find "$S/telechargements" -type f 2>/dev/null | wc -l) telechargements"
mkdir -p "$F/storage/cache" "$F/storage/views"; chown -R www-data:www-data "$F"; chown www-data:www-data "$T"; chmod 750 "$T"; chmod 755 "$T/var" "$T/var/www"
( cd "$F" && www composer install --no-dev --prefer-dist --no-progress --no-scripts -q ) </dev/null > "$T/log" 2>&1 || { tail -8 "$T/log"; non "composants du forum"; }
MDP=$(openssl rand -hex 24)
mariadb -e "DROP DATABASE IF EXISTS $E; CREATE DATABASE $E CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci; CREATE OR REPLACE USER $E@localhost IDENTIFIED BY '$MDP'; GRANT ALL ON $E.* TO $E@localhost" </dev/null && gunzip < "$DB" | mariadb "$E" || non "base illisible"
PRE=$(php -r '$c = require $argv[1]; echo $c["database"]["prefix"] ?? "";' "$F/config.php" </dev/null)
MDP=$MDP php -r '$f=$argv[1]; $c=require $f; $c["database"]["database"]=$argv[2]; $c["database"]["username"]=$argv[2]; $c["database"]["password"]=getenv("MDP"); $c["database"]["host"]="localhost"; $c["url"]="http://127.0.0.1:".$argv[3]; file_put_contents($f, "<?php return ".var_export($c, true).";");' "$F/config.php" "$E" "$PORT" </dev/null && grep -q "$E" "$F/config.php" || non "reglage de la copie"
( cd "$F" && www php flarum cache:clear && www php flarum assets:publish ) </dev/null > "$T/log" 2>&1 || { tail -8 "$T/log"; non "le forum restaure ne demarre pas"; }
setsid runuser -u www-data -- env PHP_CLI_SERVER_WORKERS=4 php -S "127.0.0.1:$PORT" -t "$F/public" </dev/null >/dev/null 2>&1 & SRV=$!
sleep 2
for p in / /all /api; do c=$(curl -s -m 40 --noproxy 127.0.0.1 -o "$T/p" -w '%{http_code}' "http://127.0.0.1:$PORT$p" </dev/null); [ "$c" = 200 ] || non "$p repond $c"; done
n() { mariadb -N "$E" -e "select count(*) from \`$PRE$1\`" </dev/null; }
[ "$(n users)" -ge 1 ] || non "aucun compte dans la base"
echo "OK      forum restaure et ouvert : $(n users) compte(s), $(n tags) rubrique(s), $(n discussions) discussion(s)"
echo "RESTAURATION REUSSIE (copie d'essai effacee, vrai forum intact)"
SERVEUR
}

case "${1:-}" in
installer)
  echo "== 1/4 Liaison avec le serveur"
  [[ "${2:-}" =~ ^[a-z_][a-z0-9_-]*@[A-Za-z0-9.:-]+$ ]] || non "adresse du serveur absente"
  mkdir -p "$(dirname "$CONF")" && echo "$2" > "$CONF"
  serveur true || non "connexion automatique impossible (Tailscale allume ? cle SSH avec phrase secrete ?)"
  serveur "sudo -n true" || non "le serveur demande un mot de passe pour sudo"
  echo "OK      connexion automatique"
  echo "== 2/4 Sauvegarde neuve et copie (environ 600 Mo, patiente)"
  serveur "sudo -n /usr/local/bin/laurzya-backup.sh" || non "la sauvegarde du serveur a echoue"
  ( TOUT=1 copier ) || exit 1
  echo "== 3/4 Essai de restauration, a part"
  essai || exit 1
  echo "== 4/4 Copie automatique"
  mkdir -p "$UNITES" "$(dirname "$MOI")"; [ "$(realpath "$0")" = "$(realpath -m "$MOI")" ] || install -m 755 "$0" "$MOI"
  printf '[Unit]\nDescription=Copie des sauvegardes Laurzya\n[Service]\nType=oneshot\nExecStart=%s auto\n' "$MOI" > "$UNITES/laurzya-sauvegarde.service"
  printf '[Unit]\nDescription=Copie des sauvegardes Laurzya, chaque jour\n[Timer]\nOnCalendar=daily\nPersistent=true\nRandomizedDelaySec=10min\n[Install]\nWantedBy=timers.target\n' > "$UNITES/laurzya-sauvegarde.timer"
  systemctl --user daemon-reload && systemctl --user start laurzya-sauvegarde.service && systemctl --user enable --now -q laurzya-sauvegarde.timer || non "la copie automatique ne marche pas"
  echo "OK      chaque jour, des que le portable est allume et Tailscale connecte"
  lsblk -no TYPE 2>/dev/null | grep -q crypt && echo "OK      disque du portable chiffre" || echo "INFO    disque du portable non chiffre : ces copies y sont lisibles en cas de vol"
  echo "SAUVEGARDES HORS DU SERVEUR : TERMINE";;
copier) copier;;
auto)
  # Le reseau peut arriver apres l'ouverture de la session : trois essais
  for i in 1 2 3; do ( copier ) && exit 0; [ $i = 3 ] || sleep "${PAUSE:-300}"; done
  [ -n "$(find "$ICI/.derniere" -mtime -7 2>/dev/null)" ] && exit 0
  notify-send -u critical "Sauvegardes Laurzya" "Aucune copie depuis plus de 7 jours. Tape : laurzya-sauvegarde copier" 2>/dev/null; exit 1;;
essai) essai;;
etat) [ -e "$ICI/.derniere" ] && echo "Derniere copie : $(date -r "$ICI/.derniere" '+%d/%m/%Y %H:%M')" && ls -lh "$ICI" || echo "Aucune copie";;
*) sed -n '2,7s/^# \?//p' "$0";;
esac
