#!/bin/bash
# Sur le SERVEUR : boutons FreeBSD et OpenBSD de Laurzya Boot sur laurzya.com, et tous les fichiers a jour.
# Refuse de changer les pages si un paquet FreeBSD ou OpenBSD manque.
# Lancer avec : sudo bash laurzya-site-boot-bsd.sh
set -eu
B=https://raw.githubusercontent.com/Laurzya/Laurzya-archive-releases/main/site
SITE=laurzya-site-20261228-boot.tar.gz
SHA=34ca72f02299cc34ce35a6e0f226adb734f45723d0b3ac9f94ae1117589f72f4
WEB=/var/www/laurzya
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
mkdir -p /var/backups/laurzya-site

echo "== 1/4 Fichiers a telecharger"
wget -q -O "$TMP/v.py" "$B/laurzya-versions.py" && test -s "$TMP/v.py" && install -m 755 "$TMP/v.py" /usr/local/bin/laurzya-versions
wget -q -O "$TMP/f.sh" "$B/laurzya-fichiers-maj.sh"
bash "$TMP/f.sh"
for a in mail remote capture boot; do
  ls "$WEB/telechargements/openbsd/laurzya-$a-"*.tgz >/dev/null 2>&1 || { echo "PROBLEME : paquet OpenBSD de $a absent, pages non changees"; exit 1; }
done
[ -f "$WEB/telechargements/laurzya-boot-latest-freebsd-amd64.pkg" ] || { echo "PROBLEME : paquet FreeBSD de boot absent, pages non changees"; exit 1; }

echo "== 2/4 Sauvegarde du site actuel"
SAV=/var/backups/laurzya-site/site-avant-boot-bsd-$(date +%Y%m%d-%H%M).tar.gz
tar czf "$SAV" -C /var/www --exclude=laurzya/telechargements --exclude=laurzya/windows laurzya
echo "Sauvegarde : $SAV"

echo "== 3/4 Nouvelle version du site"
wget -q --show-progress -O "$TMP/site.tar.gz" "$B/$SITE"
echo "$SHA  $TMP/site.tar.gz" | sha256sum -c --quiet - || { echo "PROBLEME : fichier du site abime (empreinte fausse), rien n'a ete change"; exit 1; }
tar tzf "$TMP/site.tar.gz" >/dev/null
tar xzf "$TMP/site.tar.gz" -C "$WEB" --strip-components=1
chown -R root:root "$WEB"
chmod -R u=rwX,go=rX "$WEB"

echo "== 4/4 Verification"
OK=1
for p in index mail remote capture archive boot scan drive pdf linux telechargements confidentialite; do
  c=$(curl -s -o /dev/null -w '%{http_code}' --resolve laurzya.com:443:127.0.0.1 "https://laurzya.com/$p.html" || true)
  [ "$c" = "200" ] && echo "OK      page $p.html" || { echo "PROBLEME page $p.html (code $c)"; OK=0; }
done
for p in mail remote capture boot; do
  grep -q 'data-i18n="app.obsd"' "$WEB/$p.html" && echo "OK      mention OpenBSD sur $p.html" || { echo "PROBLEME : mention OpenBSD absente de $p.html"; OK=0; }
done
n=$(grep -o 'data-i18n="app.obsd"' "$WEB/telechargements.html" | wc -l)
[ "$n" = "3" ] && echo "OK      3 mentions OpenBSD sur telechargements.html" || { echo "PROBLEME : $n mention(s) OpenBSD sur telechargements.html (3 attendues)"; OK=0; }
grep -q 'id="openbsd"' "$WEB/telechargements.html" && echo "OK      paragraphe OpenBSD" || { echo "PROBLEME : paragraphe OpenBSD absent"; OK=0; }
grep -q '"obsd.5"' "$WEB/js/site.js" && echo "OK      traductions OpenBSD" || { echo "PROBLEME : traductions absentes"; OK=0; }
for a in mail remote capture boot; do
  f=$(basename "$(ls "$WEB/telechargements/openbsd/laurzya-$a-"*.tgz | tail -1)")
  c=$(curl -s -o /dev/null -w '%{http_code}' --resolve laurzya.com:443:127.0.0.1 "https://laurzya.com/telechargements/openbsd/$f" || true)
  grep -q "data-obsd=\"$a\"" "$WEB/$a.html" && [ "$c" = "200" ] && echo "OK      bouton OpenBSD : $f" || { echo "PROBLEME : bouton ou fichier OpenBSD de $a (code $c)"; OK=0; }
done
for p in mail remote capture boot scan drive; do
  grep -q 'freebsd-amd64.pkg' "$WEB/$p.html" && echo "OK      bouton FreeBSD garde sur $p.html" || { echo "PROBLEME : bouton FreeBSD disparu de $p.html"; OK=0; }
done
if grep -qilF 'github.com' "$WEB"/*.html; then echo "PROBLEME : lien GitHub trouve dans le site"; OK=0; else echo "OK      aucun lien GitHub"; fi
if grep -qiE 'laurent|invisible_dawn|laurzeya' "$WEB"/*.html "$WEB"/js/site.js; then echo "PROBLEME : nom personnel trouve dans le site"; OK=0; else echo "OK      aucun nom personnel dans le texte du site"; fi
echo
[ $OK = 1 ] && echo "VERIFICATION OK" || echo "Il y a au moins un PROBLEME ci-dessus : copie-colle ce resultat a Claude."
echo "Pour revenir en arriere (site) : sudo tar xzf $SAV -C /var/www"
