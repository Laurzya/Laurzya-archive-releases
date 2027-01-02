#!/bin/bash
# Sur le SERVEUR : ouvre le forum (inscriptions, messages, texte d'accueil), ou le referme vite.
#  - essaie d'abord l'envoi d'un vrai e-mail : sans e-mail de confirmation, personne ne pourrait finir son inscription
#  - nouvelle rubrique « Présentations »
#  - Présentations, Installation, Entraide, Idées : les membres ouvrent des discussions et répondent. Annonces : ils répondent seulement.
#  - les membres peuvent signaler un message
#  - double authentification disponible (à activer ensuite dans les paramètres du compte)
#  - les modérateurs peuvent masquer, modifier, verrouiller, épingler, déplacer, suspendre et traiter les signalements, sans accès aux réglages
#  - 5 inscriptions par heure au plus depuis une même adresse, 60 par heure pour tout le forum
# Au moindre échec, tout est remis comme avant. Peut être relancé sans risque.
# Téléphone perdu (double authentification) : sudo bash laurzya-forum-ouvrir.sh perdu Laurzya
# Ouvrir : sudo bash laurzya-forum-ouvrir.sh        Refermer : sudo bash laurzya-forum-ouvrir.sh fermer
set -uo pipefail
export LC_ALL=C.UTF-8
F=${FORUM:-/var/www/flarum}; SAUV=${SAUV:-/var/backups/laurzya-site}; U=${URL:-https://forum.laurzya.com}; A=${ADRESSE:-contact@laurzya.com}
[ "$(id -u)" = 0 ] && [ -f "$F/config.php" ] && [ -f "$F/extend.php" ] || { echo "PROBLEME : à lancer sur le serveur, avec sudo"; exit 1; }
MODE=${1:-ouvrir}; case "$MODE" in ouvrir|fermer|perdu) ;; *) echo "Choix possibles : ouvrir, fermer ou perdu"; exit 1 ;; esac
QUI=$(stat -c %U "$F/storage"); GRP=$(stat -c %G "$F/storage"); B="$SAUV/forum-avant-$MODE-$(date +%Y%m%d-%H%M%S)"
BASE=$(php -r '$c = require $argv[1]; echo $c["database"]["database"];' "$F/config.php")
LIGNE="    ...require __DIR__.'/laurzya/inscriptions.php',"
H=$(sed 's#^https\?://##; s#[:/].*##' <<< "$U")
www() { ( cd "$F" && runuser -u "$QUI" -- env HOME=/tmp "$@" ); }
lire() { curl -s -m 40 --resolve "$H:443:127.0.0.1" "$U$1"; }
marche() { local p c; for p in / /all /api; do c=$(curl -s -m 40 -o /dev/null -w '%{http_code}' --resolve "$H:443:127.0.0.1" "$U$p"); [ "$c" = 200 ] || { echo "        $p répond $c"; return 1; }; done; }
recharger() { local s; s=$(systemctl list-units --plain --no-legend 'php*-fpm.service' 2>/dev/null | awk 'NR==1{print $1}'); [ -z "$s" ] || systemctl reload "$s"; }

PRE=$(php -r '$c = require $argv[1]; echo $c["database"]["prefix"] ?? "";' "$F/config.php")
actif() { mariadb "$BASE" -N -e "select \`value\` from \`${PRE}settings\` where \`key\`='extensions_enabled'" | grep -q "\"$1\""; }
activer() { actif "$1" || www php flarum extension:enable "$1" >> "$B/plugins" 2>&1; actif "$1"; }
if [ "$MODE" = perdu ]; then www php flarum twofactor:disable "${2:-Laurzya}" --force; exit; fi

echo "== 1/4 Sauvegarde"
mkdir -p "$SAUV" && mkdir -m 700 "$B" && mariadb-dump --single-transaction "$BASE" > "$B/base.sql" && mariadb-dump --single-transaction "$BASE" "${PRE}settings" "${PRE}group_permission" > "$B/reglages.sql" && cp -a "$F/extend.php" "$B/" || { echo "PROBLEME : sauvegarde impossible, rien n'a été changé"; exit 1; }
echo "OK      $B"
retour() {
  echo "PROBLEME : $1. Je remets le forum d'avant."
  cat "$B/extend.php" > "$F/extend.php"; mariadb "$BASE" < "$B/reglages.sql"
  if [ -d "$B/vendor" ]; then mv "$F/vendor" "$B/vendor-rate" && mv "$B/vendor" "$F/vendor" && cp -a "$B/composer.json" "$B/composer.lock" "$F/"; fi
  www php flarum cache:clear > /dev/null 2>&1; recharger
  marche && echo "OK      le forum est comme avant" || echo "PROBLEME : préviens Claude, sauvegarde dans $B"; exit 1
}
mkdir -p "$F/laurzya"
cat > "$F/laurzya/ouvrir.php" <<'PHP'
<?php
// Ouvre ou ferme le forum : php ouvrir.php <dossier> ouvrir|fermer|courriel [adresse]
[, $root, $mode] = $argv;
chdir($root);
$app = (require "$root/site.php")->bootApp()->getContainer();
$db = $app->make('db.connection');
$s = $app->make(\Flarum\Settings\SettingsRepositoryInterface::class);
use Flarum\Group\Permission;
use Flarum\Tags\Tag;
use Flarum\User\User;

if ($mode === 'courriel') {
    $d = $s->get('mail_driver');
    echo "        envoi par « $d »", $d === 'smtp' ? ' : '.$s->get('mail_host').', port '.$s->get('mail_port') : '', ', de ', $s->get('mail_from'), "\n";
    // « mail » (PHP) accepte un message même s'il ne part jamais : seul smtp est sûr
    if ($d !== 'smtp') { echo "PROBLEME : l'envoi d'e-mails n'est pas réglé sur SMTP (Administration > E-mail)\n"; exit(1); }
    try {
        $app->make(\Illuminate\Contracts\Mail\Mailer::class)->raw("Bonjour,\n\nCet e-mail prouve que le forum sait envoyer ses messages de confirmation.\n\nForum Laurzya Linux", function ($m) use ($argv) { $m->to($argv[3])->subject('Forum Laurzya Linux : essai'); });
        echo "OK      e-mail d'essai accepté par le serveur d'envoi, pour {$argv[3]}\n";
    } catch (\Throwable $e) { echo 'PROBLEME : ', mb_substr(preg_replace('/\s+/', ' ', $e->getMessage()), 0, 400), "\n"; exit(1); }
    exit;
}

$ecrire = '/(startDiscussion|discussion\.reply|startWithoutApproval|replyWithoutApproval)$/';
$tous = '/(startDiscussion|discussion\.reply|startWithoutApproval|replyWithoutApproval|flagPosts)$/';
$db->transaction(function () use ($mode, $s, $ecrire, $tous) {
    if ($mode === 'fermer') {
        // Les droits retirés sont gardés pour la réouverture ; un second « fermer » ne les écrase pas
        $p = Permission::query()->where('group_id', '<>', 1)->get()->filter(fn ($r) => preg_match($ecrire, $r->permission));
        if ($p->isNotEmpty()) $s->set('laurzya.droits_fermes', json_encode($p->map(fn ($r) => ['group_id' => $r->group_id, 'permission' => $r->permission])->values()));
        foreach ($p as $r) Permission::query()->where('group_id', $r->group_id)->where('permission', $r->permission)->delete();
        $s->set('allow_sign_up', '0');
        $s->set('welcome_title', 'Forum Laurzya Linux');
        $s->set('welcome_message', "Les inscriptions et les nouveaux messages sont suspendus pour le moment. Vous pouvez lire le forum.<br>Sign-ups and new posts are paused for now. You can still read the forum.<br>El registro y los mensajes nuevos están suspendidos por ahora. Puede seguir leyendo el foro.<br>Contact : <a href=\"mailto:contact@laurzya.com\">contact@laurzya.com</a>");
        echo 'OK      ', $p->count(), " droits d'écriture mis de côté\n";
        return;
    }
    $rub = ['annonces', 'presentations', 'installation', 'entraide', 'idees'];
    if (!Tag::query()->where('slug', 'presentations')->exists()) {
        $t = Tag::build('Présentations', 'presentations', 'Présentez-vous et faites connaissance. · Introduce yourself. · Preséntese.', '#B0467A', 'fas fa-handshake', false);
        $t->is_primary = true;
        $t->save();
        foreach ($rub as $i => $slug) Tag::query()->where('slug', $slug)->update(['position' => $i]);
        echo "OK      rubrique « Présentations » créée\n";
    }
    // Règle 3 : citer aussi la nouvelle rubrique
    foreach (['regles-du-forum' => ['Installation, Entraide ou Idées.', 'Présentations, Installation, Entraide ou Idées.'],
        'forum-rules' => ['Installation, Entraide (help) or Idées (ideas).', 'Présentations (introductions), Installation, Entraide (help) or Idées (ideas).'],
        'reglas-del-foro' => ['Installation (instalación), Entraide (ayuda) o Idées (ideas).', 'Présentations (presentaciones), Installation (instalación), Entraide (ayuda) o Idées (ideas).']] as $slug => [$de, $a]) {
        $pg = \FoF\Pages\Page::query()->where('slug', $slug)->first();
        if ($pg && str_contains($pg->content, $de) && !str_contains($pg->content, $a)) { $pg->content = str_replace($de, $a, $pg->content); $pg->save(); }
    }
    $tags = Tag::query()->whereIn('slug', $rub)->orderBy('position')->get()->keyBy('slug');
    if ($tags->count() !== 5) throw new \RuntimeException('il manque une rubrique');
    $a = $tags['annonces']->id;
    $droits = json_decode($s->get('laurzya.droits_fermes') ?: '[]', true);
    if (getenv('DROITS')) $droits = array_merge($droits, json_decode(file_get_contents(getenv('DROITS')), true)['perms'] ?? []);
    // 3 = membres, seulement après confirmation de leur adresse e-mail
    foreach (['startDiscussion', 'discussion.reply', 'discussion.startWithoutApproval', 'discussion.replyWithoutApproval', "tag$a.discussion.reply", "tag$a.discussion.replyWithoutApproval", 'discussion.flagPosts', "tag$a.discussion.flagPosts"] as $p)
        $droits[] = ['group_id' => 3, 'permission' => $p];
    foreach ($droits as $r) {
        // Jamais pour les visiteurs, ni « ouvrir une annonce » pour un autre que l'administrateur
        if ((int) $r['group_id'] <= 2 || !preg_match($tous, $r['permission']) || in_array($r['permission'], ["tag$a.startDiscussion", "tag$a.discussion.startWithoutApproval"], true)) continue;
        $q = Permission::query()->where('group_id', $r['group_id'])->where('permission', $r['permission']);
        if (!$q->exists()) Permission::query()->insert(['group_id' => $r['group_id'], 'permission' => $r['permission']]);
    }
    // 4 = modérateurs
    foreach (['discussion.hide', 'discussion.hidePosts', 'discussion.editPosts', 'discussion.rename', 'discussion.lock', 'discussion.sticky', 'discussion.tag', 'discussion.viewFlags', 'user.suspend', "tag$a.discussion.hidePosts", "tag$a.discussion.lock", "tag$a.discussion.viewFlags"] as $p)
        if (!Permission::query()->where('group_id', 4)->where('permission', $p)->exists()) Permission::query()->insert(['group_id' => 4, 'permission' => $p]);
    echo "OK      droits des modérateurs\n";
    $s->set('laurzya.droits_fermes', '[]');
    $s->set('allow_sign_up', '1');
    $s->set('welcome_title', 'Bienvenue sur le forum Laurzya Linux');
    $url = fn ($slug) => '/p/'.\FoF\Pages\Page::query()->where('slug', $slug)->value('id')."-$slug";
    $s->set('welcome_message', "Posez vos questions, aidez les autres membres et proposez vos idées. Avant d'écrire, lisez les <a style=\"color:#fff;text-decoration:underline\" href=\"{$url('regles-du-forum')}\">règles du forum</a>.<br>Ask your questions, help other members and share your ideas. Before posting, read the <a style=\"color:#fff;text-decoration:underline\" href=\"{$url('forum-rules')}\">forum rules</a>.<br>Haga sus preguntas, ayude a los demás miembros y proponga sus ideas. Antes de escribir, lea las <a style=\"color:#fff;text-decoration:underline\" href=\"{$url('reglas-del-foro')}\">reglas del foro</a>.");

    // Contrôle avec un membre imaginaire, jamais enregistré
    $m = new User(); $m->is_email_confirmed = true;
    $non = new User(); $non->is_email_confirmed = false;
    foreach ($tags as $slug => $t) {
        $ouvre = $m->can('startDiscussion', $t); $repond = $m->hasPermission($t->is_restricted ? "tag{$t->id}.discussion.reply" : 'discussion.reply');
        $bon = $repond && $ouvre === ($slug !== 'annonces') && !$non->can('startDiscussion', $t);
        echo $bon ? 'OK      ' : 'PROBLEME : ', $t->name, ' : un membre ', $ouvre ? 'ouvre une discussion et ' : '', $repond ? 'répond' : 'ne répond pas', $ouvre ? '' : ' seulement', "\n";
    }
});
PHP
if [ "$MODE" = ouvrir ]; then
cat > "$F/laurzya/LimiteInscriptions.php" <<'PHP'
<?php
namespace Laurzya;

use Flarum\Http\RequestUtil;
use Illuminate\Contracts\Cache\Repository;
use Laminas\Diactoros\Response\JsonResponse;
use Psr\Http\Message\ResponseInterface;
use Psr\Http\Message\ServerRequestInterface;
use Psr\Http\Server\MiddlewareInterface;
use Psr\Http\Server\RequestHandlerInterface;

/** Limite les inscriptions réussies : 5 par heure depuis une même adresse, 60 par heure en tout. Seule une empreinte de l'adresse est gardée, une heure. */
class Inscriptions implements MiddlewareInterface
{
    public function __construct(protected Repository $cache) {}

    public function process(ServerRequestInterface $request, RequestHandlerInterface $handler): ResponseInterface
    {
        if ($request->getAttribute('routeName') !== 'users.create' || !RequestUtil::getActor($request)->isGuest()) return $handler->handle($request);
        $h = date('YmdH');
        $limites = ['laurzya.ins.'.hash('sha256', $h.$request->getAttribute('ipAddress')) => 5, "laurzya.ins.$h" => 60];
        foreach ($limites as $cle => $max)
            if ((int) $this->cache->get($cle, 0) >= $max)
                return new JsonResponse(['errors' => [['status' => '429', 'code' => 'too_many_requests', 'detail' => "Trop d'inscriptions. Réessayez dans une heure. · Too many sign-ups, try again in an hour. · Demasiados registros, inténtelo dentro de una hora."]]], 429, ['Content-Type' => 'application/vnd.api+json']);
        $r = $handler->handle($request);
        if ($r->getStatusCode() === 201) foreach ($limites as $cle => $max) $this->cache->put($cle, (int) $this->cache->get($cle, 0) + 1, 3600);
        return $r;
    }
}
PHP
cat > "$F/laurzya/inscriptions.php" <<'PHP'
<?php
// Limite des inscriptions, contre les faux comptes
require_once __DIR__.'/LimiteInscriptions.php';

return [(new \Flarum\Extend\Middleware('api'))->add(\Laurzya\Inscriptions::class)];
PHP
fi
chown -R "$QUI:$GRP" "$F/laurzya"; chmod -R u=rwX,g=rX,o=rX "$F/laurzya"

if [ "$MODE" = ouvrir ]; then
  echo "== 2/4 Essai d'un e-mail"
  www php "$F/laurzya/ouvrir.php" "$F" courriel "$A" 2>&1 | tee "$B/courriel"
  grep -q '^OK ' "$B/courriel" || { echo "PROBLEME : le forum ne sait pas envoyer d'e-mails. Rien n'a été changé, le forum reste fermé. Copie-colle ce résultat à Claude."; exit 1; }
  echo "== 3/4 Protections et ouverture (1 minute environ)"
  if [ ! -d "$F/vendor/ianm/twofactor" ]; then
    cp -a "$F/composer.json" "$F/composer.lock" "$B/" && cp -a "$F/vendor" "$B/vendor.copie" && mv "$B/vendor.copie" "$B/vendor" || { echo "PROBLEME : sauvegarde du plugin impossible, rien n'a été changé"; exit 1; }
    www env COMPOSER_HOME=/tmp/composer-www COMPOSER_NO_INTERACTION=1 composer require "ianm/twofactor:^2.1" --prefer-dist --no-progress > "$B/plugins" 2>&1 || { tail -8 "$B/plugins"; retour "téléchargement du plugin impossible"; }
  fi
  activer flarum-flags && activer ianm-twofactor && www php flarum migrate >> "$B/plugins" 2>&1 || { tail -8 "$B/plugins"; retour "activation du plugin impossible"; }
  echo "OK      signalement et double authentification en place"
  if ! grep -qxF "$LIGNE" "$F/extend.php"; then
    [ "$(grep -cE '^return \[' "$F/extend.php")" = 1 ] || retour "fichier extend.php inattendu"
    L="$LIGNE" awk '{print} /^return \[/ {print ENVIRON["L"]}' "$B/extend.php" > "$B/extend.nouveau" && cat "$B/extend.nouveau" > "$F/extend.php"
  fi
  php -l "$F/extend.php" > /dev/null || retour "réglages refusés"
else
  echo "== 2/4 Aucun e-mail à essayer"; echo "== 3/4 Fermeture"
fi
# Droits d'écriture mis de côté par l'ancienne fermeture (11 décembre)
ANCIEN="$SAUV/forum-avant-construction.json"
[ -f "$ANCIEN" ] && DROITS=$(mktemp) && install -m 600 -o "$QUI" "$ANCIEN" "$DROITS" && export DROITS
www php "$F/laurzya/ouvrir.php" "$F" "$MODE" > "$B/journal" 2>&1; R=$?
[ -z "${DROITS:-}" ] || mv "$DROITS" "$B/droits-anciens.json"
cat "$B/journal"; [ $R = 0 ] && ! grep -q PROBLEME "$B/journal" || retour "$MODE impossible"
www php flarum cache:clear > /dev/null 2>&1 || retour "cache impossible à vider"
recharger

echo "== 4/4 Contrôle"
sleep 1; marche || retour "le forum ne répond plus bien"
[ "$MODE" = ouvrir ] && V=true || V=false
lire /api | grep -q "\"allowSignUp\":$V" || retour "les inscriptions ne sont pas dans le bon état"
if [ "$MODE" = ouvrir ]; then
  [ ! -f "$ANCIEN" ] || mv "$ANCIEN" "$ANCIEN.rouvert-$(date +%Y%m%d)"
  echo "OK      inscriptions ouvertes"; echo "VERIFICATION OK"
  echo "Pour refermer vite : sudo bash $(basename "$0") fermer"
else echo "OK      inscriptions et messages fermés, le forum reste lisible"; echo "VERIFICATION OK"; fi
