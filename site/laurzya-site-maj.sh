#!/bin/bash
# Sur le SERVEUR : met a jour laurzya.com (12/12 : Laurzya Drive, logos forces, + tout ce que faisait l'ouverture du 11/12).
#  - site : forum "en construction", mention Laurzya Mail (100 premiers utilisateurs), capture Laurzya Scan,
#           boutons de telechargement caches automatiquement si le fichier manque
#  - forum : inscriptions fermees, personne ne peut ecrire (sauf l'administrateur), message "en construction"
#  - fichiers a telecharger remis a la derniere version ; ceux qui restent en retard (anciens .rpm / .exe)
#    sont mis de cote dans /var/backups/laurzya-anciens-fichiers (pas supprimes) et leur bouton disparait
#  - verification de toutes les pages et de tous les liens de telechargement
# Lancer avec : sudo bash laurzya-ouverture.sh
# Rouvrir le forum plus tard : sudo bash laurzya-ouverture.sh forum-ouvrir
set -eu
B=https://raw.githubusercontent.com/Laurzya/Laurzya-archive-releases/claude/project-thread-kwb6ve/site
WEB=/var/www/laurzya
FORUM=/var/www/flarum
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
mkdir -p /var/backups/laurzya-site

vider_cache_forum() {
  U=$(stat -c %U "$FORUM/storage")
  sudo -u "$U" php "$FORUM/flarum" cache:clear >/dev/null && echo "Cache du forum vide."
}

if [ "${1:-}" = "forum-ouvrir" ]; then
  wget -q -O "$TMP/f.php" "$B/laurzya-forum-construction.php"
  php "$TMP/f.php" ouvrir "$FORUM"
  vider_cache_forum
  exit 0
fi

echo "== 1/5 Sauvegarde du site actuel"
SAV=/var/backups/laurzya-site/site-avant-maj-$(date +%Y%m%d-%H%M).tar.gz
tar czf "$SAV" -C /var/www --exclude=laurzya/telechargements --exclude=laurzya/windows laurzya
echo "Sauvegarde : $SAV"

echo "== 2/5 Nouvelle version du site"
wget -q --show-progress -O "$TMP/site.tar.gz" "$B/laurzya-site-20261212c.tar.gz"
tar tzf "$TMP/site.tar.gz" >/dev/null
tar xzf "$TMP/site.tar.gz" -C "$WEB" --strip-components=1
chown -R root:root "$WEB"
chmod -R u=rwX,go=rX "$WEB"

echo "== 3/5 Fichiers a telecharger : dernieres versions"
T=$WEB/telechargements
mkdir -p "$T"
G=https://raw.githubusercontent.com/Laurzya
get() { echo "-> $2"; wget -q -O "$TMP/$2" "$1" && test -s "$TMP/$2" && mv -f "$TMP/$2" "$T/$2" || echo "   ECHEC du telechargement de $2 (ancien fichier garde)"; }
for a in remote capture archive boot rootcheck; do
  get "$G/Laurzya-$a-releases/main/laurzya-${a}_latest_amd64.deb" "laurzya-${a}_latest_amd64.deb"
done
get "$G/laurzya-drive-releases/main/laurzya-drive_latest_amd64.deb" laurzya-drive_latest_amd64.deb
for a in mail remote capture boot rootcheck drive; do
  get "$B/rpm/laurzya-$a-latest.x86_64.rpm" "laurzya-$a-latest.x86_64.rpm"
done
for a in remote boot archive; do
  get "$G/Laurzya-$a-releases/main/laurzya-${a}_latest_x64-setup.exe" "laurzya-${a}_latest_x64-setup.exe"
done
get "https://github.com/Laurzya/Laurzya-mail-releases/releases/download/v0.16.1/Laurzya.Mail_0.16.1_amd64.deb" laurzya-mail_latest_amd64.deb
get "https://github.com/Laurzya/Laurzya-mail-releases/releases/download/v0.16.1/Laurzya.Mail_0.16.1_x64-setup.exe" laurzya-mail_latest_x64-setup.exe
get "$G/Laurzya-capture-releases/main/2.4.0/Laurzya-Capture_2.4.0_x64-setup.exe" laurzya-capture_latest_x64-setup.exe
chown -R root:root "$T"; chmod 644 "$T"/laurzya-* 2>/dev/null || true
wget -q -O "$TMP/v.py" "$B/laurzya-versions.py" && test -s "$TMP/v.py" && install -m 755 "$TMP/v.py" /usr/local/bin/laurzya-versions
if [ ! -x /usr/local/bin/laurzya-versions ]; then echo "PROBLEME : /usr/local/bin/laurzya-versions absent"; exit 1; fi
/usr/local/bin/laurzya-versions >/dev/null
OLD=/var/backups/laurzya-anciens-fichiers
mkdir -p "$OLD"
python3 -I - "$WEB" "$OLD" <<'PY'
import json, os, sys
web, old = sys.argv[1], sys.argv[2]
v = json.load(open(web + "/versions.json"))
names = {"deb": "laurzya-{}_latest_amd64.deb", "rpm": "laurzya-{}-latest.x86_64.rpm", "exe": "laurzya-{}_latest_x64-setup.exe"}
for app, vers in v.items():
    ref = vers.get("deb")
    for k in ("rpm", "exe"):
        if ref and k in vers and vers[k] != ref:
            f = names[k].format(app)
            os.replace(os.path.join(web, "telechargements", f), os.path.join(old, f))
            print(f"   mis de cote : {f} (version {vers[k]}, la derniere est {ref})")
PY
echo "-- Versions affichees sur le site :"
/usr/local/bin/laurzya-versions

echo "== 4/5 Forum en construction (lecture seule)"
wget -q -O "$TMP/f.php" "$B/laurzya-forum-construction.php"
php "$TMP/f.php" fermer "$FORUM"
vider_cache_forum

echo "== 5/5 Verification"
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
API=$(curl -s --resolve forum.laurzya.com:443:127.0.0.1 https://forum.laurzya.com/api || true)
echo "$API" | grep -q '"allowSignUp":false' && echo "OK      forum : inscriptions fermees" || { echo "PROBLEME forum : inscriptions pas fermees ?"; OK=0; }
echo
[ $OK = 1 ] && echo "VERIFICATION OK (le site reste ferme par Cloudflare tant que tu ne desactives pas la regle)." || echo "Il y a au moins un PROBLEME ci-dessus : copie-colle ce resultat a Claude."
echo "Pour revenir en arriere (site) : sudo tar xzf $SAV -C /var/www"
