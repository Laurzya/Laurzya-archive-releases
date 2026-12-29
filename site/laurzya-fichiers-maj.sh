#!/bin/bash
# Met a jour les fichiers a telecharger du site : Debian (.deb), Fedora (.rpm), Mac (.dmg), Windows (.exe), FreeBSD (.pkg), OpenBSD (.tgz).
# Ne touche pas aux pages. A lancer sur le serveur : sudo bash laurzya-fichiers-maj.sh
set -u
T=${T:-/var/www/laurzya/telechargements}
# Mail est sur les versions GitHub, sans latest.json : version et empreintes a changer ici a chaque sortie.
MAIL=0.19.2
MAIL_DEB=7e20b88852f57e623a874830f70c34e0b43e5e9a59c213b784603171987f3355
MAIL_RPM=b0a3b8e8cec1aece85deea56cf6c21e3a1cd40958026413c785d60fca87d7873
MAIL_PKG=bb5afe4f2f1e74f772ea2cce54f4103433e827051204321b72a8d203b9ff20ae
MAIL_DMG=d88dd9bb54f0f2afd757838100f8544bc11c7566e592f705c6d93aac886c7df9
# Windows : son numéro peut dépasser celui des autres systèmes.
MAIL_WIN=0.19.3
MAIL_EXE=cdbade0ece0905ed4e3da0ae20fc85326c84d5a8a533d95c3fdf377487b5640a
# Applis dont la version Mac est confirmée par un essai réel : leur bouton Mac apparaît sur le site.
MAC="mail studio mobile archive capture remote boot drive"
[ -d "$T" ] || { echo "PROBLEME : dossier $T absent (es-tu sur le serveur ?)"; exit 1; }
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
OK=1
G=https://raw.githubusercontent.com/Laurzya
# installe <nom sur le site> <adresse> <empreinte> : l'ancien fichier reste en place si l'empreinte est fausse
installe() {
  if [ -f "$T/$1" ] && echo "$3  $T/$1" | sha256sum -c --status - ; then echo "DEJA    $1"; return; fi
  if wget -q -O "$TMP/f" "$2" && echo "$3  $TMP/f" | sha256sum -c --status - ; then
    install -m 644 "$TMP/f" "$T/.$1.nouveau" && mv -f "$T/.$1.nouveau" "$T/$1" && echo "OK      $1" || OK=0
  else echo "PROBLEME : $1 (ancien fichier garde)"; OK=0; fi
}
M=https://github.com/Laurzya/Laurzya-mail-releases/releases/download/v$MAIL
installe laurzya-mail_latest_amd64.deb "$M/Laurzya.Mail_${MAIL}_amd64.deb" "$MAIL_DEB"
installe laurzya-mail-latest.x86_64.rpm "$G/Laurzya-mail-releases/main/laurzya-mail-latest.x86_64.rpm" "$MAIL_RPM"
installe laurzya-mail-latest-freebsd-amd64.pkg "$M/laurzya-mail-$MAIL-freebsd-amd64.pkg" "$MAIL_PKG"
installe laurzya-mail_latest_x64-setup.exe "$M/Laurzya.Mail_${MAIL_WIN}_x64-setup.exe" "$MAIL_EXE"
# mac <appli> <adresse> <empreinte> <version> : la version est écrite à côté, car elle ne se lit pas dans un .dmg sous Linux
mac() {
  case " $MAC " in *" $1 "*) ;; *) return ;; esac
  installe "laurzya-$1_latest_universal.dmg" "$2" "$3"
  if echo "$3  $T/laurzya-$1_latest_universal.dmg" | sha256sum -c --status - 2>/dev/null; then echo "$4" > "$T/.laurzya-$1.dmg.version"; chmod 644 "$T/.laurzya-$1.dmg.version"; fi
}
mac mail "$M/Laurzya.Mail_${MAIL}_universal.dmg" "$MAIL_DMG" "$MAIL"
lit() { python3 -I -c 'import json,sys;print(json.load(open(sys.argv[1]))[sys.argv[2]][sys.argv[3]])' "$TMP/j.json" "$1" "$2"; }
for r in Laurzya-remote:remote Laurzya-capture:capture Laurzya-archive:archive Laurzya-boot:boot Laurzya-rootcheck:rootcheck laurzya-drive:drive laurzya-studio:studio laurzya-iphone:mobile; do
  B="$G/${r%%:*}-releases/main"; a=${r##*:}
  if wget -q -O "$TMP/j.json" "$B/latest.json"; then
    installe "laurzya-${a}_latest_amd64.deb" "$B/$(lit deb file)" "$(lit deb sha256)"
    installe "laurzya-$a-latest.x86_64.rpm" "$B/$(lit rpm file)" "$(lit rpm sha256)"
    if grep -q '"exe"' "$TMP/j.json"; then installe "laurzya-${a}_latest_x64-setup.exe" "$B/$(lit exe file)" "$(lit exe sha256)"; fi
    if grep -q '"dmg"' "$TMP/j.json"; then mac $a "$B/$(lit dmg file)" "$(lit dmg sha256)" "$(python3 -I -c 'import json,sys;print(json.load(open(sys.argv[1]))["version"])' "$TMP/j.json")"; fi
  else echo "PROBLEME : $a (liste illisible)"; OK=0; fi
  if wget -q -O "$TMP/j.json" "$B/latest-freebsd.json"; then
    installe "laurzya-$a-latest-freebsd-amd64.pkg" "$B/$(lit pkg file)" "$(lit pkg sha256)"
  else echo "PROBLEME : $a FreeBSD (liste illisible)"; OK=0; fi
done
# OpenBSD : le nom du fichier doit garder la version (pkg_add refuse un fichier renomme)
install -d -m 755 "$T/openbsd"
# Applis OpenBSD à mettre sur le site : leur bouton et leurs textes apparaissent tout seuls.
OBSD="mail remote capture archive studio mobile boot rootcheck drive"
for r in Laurzya-mail:mail Laurzya-remote:remote Laurzya-capture:capture Laurzya-archive:archive Laurzya-boot:boot Laurzya-rootcheck:rootcheck laurzya-drive:drive laurzya-studio:studio laurzya-iphone:mobile; do
  B="$G/${r%%:*}-releases/main"; a=${r##*:}
  case " $OBSD " in *" $a "*) ;; *) continue ;; esac
  if wget -q -O "$TMP/j.json" "$B/latest-openbsd.json"; then
    n=$(basename "$(lit tgz file)")
    case $n in laurzya-$a-[0-9]*.tgz) ;; *) echo "PROBLEME : $a OpenBSD (nom inattendu)"; OK=0; continue ;; esac
    avant=$OK; OK=1
    ( T="$T/openbsd"; installe "$n" "$B/$(lit tgz file)" "$(lit tgz sha256)"; [ $OK = 1 ] ) || OK=0
    if [ $OK = 1 ]; then find "$T/openbsd" -maxdepth 1 -name "laurzya-$a-*.tgz" ! -name "$n" -delete; OK=$avant; fi
  else echo "ABSENT  $a OpenBSD (pas encore publie)"; fi
done
[ -x /usr/local/bin/laurzya-versions ] && /usr/local/bin/laurzya-versions
[ $OK = 1 ] && echo "TOUT EST BON" || echo "Il y a un PROBLEME ci-dessus : copie-colle ce resultat a Claude."
