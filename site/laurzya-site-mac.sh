#!/bin/bash
# Sur le SERVEUR : dernière version du site laurzya.com et de tous les fichiers à télécharger, puis contrôle appli par appli.
# Peut être relancé sans risque (par exemple quand une nouvelle version Mac est activée).
# Lancer avec : sudo bash laurzya-site-mac.sh
set -eu
B=${B:-https://raw.githubusercontent.com/Laurzya/Laurzya-archive-releases/main/site}
SITE=laurzya-site-20270102-c.tar.gz
SHA=b90640199df4a11203e1872bf8bd6549f287084adf5fd2ae8211c21385fc33bb
WEB=/var/www/laurzya
# Applis données seulement sur demande : pas de bouton de téléchargement (même liste dans laurzya-controle.py)
SUR_DEMANDE="mail"
T="$WEB/telechargements"
[ "$(id -u)" = 0 ] && [ -d "$T" ] || { echo "PROBLEME : à lancer sur le serveur, avec sudo"; exit 1; }
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
mkdir -p /var/backups/laurzya-site
echo "== 1/4 Fichiers à télécharger (Mac : environ 1 minute de plus la première fois)"
LIBRE=$(df --output=avail -m "$T" | tail -1)
[ "$LIBRE" -gt 1500 ] || { echo "PROBLEME : il reste seulement $LIBRE Mo sur le serveur, rien n'a été changé"; exit 1; }
wget -q -O "$TMP/v.py" "$B/laurzya-versions.py" && test -s "$TMP/v.py" && install -m 755 "$TMP/v.py" /usr/local/bin/laurzya-versions
wget -q -O "$TMP/f.sh" "$B/laurzya-fichiers-maj.sh"
bash "$TMP/f.sh"
for a in studio mobile; do
  [ -f "$T/laurzya-${a}_latest_amd64.deb" ] || { echo "PROBLEME : fichiers de $a absents, pages non changées"; exit 1; }
done

echo "== 2/4 Sauvegarde du site actuel"
SAV=/var/backups/laurzya-site/site-avant-mac-$(date +%Y%m%d-%H%M).tar.gz
tar czf "$SAV" -C /var/www --exclude=laurzya/telechargements --exclude=laurzya/windows laurzya
echo "Sauvegarde : $SAV"

echo "== 3/4 Nouvelle version du site"
wget -q -O "$TMP/site.tar.gz" "$B/$SITE"
echo "$SHA  $TMP/site.tar.gz" | sha256sum -c --quiet - || { echo "PROBLEME : fichier du site abîmé (empreinte fausse), pages non changées"; exit 1; }
tar xzf "$TMP/site.tar.gz" -C "$WEB" --strip-components=1
chown -R root:root "$WEB"
chmod -R u=rwX,go=rX "$WEB"

echo "== 4/4 Vérification"
OK=1
# Aucun outil de statistiques : la consigne aux navigateurs n'autorise plus celui de Cloudflare (l'ancienne est remise si Caddy la refuse)
CSP=${CSP:-/etc/caddy/laurzya-entetes-site.caddy} CADDYFILE=${CADDYFILE:-/etc/caddy/Caddyfile}
if [ -f "$CSP" ] && grep -q cloudflareinsights "$CSP"; then
  cp -p "$CSP" "$TMP/csp"
  sed -i 's# https://[a-z.]*cloudflareinsights\.com##g' "$CSP"
  if caddy validate --adapter caddyfile --config "$CADDYFILE" >/dev/null 2>&1 && systemctl reload caddy; then sleep 2
  else cat "$TMP/csp" > "$CSP"; systemctl reload caddy || true; echo "PROBLEME : consigne contre les statistiques refusée, ancienne remise"; OK=0; fi
fi
CONSIGNE=$(curl -s -o /dev/null -D - --resolve laurzya.com:443:127.0.0.1 https://laurzya.com/index.html | grep -i '^content-security-policy:' || true)
case "$CONSIGNE" in *cloudflareinsights*|"") echo "PROBLEME : consigne contre les statistiques"; OK=0 ;; *) echo "OK      statistiques de Cloudflare bloquées sur le site" ;; esac
code() { curl -s -o /dev/null -w '%{http_code}' --resolve laurzya.com:443:127.0.0.1 "https://laurzya.com/$1" || true; }
for p in index mail remote capture archive studio mobile boot scan drive pdf linux telechargements confidentialite; do
  c=$(code "$p.html"); [ "$c" = "200" ] && echo "OK      page $p.html" || { echo "PROBLEME page $p.html (code $c)"; OK=0; }
done
for a in $(python3 -I -c 'import json;print(*[k for k,v in json.load(open("/var/www/laurzya/versions.json")).items() if v.get("dmg")])'); do
  case " $SUR_DEMANDE " in *" $a "*) continue ;; esac
  c=$(code "telechargements/laurzya-${a}_latest_universal.dmg")
  grep -q "data-mac=\"$a\"" "$WEB/$a.html" && [ "$c" = "200" ] && echo "OK      bouton Mac de $a" || { echo "PROBLEME : bouton ou fichier Mac de $a (code $c)"; OK=0; }
done
for a in $SUR_DEMANDE; do
  BON=1
  for p in index "$a" telechargements; do
    grep -q "data-demande=\"$a\"" "$WEB/$p.html" && ! grep -q "telechargements/laurzya-$a[_-]latest" "$WEB/$p.html" || BON=0
  done
  [ $BON = 1 ] && echo "OK      $a : sur demande, sans bouton de téléchargement" || { echo "PROBLEME : bouton de demande de $a"; OK=0; }
done
grep -q 'id="mac"' "$WEB/telechargements.html" && echo "OK      aide à la première ouverture sur Mac" || { echo "PROBLEME : aide Mac absente"; OK=0; }
grep -q "Ananas" "$WEB/linux.html" && [ "$(code img/ananas.svg)" = "200" ] && echo "OK      Laurzya Linux 1.0 Ananas" || { echo "PROBLEME : nom de Laurzya Linux"; OK=0; }
grep -q "https://iso.laurzya.com/laurzya-linux-" "$WEB/linux.html" && grep -q "https://iso.laurzya.com/laurzya-linux-" "$WEB/telechargements.html" && echo "OK      bouton Télécharger de Laurzya Linux" || { echo "PROBLEME : bouton de Laurzya Linux"; OK=0; }
grep -q "Debian 13 Stable" "$WEB/linux.html" && grep -q "isobox" "$WEB/linux.html" && echo "OK      ananas et Debian 13 Stable" || { echo "PROBLEME : ananas de Laurzya Linux"; OK=0; }
grep -q 'data-i18n="maj.p2"' "$WEB/linux.html" && grep -q '"maj.p2"' "$WEB/js/site.js" && echo "OK      Laurzya Linux : texte sur les mises à jour" || { echo "PROBLEME : texte sur les mises à jour"; OK=0; }
grep -q "statistiques générales" "$WEB/confidentialite.html" && grep -q "FreeBSD 15.1 et 15.2" "$WEB/telechargements.html" && grep -q "© 2027" "$WEB/index.html" && echo "OK      statistiques, FreeBSD 15.2 et année 2027" || { echo "PROBLEME : statistiques, FreeBSD 15.2 ou année"; OK=0; }
if grep -q "existe pas encore pour OpenBSD" "$WEB/telechargements.html" "$WEB/js/site.js" || grep -q "Windows 10 LTS" "$WEB"/*.html || ! grep -q 'id="signature"' "$WEB/telechargements.html"; then echo "PROBLEME : textes OpenBSD, Windows ou fichiers non signés"; OK=0; else echo "OK      textes OpenBSD, Windows et fichiers non signés"; fi
D=$(cat "$WEB"/*.html | grep -o '<meta name="description" content="[^"]*"' | sort | uniq -d | wc -l)
if [ "$D" = 0 ] && ! grep -q "simples et gratuites" "$WEB"/*.html "$WEB/js/site.js"; then echo "OK      une description par page pour les moteurs de recherche"; else echo "PROBLEME : descriptions des pages"; OK=0; fi
# Durées annoncées dans confidentialite.html : journal du serveur un mois, copies de la base du forum hors sauvegarde de nuit 60 jours
J=/etc/systemd/journald.conf.d/laurzya.conf
if ! grep -qs '^MaxRetentionSec=1month$' "$J"; then install -d -m 755 "$(dirname "$J")" && printf '[Journal]\nMaxRetentionSec=1month\nMaxFileSec=1week\n' > "$J" && systemctl restart systemd-journald || true; fi
echo '40 3 * * * root find /var/backups/laurzya-site -type f -name "*.sql*" -mtime +60 -delete' > /etc/cron.d/laurzya-menage && chmod 644 /etc/cron.d/laurzya-menage
if grep -q 'data-i18n="priv.ps3"' "$WEB/confidentialite.html" && grep -qs '^MaxRetentionSec=1month$' "$J" && systemctl is-active -q systemd-journald && [ -s /etc/cron.d/laurzya-menage ]; then echo "OK      confidentialité : texte et durées"; else echo "PROBLEME : confidentialité, texte ou durées"; OK=0; fi
N=$(wc -l < "$WEB/SHA256SUMS.txt" 2>/dev/null || echo 0)
if [ "$N" -ge 40 ] && [ "$(code SHA256SUMS.txt)" = 200 ] && (cd "$T" && sha256sum -c --status --ignore-missing "$WEB/SHA256SUMS.txt") && (cd "$T/openbsd" && sha256sum -c --status --ignore-missing "$WEB/SHA256SUMS.txt") && [ "$(code debian/laurzya.sources)" = 200 ]; then echo "OK      $N empreintes SHA-256 et dépôt Debian signé"; else echo "PROBLEME : empreintes SHA-256 ($N) ou dépôt Debian"; OK=0; fi
grep -q "Laurzya Security" "$WEB/scan.html" && ! grep -q "Laurzya Scan" "$WEB"/*.html "$WEB/js/site.js" && echo "OK      Laurzya Security, sans l'ancien nom" || { echo "PROBLEME : ancien nom de Laurzya Security"; OK=0; }
grep -q "zya install laurzya-remote" "$WEB/telechargements.html" && grep -q '"rep.z2"' "$WEB/js/site.js" && echo "OK      commande zya dans la partie Debian" || { echo "PROBLEME : commande zya"; OK=0; }
grep -q "est prévue prochainement" "$WEB/telechargements.html" && grep -q "\"sig.3\"" "$WEB/js/site.js" && echo "OK      signature Windows et macOS annoncée" || { echo "PROBLEME : phrase sur la signature"; OK=0; }
grep -q "Pourquoi Laurzya ?" "$WEB/index.html" && grep -q "\"why.d\"" "$WEB/js/site.js" && [ "$(code img/pingouin.webp)" = 200 ] && echo "OK      accueil : Pourquoi Laurzya" || { echo "PROBLEME : Pourquoi Laurzya"; OK=0; }
grep -q ">Voir le forum<" "$WEB/index.html" && ! grep -q "Voir le forum (" "$WEB/js/site.js" && echo "OK      forum ouvert" || { echo "PROBLEME : mention du forum"; OK=0; }
if grep -qwiE "tu|toi|ton|ta|tes" "$WEB"/*.html || ! grep -q "Montez vos vidéos" "$WEB/studio.html"; then echo "PROBLEME : il reste du tutoiement sur le site"; OK=0; else echo "OK      site entièrement au vouvoiement"; fi
if grep -qilF 'github.com' "$WEB"/*.html; then echo "PROBLEME : lien GitHub trouvé dans le site"; OK=0; else echo "OK      aucun lien GitHub"; fi
echo
echo "== Chaque appli comparée à la dernière version publiée"
wget -q -O "$TMP/c.py" "$B/laurzya-controle.py" || { echo "PROBLEME : contrôle introuvable"; OK=0; }
MAC=$(sed -n 's/^MAC="\(.*\)"$/\1/p' "$TMP/f.sh") OBSD=$(sed -n 's/^OBSD="\(.*\)"$/\1/p' "$TMP/f.sh") MAIL=$(sed -n 's/^MAIL=\([0-9.]*\)$/\1/p' "$TMP/f.sh") MAIL_WIN=$(sed -n 's/^MAIL_WIN=\([0-9.]*\)$/\1/p' "$TMP/f.sh") python3 -I "$TMP/c.py" || OK=0
echo
[ $OK = 1 ] && echo "VERIFICATION OK" || echo "Il y a au moins un PROBLEME ci-dessus : copie-colle ce résultat à Claude."
echo "Pour revenir en arrière (site) : sudo tar xzf $SAV -C /var/www"
