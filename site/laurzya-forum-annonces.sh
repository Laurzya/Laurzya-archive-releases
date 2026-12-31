#!/bin/bash
# Sur le SERVEUR : rubrique « Annonces » du forum Laurzya Linux.
#  - tout le monde peut lire, seul l'administrateur ouvre une annonce, les membres peuvent répondre
#  - tant que le forum est « en construction », les réponses restent fermées (elles s'ouvriront avec le reste)
#  - montre à la fin les textes du forum écrits par nous qui tutoient encore (rien n'est changé tout seul)
# Peut être relancé sans risque. Lancer avec : sudo bash laurzya-forum-annonces.sh
set -eu
FORUM=${FORUM:-/var/www/flarum}
SAUV=${SAUV:-/var/backups/laurzya-site}
URL=${URL:-https://forum.laurzya.com}
[ "$(id -u)" = 0 ] && [ -f "$FORUM/config.php" ] || { echo "PROBLEME : à lancer sur le serveur, avec sudo"; exit 1; }
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
umask 077
mkdir -p "$SAUV"

echo "== 1/3 Sauvegarde du forum"
BASE=$(php -r '$c = require $argv[1]; echo $c["database"]["database"];' "$FORUM/config.php")
S="$SAUV/forum-avant-annonces-$(date +%Y%m%d-%H%M%S).sql.gz"
set -o pipefail
mariadb-dump --single-transaction "$BASE" | gzip > "$S" || { rm -f "$S"; echo "PROBLEME : sauvegarde impossible, rien n'a été changé"; exit 1; }
echo "OK      $S"

echo "== 2/3 Rubrique Annonces"
cat > "$TMP/a.php" <<'PHP'
<?php
[, $root, $bak] = $argv;
$d = (require "$root/config.php")['database'];
$p = $d['prefix'] ?? '';
$db = new PDO('mysql:host=' . ($d['host'] ?? 'localhost') . ';port=' . (($d['port'] ?? 0) ?: 3306) . ';dbname=' . $d['database'] . ';charset=utf8mb4', $d['username'], $d['password'], [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION]);
function rows($sql, $a = []) { global $db; $q = $db->prepare($sql); $q->execute($a); return $q->fetchAll(PDO::FETCH_ASSOC); }
function run($sql, $a = []) { global $db; $db->prepare($sql)->execute($a); }

$ext = json_decode(rows("SELECT `value` FROM `{$p}settings` WHERE `key` = 'extensions_enabled'")[0]['value'] ?? '[]', true) ?: [];
if (!in_array('flarum-tags', $ext, true)) { echo "PROBLEME : l'extension Tags (catégories) n'est pas activée, rien n'a été changé\n"; exit(1); }

// « En construction » : les droits d'écriture retirés attendent dans cette sauvegarde, remise en place à la réouverture
$ferme = is_file($bak);
$save = $ferme ? json_decode(file_get_contents($bak), true) : null;
if ($ferme && !is_array($save['perms'] ?? null)) { echo "PROBLEME : $bak illisible, rien n'a été changé\n"; exit(1); }

$db->beginTransaction();
$desc = "Les nouvelles versions et l'actualité de Laurzya Linux. · News and releases. · Novedades y versiones.";
$t = rows("SELECT id FROM `{$p}tags` WHERE slug = 'annonces'");
if ($t) {
    $id = (int) $t[0]['id'];
    run("UPDATE `{$p}tags` SET is_restricted = 1, is_hidden = 0 WHERE id = ?", [$id]);
    echo "OK      la rubrique existait déjà, ses droits sont remis\n";
} else {
    run("UPDATE `{$p}tags` SET position = position + 1 WHERE is_primary = 1 AND parent_id IS NULL AND position IS NOT NULL");
    run("INSERT INTO `{$p}tags` (name, slug, description, color, icon, is_primary, position, is_restricted) VALUES ('Annonces', 'annonces', ?, '#C96A0A', 'fas fa-bullhorn', 1, 0, 1)", [$desc]);
    $id = (int) $db->lastInsertId();
    echo "OK      rubrique « Annonces » créée, en premier\n";
}

// Droits propres à la rubrique : ceux du reste du forum pour lire, répondre et modérer, jamais « ouvrir une discussion »
$write = ['discussion.reply', 'discussion.replyWithoutApproval'];
$copy = array_merge(['viewForum', 'discussion.likePosts', 'discussion.flagPosts', 'discussion.hidePosts', 'discussion.approvePosts', 'discussion.viewFlags'], $write);
run("DELETE FROM `{$p}group_permission` WHERE permission LIKE ?", ["tag$id.%"]);
$add = function ($g, $perm) use ($p, $id) { run("INSERT INTO `{$p}group_permission` (group_id, permission) VALUES (?, ?)", [$g, "tag$id.$perm"]); };
$global = rows("SELECT group_id, permission FROM `{$p}group_permission`");
foreach ($global as $r) if ((int) $r['group_id'] !== 1 && in_array($r['permission'], $copy, true)) $add($r['group_id'], $r['permission']);
if ($ferme) {
    $keep = array_values(array_filter($save['perms'], fn($r) => !str_starts_with($r['permission'], "tag$id.")));
    foreach ($keep as $r) if (in_array($r['permission'], $write, true)) $save['perms'][] = ['group_id' => $r['group_id'], 'permission' => "tag$id." . $r['permission']];
    $save['perms'] = array_values(array_unique(array_merge($keep, array_filter($save['perms'], fn($r) => str_starts_with($r['permission'], "tag$id."))), SORT_REGULAR));
    file_put_contents("$bak.nouveau", json_encode($save, JSON_PRETTY_PRINT | JSON_UNESCAPED_UNICODE));
    chmod("$bak.nouveau", 0600);
}
$db->commit();
if ($ferme) rename("$bak.nouveau", $bak);

$n = rows("SELECT COUNT(*) n FROM `{$p}group_permission` WHERE permission IN (?, ?) AND group_id <> 1", ["tag$id.startDiscussion", "tag$id.discussion.startWithoutApproval"])[0]['n'];
echo $n ? "PROBLEME : un groupe peut encore ouvrir une annonce\n" : "OK      seul l'administrateur ouvre une annonce\n";
$rep = $ferme ? array_filter($save['perms'], fn($r) => $r['permission'] === "tag$id.discussion.reply") : rows("SELECT 1 FROM `{$p}group_permission` WHERE permission = ?", ["tag$id.discussion.reply"]);
if (!$rep) echo "PROBLEME : aucun groupe n'a le droit de répondre sur le forum\n";
else echo $ferme ? "OK      forum en construction : les réponses s'ouvriront avec le forum\n" : "OK      les membres peuvent répondre\n";

echo "== 3/3 État du forum\nRubriques : ";
echo implode(', ', array_map(fn($r) => $r['name'] . ($r['is_restricted'] ? ' (réservée)' : ''), rows("SELECT name, is_restricted FROM `{$p}tags` ORDER BY is_primary DESC, position, id"))), "\n";

$textes = [];
foreach (rows("SELECT `key`, `value` FROM `{$p}settings` WHERE `key` IN ('forum_title','forum_description','welcome_title','welcome_message','custom_header','custom_footer')") as $r) $textes['réglage ' . $r['key']] = $r['value'];
foreach (['welcome_title', 'welcome_message'] as $k) if ($ferme) $textes["accueil à la réouverture ($k)"] = $save['settings'][$k] ?? '';
foreach (rows("SELECT name, description FROM `{$p}tags`") as $r) $textes['rubrique ' . $r['name']] = $r['name'] . ' ' . $r['description'];
foreach (['pages' => ['title', 'content'], 'links' => ['title']] as $tab => $cols) {
    if (!rows("SHOW TABLES LIKE " . $db->quote("$p$tab"))) continue;
    foreach (rows("SELECT * FROM `$p$tab`") as $r) $textes[($tab === 'pages' ? 'page ' : 'lien ') . ($r['title'] ?? $r['id'])] = implode(' ', array_map(fn($c) => $r[$c] ?? '', $cols));
}
$tu = 0;
foreach ($textes as $ou => $x) {
    $x = trim(preg_replace('/\s+/u', ' ', html_entity_decode(strip_tags((string) $x), ENT_QUOTES)));
    if (preg_match("/\\b(tu|toi|ton|ta|tes|te)\\b|\\bt['’]/iu", $x)) { $tu++; echo "À REVOIR (tutoiement) $ou : $x\n"; }
}
if (!$tu) echo "OK      aucun tutoiement dans les textes du forum (", count(array_filter($textes)), " textes lus)\n";
PHP
php "$TMP/a.php" "$FORUM" "$SAUV/forum-avant-construction.json" | tee "$TMP/sortie"
H=$(echo "$URL" | sed 's#^https\?://##; s#[:/].*##')
curl -s --resolve "$H:443:127.0.0.1" "$URL/api/tags" | grep -q '"slug":"annonces"' && echo "OK      la rubrique est visible sur le forum" || { echo "PROBLEME : rubrique pas visible sur le forum" | tee -a "$TMP/sortie"; }
echo
grep -q "PROBLEME" "$TMP/sortie" && echo "Il y a au moins un PROBLEME ci-dessus : copie-colle ce résultat à Claude." || echo "VERIFICATION OK"
echo "Pour revenir en arrière : sudo sh -c 'gunzip < $S | mariadb $BASE'"
