#!/usr/bin/python3 -I
# Remarques d'un relecteur : un seul texte OpenBSD (Archive y existe), fichiers non signés annoncés clairement, éditions de Windows précises (FR / EN / ES).
# Usage : gen-remarques.py <dossier du site 20261231-f> <nouvelle étiquette>
import sys, glob, re, json
W, V = sys.argv[1], sys.argv[2]
def lire(p): return open(p, encoding="utf-8").read()
def ecrire(p, s): open(p, "w", encoding="utf-8").write(s)
def change(s, a, b, n=1):
    if s.count(a) != n: sys.exit(f"{s.count(a)} fois au lieu de {n} : {a[:90]}")
    return s.replace(a, b)
win_note = ("Windows : Windows 11 (64 bits).", "Windows: Windows 11 (64-bit).", "Windows: Windows 11 (64 bits).")
T = {
 "app.winnote": win_note, "mail.soon": win_note,
 "sig.t": ("À savoir : fichiers non signés", "Please note: unsigned files", "Importante: archivos sin firmar"),
 "sig.1": ("Pour le moment, les fichiers à télécharger de cette page ne portent pas de signature reconnue par votre système. Il ne peut donc pas vérifier tout seul qu'ils viennent bien de Laurzya : c'est pour cela que Windows et macOS affichent un avertissement, et qu'OpenBSD demande une option spéciale.",
           "For now, the files on this page do not carry a signature your system recognizes. It therefore cannot check by itself that they really come from Laurzya: this is why Windows and macOS show a warning, and why OpenBSD needs a special option.",
           "Por ahora, los archivos para descargar de esta página no llevan una firma reconocida por su sistema. Por eso no puede comprobar por sí solo que vienen realmente de Laurzya: Windows y macOS muestran una advertencia y OpenBSD exige una opción especial."),
 "sig.2": ("Téléchargez-les uniquement depuis laurzya.com. Passer outre l'avertissement reste votre choix : si vous avez un doute, n'installez pas le fichier et écrivez à contact@laurzya.com.",
           "Download them only from laurzya.com. Going past the warning is your choice: if in doubt, do not install the file and write to contact@laurzya.com.",
           "Descárguelos únicamente desde laurzya.com. Ignorar la advertencia es decisión suya: si tiene dudas, no instale el archivo y escriba a contact@laurzya.com."),
 "mac.2": ("Application non signée auprès d'Apple : macOS la bloque à la première ouverture. Si vous acceptez de l'installer quand même, ouvrez l'application, fermez le message, allez dans Réglages Système > Confidentialité et sécurité, descendez jusqu'à « Sécurité », puis cliquez sur « Ouvrir quand même ».",
           "App not signed with Apple: macOS blocks it the first time you open it. If you agree to install it anyway, open the app, close the message, go to System Settings > Privacy & Security, scroll down to “Security”, then click “Open Anyway”.",
           "Aplicación no firmada ante Apple: macOS la bloquea la primera vez que se abre. Si acepta instalarla de todos modos, abra la aplicación, cierre el mensaje, vaya a Ajustes del Sistema > Privacidad y seguridad, baje hasta «Seguridad» y haga clic en «Abrir igualmente»."),
 "win.t": ("Windows 11 (64 bits)", "Windows 11 (64-bit)", "Windows 11 (64 bits)"),
 "win.1": ("Système testé et pris en charge : Windows 11 (64 bits), dans une version que Microsoft met encore à jour.",
           "Tested and supported system: Windows 11 (64-bit), in a version Microsoft still updates.",
           "Sistema probado y compatible: Windows 11 (64 bits), en una versión que Microsoft siga actualizando."),
 "win.1b": ("Windows 10 : nos applications n'y ont pas été testées. Elles peuvent fonctionner sur les éditions encore mises à jour par Microsoft, Enterprise LTSC 2021 (jusqu'au 12 janvier 2027) et IoT Enterprise LTSC 2021 (jusqu'au 13 janvier 2032), mais sans garantie. Windows 10 Famille et Professionnel, dont le support normal a pris fin le 14 octobre 2025, et les Windows plus anciens ne sont pas pris en charge.",
            "Windows 10: our apps have not been tested on it. They may work on the editions Microsoft still updates, Enterprise LTSC 2021 (until January 12, 2027) and IoT Enterprise LTSC 2021 (until January 13, 2032), but with no guarantee. Windows 10 Home and Pro, whose normal support ended on October 14, 2025, and older versions of Windows are not supported.",
            "Windows 10: nuestras aplicaciones no se han probado en él. Pueden funcionar en las ediciones que Microsoft sigue actualizando, Enterprise LTSC 2021 (hasta el 12 de enero de 2027) e IoT Enterprise LTSC 2021 (hasta el 13 de enero de 2032), pero sin garantía. Windows 10 Home y Pro, cuyo soporte normal terminó el 14 de octubre de 2025, y las versiones anteriores de Windows no son compatibles."),
 "win.2": ("Installateurs non signés : au lancement, Windows SmartScreen peut afficher un avertissement. Si vous acceptez de continuer, cliquez sur « Informations complémentaires », puis sur « Exécuter quand même ».",
           "Unsigned installers: when you run one, Windows SmartScreen may show a warning. If you agree to continue, click “More info”, then “Run anyway”.",
           "Instaladores sin firmar: al ejecutarlos, Windows SmartScreen puede mostrar una advertencia. Si acepta continuar, haga clic en «Más información» y luego en «Ejecutar de todas formas»."),
 "obsd.sig": ("Paquets non signés : dans la commande ci-dessous, l'option « -D unsigned » autorise pkg_add à installer un paquet sans signature. Utilisez-la seulement pour un fichier que vous venez de télécharger sur laurzya.com.",
              "Unsigned packages: in the command below, the “-D unsigned” option allows pkg_add to install a package without a signature. Use it only for a file you have just downloaded from laurzya.com.",
              "Paquetes sin firmar: en el comando siguiente, la opción «-D unsigned» permite a pkg_add instalar un paquete sin firma. Úsela solo con un archivo que acabe de descargar de laurzya.com."),
}
j = lire(f"{W}/js/site.js")
val = lambda k: re.findall(r'"%s":("(?:[^"\\]|\\.)*")' % re.escape(k), j)
ancien = {k: [json.loads(x) for x in val(k)] for k in ("bsd.4", "bsd.4.o", "obsd.6", "obsd.6.o", "obsd.5", "v1.d")}
if any(len(v) != 3 for v in ancien.values()): sys.exit("textes introuvables")
for k in ("bsd.4", "obsd.6"):                       # la variante avec Archive devient le seul texte
    T[k] = tuple(ancien[k + ".o"])
    j, n = re.subn(r'"%s":"(?:[^"\\]|\\.)*",' % re.escape(k + ".o"), "", j)
    if n != 3: sys.exit("variante " + k)
T["obsd.5"] = tuple(x[x.index(". ") + 2:] for x in ancien["obsd.5"])   # première phrase remplacée par obsd.sig
T["v1.d"] = tuple(change(x, a, b) for x, a, b in zip(ancien["v1.d"], ("Windows 10 et 11", "Windows 10 and 11", "Windows 10 y 11"), ("Windows 11",) * 3))
for k, v in T.items():
    it = iter(v)
    if val(k): j, n = re.subn(r'"%s":"(?:[^"\\]|\\.)*"' % re.escape(k), lambda m: json.dumps(k) + ":" + json.dumps(next(it), ensure_ascii=False), j)
    else: j, n = re.subn(r'(?m)^((?:fr|en|es):\{)', lambda m: m[1] + json.dumps(k) + ":" + json.dumps(next(it), ensure_ascii=False) + ",", j)
    if n != 3: sys.exit(f"{k} : {n}")
j, n = re.subn(r'(?m)^ document\.querySelectorAll\("\[data-obsdsans\]"\).*\n', "", j)
if n != 1: sys.exit("bascule OpenBSD")
ecrire(f"{W}/js/site.js", j)
for f in glob.glob(f"{W}/*.html"):
    h = lire(f)
    if f.endswith("/telechargements.html"):
        h, n = re.subn(r'<p data-obsdsans="archive"[^>]*>[^<]*</p>', "", h)
        if n != 2: sys.exit("ancien texte OpenBSD")
        h, n = re.subn(r'<p data-obsdnote="archive" style="display:none" data-i18n="([a-z]+\.\d)\.o">', r'<p data-i18n="\1">', h)
        if n != 2: sys.exit("texte OpenBSD")
        h = change(h, '<section class="card help" id="mac">', '<section class="card help warn" id="signature"><h3 data-i18n="sig.t"></h3><p data-i18n="sig.1"></p><p data-i18n="sig.2"></p></section><section class="card help" id="mac">')
        h = change(h, '<p data-i18n="win.2">', '<p data-i18n="win.1b"></p><p data-i18n="win.2">')
        h = change(h, '<p data-i18n="bsd.4">', '<p data-i18n="obsd.sig"></p><p data-i18n="bsd.4">')
    for k, v in T.items():
        t = v[0].replace("&", "&amp;")
        h = re.sub(r'(data-i18n="%s"[^>]*>)[^<]*' % re.escape(k), lambda m: m[1] + t, h)
    ecrire(f, re.sub(r"\?v=[0-9a-z]+", "?v=" + V, h))
c = lire(f"{W}/css/site.css")
ecrire(f"{W}/css/site.css", c + ".warn{border:1px solid #e0a63a;border-left-width:6px}\n")
print("ok")
