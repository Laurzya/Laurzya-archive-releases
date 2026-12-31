#!/usr/bin/python3 -I
# Une description par page pour les moteurs de recherche, sans « gratuites » ni « Linux » seul (FR / EN / ES).
# Usage : gen-descriptions.py <dossier du site 20261231-h> <nouvelle étiquette>
import sys, glob, re, json, html
W, V = sys.argv[1], sys.argv[2]
def lire(p): return open(p, encoding="utf-8").read()
def ecrire(p, s): open(p, "w", encoding="utf-8").write(s)
T = {
 "title.home": ("Laurzya — applications pour Linux, Mac, Windows et BSD", "Laurzya — apps for Linux, Mac, Windows and BSD", "Laurzya — aplicaciones para Linux, Mac, Windows y BSD"),
 "hero.title": ("Des applications simples et soignées", "Simple, polished apps", "Aplicaciones sencillas y cuidadas"),
 "desc.home": ("Laurzya : des applications simples et soignées pour Linux, Mac, Windows, FreeBSD et OpenBSD, et le système Laurzya Linux. En français, anglais et espagnol.",
               "Laurzya: simple, polished apps for Linux, Mac, Windows, FreeBSD and OpenBSD, plus the Laurzya Linux system. In English, French and Spanish.",
               "Laurzya: aplicaciones sencillas y cuidadas para Linux, Mac, Windows, FreeBSD y OpenBSD, y el sistema Laurzya Linux. En español, inglés y francés."),
 "desc.dl": ("Téléchargez les applications Laurzya pour Debian, Fedora, Mac, Windows 11, FreeBSD et OpenBSD, avec l'aide à l'installation et les empreintes SHA-256.",
             "Download the Laurzya apps for Debian, Fedora, Mac, Windows 11, FreeBSD and OpenBSD, with installation help and SHA-256 checksums.",
             "Descargue las aplicaciones Laurzya para Debian, Fedora, Mac, Windows 11, FreeBSD y OpenBSD, con ayuda de instalación y huellas SHA-256."),
 "desc.mail": ("Laurzya Mail : lisez, classez et envoyez vos mails Gmail depuis votre ordinateur, sous Linux, Mac, Windows, FreeBSD et OpenBSD. Accès sur demande.",
               "Laurzya Mail: read, sort and send your Gmail messages from your computer, on Linux, Mac, Windows, FreeBSD and OpenBSD. Access on request.",
               "Laurzya Mail: lea, clasifique y envíe sus correos de Gmail desde su ordenador, en Linux, Mac, Windows, FreeBSD y OpenBSD. Acceso bajo petición."),
 "desc.remote": ("Laurzya Remote : connectez-vous à vos autres ordinateurs en un clic (bureau à distance RDP), depuis Linux, Mac, Windows, FreeBSD ou OpenBSD.",
                 "Laurzya Remote: connect to your other computers in one click (RDP remote desktop), from Linux, Mac, Windows, FreeBSD or OpenBSD.",
                 "Laurzya Remote: conéctese a sus otros ordenadores con un clic (escritorio remoto RDP), desde Linux, Mac, Windows, FreeBSD u OpenBSD."),
 "desc.capture": ("Laurzya Capture : captures d'écran et éditeur pour annoter et surligner, sous Linux, Mac, Windows, FreeBSD et OpenBSD.",
                  "Laurzya Capture: screenshots and an editor to annotate and highlight, on Linux, Mac, Windows, FreeBSD and OpenBSD.",
                  "Laurzya Capture: capturas de pantalla y editor para anotar y resaltar, en Linux, Mac, Windows, FreeBSD y OpenBSD."),
 "desc.archive": ("Laurzya Archive : ouvrez, créez et protégez vos archives RAR, ZIP, 7z et tar.gz hors ligne, sous Linux, Mac, Windows, FreeBSD et OpenBSD.",
                  "Laurzya Archive: open, create and protect RAR, ZIP, 7z and tar.gz archives offline, on Linux, Mac, Windows, FreeBSD and OpenBSD.",
                  "Laurzya Archive: abra, cree y proteja archivos RAR, ZIP, 7z y tar.gz sin conexión, en Linux, Mac, Windows, FreeBSD y OpenBSD."),
 "desc.studio": ("Laurzya Studio : montez vos vidéos, changez leur format et retouchez vos photos sans connexion, sous Linux, Mac, Windows, FreeBSD et OpenBSD.",
                 "Laurzya Studio: edit your videos, convert their format and touch up your photos offline, on Linux, Mac, Windows, FreeBSD and OpenBSD.",
                 "Laurzya Studio: monte sus vídeos, cambie su formato y retoque sus fotos sin conexión, en Linux, Mac, Windows, FreeBSD y OpenBSD."),
 "desc.mobile": ("Laurzya Mobile : récupérez les photos et fichiers de votre iPhone ou Android et sauvegardez votre iPhone, sous Linux, Mac, FreeBSD et OpenBSD.",
                 "Laurzya Mobile: get the photos and files from your iPhone or Android and back up your iPhone, on Linux, Mac, FreeBSD and OpenBSD.",
                 "Laurzya Mobile: recupere las fotos y los archivos de su iPhone o Android y haga copia de su iPhone, en Linux, Mac, FreeBSD y OpenBSD."),
 "desc.boot": ("Laurzya Boot : créez une clé USB qui démarre plusieurs systèmes, depuis Linux, Mac, Windows, FreeBSD ou OpenBSD.",
               "Laurzya Boot: create a USB drive that boots several systems, from Linux, Mac, Windows, FreeBSD or OpenBSD.",
               "Laurzya Boot: cree una memoria USB que arranca varios sistemas, desde Linux, Mac, Windows, FreeBSD u OpenBSD."),
 "desc.scan": ("Laurzya Security : rootkits, virus et audit de sécurité de votre ordinateur Linux, FreeBSD ou OpenBSD, avec des résultats expliqués simplement.",
               "Laurzya Security: rootkits, viruses and security audit for your Linux, FreeBSD or OpenBSD computer, with results explained simply.",
               "Laurzya Security: rootkits, virus y auditoría de seguridad de su ordenador Linux, FreeBSD u OpenBSD, con resultados explicados con sencillez."),
 "desc.drive": ("Laurzya Drive : OneDrive, Proton Drive, Nextcloud et GitHub comme de simples dossiers, sous Linux, Mac, FreeBSD et OpenBSD.",
                "Laurzya Drive: OneDrive, Proton Drive, Nextcloud and GitHub as simple folders, on Linux, Mac, FreeBSD and OpenBSD.",
                "Laurzya Drive: OneDrive, Proton Drive, Nextcloud y GitHub como simples carpetas, en Linux, Mac, FreeBSD y OpenBSD."),
 "desc.pdf": ("Laurzya PDF : une application complète pour lire, annoter, signer et préparer vos documents PDF. Application payante, en construction.",
              "Laurzya PDF: a complete app to read, annotate, sign and prepare your PDF documents. Paid app, under construction.",
              "Laurzya PDF: una aplicación completa para leer, anotar, firmar y preparar sus documentos PDF. Aplicación de pago, en construcción."),
 "desc.linux": ("Laurzya Linux 1.0 Ananas : système basé sur Debian 13 Stable, avec le bureau Cinnamon et les applications Laurzya déjà installées. ISO à télécharger.",
                "Laurzya Linux 1.0 Ananas: a system based on Debian 13 Stable, with the Cinnamon desktop and the Laurzya apps already installed. ISO to download.",
                "Laurzya Linux 1.0 Ananas: sistema basado en Debian 13 Stable, con el escritorio Cinnamon y las aplicaciones Laurzya ya instaladas. ISO para descargar."),
 "desc.priv": ("Politique de confidentialité de Laurzya : ce que font Laurzya Mail, les applications, le site et le forum avec vos données.",
               "Laurzya privacy policy: what Laurzya Mail, the apps, the website and the forum do with your data.",
               "Política de privacidad de Laurzya: qué hacen Laurzya Mail, las aplicaciones, el sitio y el foro con sus datos."),
}
for k, v in T.items():
    if k.startswith("desc.") and max(map(len, v)) > 160: sys.exit(f"{k} trop long : {[len(x) for x in v]}")
j = lire(f"{W}/js/site.js")
j, n = re.subn(r'"meta\.desc":"(?:[^"\\]|\\.)*",', "", j)
if n != 3: sys.exit(f"meta.desc : {n}")
for k, v in T.items():
    it = iter(v)
    if f'"{k}":"' in j: j, n = re.subn(r'"%s":"(?:[^"\\]|\\.)*"' % re.escape(k), lambda m: json.dumps(k) + ":" + json.dumps(next(it), ensure_ascii=False), j)
    else: j, n = re.subn(r'(?m)^((?:fr|en|es):\{)', lambda m: m[1] + json.dumps(k) + ":" + json.dumps(next(it), ensure_ascii=False) + ",", j)
    if n != 3: sys.exit(f"{k} : {n}")
a = 'if(m)m.content=d["meta.desc"];'
if j.count(a) != 1: sys.exit("description")
j = j.replace(a, 'var x=d["desc."+document.body.getAttribute("data-title").slice(6)];if(m&&x)m.content=x;')
ecrire(f"{W}/js/site.js", j)
for f in glob.glob(f"{W}/*.html"):
    h = lire(f); p = re.search(r'data-title="title\.([a-z]+)"', h)[1]
    h, n = re.subn(r'(<meta name="description" content=")[^"]*', lambda m: m[1] + html.escape(T["desc." + p][0]), h)
    if n != 1: sys.exit(f)
    if p == "home":
        h = re.sub(r"<title>[^<]*", "<title>" + T["title.home"][0], h)
        h, n = re.subn(r'(data-i18n="hero\.title">)[^<]*', lambda m: m[1] + T["hero.title"][0], h)
        if n != 1: sys.exit("titre")
    ecrire(f, re.sub(r"\?v=[0-9a-z]+", "?v=" + V, h))
print("ok")
