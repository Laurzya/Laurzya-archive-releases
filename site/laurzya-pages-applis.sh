#!/bin/bash
# Sur le SERVEUR : ajoute une page par application au site laurzya.com (FR/EN/ES).
# A lancer avec : sudo bash laurzya-pages-applis.sh
set -eu
B=https://raw.githubusercontent.com/Laurzya/Laurzya-archive-releases/claude/project-thread-kwb6ve/site
WEB=/var/www/laurzya
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

echo "== 1/3 Sauvegarde du site actuel (sans les gros fichiers a telecharger)"
mkdir -p /var/backups/laurzya-site
SAV=/var/backups/laurzya-site/site-avant-pages-applis-$(date +%Y%m%d-%H%M).tar.gz
tar czf "$SAV" -C /var/www --exclude=laurzya/telechargements --exclude=laurzya/windows laurzya
echo "Sauvegarde : $SAV"

echo "== 2/3 Nouvelles pages"
wget -q --show-progress -O "$TMP/site.tar.gz" "$B/laurzya-site-20261211.tar.gz"
tar tzf "$TMP/site.tar.gz" >/dev/null
tar xzf "$TMP/site.tar.gz" -C "$WEB" --strip-components=1
chown -R root:root "$WEB"
chmod -R u=rwX,go=rX "$WEB"

echo "== 3/3 Verification"
for p in index mail remote capture archive boot scan pdf linux telechargements; do
  test -s "$WEB/$p.html" && echo "OK  $p.html" || echo "MANQUE  $p.html"
done
echo
echo "Termine. Pense a vider le cache Cloudflare."
echo "Pour revenir en arriere : sudo tar xzf $SAV -C /var/www"
