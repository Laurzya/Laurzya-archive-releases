#!/bin/bash
# Sur le SERVEUR : le compte administrateur du forum s'appelle désormais « Laurzya ».
# Le mot de passe et l'adresse e-mail ne changent pas. Peut être relancé sans risque.
# Lancer avec : sudo bash laurzya-forum-nom.sh
set -euo pipefail
FORUM=${FORUM:-/var/www/flarum}
SAUV=${SAUV:-/var/backups/laurzya-site}
[ "$(id -u)" = 0 ] && [ -f "$FORUM/config.php" ] || { echo "PROBLEME : à lancer sur le serveur, avec sudo"; exit 1; }
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$SAUV"
BASE=$(php -r '$c = require $argv[1]; echo $c["database"]["database"];' "$FORUM/config.php")
S="$SAUV/forum-avant-nom-$(date +%Y%m%d-%H%M%S).sql.gz"
(umask 077; mariadb-dump --single-transaction "$BASE" | gzip > "$S") || { rm -f "$S"; echo "PROBLEME : sauvegarde impossible, rien n'a été changé"; exit 1; }
echo "OK      sauvegarde $S"
cat > "$TMP/n.php" <<'PHP'
<?php
chdir($argv[1]);
$db = (require "$argv[1]/site.php")->bootApp()->getContainer()->make('db.connection');
use Flarum\User\User;
$nom = 'Laurzya';
$admins = User::query()->whereHas('groups', fn($q) => $q->where('groups.id', 1))->get();
if ($admins->count() !== 1) { echo "PROBLEME : {$admins->count()} administrateurs au lieu d'un seul, rien n'a été changé\n"; exit; }
$u = $admins[0];
$ancien = $u->username;
if ($ancien === $nom) { echo "OK      le compte s'appelle déjà $nom\n"; exit; }
if (User::query()->where('username', $nom)->where('id', '<>', $u->id)->exists()) { echo "PROBLEME : un autre compte s'appelle déjà $nom, rien n'a été changé\n"; exit; }
$u->rename($nom);
if (array_key_exists('nickname', $u->getAttributes())) $u->nickname = null;
$u->save();
echo "OK      compte administrateur renommé : $nom\n";
$reste = $db->table('settings')->where('value', 'like', '%' . addcslashes($ancien, '%_\\') . '%')->pluck('key');
echo $reste->isEmpty() ? "OK      l'ancien nom n'est plus dans les réglages\n" : 'PROBLEME : ancien nom encore dans les réglages : ' . $reste->implode(', ') . "\n";
PHP
chmod 755 "$TMP"; chmod 644 "$TMP/n.php"
sudo -u "$(stat -c %U "$FORUM/storage")" php "$TMP/n.php" "$FORUM" 2>&1 | tee "$TMP/sortie" || { echo "PROBLEME : arrêt en cours de route"; exit 1; }
echo
if grep -q "PROBLEME" "$TMP/sortie"; then echo "Copie-colle ce résultat à Claude."; else echo "VERIFICATION OK"; echo "Connexion au forum : nom « Laurzya », même mot de passe qu'avant."; fi
echo "Pour revenir en arrière : sudo sh -c 'gunzip < $S | mariadb $BASE'"
