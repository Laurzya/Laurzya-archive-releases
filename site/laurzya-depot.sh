#!/bin/bash
# laurzya-depot : le depot Debian signe de Laurzya. A lancer sur le PORTABLE qui garde la cle (jamais sur le serveur, jamais en root).
#   laurzya-depot cle      cree la cle de signature et sa copie de secours (une seule fois)
#   laurzya-depot signer   prend les dernieres versions publiees, demande ton accord, signe et envoie sur le serveur
#   laurzya-depot etat     montre ce qui est signe
# La cle ne quitte jamais ce PC, sauf dans la copie de secours, elle-meme protegee par la phrase secrete.
set -euo pipefail
umask 077
export LC_ALL=C.UTF-8
SOURCE=${LAURZYA_SOURCE:-https://raw.githubusercontent.com/Laurzya}
ADRESSE=${LAURZYA_ADRESSE:-https://laurzya.com/debian}
DISTANT=/srv/laurzya-depot
LIEN=/var/www/laurzya/debian
MOI="Laurzya (depot Debian) <contact@laurzya.com>"
D=$HOME/.laurzya-depot          # cle et index signes
C=$HOME/.cache/laurzya-depot    # paquets deja telecharges
SERVEUR=${LAURZYA_SERVEUR:-$(cat "$D/serveur" 2>/dev/null || true)}   # demande une fois, garde sur ce PC
SECOURS=$HOME/laurzya-cle-de-secours.asc
export GNUPGHOME=$D/cle
GPG_TTY=$(tty 2>/dev/null) && export GPG_TTY || true
# depot GitHub : nom du paquet (: dossier dans ce depot, pour laurzya-systeme). Ni Mail (sur demande) ni PDF (en construction) : choix de Laurzya.
APPLIS="laurzya-archive:laurzya-archive laurzya-remote:laurzya-remote laurzya-capture:laurzya-capture laurzya-studio:laurzya-studio laurzya-iphone:laurzya-mobile laurzya-boot:laurzya-boot laurzya-rootcheck:laurzya-root-check laurzya-drive:laurzya-drive laurzya-boot:laurzya-systeme:laurzya-linux/systeme/"
SSH=(${LAURZYA_SSH:-ssh})

die() { echo "PROBLEME : $*" >&2; exit 1; }
empreinte() { gpg --batch --with-colons --list-secret-keys 2>/dev/null | awk -F: '$1=="fpr"{print $10; exit}'; }

[ "$(id -u)" != 0 ] || die "lance-moi sans sudo."
for c in gpg curl python3 dpkg-deb ssh tar sha256sum; do command -v "$c" >/dev/null || die "il manque l'outil $c."; done
mkdir -p "$D" "$C" "$GNUPGHOME"; chmod 700 "$D" "$C" "$GNUPGHOME"

secours() {
    rm -f "$SECOURS.part"
    gpg --armor --export-secret-keys "$1" > "$SECOURS.part" && grep -q 'BEGIN PGP PRIVATE KEY' "$SECOURS.part" || { rm -f "$SECOURS.part"; die "copie de secours non faite. Relance la meme commande."; }
    mv "$SECOURS.part" "$SECOURS"
}

cle() {
    F=$(empreinte)
    if [ -z "$F" ]; then
        echo "Une fenetre va te demander d'inventer une phrase secrete (deux fois)."
        echo "Prends 4 ou 5 mots, et note-la tout de suite dans Proton Pass : sans elle, la cle ne sert plus a rien."
        gpg --quiet --batch --quick-generate-key "$MOI" ed25519 sign never || die "cle non creee."
        F=$(empreinte); [ -n "$F" ] || die "cle introuvable apres sa creation."
    else echo "La cle existe deja, je la garde."; fi
    # Une cle sans phrase secrete serait utilisable par n'importe quel programme de ce PC.
    gpgconf --kill gpg-agent 2>/dev/null || true
    if echo essai | gpg --batch --pinentry-mode loopback --passphrase '' --sign -u "$F" >/dev/null 2>&1; then
        echo "Ta cle n'a pas de phrase secrete : choisis-en une maintenant."
        gpg --change-passphrase "$F" || die "phrase secrete non changee."
    fi
    secours "$F"
    echo
    echo "CLE PRETE. Empreinte (elle n'est pas secrete) :"
    echo "$F"
    echo "Copie de secours : $SECOURS"
}

# Verifie un paquet et ecrit sa fiche. Tout vient du fichier lui-meme.
fiche() { # fichier paquet version sha
    [ "$(sha256sum "$1" | cut -d' ' -f1)" = "$4" ] || die "$2 : le fichier ne correspond pas a son empreinte. Rien n'est signe."
    [ "$(dpkg-deb -f "$1" Package)" = "$2" ] || die "$2 : le fichier contient un autre paquet. Rien n'est signe."
    [ "$(dpkg-deb -f "$1" Version)" = "$3" ] || die "$2 : le numero dans le paquet n'est pas $3. Rien n'est signe."
    [ "$(dpkg-deb -f "$1" Architecture)" = amd64 ] || die "$2 : mauvais type de machine. Rien n'est signe."
    dpkg-deb -f "$1"
    printf 'Filename: pool/%s_%s_amd64.deb\nSize: %s\nSHA256: %s\n\n' "$2" "$3" "$(stat -c %s "$1")" "$4"
}

signer() {
    F=$(empreinte); [ -n "$F" ] || die "pas encore de cle : lance d'abord  laurzya-depot cle"
    if [ -z "$SERVEUR" ]; then
        read -r -p "Adresse du serveur (nom@adresse) : " SERVEUR
        [[ "$SERVEUR" =~ ^[a-z][a-z0-9_-]*@[A-Za-z0-9.-]+$ ]] || die "adresse incorrecte."
        echo "$SERVEUR" > "$D/serveur"
    fi
    N=$(mktemp -d); trap 'rm -rf "$N"' EXIT
    echo "== 1/4 Dernieres versions publiees"
    CHANGE=0; : > "$N/versions"; : > "$N/Packages"
    for a in $APPLIS; do
        IFS=: read -r depot p ou <<< "$a"; ou="$depot-releases/main/$ou"
        curl -fsSL -m 60 -H 'Cache-Control: no-cache' "$SOURCE/${ou}latest.json" -o "$N/j" || die "$p : liste des versions illisible. Verifie la connexion."
        lu=$(python3 -I - "$N/j" 2>/dev/null <<'PY'
import json, re, sys
d = json.load(open(sys.argv[1])); v, f, s = d["version"], d["deb"]["file"], d["deb"]["sha256"].lower()
# la version du .deb est dans son nom : elle peut differer de celle des autres systemes
m = re.fullmatch(r"([0-9]+(?:\.[0-9]+)+)/[A-Za-z0-9._-]+_([0-9.]+)_amd64\.deb", f)
assert m and m[1] == m[2] and re.fullmatch(r"[0-9.]+", v) and re.fullmatch(r"[0-9a-f]{64}", s)
print(m[2], f, s)
PY
        ) || die "$p : liste des versions incorrecte ou sans empreinte. Rien n'est signe."
        read -r v f s <<< "$lu"
        avant=$(awk -v p="$p" '$1==p{print $2}' "$D/versions" 2>/dev/null || true)
        ancien=$(awk -v p="$p" '$1==p{print $3}' "$D/versions" 2>/dev/null || true)
        if [ -n "$avant" ]; then
            if dpkg --compare-versions "$v" lt "$avant"; then die "$p : la version en ligne ($v) est plus ancienne que celle deja signee ($avant). Rien n'est signe, previens Claude."; fi
            if [ "$v" = "$avant" ] && [ "$s" != "$ancien" ]; then die "$p $v : le fichier a change sans changer de numero. Rien n'est signe, previens Claude."; fi
        fi
        if [ "$v" = "$avant" ]; then echo "   $p $v (deja signe)"; else echo " * $p ${avant:-nouveau} -> $v"; CHANGE=1; fi
        deb="$C/${p}_${v}_amd64.deb"
        if ! echo "$s  $deb" | sha256sum -c --status 2>/dev/null; then
            curl -fsSL "$SOURCE/$ou$f" -o "$deb.part" || die "$p : telechargement impossible."
            mv "$deb.part" "$deb"
        fi
        fiche "$deb" "$p" "$v" "$s" >> "$N/Packages"
        echo "$p $v $s" >> "$N/versions"
    done
    if [ $CHANGE = 1 ]; then
        echo "== 2/4 Ton accord"
        echo "Signe seulement si tu reconnais ces nouveautes (*)."
        read -r -p "Signer ? [o/N] " r; case "$r" in [oO]*) ;; *) echo "Rien n'est signe."; exit 0 ;; esac
        H=$(sha256sum "$N/Packages" | cut -d' ' -f1)
        mkdir -p "$N/dists/stable/main/binary-amd64/by-hash/SHA256"
        cp "$N/Packages" "$N/dists/stable/main/binary-amd64/Packages"
        cp "$N/Packages" "$N/dists/stable/main/binary-amd64/by-hash/SHA256/$H"
        { printf 'Origin: Laurzya\nLabel: Laurzya\nSuite: stable\nCodename: stable\nDate: %s\nArchitectures: amd64\nComponents: main\nAcquire-By-Hash: yes\nSHA256:\n' "$(date -u '+%a, %d %b %Y %H:%M:%S UTC')"
          printf ' %s %s main/binary-amd64/Packages\n' "$H" "$(stat -c %s "$N/Packages")"; } > "$N/Release"
        gpg --quiet --yes --local-user "$F" --clearsign --digest-algo SHA512 -o "$N/dists/stable/InRelease" "$N/Release" || die "pas signe (phrase secrete ?). Rien n'est envoye."
        gpg --batch --verify "$N/dists/stable/InRelease" 2>/dev/null || die "signature incorrecte. Rien n'est envoye."
        # Un seul fichier a installer chez les gens : adresse et cle publique ensemble.
        { printf 'Types: deb\nURIs: %s\nSuites: stable\nComponents: main\nArchitectures: amd64\nSigned-By:\n' "$ADRESSE"
          gpg --batch --armor --export "$F" | sed 's/^$/./; s/^/ /'; } > "$N/laurzya.sources"
        rm -rf "$D/signe.neuf"; mkdir "$D/signe.neuf"; cp -r "$N/dists" "$N/laurzya.sources" "$D/signe.neuf/"
        rm -rf "$D/signe"; mv "$D/signe.neuf" "$D/signe"; cp "$N/versions" "$D/versions"
    else echo "== 2/4 Rien de nouveau a signer"; fi
    [ -s "$D/signe/dists/stable/InRelease" ] || die "aucun index signe."

    echo "== 3/4 Envoi sur le serveur"
    if ! "${SSH[@]}" "$SERVEUR" "test -w $DISTANT/pool && test -e $LIEN" 2>/dev/null; then
        "${SSH[@]}" "$SERVEUR" true || die "serveur injoignable. Tailscale est-il allume ? La signature est gardee, relance la meme commande."
        echo "Premiere fois : creation du dossier sur le serveur."
        "${SSH[@]}" -t "$SERVEUR" "sudo install -d -m 755 -o \$(id -un) $DISTANT $DISTANT/pool && sudo ln -sfn $DISTANT $LIEN" || die "dossier non cree sur le serveur."
    fi
    "${SSH[@]}" "$SERVEUR" "cd $DISTANT/pool && sha256sum -- *.deb 2>/dev/null || true" > "$N/la"
    envoi=()
    while read -r p v s; do grep -q "^$s  ${p}_${v}_amd64.deb\$" "$N/la" || envoi+=("${p}_${v}_amd64.deb"); done < "$D/versions"
    if [ ${#envoi[@]} -gt 0 ]; then
        echo "${#envoi[@]} paquet(s) a envoyer, patiente."
        # Fichiers complets d'abord, noms definitifs ensuite : personne ne peut recevoir un paquet a moitie envoye.
        tar -C "$C" -cf - -- "${envoi[@]}" | "${SSH[@]}" "$SERVEUR" "umask 022; rm -rf $DISTANT/.neuf && mkdir $DISTANT/.neuf && tar -xmf - --no-same-permissions -C $DISTANT/.neuf && chmod 644 $DISTANT/.neuf/*.deb && mv -f $DISTANT/.neuf/*.deb $DISTANT/pool/ && rmdir $DISTANT/.neuf" || die "envoi interrompu. Relance la meme commande."
    fi
    # InRelease en dernier : c'est lui qui rend la nouvelle liste visible.
    tar -C "$D/signe" -cf - dists laurzya.sources | "${SSH[@]}" "$SERVEUR" "set -e; umask 022; cd $DISTANT; rm -rf .index; mkdir .index; tar -xmf - --no-same-permissions -C .index; chmod -R u=rwX,go=rX .index
        B=dists/stable/main/binary-amd64; mkdir -p \$B/by-hash/SHA256; mv -f .index/\$B/by-hash/SHA256/* \$B/by-hash/SHA256/; mv -f .index/\$B/Packages \$B/Packages
        mv -f .index/laurzya.sources laurzya.sources; mv -f .index/dists/stable/InRelease dists/stable/InRelease; rm -rf .index" || die "envoi interrompu. Relance la meme commande."

    echo "== 4/4 Controle en ligne"
    if curl -fsS -m 30 -H 'Cache-Control: no-cache' "$ADRESSE/dists/stable/InRelease" -o "$N/lu" 2>/dev/null && cmp -s "$N/lu" "$D/signe/dists/stable/InRelease"; then
        # Les anciens paquets ne servent plus sur ce PC.
        for f in "$C"/*.deb; do n=$(basename "$f" _amd64.deb); grep -q "^${n%_*} ${n##*_} " "$D/versions" || rm -f "$f"; done
        echo "DEPOT EN LIGNE ET SIGNE : $ADRESSE"
    else die "le depot est envoye, mais je ne le relis pas a $ADRESSE. Copie ce resultat a Claude."; fi
}

case "${1:-}" in
    cle) cle ;;
    signer) signer ;;
    etat) echo "Cle : $(empreinte)"; awk '{print "  "$1" "$2}' "$D/versions" 2>/dev/null || echo "  rien de signe" ;;
    *) echo "Usage : laurzya-depot cle | signer | etat"; exit 1 ;;
esac
