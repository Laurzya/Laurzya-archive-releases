#!/bin/bash
# Sur le SERVEUR : ajoute au site et au forum les consignes de securite pour les navigateurs
#  (toujours en HTTPS, jamais affiche dans un autre site, rien charge depuis ailleurs).
#  - la configuration d'avant est gardee, et remise toute seule au moindre probleme
# Peut etre relance sans risque. Lancer avec : sudo bash laurzya-entetes.sh
# Pour revenir en arriere : sudo bash laurzya-entetes.sh retour
set -u
export LC_ALL=C.UTF-8
C=/etc/caddy/Caddyfile; S=/etc/caddy/laurzya-entetes-site.caddy; F=/etc/caddy/laurzya-entetes-forum.caddy; SAUV=/var/backups/laurzya-site
[ "$(id -u)" = 0 ] && [ -f "$C" ] || { echo "PROBLEME : a lancer sur le serveur, avec sudo"; exit 1; }
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
page() { curl -sS -m 30 -D "$T/h" -o "$T/b" -w '%{http_code}' --resolve "$1:443:127.0.0.1" ${CURL_ESSAI:-} "https://$1$2" 2>/dev/null; }
marche() { local u; for u in "laurzya.com /" "laurzya.com /telechargements.html" "laurzya.com /debian/laurzya.sources" "forum.laurzya.com /" "forum.laurzya.com /api"; do [ "$(page $u)" = 200 ] || { echo "        $u ne repond pas bien"; return 1; }; done; }
recharger() { caddy validate --adapter caddyfile --config "$C" > "$T/v" 2>&1 || { grep -i error "$T/v" | tail -3 | cut -c1-300; return 1; }; systemctl reload caddy && sleep 2; }
# Ajoute (ou retire) une ligne « import » au debut du bloc du site et de celui du forum
regler() { python3 -I - "$C" "$S" "$F" "$1" > "$T/c" <<'P'
import re, sys
c, s, f, sens = sys.argv[1:]
l = [x for x in open(c).read().split("\n") if x.strip() not in ("import " + s, "import " + f)]
out, fait, niveau = [], {s: 0, f: 0}, 0
for x in l:
    out.append(x); nu = re.sub(r"(^|\s)#.*", "", x).rstrip()
    if sens == "ajout" and niveau == 0 and nu.endswith("{"):
        noms = [re.sub(r"^https://|:443$", "", n) for n in re.split(r"[\s,]+", nu[:-1].strip()) if n]
        for nom, fic in (("laurzya.com", s), ("forum.laurzya.com", f)):
            if nom in noms: out.append("\timport " + fic); fait[fic] += 1
    niveau += len(re.findall(r"(?:^|\s)\{(?=\s|$)|\S\{$", nu)) - len(re.findall(r"^\s*\}", nu))
if sens == "ajout" and list(fait.values()) != [1, 1]: sys.exit(1)
print("\n".join(out), end="")
P
}

echo "== 1/3 Etat d'avant"
marche || { echo "PROBLEME : le site ou le forum ne repond deja pas bien, rien n'a ete change"; exit 1; }
install -d -m 700 "$SAUV"; B="$SAUV/Caddyfile-avant-entetes-$(date +%Y%m%d-%H%M%S)"; cp -p "$C" "$B" || { echo "PROBLEME : sauvegarde impossible"; exit 1; }
echo "OK      sauvegarde $B"

echo "== 2/3 Reglage"
trap '' INT HUP TERM
retour() { echo "PROBLEME : $1. Je remets la configuration d'avant."; cat "$B" > "$C"; recharger; marche && echo "OK      tout repond comme avant" || echo "PROBLEME : previens Claude"; exit 1; }
if [ "${1:-}" = retour ]; then
  regler retrait && cat "$T/c" > "$C" && recharger && marche || retour "retrait impossible"
  rm -f "$S" "$F"; echo "CONSIGNES RETIREES"; exit
fi
cat > "$S" <<'X'
header {
	Strict-Transport-Security "max-age=2592000"
	X-Content-Type-Options nosniff
	X-Frame-Options DENY
	Referrer-Policy strict-origin-when-cross-origin
	Content-Security-Policy "default-src 'self'; script-src 'self' 'unsafe-inline' https://static.cloudflareinsights.com; style-src 'self' 'unsafe-inline'; img-src 'self' data:; connect-src 'self' https://cloudflareinsights.com; object-src 'none'; base-uri 'self'; form-action 'self'; frame-ancestors 'none'"
}
X
cat > "$F" <<'X'
header {
	Strict-Transport-Security "max-age=2592000"
	X-Frame-Options SAMEORIGIN
	Content-Security-Policy "object-src 'none'; base-uri 'self'; frame-ancestors 'self'"
}
X
chmod 644 "$S" "$F"
regler ajout || { echo "PROBLEME : blocs du site ou du forum introuvables, rien n'a ete change"; grep -nE '^[^[:space:]#}].*\{' "$C" | cut -c1-120; exit 1; }
cat "$T/c" > "$C"; recharger || retour "configuration refusee"

echo "== 3/3 Controle"
marche || retour "une page ne repond plus"
for h in laurzya.com forum.laurzya.com; do
  page "$h" / >/dev/null
  for k in strict-transport-security x-frame-options content-security-policy x-content-type-options referrer-policy; do [ "$(grep -ci "^$k:" "$T/h")" = 1 ] || retour "$h : $k absent ou en double"; done
  echo "OK      $h : 5 consignes"
done
echo "CONSIGNES POUR LES NAVIGATEURS : TERMINE"
