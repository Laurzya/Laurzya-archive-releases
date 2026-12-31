#!/bin/bash
# Sur le SERVEUR : SSH n'est plus joignable que par Tailscale, plus par l'internet public.
#  - refuse de s'executer si tu n'es pas deja passe par Tailscale (sinon tu te fermerais dehors)
#  - par securite, l'acces public se REOUVRE tout seul dans 10 minutes, sauf si tu confirmes
# Utilisation :
#   sudo bash laurzya-ssh.sh            ferme SSH a l'internet, et arme la reouverture de secours
#   sudo bash laurzya-ssh.sh confirmer  garde SSH ferme (a lancer apres t'etre reconnecte par Tailscale)
#   sudo bash laurzya-ssh.sh retour     rouvre SSH a l'internet
set -u
export LC_ALL=C.UTF-8
NOTE='SSH Tailscale'; TS=${TS:-100.64.0.0/10}; MARQUE=/run/laurzya-ssh-arme
[ "$(id -u)" = 0 ] && command -v ufw >/dev/null || { echo "PROBLEME : a lancer sur le serveur, avec sudo"; exit 1; }
ufw status | grep -q '^Status: active' || { echo "PROBLEME : pare-feu arrete, rien n'a ete change"; exit 1; }
regles() { ufw show added | grep '^ufw '; }
publiques() { ufw status | grep -E '^(22|22/tcp|OpenSSH|SSH)[^a-zA-Z]*(\(v6\))? +(ALLOW|LIMIT) +Anywhere'; }
tailscale_ok() { command -v tailscale >/dev/null && [ "$(tailscale status --json 2>/dev/null | python3 -I -c 'import json,sys;print(json.load(sys.stdin).get("BackendState",""))')" = Running ]; }
# D'ou vient la connexion qui lance ce script : il faut une adresse Tailscale (100.64.0.0/10)
par_tailscale() {
  local a
  for a in $(who --ips 2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+') ${SSH_CLIENT:- } ${SSH_CONNECTION:- }; do
    python3 -I -c 'import ipaddress,sys; sys.exit(0 if ipaddress.ip_address(sys.argv[1]) in ipaddress.ip_network(sys.argv[2]) else 1)' "$a" "$TS" 2>/dev/null && return 0
  done; return 1
}
ouvrir_public() { ufw allow 22/tcp >/dev/null; }
poser_tailscale() { regles | grep -q "to any port 22.*comment '$NOTE'" || ufw allow from "$TS" to any port 22 proto tcp comment "$NOTE" >/dev/null; }
fermer_public() { local r; for r in '22/tcp' '22' 'OpenSSH' 'OpenSSH (v6)' '22/tcp (v6)'; do ufw --force delete allow "$r" >/dev/null 2>&1; done; regles | grep "comment '$NOTE'" >/dev/null; }
desarmer() { systemctl stop laurzya-ssh-secours.timer 2>/dev/null; systemctl reset-failed laurzya-ssh-secours.timer 2>/dev/null; rm -f "$MARQUE"; }

case "${1:-}" in
retour) ouvrir_public; echo "OK      SSH est de nouveau ouvert a l'internet"; desarmer; exit;;
confirmer)
  [ -e "$MARQUE" ] || { echo "INFO    rien a confirmer (la fermeture n'etait pas armee)"; }
  par_tailscale || { echo "PROBLEME : tu n'es pas passe par Tailscale. Je n'ai rien confirme, par securite."; exit 1; }
  ssh-keygen -F localhost >/dev/null 2>&1 # pas d'effet, garde la forme
  desarmer; echo "OK      SSH reste ferme a l'internet, joignable seulement par Tailscale"; exit;;
esac

echo "== 1/3 Verifications"
tailscale_ok || { echo "PROBLEME : Tailscale n'est pas actif sur le serveur, rien n'a ete change"; exit 1; }
par_tailscale || { echo "PROBLEME : cette session n'arrive pas par Tailscale. Je refuse, pour ne pas te fermer dehors."; exit 1; }
poser_tailscale; regles | grep -q "comment '$NOTE'" || { echo "PROBLEME : regle Tailscale refusee, rien n'a ete change"; exit 1; }
echo "OK      tu passes bien par Tailscale, et SSH y est autorise"

echo "== 2/3 Reouverture de secours dans 10 minutes"
trap '' INT HUP TERM
touch "$MARQUE"
systemctl stop laurzya-ssh-secours.timer 2>/dev/null
systemd-run --unit laurzya-ssh-secours --on-active=10min --timer-property=AccuracySec=5s \
  /bin/sh -c "[ -e $MARQUE ] && ufw allow 22/tcp" >/dev/null 2>&1 \
  || { echo "PROBLEME : impossible d'armer la reouverture de secours, rien d'autre n'a ete change"; rm -f "$MARQUE"; exit 1; }
echo "OK      si tu n'arrives plus a te connecter, l'acces public revient tout seul dans 10 min"

echo "== 3/3 Fermeture de SSH a l'internet"
fermer_public
[ -z "$(publiques)" ] || { publiques; echo "PROBLEME : une ouverture publique reste, je rouvre tout"; ouvrir_public; desarmer; exit 1; }
echo "OK      SSH n'est plus joignable que par Tailscale"
echo
echo "A FAIRE MAINTENANT : ouvre une NOUVELLE connexion SSH par Tailscale (ton adresse habituelle),"
echo "puis lance :  sudo bash laurzya-ssh.sh confirmer"
echo "Sans cette confirmation, l'acces public reviendra tout seul dans 10 minutes."
