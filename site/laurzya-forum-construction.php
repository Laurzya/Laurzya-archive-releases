<?php
// Forum Laurzya : lecture seule "en construction" (fermer) ou retour a l'etat d'avant (ouvrir).
// Usage : php laurzya-forum-construction.php fermer|ouvrir [dossier flarum]
$mode = $argv[1] ?? 'fermer';
$root = $argv[2] ?? '/var/www/flarum';
$bak  = getenv('LAURZYA_BAK') ?: '/var/backups/laurzya-site/forum-avant-construction.json';
$c = require "$root/config.php";
$d = $c['database'];
$p = $d['prefix'] ?? '';
if (($d['driver'] ?? 'mysql') === 'sqlite') {
    $db = new PDO('sqlite:' . $d['database']);
} else {
    $dsn = 'mysql:host=' . ($d['host'] ?? 'localhost') . ';port=' . ($d['port'] ?? 3306) . ';dbname=' . $d['database'] . ';charset=utf8mb4';
    $db = new PDO($dsn, $d['username'], $d['password']);
}
$db->setAttribute(PDO::ATTR_ERRMODE, PDO::ERRMODE_EXCEPTION);
$S = $p . 'settings';
$G = $p . 'group_permission';
$KEYS = ['allow_sign_up', 'welcome_title', 'welcome_message'];
$PERM = '/(startDiscussion|discussion\.reply|startWithoutApproval|replyWithoutApproval)$/';

function getSetting($db, $S, $k) {
    $q = $db->prepare("SELECT `value` FROM `$S` WHERE `key` = ?");
    $q->execute([$k]);
    $v = $q->fetchColumn();
    return $v === false ? null : $v;
}
function setSetting($db, $S, $k, $v) {
    $db->prepare("DELETE FROM `$S` WHERE `key` = ?")->execute([$k]);
    if ($v !== null) $db->prepare("INSERT INTO `$S` (`key`, `value`) VALUES (?, ?)")->execute([$k, $v]);
}

if ($mode === 'fermer') {
    if (!file_exists($bak)) {
        $save = ['settings' => [], 'perms' => []];
        foreach ($KEYS as $k) $save['settings'][$k] = getSetting($db, $S, $k);
        foreach ($db->query("SELECT * FROM `$G`")->fetchAll(PDO::FETCH_ASSOC) as $r) {
            if ((int)$r['group_id'] !== 1 && preg_match($PERM, $r['permission'])) $save['perms'][] = $r;
        }
        @mkdir(dirname($bak), 0700, true);
        file_put_contents($bak, json_encode($save, JSON_PRETTY_PRINT | JSON_UNESCAPED_UNICODE));
        chmod($bak, 0600);
        echo "Sauvegarde de l'etat du forum : $bak\n";
    } else {
        echo "Sauvegarde deja presente (gardee telle quelle) : $bak\n";
    }
    $db->beginTransaction();
    setSetting($db, $S, 'allow_sign_up', '0');
    setSetting($db, $S, 'welcome_title', 'Forum Laurzya Linux — en construction');
    setSetting($db, $S, 'welcome_message',
        'Le forum ouvrira avec Laurzya Linux. En attendant, les inscriptions et les nouveaux messages sont fermés.<br>'
        . 'The forum will open with Laurzya Linux. Until then, sign-ups and new posts are closed.<br>'
        . 'El foro abrirá con Laurzya Linux. Mientras tanto, el registro y los mensajes nuevos están cerrados.<br>'
        . 'Contact : <a href="mailto:contact@laurzya.com">contact@laurzya.com</a>');
    $n = 0;
    foreach ($db->query("SELECT * FROM `$G`")->fetchAll(PDO::FETCH_ASSOC) as $r) {
        if ((int)$r['group_id'] !== 1 && preg_match($PERM, $r['permission'])) {
            $db->prepare("DELETE FROM `$G` WHERE group_id = ? AND permission = ?")->execute([$r['group_id'], $r['permission']]);
            echo "  retire : groupe {$r['group_id']} -> {$r['permission']}\n";
            $n++;
        }
    }
    $db->commit();
    echo "Forum en construction : inscriptions fermees, $n droit(s) d'ecriture retire(s) (l'administrateur garde tout).\n";
} elseif ($mode === 'ouvrir') {
    if (!file_exists($bak)) { fwrite(STDERR, "Pas de sauvegarde $bak : rien a restaurer.\n"); exit(1); }
    $save = json_decode(file_get_contents($bak), true);
    $db->beginTransaction();
    foreach ($save['settings'] as $k => $v) setSetting($db, $S, $k, $v);
    foreach ($save['perms'] as $r) {
        $q = $db->prepare("SELECT COUNT(*) FROM `$G` WHERE group_id = ? AND permission = ?");
        $q->execute([$r['group_id'], $r['permission']]);
        if ($q->fetchColumn()) continue;
        $cols = array_keys($r);
        $sql = "INSERT INTO `$G` (" . implode(',', array_map(fn($x) => "`$x`", $cols)) . ") VALUES (" . implode(',', array_fill(0, count($cols), '?')) . ")";
        $db->prepare($sql)->execute(array_values($r));
    }
    $db->commit();
    rename($bak, $bak . '.restaure-' . date('Ymd-His'));
    echo "Forum rouvert : inscriptions et droits d'ecriture remis comme avant.\n";
} else {
    fwrite(STDERR, "Usage : php laurzya-forum-construction.php fermer|ouvrir\n"); exit(2);
}
