#!/bin/bash
# Controle de securite du SERVEUR, en lecture seule : ne change rien et n'installe rien.
# Seul echange avec l'exterieur : la liste publique des failles connues (composer audit, pour le forum).
# Lancer avec : sudo bash laurzya-controle-serveur.sh
# N'affiche ni mot de passe, ni cle, ni adresse internet.
set -u
export LC_ALL=C.UTF-8
[ "$(id -u)" = 0 ] || { echo "Lance-moi avec sudo."; exit 1; }
B=0; V=0
ok()   { echo "OK      $*"; B=$((B+1)); }
voir() { echo "A VOIR  $*"; V=$((V+1)); }
info() { echo "INFO    $*"; }
a() { command -v "$1" >/dev/null 2>&1; }

echo "== Connexion au serveur"
S=$(sshd -T 2>/dev/null)
if [ -z "$S" ]; then voir "reglages SSH illisibles"; else
  p() { awk -v k="$1" '$1==k{print $2; exit}' <<< "$S"; }
  [ "$(p passwordauthentication)" = no ] && [ "$(p kbdinteractiveauthentication)" = no ] && ok "SSH : par cle seulement" || voir "SSH : un mot de passe est encore accepte"
  [ "$(p permitrootlogin)" = no ] && ok "SSH : root interdit" || voir "SSH : root = $(p permitrootlogin)"
fi
if systemctl is-active -q fail2ban 2>/dev/null; then ok "blocage des intrusions actif ($(fail2ban-client status 2>/dev/null | sed -n 's/.*Jail list:[[:space:]]*//p'))"; else voir "fail2ban arrete"; fi
for h in /root /home/*; do f=$h/.ssh/authorized_keys; [ -f "$f" ] && info "cles SSH de $(basename "$h") : $(grep -cE '^[^#]*(ssh-|ecdsa-|sk-)' "$f")"; done

echo "== Pare-feu et ports"
U=$(ufw status verbose 2>/dev/null)
if grep -q '^Status: active' <<< "$U"; then
  grep -q 'deny (incoming)' <<< "$U" && ok "pare-feu actif, ferme par defaut" || voir "pare-feu actif, mais ouvert par defaut"
  # Ouvert a tout le monde = « Anywhere » sans interface precisee
  T=$(awk '/ALLOW IN|LIMIT IN/ && /Anywhere/ && $0 !~ / on /{print $1}' <<< "$U" | sort -u | tr '\n' ' ')
  info "ports ouverts a tout internet : ${T:-aucun}"
  if grep -qE '(^| )(80|443|80,443)(/tcp|/udp)?( |$)|WWW|Nginx' <<< "$T"; then voir "le web est joignable sans passer par Cloudflare"; else ok "web limite (Cloudflare)"; fi
  grep -qE '(^| )(22(/tcp)?|OpenSSH|SSH) ' <<< "$T" && voir "SSH est ouvert a tout internet (Tailscale suffirait)" || ok "SSH ferme a internet"
else voir "pare-feu UFW inactif ou illisible"; fi
info "programmes a l'ecoute hors de la machine :"
ss -Hltnup 2>/dev/null | awk '{l=$5; pr=$1; if (l ~ /^(127\.|\[::1\]|\[::ffff:127)/) next; n=split(l,x,":"); port=x[n]; h=(l ~ /^(100\.|\[fd7a)/)?"Tailscale":"tout"; m=$0; if (match(m,/\(\("[^"]+"/)) q=substr(m,RSTART+3,RLENGTH-4); else q="?"; print "          "pr" "port" "q" ("h")"}' | sort -u -k2,2n | head -25
a docker && [ -n "$(docker ps -q 2>/dev/null)" ] && voir "Docker tourne : ses ports passent a cote du pare-feu"

echo "== Mises a jour"
systemctl is-enabled -q unattended-upgrades 2>/dev/null && grep -rqsE 'Unattended-Upgrade "1"' /etc/apt/apt.conf.d && ok "mises a jour de securite automatiques" || voir "mises a jour de securite automatiques absentes"
L=$(apt-get -s -o Debug::NoLocking=1 dist-upgrade 2>/dev/null | grep '^Inst'); N=$(grep -c . <<< "$L"); C=$(grep -ci security <<< "$L")
[ "$C" = 0 ] && ok "aucune mise a jour de securite en attente (autres : $N)" || voir "$C mise(s) a jour de securite en attente"
d=$(stat -c %Y /var/lib/apt/periodic/update-success-stamp 2>/dev/null || stat -c %Y /var/lib/apt/lists 2>/dev/null || echo 0); d=$(( ($(date +%s)-d)/86400 )); [ $d -le 3 ] || voir "liste des mises a jour vieille de $d jours"
[ -e /run/reboot-required ] || [ -e /var/run/reboot-required ] && voir "redemarrage demande par une mise a jour" || true

echo "== Site et forum"
for s in caddy mariadb "$(systemctl list-units --plain --no-legend 'php*-fpm.service' 2>/dev/null | awk 'NR==1{print $1}')"; do [ -n "$s" ] || continue; systemctl is-active -q "$s" && ok "$s tourne" || voir "$s ne tourne pas"; done
for h in laurzya.com forum.laurzya.com; do
  E=$(curl -sSI -m 10 --resolve "$h:443:127.0.0.1" "https://$h/" 2>&1); c=$(awk 'NR==1{print $2}' <<< "$E")
  info "$h repond $c en direct, sans Cloudflare"
  m=""; for k in strict-transport-security content-security-policy x-frame-options x-content-type-options referrer-policy; do grep -qi "^$k:" <<< "$E" || m="$m $k"; done
  [ -z "$m" ] && ok "$h : protections du navigateur" || voir "$h : manque$m"
  e=$(echo | timeout 10 openssl s_client -connect 127.0.0.1:443 -servername "$h" 2>/dev/null | openssl x509 -noout -enddate 2>/dev/null | cut -d= -f2)
  [ -n "$e" ] && { j=$(( ($(date -d "$e" +%s)-$(date +%s))/86400 )); [ $j -gt 14 ] && ok "$h : certificat valable $j jours" || voir "$h : certificat, plus que $j jours"; } || voir "$h : certificat illisible"
done
I=/var/www/flarum
if [ -f $I/config.php ]; then
  [ "$(( 0$(stat -c %a $I/config.php) & 0007 ))" = 0 ] && ok "mot de passe de la base illisible par les autres comptes" || voir "config.php du forum lisible par tous les comptes du serveur"
  grep -qE "'debug' *=> *true" $I/config.php && voir "forum en mode debug" || ok "forum : mode debug coupe"
  v=$(python3 -I -c 'import json;print(next(p["version"] for p in json.load(open("/var/www/flarum/vendor/composer/installed.json"))["packages"] if p["name"]=="flarum/core"))' 2>/dev/null); info "Flarum ${v:-version inconnue}"
  a composer && { X=$(cd $I && COMPOSER_ALLOW_SUPERUSER=1 timeout 60 composer audit --locked --no-dev --no-interaction --no-plugins --format=json 2>/dev/null | python3 -I -c 'import json,sys;d=json.load(sys.stdin)["advisories"];print(len(d), *sorted(d))' 2>/dev/null); case "$X" in "0"*) ok "forum : aucune faille connue dans ses composants" ;; "") info "forum : failles connues non verifiees" ;; *) voir "forum, composants avec faille connue : $X" ;; esac; }
fi
W=$(find /var/www/laurzya /srv/laurzya-depot /usr/local/bin /etc/caddy /etc/cron.d -xdev -perm -o+w ! -type l 2>/dev/null | head -3); [ -z "$W" ] && ok "aucun fichier du site modifiable par tous" || voir "modifiable par tous : $W"
M=$(mariadb -N -e "select count(*) from mysql.global_priv where user='' or (host not in ('localhost','127.0.0.1','::1') and user not in ('PUBLIC'))" 2>/dev/null); case "$M" in 0) ok "base de donnees : aucun compte distant ou anonyme" ;; "") info "base de donnees : comptes non lus" ;; *) voir "base de donnees : $M compte(s) distant(s) ou anonyme(s)" ;; esac

echo "== Sauvegardes"
R=/usr/local/bin/laurzya-backup.sh
if [ -f $R ]; then
  D=$(grep -oE '/(var|srv|home|root|mnt|opt)/[A-Za-z0-9_./-]*(backup|sauvegarde)[A-Za-z0-9_./-]*' $R | head -1); [ -d "${D:-/x}" ] || D=$(dirname "${D:-/x/x}"); [ -d "$D" ] || D=/var/backups
  F=$(find "$D" -type f \( -name '*.gz' -o -name '*.zst' -o -name '*.sql' -o -name '*.xz' -o -name '*.tar' \) -mtime -2 2>/dev/null)
  if [ -n "$F" ]; then ok "sauvegarde de moins de 2 jours dans $D"; while read -r f; do t=lisible; case "$f" in *.gz) gzip -t "$f" 2>/dev/null || t=ABIMEE ;; esac; echo "          $(basename "$f") $(du -h "$f" | cut -f1) $t"; done <<< "$(head -8 <<< "$F")"
  else voir "aucune sauvegarde recente dans $D"; fi
  [ "$(( 0$(stat -c %a "$D") & 0007 ))" = 0 ] && ok "sauvegardes illisibles par les autres comptes" || voir "dossier des sauvegardes ouvert aux autres comptes"
  grep -qE 'rclone|rsync .*:|scp |sftp|restic|borg' $R && ok "copie hors du serveur" || voir "sauvegardes seulement sur ce serveur"
else voir "script de sauvegarde absent"; fi
df -h / | awk 'NR==2{print "INFO    disque utilise : "$5}'
echo
echo "FIN : $B points bons, $V a voir. Rien n'a ete modifie."
