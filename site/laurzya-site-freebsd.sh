#!/bin/bash
# Sur le SERVEUR : met a jour laurzya.com (14/12) : boutons FreeBSD (.pkg) pour Mail, Remote, Capture, Scan et Drive,
# aide a l'installation FreeBSD, mention de chkrootkit pour Scan sous FreeBSD, "OpenBSD : bientot",
# Laurzya Mail a sa derniere version (deb, exe, pkg). Le forum n'est PAS touche.
# Lancer avec : sudo bash laurzya-site-freebsd.sh
set -eu
B=https://raw.githubusercontent.com/Laurzya/Laurzya-archive-releases/claude/project-thread-cavhpr/site
WEB=/var/www/laurzya
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
mkdir -p /var/backups/laurzya-site

echo "== 1/4 Sauvegarde du site actuel"
SAV=/var/backups/laurzya-site/site-avant-freebsd-$(date +%Y%m%d-%H%M).tar.gz
tar czf "$SAV" -C /var/www --exclude=laurzya/telechargements --exclude=laurzya/windows laurzya
echo "Sauvegarde : $SAV"

echo "== 2/4 Nouvelle version du site"
wget -q --show-progress -O "$TMP/site.tar.gz" "$B/laurzya-site-20261214.tar.gz"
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

# Laurzya Mail : derniere version publiee
MV=$(curl -s -o /dev/null -w '%{redirect_url}' https://github.com/Laurzya/Laurzya-mail-releases/releases/latest | sed -n 's#.*/tag/v\([0-9][0-9A-Za-z.+-]*\)$#\1#p')
[ -n "$MV" ] || MV=$(curl -s https://api.github.com/repos/Laurzya/Laurzya-mail-releases/releases/latest | python3 -I -c 'import json,sys;print(json.load(sys.stdin).get("tag_name","").lstrip("v"))' 2>/dev/null || true)
[ -n "$MV" ] || MV=0.17.1
if [ -n "$MV" ]; then
  echo "Laurzya Mail : version $MV"
  R=https://github.com/Laurzya/Laurzya-mail-releases/releases/download/v$MV
  get "$R/Laurzya.Mail_${MV}_amd64.deb" laurzya-mail_latest_amd64.deb
  get "$R/Laurzya.Mail_${MV}_x64-setup.exe" laurzya-mail_latest_x64-setup.exe
  echo "-> laurzya-mail-latest-freebsd-amd64.pkg"
  if wget -q -O "$TMP/m.pkg" "$R/laurzya-mail-${MV}-freebsd-amd64.pkg" && test -s "$TMP/m.pkg"; then
    mv -f "$TMP/m.pkg" "$T/laurzya-mail-latest-freebsd-amd64.pkg"; echo "$MV" > "$T/laurzya-mail-latest-freebsd-amd64.pkg.version"
  else echo "   pas de paquet FreeBSD pour Mail $MV (ancien fichier garde)"; fi
else
  echo "PROBLEME : version de Laurzya Mail introuvable (anciens fichiers gardes)"
fi

# Paquets FreeBSD des autres applis : latest-freebsd.json + verification SHA-256
pkgbsd() { # $1 = depot, $2 = appli
  echo "-> laurzya-$2-latest-freebsd-amd64.pkg"
  wget -q -O "$TMP/l.json" "$G/$1/main/latest-freebsd.json" || { echo "   ECHEC latest-freebsd.json"; return 0; }
  set -- "$1" "$2" $(python3 -I -c 'import json,sys;d=json.load(open(sys.argv[1]));print(d["version"],d["pkg"]["file"],d["pkg"]["sha256"])' "$TMP/l.json")
  wget -q -O "$TMP/p.pkg" "$G/$1/main/$4" || { echo "   ECHEC du telechargement"; return 0; }
  if [ "$(sha256sum "$TMP/p.pkg" | cut -d' ' -f1)" = "$5" ]; then
    mv -f "$TMP/p.pkg" "$T/laurzya-$2-latest-freebsd-amd64.pkg"; echo "$3" > "$T/laurzya-$2-latest-freebsd-amd64.pkg.version"; echo "   version $3, empreinte SHA-256 OK"
  else echo "   PROBLEME : empreinte SHA-256 differente, fichier refuse"; fi
}
pkgbsd Laurzya-remote-releases remote
pkgbsd Laurzya-capture-releases capture
pkgbsd Laurzya-rootcheck-releases rootcheck
pkgbsd laurzya-drive-releases drive

chown -R root:root "$T"; chmod 644 "$T"/laurzya-* 2>/dev/null || true
wget -q -O "$TMP/v.py" "$B/laurzya-versions.py" && test -s "$TMP/v.py" && install -m 755 "$TMP/v.py" /usr/local/bin/laurzya-versions
/usr/local/bin/laurzya-versions >/dev/null
OLD=/var/backups/laurzya-anciens-fichiers
mkdir -p "$OLD"
python3 -I - "$WEB" "$OLD" <<'PY'
import json, os, sys
web, old = sys.argv[1], sys.argv[2]
v = json.load(open(web + "/versions.json"))
names = {"rpm": "laurzya-{}-latest.x86_64.rpm", "exe": "laurzya-{}_latest_x64-setup.exe", "pkg": "laurzya-{}-latest-freebsd-amd64.pkg"}
for app, vers in v.items():
    ref = vers.get("deb")
    for k in ("rpm", "exe", "pkg"):
        if ref and k in vers and vers[k] != ref:
            f = names[k].format(app)
            os.replace(os.path.join(web, "telechargements", f), os.path.join(old, f))
            if k == "pkg" and os.path.exists(os.path.join(web, "telechargements", f + ".version")):
                os.replace(os.path.join(web, "telechargements", f + ".version"), os.path.join(old, f + ".version"))
            print(f"   mis de cote : {f} (version {vers[k]}, la derniere est {ref})")
PY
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
grep -q 'FreeBSD 15.1' "$WEB/telechargements.html" && echo "OK      aide FreeBSD presente" || { echo "PROBLEME : aide FreeBSD absente"; OK=0; }
if grep -qilF 'github.com' "$WEB"/*.html; then echo "PROBLEME : lien GitHub trouve dans le site"; OK=0; else echo "OK      aucun lien GitHub"; fi
if grep -qiE 'laurent|invisible_dawn|laurzeya' "$WEB"/*.html "$WEB"/js/site.js; then echo "PROBLEME : nom personnel trouve dans le site"; OK=0; else echo "OK      aucun nom personnel dans le texte du site"; fi
echo
[ $OK = 1 ] && echo "VERIFICATION OK" || echo "Il y a au moins un PROBLEME ci-dessus : copie-colle ce resultat a Claude."
echo "Pour revenir en arriere (site) : sudo tar xzf $SAV -C /var/www"
