#!/bin/bash
# Sur le SERVEUR : rubriques « Installation », « Entraide » et « Idées » du forum Laurzya Linux.
#  - efface les deux discussions d'essai (« Forum Test » et « Test 2 »), et rien d'autre
#  - retire « General » seulement si elle est vide
# Le forum reste « en construction ». Peut être relancé sans risque. Lancer avec : sudo bash laurzya-forum-rubriques.sh
set -euo pipefail
FORUM=${FORUM:-/var/www/flarum}
SAUV=${SAUV:-/var/backups/laurzya-site}
URL=${URL:-https://forum.laurzya.com}
[ "$(id -u)" = 0 ] && [ -f "$FORUM/config.php" ] || { echo "PROBLEME : à lancer sur le serveur, avec sudo"; exit 1; }
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$SAUV"

echo "== 1/2 Sauvegarde du forum"
BASE=$(php -r '$c = require $argv[1]; echo $c["database"]["database"];' "$FORUM/config.php")
S="$SAUV/forum-avant-rubriques-$(date +%Y%m%d-%H%M%S).sql.gz"
(umask 077; mariadb-dump --single-transaction "$BASE" | gzip > "$S") || { rm -f "$S"; echo "PROBLEME : sauvegarde impossible, rien n'a été changé"; exit 1; }
echo "OK      $S"

echo "== 2/2 Rubriques"
cat > "$TMP/r.php" <<'PHP'
<?php
chdir($argv[1]);
$db = (require "$argv[1]/site.php")->bootApp()->getContainer()->make('db.connection');
use Flarum\Discussion\Discussion;
use Flarum\Tags\Tag;
use Flarum\User\User;

$db->transaction(function () {
    foreach ([1 => 'Forum Test', 2 => 'Test 2'] as $id => $titre) {
        $d = Discussion::query()->where('id', $id)->where('title', $titre)->first();
        if (!$d) continue;
        $users = $d->posts()->pluck('user_id')->push($d->user_id)->unique()->filter();
        $d->posts()->delete();
        $d->delete();
        foreach (User::query()->whereIn('id', $users)->get() as $u) $u->refreshCommentCount()->refreshDiscussionCount()->save();
        echo "OK      discussion d'essai « $titre » effacée\n";
    }
    $rub = [
        ['Installation', 'installation', "Télécharger, installer et démarrer Laurzya Linux. · Installing · Instalación.", '#2F6FB5', 'fas fa-compact-disc'],
        ['Entraide', 'entraide', "Posez vos questions et aidez les autres membres. · Help and support · Ayuda.", '#2E7D4F', 'fas fa-life-ring'],
        ['Idées', 'idees', "Proposez vos idées pour les prochaines versions. · Ideas · Ideas y sugerencias.", '#7A4FB5', 'fas fa-lightbulb'],
    ];
    foreach ($rub as [$nom, $slug, $desc, $couleur, $icone]) {
        if (Tag::query()->where('slug', $slug)->exists()) { echo "OK      « $nom » existe déjà\n"; continue; }
        $t = Tag::build($nom, $slug, $desc, $couleur, $icone, false);
        $t->is_primary = true;
        $t->save();
        echo "OK      rubrique « $nom » créée\n";
    }
    $g = Tag::query()->where('slug', 'general')->first();
    if ($g && ($g->discussions()->exists() || $g->children()->exists())) echo "PROBLEME : « General » contient encore quelque chose, je l'ai gardée\n";
    elseif ($g) { $g->delete(); echo "OK      « General » retirée\n"; }
    foreach (['annonces', 'installation', 'entraide', 'idees'] as $i => $slug) Tag::query()->where('slug', $slug)->update(['position' => $i]);
});
echo 'Rubriques : ', Tag::query()->where('is_primary', true)->orderBy('position')->pluck('name')->implode(', '), ' ; discussions : ', Discussion::query()->count(), "\n";
PHP
chmod 755 "$TMP"; chmod 644 "$TMP/r.php"
sudo -u "$(stat -c %U "$FORUM/storage")" php "$TMP/r.php" "$FORUM" 2>&1 | tee "$TMP/sortie" || { echo "PROBLEME : arrêt en cours de route, aucune rubrique changée"; exit 1; }
H=$(echo "$URL" | sed 's#^https\?://##; s#[:/].*##')
curl -s --resolve "$H:443:127.0.0.1" "$URL/api/tags" > "$TMP/tags" || true
for s in annonces installation entraide idees; do
  grep -q "\"slug\":\"$s\"" "$TMP/tags" && echo "OK      $s visible sur le forum" || echo "PROBLEME : $s pas visible sur le forum" | tee -a "$TMP/sortie"
done
echo
grep -q "PROBLEME" "$TMP/sortie" && echo "Il y a au moins un PROBLEME ci-dessus : copie-colle ce résultat à Claude." || echo "VERIFICATION OK"
echo "Pour revenir en arrière : sudo sh -c 'gunzip < $S | mariadb $BASE'"
