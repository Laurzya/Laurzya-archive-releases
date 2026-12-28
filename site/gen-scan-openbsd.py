#!/usr/bin/python3 -I
# OpenBSD présenté comme FreeBSD (section à part, phrase du haut, bas de page), boutons OpenBSD de Scan et Drive
# (cachés tant que versions.json n'a pas de « tgz »), vouvoiement et ordre des commandes de la page Téléchargements.
# Usage : gen-scan-openbsd.py <dossier du site 20261228-mac>
import re, sys, json, glob
W = sys.argv[1]; V_OLD, V = "v=20261228-mac", "v=20261228-obsd3"
rd = lambda p: open(f"{W}/{p}", encoding="utf-8").read()
def wr(p, s): open(f"{W}/{p}", "w", encoding="utf-8").write(s)
def un(s, a, b):
    if s.count(a) != 1: sys.exit(f"{s.count(a)} fois : {a[:80]}")
    return s.replace(a, b)
SET = {
 "bsd.4": ("Laurzya Mail, Remote, Capture, Boot et Scan existent aussi pour OpenBSD 8.0 (64 bits), avec un bureau graphique comme MATE ou Xfce. Après le téléchargement, installez le paquet en root, sans renommer le fichier (exemple avec Laurzya Capture) :",
           "Laurzya Mail, Remote, Capture, Boot and Scan are also available for OpenBSD 8.0 (64-bit), with a graphical desktop such as MATE or Xfce. After downloading, install the package as root, without renaming the file (example with Laurzya Capture):",
           "Laurzya Mail, Remote, Capture, Boot y Scan también existen para OpenBSD 8.0 (64 bits), con un escritorio gráfico como MATE o Xfce. Tras la descarga, instala el paquete como root, sin cambiar el nombre del archivo (ejemplo con Laurzya Capture):"),
 "obsd.6": ("Différences sous OpenBSD : Laurzya Scan lance les contrôles fournis avec le système, car il n'y a pas de détecteur de rootkits dans les paquets ; Laurzya Capture fonctionne en session X11 seulement ; Laurzya Remote ne copie pas de fichiers avec le PC distant (le texte et les images, oui) ; Laurzya Boot ne se met pas encore à jour depuis l'application, il faut réinstaller le nouveau paquet. Laurzya Archive et Laurzya Drive n'existent pas encore pour OpenBSD.",
            "Differences on OpenBSD: Laurzya Scan runs the checks that come with the system, because there is no rootkit detector in the packages; Laurzya Capture works in an X11 session only; Laurzya Remote does not copy files to or from the remote PC (text and images work); Laurzya Boot cannot update itself from the app yet, so install the new package again. Laurzya Archive and Laurzya Drive are not available for OpenBSD yet.",
            "Diferencias en OpenBSD: Laurzya Scan ejecuta los controles incluidos en el sistema, porque no hay detector de rootkits en los paquetes; Laurzya Capture funciona solo en una sesión X11; Laurzya Remote no copia archivos con el PC remoto (texto e imágenes sí); Laurzya Boot todavía no se actualiza desde la aplicación, hay que instalar el nuevo paquete. Laurzya Archive y Laurzya Drive todavía no existen para OpenBSD."),
 "dl.lead": ("Choisissez votre application, puis le fichier de votre système : .deb pour Debian, Ubuntu et Mint, .rpm pour Fedora, .dmg pour Mac, .exe pour Windows, .pkg pour FreeBSD, .tgz pour OpenBSD.",
             "Pick an app, then the file for your system: .deb for Debian, Ubuntu and Mint, .rpm for Fedora, .dmg for Mac, .exe for Windows, .pkg for FreeBSD, .tgz for OpenBSD.",
             "Elige una aplicación y luego el archivo de tu sistema: .deb para Debian, Ubuntu y Mint, .rpm para Fedora, .dmg para Mac, .exe para Windows, .pkg para FreeBSD, .tgz para OpenBSD."),
 "foot.free": ("Applications pour Linux (Debian, Fedora), FreeBSD, OpenBSD, Mac et Windows", "Apps for Linux (Debian, Fedora), FreeBSD, OpenBSD, Mac and Windows", "Aplicaciones para Linux (Debian, Fedora), FreeBSD, OpenBSD, Mac y Windows"),
 "v1.t": ("Debian, Fedora, FreeBSD, OpenBSD, Mac et Windows", "Debian, Fedora, FreeBSD, OpenBSD, Mac and Windows", "Debian, Fedora, FreeBSD, OpenBSD, Mac y Windows"),
 "v1.d": ("Chaque application existe en .deb (Debian, Ubuntu, Mint). Selon l'application, elle existe aussi en .rpm (Fedora), en .dmg (Mac), en .exe (Windows 10 et 11), en .pkg (FreeBSD) et en .tgz (OpenBSD).",
          "Every app comes as a .deb (Debian, Ubuntu, Mint). Depending on the app, there is also an .rpm (Fedora), a .dmg (Mac), an .exe (Windows 10 and 11), a .pkg (FreeBSD) and a .tgz (OpenBSD).",
          "Cada aplicación existe en .deb (Debian, Ubuntu, Mint). Según la aplicación, también existe en .rpm (Fedora), .dmg (Mac), .exe (Windows 10 y 11), .pkg (FreeBSD) y .tgz (OpenBSD)."),
 "hero.lead": ("Messagerie, bureau à distance, captures d'écran, archives, photos et vidéos, téléphone, drives en ligne, clés USB multi-systèmes et analyse de sécurité : la gamme Laurzya fonctionne sur Debian et Fedora, et en partie sur FreeBSD, OpenBSD, Mac et Windows, en français, English et español.",
               "Email, remote desktop, screenshots, archives, photos and videos, phone, online drives, multi-boot USB sticks and security scanning: the Laurzya range runs on Debian and Fedora, and partly on FreeBSD, OpenBSD, Mac and Windows, in English, français and español.",
               "Correo, escritorio remoto, capturas de pantalla, archivos comprimidos, fotos y vídeos, teléfono, drives en línea, memorias USB multisistema y análisis de seguridad: la gama Laurzya funciona en Debian y Fedora, y en parte en FreeBSD, OpenBSD, Mac y Windows, en español, English y français."),
 "app.rootcheck": ("Recherche de rootkits (rkhunter, ou chkrootkit sur FreeBSD ; contrôles du système sur OpenBSD), de virus (ClamAV) et audit de sécurité (Lynis), résultats expliqués simplement.",
                   "Scans for rootkits (rkhunter, or chkrootkit on FreeBSD; system checks on OpenBSD), viruses (ClamAV) and runs a security audit (Lynis), with results explained simply.",
                   "Búsqueda de rootkits (rkhunter, o chkrootkit en FreeBSD; controles del sistema en OpenBSD), de virus (ClamAV) y auditoría de seguridad (Lynis), con resultados explicados con sencillez."),
 "app.drive": ("OneDrive, Proton Drive, Nextcloud et GitHub comme de simples dossiers sur votre ordinateur.", "OneDrive, Proton Drive, Nextcloud and GitHub as simple folders on your computer.", "OneDrive, Proton Drive, Nextcloud y GitHub como simples carpetas en tu ordenador."),
 "boot.bsd": ("Pas encore essayé avec une vraie clé USB ni une vraie ISO Windows : à utiliser avec une clé dont le contenu peut être effacé.", "Not yet tested with a real USB stick or a real Windows ISO: use a stick you can erase.", "Aún no se ha probado con una memoria USB real ni con una ISO de Windows real: usa una memoria que puedas borrar."),
 "scan.f1": ("Recherche de rootkits (programmes malveillants cachés) avec rkhunter, ou chkrootkit sur FreeBSD ; contrôles du système sur OpenBSD.",
             "Rootkit search (hidden malicious programs) with rkhunter, or chkrootkit on FreeBSD; system checks on OpenBSD.",
             "Búsqueda de rootkits (programas maliciosos ocultos) con rkhunter, o chkrootkit en FreeBSD; controles del sistema en OpenBSD."),
 "scan.f7": ("Disponible pour Linux (Debian et Fedora), FreeBSD 15.1 et OpenBSD 8.0.", "Available for Linux (Debian and Fedora), FreeBSD 15.1 and OpenBSD 8.0.", "Disponible para Linux (Debian y Fedora), FreeBSD 15.1 y OpenBSD 8.0."),
 "remote.lead": ("Connecte-toi à tes autres ordinateurs en un clic (bureau à distance RDP), depuis Linux, FreeBSD, OpenBSD, Mac ou Windows.", "Connect to your other computers in one click (RDP remote desktop), from Linux, FreeBSD, OpenBSD, Mac or Windows.", "Conéctate a tus otros ordenadores con un clic (escritorio remoto RDP), desde Linux, FreeBSD, OpenBSD, Mac o Windows."),
 "mail.lead": ("Un client mail de bureau pour lire, classer et envoyer tes mails Gmail depuis ton ordinateur, sous Linux (Debian, Fedora), FreeBSD, OpenBSD, Windows et macOS.",
               "A desktop email client to read, organize and send your Gmail messages from your computer, on Linux (Debian, Fedora), FreeBSD, OpenBSD, Windows and macOS.",
               "Un cliente de correo de escritorio para leer, clasificar y enviar tus correos de Gmail desde tu ordenador, en Linux (Debian, Fedora), FreeBSD, OpenBSD, Windows y macOS."),
 "drive.f7": ("Disponible pour Linux (Debian, Ubuntu, Mint et Fedora), FreeBSD 15.1 et Mac.", "Available for Linux (Debian, Ubuntu, Mint and Fedora), FreeBSD 15.1 and Mac.", "Disponible para Linux (Debian, Ubuntu, Mint y Fedora), FreeBSD 15.1 y Mac."),
 "drive.lead": ("Retrouve OneDrive, Proton Drive, Nextcloud et GitHub comme de simples dossiers sur ton ordinateur Linux, FreeBSD ou Mac.", "Get OneDrive, Proton Drive, Nextcloud and GitHub as simple folders on your Linux, FreeBSD or Mac computer.", "Encuentra OneDrive, Proton Drive, Nextcloud y GitHub como simples carpetas en tu ordenador Linux, FreeBSD o Mac."),
 "dl.how2": ("Fedora : même chose, avec cette commande :", "Fedora: the same, with this command:", "Fedora: lo mismo, con este comando:"),
 "scan.lead": ("Vérifie que ton ordinateur Linux, FreeBSD ou OpenBSD est sain : rootkits, virus et audit de sécurité, avec des résultats expliqués simplement.",
               "Check that your Linux, FreeBSD or OpenBSD computer is healthy: rootkits, viruses and security audit, with results explained simply.",
               "Comprueba que tu ordenador Linux, FreeBSD u OpenBSD está sano: rootkits, virus y auditoría de seguridad, con resultados explicados con sencillez."),
}
NEW = {"scan.obsd": ("Sous OpenBSD, il n'existe pas de détecteur de rootkits dans les paquets : Laurzya Scan lance les contrôles fournis avec le système (comptes, droits, réglages et fichiers modifiés), puis les virus et l'audit, comme ailleurs.",
                     "OpenBSD has no rootkit detector in its packages: Laurzya Scan runs the checks that come with the system (accounts, permissions, changed settings and files), then the virus scan and the audit, as on other systems.",
                     "OpenBSD no tiene ningún detector de rootkits en sus paquetes: Laurzya Scan ejecuta los controles incluidos en el sistema (cuentas, permisos, ajustes y archivos modificados) y después los virus y la auditoría, como en los demás sistemas."),
 "remote.mac": ("Sur Mac : la copie de texte et d'images fonctionne dans les deux sens ; pour les fichiers, utilise ton dossier Téléchargements, visible depuis le PC distant.",
                "On a Mac: text and images can be copied both ways; for files, use your Downloads folder, visible from the remote PC.",
                "En Mac: el texto y las imágenes se copian en ambos sentidos; para los archivos, usa tu carpeta Descargas, visible desde el PC remoto."),
 "boot.mac": ("Sur Mac : pas encore essayé avec une vraie clé USB. À utiliser avec une clé dont le contenu peut être effacé.",
              "On a Mac: not yet tested with a real USB stick. Use a stick you can erase.",
              "En Mac: aún no se ha probado con una memoria USB real. Usa una memoria que puedas borrar."),
 "obsd.t": ("OpenBSD 8.0",) * 3,
 "obsd.7": ("Fenêtre du mot de passe : sous OpenBSD, elle s'ouvre (mises à jour, Laurzya Scan, Laurzya Boot) seulement si le bureau est lancé par ck-launch-session. Activez d'abord le service messagebus en root (rcctl enable messagebus, puis rcctl start messagebus). Ensuite, avec MATE, la dernière ligne du fichier .xsession de votre dossier personnel doit être :",
            "Password window: on OpenBSD, it opens (updates, Laurzya Scan, Laurzya Boot) only if the desktop is started by ck-launch-session. First enable the messagebus service as root (rcctl enable messagebus, then rcctl start messagebus). Then, with MATE, the last line of the .xsession file in your home folder must be:",
            "Ventana de la contraseña: en OpenBSD, solo se abre (actualizaciones, Laurzya Scan, Laurzya Boot) si el escritorio se inicia con ck-launch-session. Activa primero el servicio messagebus como root (rcctl enable messagebus y luego rcctl start messagebus). Después, con MATE, la última línea del archivo .xsession de tu carpeta personal debe ser:"),
 "obsd.8": ("Fermez ensuite votre session, puis rouvrez-la. Le mot de passe demandé est celui de votre compte, s'il fait partie du groupe wheel. Avec un autre bureau, remplacez mate-session par sa commande de démarrage (nous avons essayé avec MATE seulement).",
            "Then log out and log in again. The password requested is that of your account, if it belongs to the wheel group. With another desktop, replace mate-session with its start command (we have only tested MATE).",
            "Después cierra tu sesión y vuelve a abrirla. La contraseña solicitada es la de tu cuenta, si pertenece al grupo wheel. Con otro escritorio, sustituye mate-session por su comando de inicio (solo lo hemos probado con MATE)."),
 "dl.how3": ("Windows : double-cliquez sur le fichier .exe téléchargé et suivez l'assistant. Remplacez toujours le nom du fichier par celui que vous avez téléchargé.",
             "Windows: double-click the downloaded .exe file and follow the wizard. Always replace the file name with the one you downloaded.",
             "Windows: haz doble clic en el archivo .exe descargado y sigue el asistente. Sustituye siempre el nombre del archivo por el que has descargado.")}
js = rd("js/site.js")
if '"scan.obsd"' in js: sys.exit("deja applique")
st = [m.start() for m in re.finditer(r"\n(fr|en|es):\{", js)] + [len(js)]
if len(st) != 4: sys.exit("dictionnaire inattendu")
q = lambda t: json.dumps(t, ensure_ascii=False); parts = [js[:st[0]]]
for li in range(3):
    p = js[st[li]:st[li+1]]
    for k, v in SET.items():
        p, n = re.subn(r'"%s":"(?:[^"\\]|\\.)*"' % re.escape(k), lambda m: f'"{k}":{q(v[li])}', p)
        if n != 1: sys.exit(f"{k} : {n}")
    p = re.sub(r"^(\n(?:fr|en|es):\{)", lambda m: m[1] + ",".join(f"{q(k)}:{q(v[li])}" for k, v in NEW.items()) + ",", p)
    parts.append(p)
wr("js/site.js", "".join(parts))
NOTE = '<p class="dlnote obsd"><span data-i18n="app.obsd">OpenBSD : OpenBSD 8.0 (64 bits), avec un bureau graphique.</span> <a href="telechargements.html#openbsd" data-i18n="app.obsdmore">Installer sous OpenBSD</a></p>'
def note(a): return NOTE.replace('class="dlnote obsd"', f'class="dlnote obsd" data-obsdnote="{a}" style="display:none"')
for f in glob.glob(f"{W}/*.html"):
    f = f.rsplit("/", 1)[1]; s = rd(f).replace(V_OLD, V)
    for k, v in SET.items(): s = re.sub(r'(data-i18n="%s"[^>]*>)[^<]*' % re.escape(k), lambda m: m[1] + v[0].replace("&", "&amp;"), s)
    for a, page in (("rootcheck", "scan.html"), ("drive", "drive.html")):
        if f == "telechargements.html":
            b = f'href="telechargements/laurzya-{a}-latest-freebsd-amd64.pkg">FreeBSD · .pkg</a>'
            s = un(s, b + "</div>", f'{b}<a class="btn bsd" data-obsd="{a}" href="telechargements.html#openbsd" style="display:none">OpenBSD · .tgz</a></div>')
        if f == page:
            b = f'href="telechargements/laurzya-{a}-latest-freebsd-amd64.pkg">FreeBSD · .pkg</a>'
            s = un(s, b + "</div>", f'{b}<a class="btn primary bsd" data-obsd="{a}" href="telechargements.html#openbsd" style="display:none">OpenBSD · .tgz</a></div>')
            extra = '<p class="dlnote" data-obsdnote="rootcheck" style="display:none" data-i18n="scan.obsd">%s</p>' % NEW["scan.obsd"][0] if a == "rootcheck" else ""
            s = un(s, '<h2 data-i18n="mail.hc">', note(a) + extra + '<h2 data-i18n="mail.hc">')
    # Boutons Mac (cachés tant que versions.json n'a pas de « dmg »)
    for a in ("remote", "boot", "drive"):
        if f not in ("telechargements.html", a + ".html"): continue
        c = "btn mac" if f == "telechargements.html" else "btn primary mac"
        b = f'href="telechargements/laurzya-{a}-latest.x86_64.rpm">Fedora · .rpm</a>'
        s = un(s, b, f'{b}<a class="{c}" data-mac="{a}" href="telechargements/laurzya-{a}_latest_universal.dmg" style="display:none">Mac · .dmg</a>')
        p = lambda k: f'<p class="dlnote" data-mac="{a}" style="display:none" data-i18n="{k}">{NEW[k][0]}</p>'
        if f == "telechargements.html":
            if a == "boot": s = un(s, '<p class="dlnote"><b>FreeBSD, OpenBSD :</b>', p("boot.mac") + '<p class="dlnote"><b>FreeBSD, OpenBSD :</b>')
        else:
            n = f'<p class="dlnote" data-mac="{a}" style="display:none"><span data-i18n="app.macnote">Mac : macOS 12 ou plus récent, Intel et Apple Silicon.</span> <a href="telechargements.html#mac" data-i18n="app.machelp">Première ouverture sur Mac</a></p>'
            if a + ".mac" in NEW: n += p(a + ".mac")
            i = s.index("</div>", s.index('<div class="btns">')) + 6; s = s[:i] + n + s[i:]
    if f == "telechargements.html":
        s = s.replace(NOTE, "")
        s = un(s, '<p id="openbsd" data-i18n="bsd.4">', '</section><section class="card help" id="openbsd"><h3 data-i18n="obsd.t">OpenBSD 8.0</h3><p data-i18n="bsd.4">')
        t = lambda k: NEW[k][0]
        ck = f'<p data-i18n="obsd.7">{t("obsd.7")}</p><pre>exec /usr/local/bin/ck-launch-session mate-session</pre><p data-i18n="obsd.8">{t("obsd.8")}</p>'
        d6 = s.index('<p data-i18n="obsd.6"'); s = s[:d6] + ck + s[d6:]
        dnf = "<pre>sudo dnf install ./laurzya-archive-latest.x86_64.rpm</pre>"
        s = un(s, dnf, "")
        h2 = s.index('<p data-i18n="dl.how2">'); e = s.index("</p>", h2) + 4
        s = s[:e] + dnf + f'<p data-i18n="dl.how3">{t("dl.how3")}</p>' + s[e:]
    wr(f, s)
js = rd("js/site.js")
js = un(js, ' document.querySelectorAll("[data-obsd]")', ' document.querySelectorAll("[data-obsdnote]").forEach(function(a){if((j[a.getAttribute("data-obsdnote")]||{}).tgz)a.style.display=""});\n document.querySelectorAll("[data-obsd]")')
wr("js/site.js", js)
print("ok")
