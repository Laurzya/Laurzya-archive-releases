#!/bin/bash
# Met a jour sur le site les paquets FreeBSD (.pkg) seulement ; ne touche pas aux pages.
# A lancer sur le serveur : sudo bash laurzya-freebsd-maj.sh
set -u
T=${T:-/var/www/laurzya/telechargements}
MAIL=0.19.0
MAIL_SHA=e12fdad1cc4a917695627cf9ff2a1dfe7b20fbed581afd6a4c2bb4aa0a5beced
[ -d "$T" ] || { echo "PROBLEME : dossier $T absent (es-tu sur le serveur ?)"; exit 1; }
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
OK=1
# installe <appli> <adresse> <empreinte> : l'ancien fichier reste en place si l'empreinte est fausse
installe() {
  f="laurzya-$1-latest-freebsd-amd64.pkg"
  if wget -q -O "$TMP/$f" "$2" && echo "$3  $TMP/$f" | sha256sum -c --quiet - ; then
    install -m 644 "$TMP/$f" "$T/.$f.nouveau" && mv -f "$T/.$f.nouveau" "$T/$f" && echo "OK      $1 : $(basename "$2")"
  else echo "PROBLEME : $1 (ancien fichier garde)"; OK=0; fi
}
installe mail "https://github.com/Laurzya/Laurzya-mail-releases/releases/download/v$MAIL/laurzya-mail-$MAIL-freebsd-amd64.pkg" "$MAIL_SHA"
G=https://raw.githubusercontent.com/Laurzya
for r in Laurzya-remote-releases:remote Laurzya-capture-releases:capture Laurzya-rootcheck-releases:rootcheck laurzya-drive-releases:drive; do
  repo=${r%%:*}; a=${r##*:}
  wget -q -O "$TMP/j.json" "$G/$repo/main/latest-freebsd.json" || { echo "PROBLEME : $a (liste illisible)"; OK=0; continue; }
  lit() { python3 -I -c 'import json,sys;print(json.load(open(sys.argv[1]))["pkg"][sys.argv[2]])' "$TMP/j.json" "$1"; }
  installe "$a" "$G/$repo/main/$(lit file)" "$(lit sha256)"
done
[ -x /usr/local/bin/laurzya-versions ] && /usr/local/bin/laurzya-versions
[ $OK = 1 ] && echo "TOUT EST BON" || echo "Il y a un PROBLEME ci-dessus : copie-colle ce resultat a Claude."
