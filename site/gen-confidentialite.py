#!/usr/bin/python3 -I
# Page Confidentialité : données techniques du site, de Cloudflare, de l'hébergement et du forum (FR / EN / ES). La partie Laurzya Mail n'est pas touchée.
# Usage : gen-confidentialite.py <dossier du site 20261231-i> <nouvelle étiquette>
import sys, glob, re, json
W, V = sys.argv[1], sys.argv[2]
def lire(p): return open(p, encoding="utf-8").read()
def ecrire(p, s): open(p, "w", encoding="utf-8").write(s)
T = {
 "priv.hs": ("Le site et l'hébergement", "The website and its hosting", "El sitio y su alojamiento"),
 "priv.ps1": ("Ce qui précède concerne surtout Laurzya Mail. Le site, lui, ne demande aucun compte et ne sert ni à la publicité ni au suivi. Quelques données techniques sont pourtant nécessaires pour l'afficher et le protéger.",
              "The text above is mainly about Laurzya Mail. The website itself requires no account and is used neither for advertising nor for tracking. A few technical data are nevertheless needed to display and protect it.",
              "Lo anterior se refiere sobre todo a Laurzya Mail. El sitio, por su parte, no exige ninguna cuenta y no sirve para publicidad ni para rastreo. Aun así, se necesitan algunos datos técnicos para mostrarlo y protegerlo."),
 "priv.ps2": ("Cloudflare protège le site et le forum. Il traite l'adresse IP de chaque visiteur et les pages demandées, et nous donne des chiffres de trafic. Il peut déposer un cookie de sécurité (cf_clearance, un an au maximum), qui sert à reconnaître les robots.",
              "Cloudflare protects the website and the forum. It processes each visitor's IP address and the pages requested, and gives us traffic figures. It may set a security cookie (cf_clearance, one year at most), used to recognize robots.",
              "Cloudflare protege el sitio y el foro. Trata la dirección IP de cada visitante y las páginas solicitadas, y nos da cifras de tráfico. Puede instalar una cookie de seguridad (cf_clearance, un año como máximo), que sirve para reconocer a los robots."),
 "priv.ps3": ("L'hébergement est assuré par OVHcloud, en France. Notre serveur ne tient pas de journal des visites. Il note seulement les erreurs techniques, parfois avec l'adresse IP concernée, et les efface au bout d'un mois environ.",
              "Hosting is provided by OVHcloud, in France. Our server keeps no log of visits. It only records technical errors, sometimes with the IP address concerned, and deletes them after about one month.",
              "El alojamiento corre a cargo de OVHcloud, en Francia. Nuestro servidor no lleva ningún registro de visitas. Solo anota los errores técnicos, a veces con la dirección IP correspondiente, y los borra al cabo de un mes aproximadamente."),
 "priv.pf": ("Le forum utilise un cookie de connexion. Si vous avez un compte, il garde votre pseudo, votre adresse e-mail et vos messages. Pour prévenir les abus, il garde aussi l'adresse IP de chaque message, aussi longtemps que le message, et celle de chaque connexion, jusqu'à ce que vous vous déconnectiez ou que la connexion expire : après une heure sans activité, ou cinq ans si vous avez choisi de rester connecté. Seuls les modérateurs peuvent voir ces adresses. Les sauvegardes sont effacées au bout de deux mois environ.",
             "The forum uses a sign-in cookie. If you have an account, it keeps your username, your email address and your messages. To prevent abuse, it also keeps the IP address of each message, for as long as the message, and that of each sign-in, until you sign out or the sign-in expires: after one hour without activity, or five years if you chose to stay signed in. Only moderators can see these addresses. Backups are deleted after about two months.",
             "El foro usa una cookie de inicio de sesión. Si tiene una cuenta, guarda su seudónimo, su dirección de correo y sus mensajes. Para prevenir abusos, también guarda la dirección IP de cada mensaje, mientras exista el mensaje, y la de cada inicio de sesión, hasta que usted cierre la sesión o esta caduque: tras una hora sin actividad, o cinco años si eligió seguir conectado. Solo los moderadores pueden ver estas direcciones. Las copias de seguridad se borran al cabo de unos dos meses."),
 "priv.hd": ("Vos demandes", "Your requests", "Sus solicitudes"),
 "priv.pd": ("Si vous nous écrivez, votre adresse et votre message servent seulement à vous répondre. Pour consulter, corriger ou effacer vos données, écrivez à contact@laurzya.com. Vous pouvez aussi vous adresser à l'autorité de protection des données, en France la CNIL (cnil.fr).",
             "If you write to us, your address and your message are used only to reply to you. To view, correct or delete your data, write to contact@laurzya.com. You can also contact the data protection authority, in France the CNIL (cnil.fr).",
             "Si nos escribe, su dirección y su mensaje sirven solo para responderle. Para consultar, corregir o borrar sus datos, escriba a contact@laurzya.com. También puede dirigirse a la autoridad de protección de datos, en Francia la CNIL (cnil.fr)."),
}
j = lire(f"{W}/js/site.js")
def poser(k, v):
    global j
    it = iter(v)
    if f'"{k}":"' in j: j, n = re.subn(r'"%s":"(?:[^"\\]|\\.)*"' % re.escape(k), lambda m: json.dumps(k) + ":" + json.dumps(next(it), ensure_ascii=False), j)
    else: j, n = re.subn(r'(?m)^((?:fr|en|es):\{)', lambda m: m[1] + json.dumps(k) + ":" + json.dumps(next(it), ensure_ascii=False) + ",", j)
    if n != 3: sys.exit(f"{k} : {n}")
for k, v in T.items(): poser(k, v)
f = f"{W}/confidentialite.html"; h = lire(f)
k = re.search(r'data-i18n="([\w.]+)"[^>]*>Dernière mise à jour : 8 décembre 2026<', h)[1]
D = ("Dernière mise à jour : 31 décembre 2026", "Last updated: 31 December 2026", "Última actualización: 31 de diciembre de 2026")
print([re.findall(r'"%s":"([^"]*)"' % re.escape(k), j)]); poser(k, D); h = h.replace("Dernière mise à jour : 8 décembre 2026", D[0])
P = lambda k: f'<p data-i18n="{k}">{T[k][0]}</p>'
H = lambda k: f'<h2 data-i18n="{k}">{T[k][0]}</h2>'
h, n = re.subn(r'(<h2 data-i18n="priv\.hf">[^<]*</h2>)<p data-i18n="priv\.pf">[^<]*</p>', lambda m: H("priv.hs") + P("priv.ps1") + P("priv.ps2") + P("priv.ps3") + m[1] + P("priv.pf") + H("priv.hd") + P("priv.pd"), h)
if n != 1: sys.exit("section forum")
ecrire(f, h); ecrire(f"{W}/js/site.js", j)
for f in glob.glob(f"{W}/*.html"): ecrire(f, re.sub(r"\?v=[0-9a-z]+", "?v=" + V, lire(f)))
print("ok")
