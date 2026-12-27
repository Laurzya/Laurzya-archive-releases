#!/bin/bash
# Met a jour les pages du site laurzya.com (sans toucher aux telechargements), sur le SERVEUR. A lancer avec : sudo bash laurzya-maj-site.sh
set -eu
WEB=/var/www/laurzya
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
wget -q --show-progress -O "$TMP/site.tar.gz" https://raw.githubusercontent.com/InvisibleDawn/Laurzya-archive-releases/claude/project-thread-fcne7j/site/laurzya-site-20261207-d.tar.gz
tar xzf "$TMP/site.tar.gz" -C "$WEB" --strip-components=1
chown -R root:root "$WEB"
chmod -R u=rwX,go=rX "$WEB"
echo "Termine : page Confidentialite en ligne (laurzya.com/confidentialite.html)"
