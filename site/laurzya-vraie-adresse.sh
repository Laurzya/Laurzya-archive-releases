#!/bin/bash
# Sur le SERVEUR : le forum voit la vraie adresse de chaque visiteur, et plus celle de Cloudflare.
#  Sinon, quelques mots de passe faux tapes par un inconnu bloqueraient la connexion de tous les autres.
#  - l'adresse donnee par Cloudflare n'est crue que si la demande vient vraiment de Cloudflare
#  - la configuration d'avant est gardee, et remise toute seule au moindre probleme
# Peut etre relance (il met alors la liste a jour). Lancer avec : sudo bash laurzya-vraie-adresse.sh
# Pour revenir en arriere : sudo bash laurzya-vraie-adresse.sh retour
set -u
export LC_ALL=C.UTF-8
C=/etc/caddy/Caddyfile; A=/etc/caddy/laurzya-vraie-adresse.caddy; SAUV=/var/backups/laurzya-site; H=forum.laurzya.com
L4=${L4:-https://www.cloudflare.com/ips-v4}; L6=${L6:-https://www.cloudflare.com/ips-v6}; LIGNE='env REMOTE_ADDR {http.request.header.Cf-Connecting-Ip}'
[ "$(id -u)" = 0 ] && [ -f "$C" ] || { echo "PROBLEME : a lancer sur le serveur, avec sudo"; exit 1; }
T=$(mktemp -d); trap 'rm -rf "${T:?}"' EXIT
marche() { local p; for p in / /all /api; do [ "$(curl -s -m 30 -o /dev/null -w '%{http_code}' --resolve "$H:443:127.0.0.1" ${CURL_ESSAI:-} "https://$H$p")" = 200 ] || { echo "        $p ne repond pas bien"; return 1; }; done; }
recharger() { caddy validate --adapter caddyfile --config "$C" > "$T/v" 2>&1 || { grep -i error "$T/v" | tail -3 | cut -c1-300; return 1; }; systemctl reload caddy && sleep 2; }
# Dans le bloc du forum : « import » au debut, et la ligne « env » dans php_fastcgi
regler() { python3 -I - "$C" "$A" "$LIGNE" "$1" > "$T/c" <<'P'
import re, sys
c, a, env, sens = sys.argv[1:]
l = open(c).read().split("\n")
# retirer ce qui avait ete ajoute (et l'accolade vide laissee par php_fastcgi)
l = [x for x in l if x.strip() not in ("import " + a, env)]
r, i = [], 0
while i < len(l):
    if re.match(r"\s*php_fastcgi\s.*\{$", l[i]) and i + 1 < len(l) and l[i + 1].strip() == "}": r.append(l[i][:-1].rstrip()); i += 2
    else: r.append(l[i]); i += 1
if sens == "ajout":
    out, n, bloc, niveau = [], 0, False, 0
    for x in r:
        nu = re.sub(r"(^|\s)#.*", "", x).rstrip()
        if niveau == 0 and nu.endswith("{"):
            bloc = "forum.laurzya.com" in [re.sub(r"^https://|:443$", "", k) for k in re.split(r"[\s,]+", nu[:-1])]
            out.append(x)
            if bloc: out.append("\timport " + a)
        elif bloc and re.match(r"\s*php_fastcgi\s", nu):
            t = re.match(r"\s*", x).group(0); n += 1
            if nu.endswith("{"): out += [x, t + "\t" + env]
            else: out += [x + " {", t + "\t" + env, t + "}"]
        else: out.append(x)
        niveau += len(re.findall(r"(?:^|\s)\{(?=\s|$)|\S\{$", nu)) - len(re.findall(r"^\s*\}", nu))
    if n != 1: sys.exit(1)
    r = out
print("\n".join(r), end="")
P
}

echo "== 1/3 Etat d'avant"
marche || { echo "PROBLEME : le forum ne repond deja pas bien, rien n'a ete change"; exit 1; }
if [ "${1:-}" != retour ]; then
  curl -fsS -m 20 "$L4" > "$T/4" && echo >> "$T/4" && curl -fsS -m 20 "$L6" > "$T/6" || { echo "PROBLEME : liste de Cloudflare illisible, rien n'a ete change"; exit 1; }
  R=$(python3 -I -c 'import ipaddress, sys
n = [ipaddress.ip_network(x.strip()) for f in sys.argv[1:] for x in open(f) if x.strip()]
if not 12 <= len(n) <= 120 or any(not x.is_global or x.prefixlen < (8 if x.version == 4 else 24) for x in n): sys.exit(1)
print(*n)' "$T/4" "$T/6") || { echo "PROBLEME : liste de Cloudflare bizarre, rien n'a ete change"; exit 1; }
fi
install -d -m 700 "$SAUV"; B="$SAUV/Caddyfile-avant-adresse-$(date +%Y%m%d-%H%M%S)"; cp -p "$C" "$B" || { echo "PROBLEME : sauvegarde impossible"; exit 1; }
echo "OK      sauvegarde $B"

echo "== 2/3 Reglage"
trap '' INT HUP TERM
retour() { echo "PROBLEME : $1. Je remets la configuration d'avant."; cat "$B" > "$C"; recharger; marche && echo "OK      le forum repond comme avant" || echo "PROBLEME : previens Claude"; exit 1; }
if [ "${1:-}" = retour ]; then
  regler retrait && cat "$T/c" > "$C" && recharger && marche || retour "retrait impossible"; rm -f "$A"; echo "REGLAGE RETIRE"; exit
fi
printf '# Demande qui ne vient pas de Cloudflare : on garde sa propre adresse\n@direct not remote_ip %s\nrequest_header @direct Cf-Connecting-Ip {remote_host}\n' "$R" > "$A"; chmod 644 "$A"
regler ajout || { echo "PROBLEME : bloc du forum introuvable, rien n'a ete change"; exit 1; }
cat "$T/c" > "$C"; recharger || retour "configuration refusee"

echo "== 3/3 Controle"
marche || retour "le forum ne repond plus"
echo "OK      le forum repond"
echo "VRAIE ADRESSE DES VISITEURS : TERMINE"
