#!/usr/bin/python3 -I
# Versions Mac, Laurzya Studio et Laurzya Mobile sur laurzya.com.
# Usage : gen-mac-20261228.py <dossier du site 20261228-boot> <dossier des images : studio.png mobile.png icon-studio.png icon-mobile.png>
# Les boutons Mac sont dans toutes les pages prévues (Mail, Capture, Archive, Studio, Mobile) mais restent cachés tant que
# versions.json ne contient pas de version « dmg » : c'est la liste MAC de laurzya-fichiers-maj.sh qui les active.
import re, sys, json, glob, os
W, I = sys.argv[1:3]
V_OLD, V = "20261228-1500", "20261228-mac"
def rd(p): return open(f"{W}/{p}", encoding="utf-8").read()
def wr(p, s): open(f"{W}/{p}", "w", encoding="utf-8").write(s)
def un(s, a, b):
    if s.count(a) != 1: sys.exit(f"{s.count(a)} fois : {a[:80]}")
    return s.replace(a, b)

SET = {
 "foot.free": ("Applications pour Linux (Debian, Fedora), FreeBSD, Mac et Windows", "Apps for Linux (Debian, Fedora), FreeBSD, Mac and Windows", "Aplicaciones para Linux (Debian, Fedora), FreeBSD, Mac y Windows"),
 "v1.t": ("Debian, Fedora, FreeBSD, Mac et Windows", "Debian, Fedora, FreeBSD, Mac and Windows", "Debian, Fedora, FreeBSD, Mac y Windows"),
 "v1.d": ("Chaque application existe en .deb (Debian, Ubuntu, Mint). Selon l'application, elle existe aussi en .rpm (Fedora), en .dmg (Mac), en .exe (Windows 10 et 11) et en .pkg (FreeBSD).",
          "Every app comes as a .deb (Debian, Ubuntu, Mint). Depending on the app, there is also an .rpm (Fedora), a .dmg (Mac), an .exe (Windows 10 and 11) and a .pkg (FreeBSD).",
          "Cada aplicación existe en .deb (Debian, Ubuntu, Mint). Según la aplicación, también existe en .rpm (Fedora), .dmg (Mac), .exe (Windows 10 y 11) y .pkg (FreeBSD)."),
 "dl.lead": ("Choisissez votre application, puis le fichier de votre système : .deb pour Debian, Ubuntu et Mint, .rpm pour Fedora, .dmg pour Mac, .exe pour Windows, .pkg pour FreeBSD.",
             "Pick an app, then the file for your system: .deb for Debian, Ubuntu and Mint, .rpm for Fedora, .dmg for Mac, .exe for Windows, .pkg for FreeBSD.",
             "Elige una aplicación y luego el archivo de tu sistema: .deb para Debian, Ubuntu y Mint, .rpm para Fedora, .dmg para Mac, .exe para Windows, .pkg para FreeBSD."),
 "hero.lead": ("Messagerie, bureau à distance, captures d'écran, archives, photos et vidéos, téléphone, drives en ligne, clés USB multi-systèmes et analyse de sécurité : la gamme Laurzya fonctionne sur Debian et Fedora, et en partie sur Mac et Windows, en français, English et español.",
               "Email, remote desktop, screenshots, archives, photos and videos, phone, online drives, multi-boot USB sticks and security scanning: the Laurzya range runs on Debian and Fedora, and partly on Mac and Windows, in English, français and español.",
               "Correo, escritorio remoto, capturas de pantalla, archivos comprimidos, fotos y vídeos, teléfono, drives en línea, memorias USB multisistema y análisis de seguridad: la gama Laurzya funciona en Debian y Fedora, y en parte en Mac y Windows, en español, English y français."),
 "mail.soon": ("Windows : Windows 10 LTS et Windows 11 (64 bits).", "Windows: Windows 10 LTS and Windows 11 (64-bit).", "Windows: Windows 10 LTS y Windows 11 (64 bits)."),
}
NEW = {
 "app.macnote": ("Mac : macOS 12 ou plus récent, Intel et Apple Silicon.", "Mac: macOS 12 or later, Intel and Apple Silicon.", "Mac: macOS 12 o posterior, Intel y Apple Silicon."),
 "app.machelp": ("Première ouverture sur Mac", "First launch on a Mac", "Primera apertura en Mac"),
 "mac.t": ("Mac (macOS 12 ou plus récent)", "Mac (macOS 12 or later)", "Mac (macOS 12 o posterior)"),
 "mac.1": ("Le même fichier .dmg convient aux Mac Intel et Apple Silicon (M1, M2…). Ouvrez-le, puis glissez l'application dans le dossier Applications.",
           "The same .dmg file works on Intel and Apple Silicon Macs (M1, M2…). Open it, then drag the app into the Applications folder.",
           "El mismo archivo .dmg sirve para los Mac Intel y Apple Silicon (M1, M2…). Ábrelo y arrastra la aplicación a la carpeta Aplicaciones."),
 "mac.2": ("Première ouverture : nos applications ne sont pas encore signées auprès d'Apple, donc macOS les bloque une fois. Ouvrez l'application, fermez le message, allez dans Réglages Système > Confidentialité et sécurité, descendez jusqu'à « Sécurité », puis cliquez sur « Ouvrir quand même ».",
           "First launch: our apps are not signed with Apple yet, so macOS blocks them once. Open the app, close the message, go to System Settings > Privacy & Security, scroll down to “Security”, then click “Open Anyway”.",
           "Primera apertura: nuestras aplicaciones todavía no están firmadas ante Apple, por eso macOS las bloquea una vez. Abre la aplicación, cierra el mensaje, ve a Ajustes del Sistema > Privacidad y seguridad, baja hasta «Seguridad» y haz clic en «Abrir igualmente»."),
 "mac.3": ("Ensuite, l'application s'ouvre normalement et vous prévient des mises à jour.", "After that, the app opens normally and tells you about updates.", "Después, la aplicación se abre normalmente y te avisa de las actualizaciones."),
 "capture.mac": ("Sur Mac : à la première capture, autorise Laurzya Capture dans Réglages Système > Confidentialité et sécurité > Enregistrement de l'écran, puis rouvre l'application. La vidéo n'existe pas encore sur Mac.",
                 "On a Mac: at the first capture, allow Laurzya Capture in System Settings > Privacy & Security > Screen Recording, then reopen the app. Video is not available on Mac yet.",
                 "En Mac: en la primera captura, autoriza Laurzya Capture en Ajustes del Sistema > Privacidad y seguridad > Grabación de pantalla y vuelve a abrir la aplicación. El vídeo todavía no existe en Mac."),
 # Laurzya Studio
 "title.studio": ("Laurzya Studio — vidéos et photos", "Laurzya Studio — videos and photos", "Laurzya Studio — vídeos y fotos"),
 "app.studio": ("Montez vos vidéos, changez leur format et retouchez vos photos, sans connexion internet.", "Edit your videos, change their format and touch up your photos, without an internet connection.", "Monta tus vídeos, cambia su formato y retoca tus fotos, sin conexión a internet."),
 "studio.lead": ("Monte tes vidéos, change leur format et retouche tes photos, simplement. Tout se passe sur ton ordinateur, et tes originaux ne sont jamais modifiés.",
                 "Edit your videos, change their format and touch up your photos, simply. Everything happens on your computer, and your originals are never changed.",
                 "Monta tus vídeos, cambia su formato y retoca tus fotos, de forma sencilla. Todo ocurre en tu ordenador y tus originales nunca se modifican."),
 "studio.f1": ("Couper, assembler, ralentir ou accélérer tes vidéos, avec des transitions et un zoom.", "Cut, join, slow down or speed up your videos, with transitions and zoom.", "Corta, une, ralentiza o acelera tus vídeos, con transiciones y zoom."),
 "studio.f2": ("Ajouter des titres, de la musique, des bruitages ou ta voix enregistrée au micro.", "Add titles, music, sound effects or your voice recorded with the microphone.", "Añade títulos, música, efectos de sonido o tu voz grabada con el micrófono."),
 "studio.f3": ("Retoucher une photo : cadrer, régler la lumière, appliquer un filtre, écrire dessus, flouter.", "Touch up a photo: crop, adjust the light, apply a filter, write on it, blur.", "Retoca una foto: recorta, ajusta la luz, aplica un filtro, escribe encima, desenfoca."),
 "studio.f4": ("Convertir plusieurs vidéos à la fois : MP4, MOV, MKV, WebM, AVI, GIF, ou seulement le son en MP3.", "Convert several videos at once: MP4, MOV, MKV, WebM, AVI, GIF, or only the sound as MP3.", "Convierte varios vídeos a la vez: MP4, MOV, MKV, WebM, AVI, GIF, o solo el sonido en MP3."),
 "studio.f5": ("Lire les photos HEIC et les vidéos HDR de l'iPhone.", "Open iPhone HEIC photos and HDR videos.", "Abre las fotos HEIC y los vídeos HDR del iPhone."),
 # Laurzya Mobile
 "title.mobile": ("Laurzya Mobile — photos et fichiers de ton téléphone", "Laurzya Mobile — your phone's photos and files", "Laurzya Mobile — fotos y archivos de tu teléfono"),
 "app.mobile": ("Récupérez les photos et les fichiers de votre iPhone ou Android, et sauvegardez votre iPhone.", "Get the photos and files from your iPhone or Android phone, and back up your iPhone.", "Recupera las fotos y los archivos de tu iPhone o Android, y haz copias de tu iPhone."),
 "mobile.lead": ("Récupère les photos et les fichiers de ton iPhone ou de ton téléphone Android, et sauvegarde ton iPhone sur ton ordinateur.",
                 "Get the photos and files from your iPhone or Android phone, and back up your iPhone to your computer.",
                 "Recupera las fotos y los archivos de tu iPhone o de tu teléfono Android, y guarda una copia de tu iPhone en tu ordenador."),
 "mobile.f1": ("Importer tes photos et vidéos, toutes ou seulement les nouvelles, avec conversion HEIC en JPG si tu veux.", "Import your photos and videos, all of them or only the new ones, with HEIC to JPG conversion if you want.", "Importa tus fotos y vídeos, todos o solo los nuevos, con conversión de HEIC a JPG si quieres."),
 "mobile.f2": ("Copier les fichiers dans les deux sens entre l'ordinateur et les applis du téléphone (VLC, etc.).", "Copy files both ways between the computer and the phone's apps (VLC, etc.).", "Copia archivos en ambos sentidos entre el ordenador y las aplicaciones del teléfono (VLC, etc.)."),
 "mobile.f3": ("iPhone : sauvegarde complète, avec mot de passe si tu veux, restauration et mise à jour d'iOS en gardant tes données (mise à jour d'iOS : Linux Debian seulement).", "iPhone: full backup, with a password if you want, restore, and iOS update that keeps your data (iOS update: Debian Linux only).", "iPhone: copia completa, con contraseña si quieres, restauración y actualización de iOS conservando tus datos (actualización de iOS: solo Linux Debian)."),
 "mobile.f4": ("Voir l'état de la batterie et la place libre.", "See the battery health and the free space.", "Consulta el estado de la batería y el espacio libre."),
 "mobile.f5": ("Avec un câble, ou sans fil pour les photos et les fichiers. Tout reste sur ton ordinateur.", "With a cable, or wirelessly for photos and files. Everything stays on your computer.", "Con cable, o sin cable para las fotos y los archivos. Todo se queda en tu ordenador."),
 "mobile.new": ("Pas encore essayé sur de vrais appareils : la restauration d'un iPhone, la mise à jour d'iOS et les téléphones Android. Garde une autre copie de tes données importantes.",
                "Not yet tested on real devices: restoring an iPhone, updating iOS, and Android phones. Keep another copy of your important data.",
                "Aún no se ha probado en dispositivos reales: la restauración de un iPhone, la actualización de iOS y los teléfonos Android. Guarda otra copia de tus datos importantes."),
 "mobile.note": ("Laurzya Mobile est une application indépendante, sans lien avec Apple ni Google.", "Laurzya Mobile is an independent app, not affiliated with Apple or Google.", "Laurzya Mobile es una aplicación independiente, sin relación con Apple ni Google."),
 "app.f.langs": ("Thème clair ou sombre, interface en français, anglais et espagnol, mises à jour intégrées.", "Light or dark theme, interface in French, English and Spanish, built-in updates.", "Tema claro u oscuro, interfaz en francés, inglés y español, actualizaciones integradas."),
}
q = lambda t: json.dumps(t, ensure_ascii=False)
js = rd("js/site.js")
if '"mac.t"' in js: sys.exit("deja applique")
st = [m.start() for m in re.finditer(r"\n(fr|en|es):\{", js)] + [len(js)]
if len(st) != 4: sys.exit("dictionnaire inattendu")
parts = [js[:st[0]]] + [js[st[i]:st[i+1]] for i in range(3)]
for li in range(3):
    p = parts[1+li]
    for k, v in SET.items():
        p, n = re.subn(r'"%s":"(?:[^"\\]|\\.)*"' % re.escape(k), lambda m: f'"{k}":{q(v[li])}', p)
        if n != 1: sys.exit(f"clé {k} : {n}")
    for k in NEW:
        if f'"{k}":' in p: sys.exit(f"clé déjà là : {k}")
    h = re.match(r"\n(fr|en|es):\{", p).group(0)
    parts[1+li] = h + "".join(f"{q(k)}:{q(v[li])}," for k, v in NEW.items()) + p[len(h):]
js = "".join(parts)
js = un(js, ' document.querySelectorAll("[data-obsd]")', ' document.querySelectorAll("[data-mac]").forEach(function(a){if((j[a.getAttribute("data-mac")]||{}).dmg)a.style.display=""});\n document.querySelectorAll("[data-obsd]")')
js = un(js, '["exe","Windows"],', '["dmg","Mac"],["exe","Windows"],')
wr("js/site.js", js)

fr = {k: v[0] for k, v in {**SET, **NEW}.items()}
esc = lambda t: t.replace("&", "&amp;").replace("<", "&lt;")
sp = lambda k: f'<span data-i18n="{k}">{esc(fr[k])}</span>'
def mac(a, cls): return f'<a class="{cls} mac" data-mac="{a}" href="telechargements/laurzya-{a}_latest_universal.dmg" style="display:none">Mac · .dmg</a>'
def macnote(a): return f'<p class="dlnote" data-mac="{a}" style="display:none">{sp("app.macnote")} <a href="telechargements.html#mac" data-i18n="app.machelp">{fr["app.machelp"]}</a></p>'
def deb_rpm(a, cls): return f'<a class="{cls}" href="telechargements/laurzya-{a}_latest_amd64.deb">Debian · .deb</a><a class="{cls}" href="telechargements/laurzya-{a}-latest.x86_64.rpm">Fedora · .rpm</a>'
def rpm(a, cls): return f'<a class="{cls}" href="telechargements/laurzya-{a}-latest.x86_64.rpm">Fedora · .rpm</a>'

# Bouton Mac après Fedora sur les pages et les cartes existantes
for a in ("mail", "capture", "archive"):
    s = rd(f"{a}.html")
    s = un(s, rpm(a, "btn primary"), rpm(a, "btn primary") + mac(a, "btn primary"))
    extra = macnote(a) + (f'<p class="dlnote" data-mac="capture" style="display:none" data-i18n="capture.mac">{esc(fr["capture.mac"])}</p>' if a == "capture" else "")
    m = re.search(r'</div>(?=<p class="dlnote"><span data-i18n="(app\.winnote|mail\.soon)")', s)
    if not m: sys.exit(f"notes de {a}")
    wr(f"{a}.html", s[:m.end()] + extra + s[m.end():])

def carte(a, nom):
    return (f'<article class="card app" id="{a}"><img class="shot" src="img/shot-{a}.webp?v={V}" alt="{nom}" loading="lazy">\n'
     f'<div class="ah"><img src="img/icon-{a}.png?v={V}" alt="" width="48" height="48"><div><h3>{nom}</h3><p class="ver" data-app="{a}"><span data-i18n="dl.version">Version</span> <span class="v"></span></p></div></div>\n'
     f'<p data-i18n="app.{a}">{esc(fr["app."+a])}</p><p><a class="more" href="{a}.html" data-i18n="more">En savoir plus</a></p><div class="btns">{deb_rpm(a, "btn")}{mac(a, "btn")}</div></article>')
d = rd("telechargements.html")
for a in ("mail", "capture", "archive"): d = un(d, rpm(a, "btn"), rpm(a, "btn") + mac(a, "btn"))
d = un(d, '<article class="card app" id="boot">', carte("studio", "Laurzya Studio") + carte("mobile", "Laurzya Mobile") + '<article class="card app" id="boot">')
aide = '<section class="card help" id="mac"><h3 data-i18n="mac.t">' + fr["mac.t"] + "</h3>" + "".join(f'<p data-i18n="mac.{i}">{esc(fr[f"mac.{i}"])}</p>' for i in (1, 2, 3)) + "</section>"
d = un(d, '<section class="card help" id="windows">', aide + '<section class="card help" id="windows">')
wr("telechargements.html", d)

base = rd("remote.html")
def page(a, nom, n, notes):
    head, foot = base[:base.index("<main>")], base[base.index("</main>"):]
    head = re.sub(r"<title>.*?</title>", f"<title>{esc(fr['title.'+a])}</title>", head).replace('data-title="title.remote"', f'data-title="title.{a}"')
    li = "".join(f'<li data-i18n="{k}">{esc(fr[k])}</li>' for k in [f"{a}.f{i}" for i in range(1, n+1)] + ["app.f.langs"])
    c = "btn primary"
    wr(f"{a}.html", head + f'<main><section class="card apppage" id="{a}"><div class="apphead"><img src="img/icon-{a}.png?v={V}" alt="" width="72" height="72"><div><h1>{nom}</h1><p class="ver" data-app="{a}"><span data-i18n="dl.version">Version</span> <span class="v"></span></p></div></div>'
      f'<p class="lead" data-i18n="{a}.lead">{esc(fr[a+".lead"])}</p><img class="bigshot" src="img/shot-{a}.webp?v={V}" alt="{nom}"><h2 data-i18n="app.hf">Ce qu\'elle fait</h2><ul class="feat">{li}</ul>'
      f'<h2 data-i18n="app.hdl">Télécharger</h2><div class="btns">{deb_rpm(a, c)}{mac(a, c)}</div>{macnote(a)}'
      + "".join(f'<p class="dlnote" data-i18n="{k}">{esc(fr.get(k) or "Pas de version Windows.")}</p>' for k in notes + ["app.nowin"])
      + '<h2 data-i18n="mail.hc">Contact</h2><p data-i18n="mail.c">Une question ? Écris à contact@laurzya.com.</p><p><a class="btn" href="index.html#apps" data-i18n="app.alldl">Toutes les applications</a></p></section>' + foot)
page("studio", "Laurzya Studio", 5, [])
page("mobile", "Laurzya Mobile", 5, ["mobile.new", "mobile.note"])

s = rd("index.html")
mini = lambda a, n: f'<a class="mini" href="{a}.html"><img src="img/icon-{a}.png?v={V}" alt="" width="40" height="40"><span>{n}</span></a>'
s = un(s, '<a class="mini" href="boot.html">', mini("studio", "Laurzya Studio") + mini("mobile", "Laurzya Mobile") + '<a class="mini" href="boot.html">')
wr("index.html", s)

import subprocess
for f in sorted(glob.glob(f"{W}/*.html")):
    n = os.path.basename(f); s = rd(n)
    for k, v in SET.items(): s = re.sub(r'(data-i18n="%s">)[^<]*' % re.escape(k), lambda m: m.group(1) + esc(v[0]), s)
    wr(n, s.replace("?v=" + V_OLD, "?v=" + V))
sys.path.append("/usr/lib/python3/dist-packages")
from PIL import Image
for a in ("studio", "mobile"):
    im = Image.open(f"{I}/{a}.png").convert("RGB"); im.resize((1000, round(im.height * 1000 / im.width)), Image.LANCZOS).save(f"{W}/img/shot-{a}.webp", quality=86, method=6)
    Image.open(f"{I}/icon-{a}.png").convert("RGBA").resize((192, 192), Image.LANCZOS).save(f"{W}/img/icon-{a}.png", optimize=True)
print("OK")
