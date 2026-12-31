#!/bin/bash
# Sur le SERVEUR : le site et le forum ne repondent plus qu'a travers Cloudflare (ports 80 et 443).
#  - la liste des adresses vient de Cloudflare ; SSH et Tailscale ne sont pas touches
#  - si le site ne repond plus par Cloudflare apres le changement, le pare-feu d'avant est remis tout seul
# Peut etre relance (il met alors la liste a jour). Lancer avec : sudo bash laurzya-web-cloudflare.sh
# Pour revenir en arriere : sudo bash laurzya-web-cloudflare.sh retour
set -u
export LC_ALL=C
L4=${L4:-https://www.cloudflare.com/ips-v4}; L6=${L6:-https://www.cloudflare.com/ips-v6}
URL=${URL:-https://laurzya.com/debian/laurzya.sources}; NOTE="Cloudflare web"
[ "$(id -u)" = 0 ] && command -v ufw >/dev/null && systemctl is-active -q caddy || { echo "PROBLEME : a lancer sur le serveur, avec sudo"; exit 1; }
ufw status | grep -q '^Status: active' || { echo "PROBLEME : pare-feu arrete, rien n'a ete change"; exit 1; }
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
# Une page publique du depot Debian, demandee par internet avec apt lui-meme : Cloudflare peut demander a curl
# de prouver qu'il n'est pas un robot, alors qu'il laisse passer apt, pour qui ce depot est fait
site() { rm -f "$T/p"; /usr/lib/apt/apt-helper -o Acquire::Retries=0 -o Acquire::http::Timeout=15 -o Acquire::https::Timeout=15 download-file "$URL?controle=$RANDOM$RANDOM" "$T/p" > "$T/apt" 2>&1 && [ -s "$T/p" ]; }
regles() { ufw show added | grep '^ufw ' ; }
ouvertes() { ufw status | grep -E '^(80|443|80,443|WWW|Nginx|Apache)[^ ]*( Full| \(v6\))* +(ALLOW|LIMIT) +Anywhere'; }
ouvrir() { ufw allow 80/tcp >/dev/null && ufw allow 443/tcp >/dev/null; }
vider() { regles | grep "comment '$NOTE'" | sed "s/^ufw //; s/ comment .*//" | while read -r r; do ufw delete $r >/dev/null </dev/null; done; }

if [ "${1:-}" = retour ]; then ouvrir && vider; site && echo "OK      le web est de nouveau ouvert a tous" || echo "PROBLEME : le site ne repond pas"; exit; fi

echo "== 1/3 Adresses de Cloudflare"
curl -fsS -m 20 "$L4" > "$T/4" && echo >> "$T/4" && curl -fsS -m 20 "$L6" > "$T/6" || { echo "PROBLEME : liste illisible, rien n'a ete change"; exit 1; }
python3 -I - "$T/4" "$T/6" > "$T/l" <<'P' || { echo "PROBLEME : liste bizarre, rien n'a ete change"; exit 1; }
import ipaddress, sys
for f, v, court, mini in ((sys.argv[1], 4, 8, 8), (sys.argv[2], 6, 24, 4)):
    n = [ipaddress.ip_network(x.strip()) for x in open(f) if x.strip()]
    if not mini <= len(n) <= 60 or any(x.version != v or x.prefixlen < court or not x.is_global for x in n): sys.exit(1)
    print(*n, sep="\n")
P
# Serveur sans IPv6 dans le pare-feu : seules les adresses IPv4 comptent
ufw --dry-run allow proto tcp from 2400:cb00::/32 to any port 80,443 >/dev/null 2>&1 || { grep -v : "$T/l" > "$T/l4"; mv "$T/l4" "$T/l"; echo "INFO    pare-feu sans IPv6"; }
site || { grep -m1 -E '^E:|Err' "$T/apt" | sed -E 's/\[?IP: [^]]*\]?//' | cut -c1-160; echo "PROBLEME : le site ne repond deja pas par Cloudflare, rien n'a ete change"; exit 1; }
echo "OK      $(wc -l < "$T/l") groupes d'adresses"

echo "== 2/3 Pare-feu"
trap '' INT HUP TERM
rate() { echo "PROBLEME : $1. Je remets l'ouverture d'avant."; ouvrir; vider; systemctl start caddy; sleep 1; site && echo "OK      le site repond comme avant" || echo "PROBLEME : le site ne repond pas, previens Claude"; exit 1; }
while read -r a; do ufw allow proto tcp from "$a" to any port 80,443 comment "$NOTE" >/dev/null </dev/null || rate "regle refusee"; done < "$T/l"
# Adresses que Cloudflare n'utilise plus
regles | grep "comment '$NOTE'" | while read -r r; do a=$(grep -oE 'from [^ ]+' <<< "$r" | cut -d' ' -f2); grep -qxF "$a" "$T/l" || { r=${r#ufw }; ufw delete ${r%% comment *} >/dev/null </dev/null; }; done
for r in 80/tcp 443/tcp 80 443 443/udp 80,443/tcp WWW 'WWW Full' 'WWW Secure'; do ufw --force delete allow "$r" >/dev/null 2>&1; done
[ -z "$(ouvertes)" ] || { ouvertes; rate "une ancienne ouverture reste"; }
N=$(regles | grep -c "comment '$NOTE'"); [ "$N" = "$(wc -l < "$T/l")" ] || rate "il manque des regles"
echo "OK      ports 80 et 443 reserves a Cloudflare ($N regles)"

echo "== 3/3 Controle"
# Les liaisons deja ouvertes echappent au nouveau reglage : on les coupe pour que le controle soit vrai
systemctl restart caddy || rate "le serveur web ne redemarre pas"
sleep 2; site || { sleep 5; site; } || rate "le site ne repond plus par Cloudflare"
echo "OK      le site repond par Cloudflare"
ufw status | grep -qE '^(22|22/tcp|OpenSSH)( |$)' && echo "OK      SSH inchange" || echo "INFO    pas de regle SSH publique"
echo "WEB RESERVE A CLOUDFLARE : TERMINE"
