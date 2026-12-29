#!/usr/bin/python3 -I
# Laurzya Mail sur demande, priorité à Laurzya Linux (29/12/2026). Usage : gen-mail-sur-demande.py <dossier du site 20261229-c>
# Pour rouvrir le téléchargement : repartir de l'archive 20261229-c, et vider SUR_DEMANDE dans laurzya-controle.py et laurzya-site-mac.sh.
import sys, glob, re
W = sys.argv[1]; V_OLD, V = "v=20261229-c", "v=20261229-d"
def lire(p): return open(p, encoding="utf-8").read()
def ecrire(p, s): open(p, "w", encoding="utf-8").write(s)
def un(s, a, b, n=1):
    if s.count(a) != n: sys.exit(f"{s.count(a)} fois au lieu de {n} : {a[:70]}")
    return s.replace(a, b)
AVANT = {
 "fr": {"first.t": "Laurzya Mail, sur demande", "first.d": "Le client Gmail de la gamme est en accès limité. Priorité aux utilisateurs de Laurzya Linux.", "first.cta": "Demander l'accès", "first.pill": "Sur demande",
  "mail.limit": "Accès limité, sur demande : Laurzya Mail n'est pas en téléchargement libre tant que Google n'a pas terminé sa validation (100 places au maximum). Priorité aux utilisateurs de Laurzya Linux, en construction. Pour demander l'accès : contact@laurzya.com, en précisant le système utilisé (Laurzya Linux, Debian, Windows, Mac…). Une fois l'accès accordé, Google affiche encore un avertissement à la connexion (« Google n’a pas validé cette application ») : il suffit de cliquer sur « Paramètres avancés », puis sur « Accéder à Laurzya Mail »."},
 "en": {"first.t": "Laurzya Mail, on request", "first.d": "The Gmail client of the range has limited access. Laurzya Linux users have priority.", "first.cta": "Request access", "first.pill": "On request",
  "mail.limit": "Limited access, on request: Laurzya Mail is not freely downloadable until Google finishes its review (100 spots at most). Priority goes to users of Laurzya Linux, under construction. To request access: contact@laurzya.com, stating the system you use (Laurzya Linux, Debian, Windows, Mac…). Once access is granted, Google still shows a warning when you sign in (“Google hasn’t verified this app”): just click “Advanced”, then “Go to Laurzya Mail”."},
 "es": {"first.t": "Laurzya Mail, bajo petición", "first.d": "El cliente de Gmail de la gama tiene acceso limitado. Prioridad para los usuarios de Laurzya Linux.", "first.cta": "Solicitar acceso", "first.pill": "Bajo petición",
  "mail.limit": "Acceso limitado, bajo petición: Laurzya Mail no se puede descargar libremente hasta que Google termine su verificación (100 plazas como máximo). Prioridad para los usuarios de Laurzya Linux, en construcción. Para solicitar acceso: contact@laurzya.com, indicando el sistema utilizado (Laurzya Linux, Debian, Windows, Mac…). Una vez concedido el acceso, Google sigue mostrando un aviso al iniciar sesión («Google no ha verificado esta aplicación»): basta con hacer clic en «Configuración avanzada» y luego en «Ir a Laurzya Mail»."}}
js = lire(f"{W}/js/site.js")
for cle in AVANT["fr"]:
    i = iter(("fr", "en", "es"))
    js, n = re.subn(r'"%s":"[^"]*"' % re.escape(cle), lambda m: '"%s":"%s"' % (cle, AVANT[next(i)][cle]), js)
    if n != 3: sys.exit(f"{cle} : {n} fois")
for x in ("Laurzya Mail 0.19.0, Remote 3.5.0 ou Capture 2.5.1", "Laurzya Mail 0.19.0, Remote 3.5.0 or Capture 2.5.1", "Laurzya Mail 0.19.0, Remote 3.5.0 o Capture 2.5.1"):
    js = un(js, x, x.replace("Mail 0.19.0, ", ""))
ecrire(f"{W}/js/site.js", js)
F = AVANT["fr"]
# email_off : sinon Cloudflare masque l'adresse, et le bouton ne marche pas sans JavaScript
def bouton(c): return f'<!--email_off--><a class="{c}" data-demande="mail" href="mailto:contact@laurzya.com?subject=Laurzya%20Mail" data-i18n="first.cta">{F["first.cta"]}</a><!--/email_off-->'
NOTE = f'<!--email_off--><p class="mailnote" data-i18n="mail.limit">{F["mail.limit"]}</p><!--/email_off-->'
note = re.compile(r'<p class="mailnote" data-i18n="mail\.limit">.*?</p>', re.S)
boutons = re.compile(r'<div class="btns"><a class="btn[^"]*" href="telechargements/laurzya-mail_latest_amd64\.deb">.*?</div>', re.S)
def une(r, b, s):
    s, n = r.subn(lambda m: b, s)
    if n != 1: sys.exit(f"{n} fois : {r.pattern[:60]}")
    return s
s = une(note, "", lire(f"{W}/mail.html"))
ecrire(f"{W}/mail.html", une(boutons, f'{NOTE}<div class="btns">{bouton("btn primary")}</div>', s))
s = une(note, NOTE, lire(f"{W}/telechargements.html"))
s = un(s, "Laurzya Mail 0.19.0, Remote 3.5.0", "Laurzya Remote 3.5.0")
ecrire(f"{W}/telechargements.html", une(boutons, f'<div class="btns">{bouton("btn")}</div>', s))
s = lire(f"{W}/index.html")
s = une(re.compile(r'<a class="btn primary" href="telechargements\.html#mail" data-i18n="first\.cta">.*?</a>'), bouton("btn primary"), s)
for cle in ("first.t", "first.d", "first.pill"):
    s = une(re.compile(r'(?<=data-i18n="%s">)[^<]*' % re.escape(cle)), F[cle], s)
ecrire(f"{W}/index.html", s)
for f in glob.glob(f"{W}/*.html"): ecrire(f, lire(f).replace(V_OLD, V))
print("ok")
