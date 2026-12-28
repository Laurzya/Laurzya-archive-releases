#!/bin/bash
# Sur le SERVEUR : met a jour le site laurzya.com (versions automatiques) et les .deb des applis.
# A lancer avec : sudo bash laurzya-versions-site.sh
set -eu
B=https://raw.githubusercontent.com/Laurzya/Laurzya-archive-releases/claude/project-thread-6dcm2t/site
WEB=/var/www/laurzya
T=$WEB/telechargements
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
command -v python3 >/dev/null || apt-get install -y python3

echo "== 1/4 Pages du site"
wget -q --show-progress -O "$TMP/site.tar.gz" "$B/laurzya-site-20261210.tar.gz"
tar xzf "$TMP/site.tar.gz" -C "$WEB" --strip-components=1

echo "== 2/4 Derniers .deb (Remote, Capture, Archive, Boot, Scan)"
for a in remote capture archive boot rootcheck; do
  wget -q --show-progress -O "$TMP/laurzya-${a}_latest_amd64.deb" "https://raw.githubusercontent.com/Laurzya/laurzya-$a-releases/main/laurzya-${a}_latest_amd64.deb"
  dpkg-deb -f "$TMP/laurzya-${a}_latest_amd64.deb" Version >/dev/null
  mv -f "$TMP/laurzya-${a}_latest_amd64.deb" "$T/"
done

echo "== 3/4 Lecteur de versions (automatique toutes les 10 min)"
wget -q -O /usr/local/bin/laurzya-versions "$B/laurzya-versions.py"
chmod 755 /usr/local/bin/laurzya-versions
echo '*/10 * * * * root /usr/local/bin/laurzya-versions >/dev/null 2>&1' > /etc/cron.d/laurzya-versions
chmod 644 /etc/cron.d/laurzya-versions

chown -R root:root "$WEB"
chmod -R u=rwX,go=rX "$WEB"

echo "== 4/4 Versions trouvees sur le serveur"
/usr/local/bin/laurzya-versions
echo
echo "Termine. Pense a vider le cache Cloudflare."
