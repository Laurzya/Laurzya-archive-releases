#!/bin/bash
# Sur le SERVEUR : SSH n'est plus joignable que par Tailscale, plus par l'internet public.
#  - A LANCER SANS sudo : le script voit ainsi ta connexion Tailscale, puis demande le mot de passe lui-meme.
#  - refuse de s'executer si tu n'es pas deja passe par Tailscale (sinon tu te fermerais dehors)
#  - par securite, l'acces public se REOUVRE tout seul dans 10 minutes, sauf si tu confirmes
# Utilisation (sans sudo) :
#   bash laurzya-ssh.sh            ferme SSH a l'internet, et arme la reouverture de secours
#   bash laurzya-ssh.sh confirmer  garde SSH ferme (a lancer apres t'etre reconnecte par Tailscale)
#   bash laurzya-ssh.sh retour     rouvre SSH a l'internet
set -u
export LC_ALL=C.UTF-8
export PATH="$PATH:/usr/sbin:/sbin"  # sans sudo, le PATH n'a pas /usr/sbin (ou vit ufw)
NOTE='SSH Tailscale'; TS=${TS:-100.64.0.0/10}; TS6=${TS6:-fd7a:115c:a1e0::/48}; MARQUE=/run/laurzya-ssh-arme

# Doit tourner SANS sudo, sinon SSH_CONNECTION (d'ou vient ta connexion) est efface et je ne peux plus verifier
if [ "$(id -u)" = 0 ]; then
  echo "PROBLEME : lance ce script SANS sudo (bash laurzya-ssh.sh). Je demanderai le mot de passe moi-meme."
  exit 1
fi
command -v ufw >/dev/null || { echo "PROBLEME : a lancer sur le serveur (ufw introuvable)"; exit 1; }
SUDO=sudo
$SUDO -v 2>/dev/null || { echo "PROBLEME : je n'ai pas pu obtenir les droits administrateur (sudo)"; exit 1; }
$SUDO ufw status | grep -q '^Status: active' || { echo "PROBLEME : pare-feu arrete, rien n'a ete change"; exit 1; }

regles() { $SUDO ufw show added | grep '^ufw '; }
publiques() { $SUDO ufw status | grep -E '^(22|22/tcp|OpenSSH|SSH)[^a-zA-Z]*(\(v6\))? +(ALLOW|LIMIT) +Anywhere'; }
tailscale_ok() { command -v tailscale >/dev/null && [ "$(tailscale status --json 2>/dev/null | python3 -I -c 'import json,sys;print(json.load(sys.stdin).get("BackendState",""))')" = Running ]; }
dans_tailscale() { python3 -I -c 'import ipaddress,sys
a=ipaddress.ip_address(sys.argv[1].strip("[]").split("%")[0])
sys.exit(0 if any(a in ipaddress.ip_network(n) for n in sys.argv[2:]) else 1)' "$1" "$TS" "$TS6" 2>/dev/null; }
# Adresse du pair de la connexion SSH qui a lance ce script (secours : via la socket)
ip_connexion() {
  local anc=" $$ " p=$$ i peer pid
  for i in $(seq 1 15); do set -- $(sed 's/^[0-9]* (.*) //' /proc/"$p"/stat 2>/dev/null); p=${2:-0}; [ "$p" -gt 1 ] 2>/dev/null || break; anc="$anc$p "; done
  $SUDO ss -Hntp state established '( sport = :22 )' 2>/dev/null | while read -r line; do
    pid=$(printf '%s' "$line" | grep -oE 'pid=[0-9]+' | head -1 | cut -d= -f2)
    peer=$(printf '%s' "$line" | grep -oE '[0-9a-fA-F.:]+:[0-9]+' | sed -n 2p)
    case "$anc" in *" ${pid:-x} "*) printf '%s\n' "${peer%:*}"; return;; esac
  done
}
# Il faut passer par Tailscale, sinon on se fermerait dehors.
# Signal principal : SSH_CONNECTION / SSH_CLIENT (fiable car le script tourne SANS sudo) ; secours : la socket.
par_tailscale() {
  local a
  for a in ${SSH_CONNECTION:- } ${SSH_CLIENT:- }; do dans_tailscale "$a" && return 0; done
  a=$(ip_connexion); [ -n "$a" ] && dans_tailscale "$a" && return 0
  for a in $(who --ips 2>/dev/null | grep -oE '[0-9a-fA-F:.]{7,}'); do dans_tailscale "$a" && return 0; done
  return 1
}
ouvrir_public() { $SUDO ufw allow 22/tcp >/dev/null; }
poser_tailscale() { regles | grep -q "to any port 22.*comment '$NOTE'" || $SUDO ufw allow from "$TS" to any port 22 proto tcp comment "$NOTE" >/dev/null; }
fermer_public() { local r; for r in '22/tcp' '22' 'OpenSSH' 'OpenSSH (v6)' '22/tcp (v6)'; do $SUDO ufw --force delete allow "$r" >/dev/null 2>&1; done; regles | grep "comment '$NOTE'" >/dev/null; }
desarmer() { $SUDO systemctl stop laurzya-ssh-secours.timer 2>/dev/null; $SUDO systemctl reset-failed laurzya-ssh-secours.timer 2>/dev/null; $SUDO rm -f "$MARQUE"; }

case "${1:-}" in
retour) ouvrir_public; echo "OK      SSH est de nouveau ouvert a l'internet"; desarmer; exit;;
confirmer)
  [ -e "$MARQUE" ] || echo "INFO    rien a confirmer (la fermeture n'etait pas armee)"
  par_tailscale || { echo "PROBLEME : tu n'es pas passe par Tailscale. Je n'ai rien confirme, par securite."; exit 1; }
  desarmer; echo "OK      SSH reste ferme a l'internet, joignable seulement par Tailscale"; exit;;
esac

echo "== 1/3 Verifications"
tailscale_ok || { echo "PROBLEME : Tailscale n'est pas actif sur le serveur, rien n'a ete change"; exit 1; }
par_tailscale || { echo "PROBLEME : je n'arrive pas a confirmer que tu passes par Tailscale, je refuse par securite. Previens Claude."; exit 1; }
poser_tailscale; regles | grep -q "comment '$NOTE'" || { echo "PROBLEME : regle Tailscale refusee, rien n'a ete change"; exit 1; }
echo "OK      tu passes bien par Tailscale, et SSH y est autorise"

echo "== 2/3 Reouverture de secours dans 10 minutes"
$SUDO touch "$MARQUE"
$SUDO systemctl stop laurzya-ssh-secours.timer 2>/dev/null
$SUDO systemctl reset-failed laurzya-ssh-secours.service laurzya-ssh-secours.timer 2>/dev/null
$SUDO systemd-run --unit laurzya-ssh-secours --on-active=10min --timer-property=AccuracySec=5s \
  /bin/sh -c "[ -e $MARQUE ] && ufw allow 22/tcp" >/dev/null 2>&1 \
  || { echo "PROBLEME : impossible d'armer la reouverture de secours, rien d'autre n'a ete change"; $SUDO rm -f "$MARQUE"; exit 1; }
echo "OK      si tu n'arrives plus a te connecter, l'acces public revient tout seul dans 10 min"

echo "== 3/3 Fermeture de SSH a l'internet"
fermer_public
[ -z "$(publiques)" ] || { publiques; echo "PROBLEME : une ouverture publique reste, je rouvre tout"; ouvrir_public; desarmer; exit 1; }
echo "OK      SSH n'est plus joignable que par Tailscale"
echo
echo "A FAIRE MAINTENANT : ouvre une NOUVELLE connexion SSH par Tailscale (ton adresse habituelle),"
echo "puis lance (sans sudo) :  bash laurzya-ssh.sh confirmer"
echo "Sans cette confirmation, l'acces public reviendra tout seul dans 10 minutes."
