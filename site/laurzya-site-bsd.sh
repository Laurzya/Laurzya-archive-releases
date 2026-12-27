#!/bin/bash
# Sur le SERVEUR : met a jour laurzya.com (14/12 : FreeBSD).
#  - site : boutons « FreeBSD · .pkg » (Mail, Remote, Capture, Scan, Drive), encart « FreeBSD 15.1 » sur la page
#           Telechargements, notes FreeBSD sur les pages des applis (Scan : chkrootkit au lieu de rkhunter)
#  - fichiers a telecharger : derniers .deb, Laurzya Mail 0.17.1, paquets FreeBSD (empreinte SHA-256 verifiee)
#  - versions affichees : FreeBSD ajoute (paquet zstd installe pour lire les .pkg)
#  - le forum n'est pas touche
# Lancer avec : sudo bash laurzya-site-bsd.sh
set -eu
B=https://raw.githubusercontent.com/Laurzya/Laurzya-archive-releases/claude/project-thread-0x58f1/site
SITE=laurzya-site-20261214.tar.gz
WEB=/var/www/laurzya
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
mkdir -p /var/backups/laurzya-site

echo "== 1/4 Sauvegarde du site actuel"
SAV=/var/backups/laurzya-site/site-avant-bsd-$(date +%Y%m%d-%H%M).tar.gz
tar czf "$SAV" -C /var/www --exclude=laurzya/telechargements --exclude=laurzya/windows laurzya
echo "Sauvegarde : $SAV"

echo "== 2/4 Nouvelle version du site"
wget -q --show-progress -O "$TMP/site.tar.gz" "$B/$SITE"
tar tzf "$TMP/site.tar.gz" >/dev/null
tar xzf "$TMP/site.tar.gz" -C "$WEB" --strip-components=1
chown -R root:root "$WEB"
chmod -R u=rwX,go=rX "$WEB"

echo "== 3/4 Fichiers a telecharger"
T=$WEB/telechargements
mkdir -p "$T"
G=https://raw.githubusercontent.com/Laurzya
get() { echo "-> $2"; wget -q -O "$TMP/$2" "$1" && test -s "$TMP/$2" && mv -f "$TMP/$2" "$T/$2" || echo "   ECHEC du telechargement de $2 (ancien fichier garde)"; }
for a in remote capture archive boot rootcheck; do
  get "$G/Laurzya-$a-releases/main/laurzya-${a}_latest_amd64.deb" "laurzya-${a}_latest_amd64.deb"
done
get "$G/laurzya-drive-releases/main/laurzya-drive_latest_amd64.deb" laurzya-drive_latest_amd64.deb
M=https://github.com/Laurzya/Laurzya-mail-releases/releases/download/v0.17.1
get "$M/Laurzya.Mail_0.17.1_amd64.deb" laurzya-mail_latest_amd64.deb
get "$M/Laurzya.Mail_0.17.1_x64-setup.exe" laurzya-mail_latest_x64-setup.exe
get "$M/laurzya-mail-0.17.1-freebsd-amd64.pkg" laurzya-mail-latest-freebsd-amd64.pkg
# Paquets FreeBSD : chemin et empreinte lus dans latest-freebsd.json, empreinte verifiee
for r in Laurzya-remote-releases:remote Laurzya-capture-releases:capture Laurzya-rootcheck-releases:rootcheck laurzya-drive-releases:drive; do
  repo=${r%%:*}; a=${r##*:}; f="laurzya-$a-latest-freebsd-amd64.pkg"
  echo "-> $f"
  if wget -q -O "$TMP/j.json" "$G/$repo/main/latest-freebsd.json"; then
    chemin=$(python3 -I -c 'import json,sys;print(json.load(open(sys.argv[1]))["pkg"]["file"])' "$TMP/j.json")
    sha=$(python3 -I -c 'import json,sys;print(json.load(open(sys.argv[1]))["pkg"]["sha256"])' "$TMP/j.json")
    if wget -q -O "$TMP/$f" "$G/$repo/main/$chemin" && echo "$sha  $TMP/$f" | sha256sum -c --quiet -; then
      mv -f "$TMP/$f" "$T/$f"
    else echo "   ECHEC ou empreinte fausse pour $f (fichier non installe)"; rm -f "$TMP/$f"; fi
  else echo "   ECHEC lecture de latest-freebsd.json ($repo)"; fi
done
chown -R root:root "$T"; chmod 644 "$T"/laurzya-* 2>/dev/null || true
command -v zstd >/dev/null || { echo "-> installation de zstd (pour lire la version des .pkg)"; apt-get install -y -q zstd >/dev/null; }
wget -q -O "$TMP/v.py" "$B/laurzya-versions.py" && test -s "$TMP/v.py" && install -m 755 "$TMP/v.py" /usr/local/bin/laurzya-versions
echo "-- Versions affichees sur le site :"
/usr/local/bin/laurzya-versions

echo "== 4/4 Verification"
OK=1
for p in index mail remote capture archive boot scan drive pdf linux telechargements confidentialite; do
  c=$(curl -s -o /dev/null -w '%{http_code}' --resolve laurzya.com:443:127.0.0.1 "https://laurzya.com/$p.html" || true)
  [ "$c" = "200" ] && echo "OK      page $p.html" || { echo "PROBLEME page $p.html (code $c)"; OK=0; }
done
echo "-- Fichiers a telecharger (un fichier absent = bouton cache automatiquement sur le site) :"
for f in $(grep -oh 'telechargements/laurzya-[A-Za-z0-9._-]*' "$WEB"/*.html | sort -u); do
  if [ -s "$WEB/$f" ]; then echo "OK      $f"; else echo "ABSENT  $f  (bouton cache)"; fi
done
if grep -qilF 'github.com' "$WEB"/*.html; then echo "PROBLEME : lien GitHub trouve dans le site"; OK=0; else echo "OK      aucun lien GitHub"; fi
if grep -qiE 'laurent|invisible_dawn|laurzeya' "$WEB"/*.html "$WEB"/js/site.js; then echo "PROBLEME : nom personnel trouve dans le site"; OK=0; else echo "OK      aucun nom personnel dans le texte du site"; fi
grep -q '"pkg"' "$WEB/versions.json" && echo "OK      versions FreeBSD lues" || { echo "PROBLEME : aucune version FreeBSD lue"; OK=0; }
echo
[ $OK = 1 ] && echo "VERIFICATION OK" || echo "Il y a au moins un PROBLEME ci-dessus : copie-colle ce resultat a Claude."
echo "Pour revenir en arriere (site) : sudo tar xzf $SAV -C /var/www"
