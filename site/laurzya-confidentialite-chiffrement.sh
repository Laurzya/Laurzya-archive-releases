#!/bin/bash
# Page Confidentialite : chiffrement local (Laurzya Mail 0.11) et PGP (0.12), FR / EN / ES.
# Ne remplace que confidentialite.html, mail.html, js/site.js et le numero de cache des pages.
# Sur le SERVEUR : sudo bash laurzya-confidentialite-chiffrement.sh
set -eu
WEB=/var/www/laurzya
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
wget -q --show-progress -O "$TMP/site.tar.gz" https://raw.githubusercontent.com/Laurzya/Laurzya-archive-releases/claude/project-thread-djt4xt/site/laurzya-site-20261208c.tar.gz
tar xzf "$TMP/site.tar.gz" -C "$TMP"
cp -a "$WEB/js/site.js" "$WEB/js/site.js.avant-chiffrement"
cp -a "$WEB/confidentialite.html" "$WEB/confidentialite.html.avant-chiffrement"
cp -a "$WEB/mail.html" "$WEB/mail.html.avant-chiffrement"
install -m 644 -o root -g root "$TMP/laurzya-site/js/site.js" "$WEB/js/site.js"
install -m 644 -o root -g root "$TMP/laurzya-site/confidentialite.html" "$WEB/confidentialite.html"
install -m 644 -o root -g root "$TMP/laurzya-site/mail.html" "$WEB/mail.html"
for f in index.html telechargements.html; do
  [ -f "$WEB/$f" ] && sed -i 's/site\.js?v=[0-9-]*/site.js?v=20261208-2200/' "$WEB/$f"
done
echo
echo "Termine. Verification :"
grep -c "XChaCha20" "$WEB/js/site.js"
