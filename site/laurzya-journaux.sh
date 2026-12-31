#!/bin/bash
# Sur le SERVEUR, lecture seule : dit quelles donnees techniques des visiteurs sont gardees, et combien de temps (page Confidentialite).
#  Aucun reglage n'est change. Aucune adresse, aucun nom n'est affiche : seulement des nombres et des dates.
# Lancer avec : sudo bash laurzya-journaux.sh
set -u
export LC_ALL=C.UTF-8
C=${C:-/etc/caddy/Caddyfile}; F=${F:-/var/www/flarum}; V=${V:-/var/log}; S=${S:-/var/backups}
[ "$(id -u)" = 0 ] || { echo "PROBLEME : a lancer sur le serveur, avec sudo"; exit 1; }
IP='([0-9]{1,3}\.){3}[0-9]{1,3}|"remote_ip"|"client_ip"'
echo "== 1/5 Caddy : journal des visites"
caddy adapt --adapter caddyfile --config "$C" 2>/dev/null | python3 -I -c '
import json, sys
try: d = json.load(sys.stdin)
except ValueError: sys.exit("illisible")
for n, s in d.get("apps", {}).get("http", {}).get("servers", {}).items():
    print("  serveur", n, ": journal des visites", "OUI" if "logs" in s else "NON", list((s.get("logs") or {}).get("logger_names", {})))
for n, l in d.get("logging", {}).get("logs", {}).items():
    w = l.get("writer", {}); print("  journal", n, w.get("output", "defaut"), {k: v for k, v in w.items() if k.startswith("roll")}, "niveau", l.get("level", "INFO"))
print("  journaux regles :", len(d.get("logging", {}).get("logs", {})))'
echo "== 2/5 Journal du systeme"
j=$(journalctl -u caddy --no-pager -o short-iso 2>/dev/null); echo "  caddy : $(printf '%s\n' "$j" | wc -l) lignes, dont $(printf '%s\n' "$j" | grep -cE '"(remote_ip|client_ip)"') avec une adresse ; plus ancienne $(printf '%s\n' "$j" | grep -m1 -oE '^[0-9]{4}-[0-9]{2}-[0-9]{2}')"
echo "  journal entier : $(journalctl --disk-usage 2>/dev/null | grep -oE '[0-9.]+[KMGT]' | head -1), plus ancien $(journalctl -q --no-pager -o short-iso 2>/dev/null | head -1 | cut -c1-10)"
systemd-analyze cat-config systemd/journald.conf 2>/dev/null | grep -E '^(Storage|SystemMaxUse|MaxRetentionSec|MaxFileSec)=' | sed 's/^/  /' || true
echo "== 3/5 Fichiers journaux du site, de PHP et du forum"
for d in "$V/caddy" "$F/storage/logs"; do [ -d "$d" ] && find "$d" -type f -printf '  %p  %TY-%Tm-%Td  %s octets\n' | sort | tail -8 && echo "  $d : $(find "$d" -type f | wc -l) fichiers, $(find "$d" -type f -exec zgrep -hE "$IP" {} + 2>/dev/null | wc -l) lignes avec une adresse"; done
ls "$V" | grep -E '^php|fpm' | sed 's/^/  /'
grep -hE '^\s*(access\.log|slowlog)\s*=' /etc/php/*/fpm/pool.d/*.conf 2>/dev/null | sed 's/^/  php : /'
echo "== 4/5 Forum"
lire() { php -r '$c = require $argv[1]; echo $c["database"][$argv[2]] ?? "";' "$F/config.php" "$1"; }
B=$(lire database); P=$(lire prefix); q() { mariadb -N "$B" -e "$1" 2>&1 | sed 's/^/  /'; }
echo "  connexions gardees (genre, nombre, avec adresse, plus ancienne) :"; q "select type, count(*), sum(last_ip_address is not null), date(min(created_at)) from \`${P}access_tokens\` group by type"
echo "  messages, dont avec adresse :"; q "select count(*), sum(ip_address is not null) from \`${P}posts\`"
echo "  comptes :"; q "select count(*) from \`${P}users\`"
grep -hE 'lifetime *=' "$F"/vendor/flarum/core/src/Http/{Session,Remember}AccessToken.php | sed 's/^ */  duree en secondes : /'
echo "== 5/5 Sauvegardes"
for d in "$S/laurzya" "$S/laurzya-site"; do [ -d "$d" ] && echo "  $d : $(find "$d" -type f | wc -l) fichiers, base du forum : $(find "$d" -type f -name '*.sql*' | wc -l), plus ancien $(find "$d" -type f -printf '%TY-%Tm-%Td\n' | sort | head -1)"; done
grep -oE 'mtime \+[0-9]+' /usr/local/bin/laurzya-backup.sh 2>/dev/null | sed 's/^/  menage : /'
echo "LECTURE TERMINEE"
