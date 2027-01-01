#!/bin/bash
# Sur le SERVEUR : le forum affiche, à côté de chaque message, le système utilisé (Linux, Windows 11, macOS, iOS...).
#  - détection automatique ; les membres ne peuvent pas la couper
#  - seul le nom du système est gardé : ni navigateur, ni modèle d'appareil, ni adresse IP, ni pays
#  - rien n'est gardé ni affiché pour l'administrateur
# Au moindre échec, tout est remis comme avant. Peut être relancé sans risque.
# Lancer avec : sudo bash laurzya-forum-systeme.sh        Pour l'enlever : sudo bash laurzya-forum-systeme.sh retour
set -uo pipefail
export LC_ALL=C.UTF-8
F=${FORUM:-/var/www/flarum}; SAUV=${SAUV:-/var/backups/laurzya-site}; U=${URL:-https://forum.laurzya.com}
[ "$(id -u)" = 0 ] && [ -f "$F/config.php" ] && [ -f "$F/extend.php" ] || { echo "PROBLEME : à lancer sur le serveur, avec sudo"; exit 1; }
QUI=$(stat -c %U "$F/storage"); GRP=$(stat -c %G "$F/storage"); D=$(date +%Y%m%d-%H%M%S); B="$SAUV/forum-avant-systeme-$D"
BASE=$(php -r '$c = require $argv[1]; echo $c["database"]["database"];' "$F/config.php")
LIGNE="    ...require __DIR__.'/laurzya/systeme.php',"
www() { ( cd "$F" && runuser -u "$QUI" -- env HOME=/tmp COMPOSER_HOME=/tmp/composer-www COMPOSER_NO_INTERACTION=1 "$@" ); }
H=$(sed 's#^https\?://##; s#[:/].*##' <<< "$U")
marche() { local p c; for p in / /all /api; do c=$(curl -s -m 40 -o /dev/null -w '%{http_code}' --resolve "$H:443:127.0.0.1" "$U$p"); [ "$c" = 200 ] || { echo "        $p répond $c"; return 1; }; done; }
recharger() { local s; s=$(systemctl list-units --plain --no-legend 'php*-fpm.service' 2>/dev/null | awk 'NR==1{print $1}'); [ -z "$s" ] || systemctl reload "$s"; }

actif() { mariadb "$BASE" -N -e "select \`value\` from \`$(php -r '$c = require $argv[1]; echo $c["database"]["prefix"] ?? "";' "$F/config.php")settings\` where \`key\`='extensions_enabled'" | grep -q datlechin-posted-on; }

if [ "${1:-}" = retour ]; then
  SANS=$(grep -vxF "$LIGNE" "$F/extend.php") && printf '%s\n' "$SANS" > "$F/extend.php"
  www php flarum extension:disable datlechin-posted-on; www php flarum cache:clear > /dev/null; recharger
  marche && echo "AFFICHAGE DU SYSTEME RETIRE" || echo "PROBLEME : préviens Claude"; exit
fi

echo "== 1/4 Sauvegarde"
marche || { echo "PROBLEME : le forum ne répond déjà pas bien, rien n'a été changé"; exit 1; }
mkdir -p "$SAUV" && mkdir -m 700 "$B" && mariadb-dump --single-transaction "$BASE" > "$B/base.sql" && cp -a "$F/composer.json" "$F/composer.lock" "$F/extend.php" "$F/vendor" "$B/" || { echo "PROBLEME : sauvegarde impossible, rien n'a été changé"; exit 1; }
echo "OK      $B"
trap '' INT HUP TERM
retour() {
  echo "PROBLEME : $1. Je remets le forum d'avant."
  mv "$F/vendor" "$B/vendor-rate" && mv "$B/vendor" "$F/vendor" && cp -a "$B/composer.json" "$B/composer.lock" "$B/extend.php" "$F/" && mariadb "$BASE" < "$B/base.sql"
  www php flarum cache:clear > /dev/null 2>&1; recharger
  marche && echo "OK      le forum remarche comme avant" || echo "PROBLEME : préviens Claude, sauvegarde dans $B"; exit 1
}

echo "== 2/4 Plugin"
www composer require "datlechin/flarum-posted-on:^2.0" --prefer-dist --no-progress > "$B/journal" 2>&1 || { tail -8 "$B/journal"; retour "téléchargement impossible"; }
echo "OK      plugin téléchargé"

echo "== 3/4 Réglages"
mkdir -p "$F/laurzya/locale"
cat > "$F/laurzya/Systeme.php" <<'PHP'
<?php
namespace Laurzya;

use Datlechin\PostedOn\Platform;
use Datlechin\PostedOn\PlatformResolver;
use Flarum\Http\RequestUtil;
use Psr\Http\Message\ServerRequestInterface;

/** Ne garde que le nom du système, avec la version pour Windows seulement. Rien pour l'administrateur. */
class Systeme extends PlatformResolver
{
    public function resolve(ServerRequestInterface $request): ?Platform
    {
        if (RequestUtil::getActor($request)->isAdmin()) return null;
        $p = parent::resolve($request);
        if (!$p || $p->osName === null) return null;
        $nom = $p->osName === 'GNU/Linux' ? 'Linux' : $p->osName;
        return new Platform(osName: $nom, osVersion: $nom === 'Windows' ? $p->osVersion : null);
    }
}
PHP
cat > "$F/laurzya/SystemeProvider.php" <<'PHP'
<?php
namespace Laurzya;

class SystemeProvider extends \Flarum\Foundation\AbstractServiceProvider
{
    public function register(): void
    {
        $this->container->bind(\Datlechin\PostedOn\PlatformResolver::class, function () {
            require_once __DIR__.'/Systeme.php';
            return new Systeme();
        });
    }
}
PHP
cat > "$F/laurzya/systeme.php" <<'PHP'
<?php
// Réglages de Laurzya pour l'extension « Posted On » (système affiché à côté des messages)
use Flarum\Api\Resource\UserResource;
use Flarum\Extend;

require_once __DIR__.'/SystemeProvider.php';

return [
    (new Extend\Conditional)->whenExtensionEnabled('datlechin-posted-on', fn () => [
        (new Extend\ServiceProvider)->register(\Laurzya\SystemeProvider::class),
        // Les membres ne peuvent pas couper l'affichage
        (new Extend\ApiResource(UserResource::class))->field('disclosePostedOn', fn ($champ) => $champ->writable(fn () => false)),
        (new Extend\Frontend('forum'))->js(__DIR__.'/systeme.js'),
        new Extend\Locales(__DIR__.'/locale'),
    ]),
];
PHP
cat > "$F/laurzya/systeme.js" <<'JS'
// Retire de la page Paramètres le bouton qui cacherait le système
app.initializers.add('laurzya-systeme', function () {
  flarum.reg.onLoad('core', 'forum/components/SettingsPage', function (Page) {
    var avant = Page.prototype.settingsItems;
    Page.prototype.settingsItems = function () {
      this.privacyItems = function () {
        var items = Object.getPrototypeOf(this).privacyItems.call(this);
        if (items.has('disclosePostedOn')) items.remove('disclosePostedOn');
        return items;
      };
      return avant.apply(this, arguments);
    };
  });
});
module.exports = {};
JS
loc() { printf 'datlechin-posted-on:\n  forum:\n    post:\n      posted_on_text: "%s {posted_on}"\n      tooltip:\n        os: "%s"\n' "$2" "$3" > "$F/laurzya/locale/$1.yml"; }
loc fr "Envoyé depuis" "Système"; loc es "Enviado desde" "Sistema"
chown -R "$QUI:$GRP" "$F/laurzya"; chmod -R u=rwX,g=rX,o=rX "$F/laurzya"
if ! grep -qxF "$LIGNE" "$F/extend.php"; then
  [ "$(grep -cE '^return \[' "$F/extend.php")" = 1 ] || retour "fichier extend.php inattendu"
  L="$LIGNE" awk '{print} /^return \[/ {print ENVIRON["L"]}' "$B/extend.php" > "$B/extend.nouveau" && cat "$B/extend.nouveau" > "$F/extend.php"
fi
php -l "$F/extend.php" > /dev/null || retour "réglages refusés"
{ actif || www php flarum extension:enable datlechin-posted-on >> "$B/journal" 2>&1; } && www php flarum migrate >> "$B/journal" 2>&1 && www php flarum cache:clear >> "$B/journal" 2>&1 || { tail -8 "$B/journal"; retour "activation impossible"; }
actif || retour "le plugin n'est pas activé"
recharger
echo "OK      plugin activé, réglages de Laurzya en place"

echo "== 4/4 Contrôle"
sleep 1; marche || retour "le forum ne répond plus bien"
echo "OK      le forum répond"
echo "VERIFICATION OK"
