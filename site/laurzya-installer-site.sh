#!/bin/bash
# Installe le site laurzya.com et tous les fichiers a telecharger, sur le SERVEUR. A lancer avec : sudo bash laurzya-installer-site.sh
set -eu
B=https://raw.githubusercontent.com/InvisibleDawn
R=claude/project-thread-fcne7j
WEB=/var/www/laurzya
T=$WEB/telechargements
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
get() { echo "-> $2"; wget -q --show-progress -O "$TMP/$2" "$1"; }
mkdir -p "$WEB" "$T"

echo "== 1/4 Site"
get "$B/Laurzya-archive-releases/$R/site/laurzya-site-20261207-d.tar.gz" site.tar.gz
tar xzf "$TMP/site.tar.gz" -C "$WEB" --strip-components=1

echo "== 2/4 Fichiers Debian (.deb)"
get "https://github.com/InvisibleDawn/Laurzya-mail-releases/releases/download/v0.9.2/Laurzya.Mail_0.9.2_amd64.deb" laurzya-mail_latest_amd64.deb
for a in remote capture archive boot rootcheck; do
  get "$B/laurzya-$a-releases/main/laurzya-${a}_latest_amd64.deb" "laurzya-${a}_latest_amd64.deb"
done

echo "== 3/4 Fichiers Fedora (.rpm)"
for a in mail remote capture archive boot rootcheck; do
  get "$B/laurzya-archive-releases/$R/site/rpm/laurzya-$a-latest.x86_64.rpm" "laurzya-$a-latest.x86_64.rpm"
done

echo "== 4/4 Fichiers Windows (.exe)"
get "https://github.com/InvisibleDawn/Laurzya-mail-releases/releases/download/v0.9.2/Laurzya.Mail_0.9.2_x64-setup.exe" laurzya-mail_latest_x64-setup.exe
get "$B/laurzya-remote-releases/$R/windows/laurzya-remote_3.2.0_x64-setup.exe" laurzya-remote_latest_x64-setup.exe
get "$B/laurzya-capture-releases/main/windows/Laurzya-Capture-2.3.0-windows-x64-setup.exe" laurzya-capture_latest_x64-setup.exe
get "$B/laurzya-archive-releases/$R/windows/laurzya-archive_4.1.0_x64-setup.exe" laurzya-archive_latest_x64-setup.exe
get "$B/laurzya-boot-releases/main/laurzya-boot_latest_x64-setup.exe" laurzya-boot_latest_x64-setup.exe

# Mise en place (ancien dossier windows supprime)
for f in "$TMP"/laurzya-*; do
  mv -f "$f" "$T/$(basename "$f")"
done
rm -rf "$WEB/windows"
rm -f "$T"/laurzya-pdf_*
chown -R root:root "$WEB"
chmod -R u=rwX,go=rX "$WEB"
echo
echo "Termine. Fichiers disponibles :"
ls -lh "$T"
