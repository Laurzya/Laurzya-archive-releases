#!/bin/bash
# Sur le SERVEUR : met a jour laurzya.com (14/12 : OpenBSD).
#  - mention « Fonctionne sous OpenBSD · paquet bientot » (FR/EN/ES) sur Laurzya Mail, Remote et Capture
#    (pages des applis + cartes de la page Telechargements), sans bouton ni fichier a telecharger
#  - paragraphe OpenBSD de la page Telechargements mis a jour (Scan et Drive encore en essai)
#  - les fichiers a telecharger et le forum ne sont pas touches
# Lancer avec : sudo bash laurzya-site-openbsd.sh
set -eu
B=https://raw.githubusercontent.com/Laurzya/Laurzya-archive-releases/claude/project-thread-857gx7/site
SITE=laurzya-site-20261214-openbsd.tar.gz
SHA=b11d239ccefaa7885aaf325e9696cbf4c2b11149347441e1b229015cf76e45b6
WEB=/var/www/laurzya
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
mkdir -p /var/backups/laurzya-site

echo "== 1/3 Sauvegarde du site actuel"
SAV=/var/backups/laurzya-site/site-avant-openbsd-$(date +%Y%m%d-%H%M).tar.gz
tar czf "$SAV" -C /var/www --exclude=laurzya/telechargements --exclude=laurzya/windows laurzya
echo "Sauvegarde : $SAV"

echo "== 2/3 Nouvelle version du site"
wget -q --show-progress -O "$TMP/site.tar.gz" "$B/$SITE"
echo "$SHA  $TMP/site.tar.gz" | sha256sum -c --quiet - || { echo "PROBLEME : fichier du site abime (empreinte fausse), rien n'a ete change"; exit 1; }
tar tzf "$TMP/site.tar.gz" >/dev/null
tar xzf "$TMP/site.tar.gz" -C "$WEB" --strip-components=1
chown -R root:root "$WEB"
chmod -R u=rwX,go=rX "$WEB"

echo "== 3/3 Verification"
OK=1
for p in index mail remote capture archive boot scan drive pdf linux telechargements confidentialite; do
  c=$(curl -s -o /dev/null -w '%{http_code}' --resolve laurzya.com:443:127.0.0.1 "https://laurzya.com/$p.html" || true)
  [ "$c" = "200" ] && echo "OK      page $p.html" || { echo "PROBLEME page $p.html (code $c)"; OK=0; }
done
for p in mail remote capture; do
  grep -q 'data-i18n="app.obsd"' "$WEB/$p.html" && echo "OK      mention OpenBSD sur $p.html" || { echo "PROBLEME : mention OpenBSD absente de $p.html"; OK=0; }
done
n=$(grep -o 'data-i18n="app.obsd"' "$WEB/telechargements.html" | wc -l)
[ "$n" = "3" ] && echo "OK      3 mentions OpenBSD sur telechargements.html" || { echo "PROBLEME : $n mention(s) OpenBSD sur telechargements.html (3 attendues)"; OK=0; }
grep -q 'id="openbsd"' "$WEB/telechargements.html" && echo "OK      paragraphe OpenBSD" || { echo "PROBLEME : paragraphe OpenBSD absent"; OK=0; }
for l in 'Works on OpenBSD' 'Funciona en OpenBSD'; do
  grep -qF "$l" "$WEB/js/site.js" && echo "OK      traduction : $l" || { echo "PROBLEME : traduction absente ($l)"; OK=0; }
done
if grep -qi 'openbsd[^"]*\.pkg\|telechargements/[^"]*openbsd' "$WEB"/*.html; then echo "PROBLEME : un bouton OpenBSD a ete trouve"; OK=0; else echo "OK      aucun bouton OpenBSD (normal)"; fi
for p in mail remote capture scan drive; do
  grep -q 'freebsd-amd64.pkg' "$WEB/$p.html" && echo "OK      bouton FreeBSD garde sur $p.html" || { echo "PROBLEME : bouton FreeBSD disparu de $p.html"; OK=0; }
done
if grep -qilF 'github.com' "$WEB"/*.html; then echo "PROBLEME : lien GitHub trouve dans le site"; OK=0; else echo "OK      aucun lien GitHub"; fi
if grep -qiE 'laurent|invisible_dawn|laurzeya' "$WEB"/*.html "$WEB"/js/site.js; then echo "PROBLEME : nom personnel trouve dans le site"; OK=0; else echo "OK      aucun nom personnel dans le texte du site"; fi
echo
[ $OK = 1 ] && echo "VERIFICATION OK" || echo "Il y a au moins un PROBLEME ci-dessus : copie-colle ce resultat a Claude."
echo "Pour revenir en arriere (site) : sudo tar xzf $SAV -C /var/www"
