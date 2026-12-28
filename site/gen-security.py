#!/usr/bin/python3 -I
# Laurzya Scan devient Laurzya Security ; Drive pour OpenBSD ; Archive pour FreeBSD et OpenBSD (textes OpenBSD affichés tout seuls dès que versions.json a son « tgz »).
# Usage : gen-security.py <dossier du site 20261228-obsd3> <image shot-security.webp>
import re, sys, json, glob, shutil
W, SHOT = sys.argv[1:3]; V_OLD, V = "v=20261228-obsd3", "v=20261228-security"
rd = lambda p: open(f"{W}/{p}", encoding="utf-8").read()
def wr(p, s): open(f"{W}/{p}", "w", encoding="utf-8").write(s)
def un(s, a, b):
    if s.count(a) != 1: sys.exit(f"{s.count(a)} fois : {a[:80]}")
    return s.replace(a, b)
SET = {
 "bsd.4": ("Laurzya Mail, Remote, Capture, Boot, Security et Drive existent aussi pour OpenBSD 8.0 (64 bits), avec un bureau graphique comme MATE ou Xfce. Après le téléchargement, installez le paquet en root, sans renommer le fichier (exemple avec Laurzya Capture) :",
             "Laurzya Mail, Remote, Capture, Boot, Security and Drive are also available for OpenBSD 8.0 (64-bit), with a graphical desktop such as MATE or Xfce. After downloading, install the package as root, without renaming the file (example with Laurzya Capture):",
             "Laurzya Mail, Remote, Capture, Boot, Security y Drive también existen para OpenBSD 8.0 (64 bits), con un escritorio gráfico como MATE o Xfce. Tras la descarga, instala el paquete como root, sin cambiar el nombre del archivo (ejemplo con Laurzya Capture):"),
 "obsd.6": ("Différences sous OpenBSD : Laurzya Security lance les contrôles fournis avec le système, car il n'y a pas de détecteur de rootkits dans les paquets ; Laurzya Drive garde une vraie copie des fichiers sur le disque, synchronisée dans les deux sens ; Laurzya Capture fonctionne en session X11 seulement ; Laurzya Remote ne copie pas de fichiers avec le PC distant (le texte et les images, oui) ; Laurzya Boot ne se met pas encore à jour depuis l'application, il faut réinstaller le nouveau paquet. Laurzya Archive n'existe pas encore pour OpenBSD.",
              "Differences on OpenBSD: Laurzya Security runs the checks that come with the system, because there is no rootkit detector in the packages; Laurzya Drive keeps a real copy of the files on the disk, synced both ways; Laurzya Capture works in an X11 session only; Laurzya Remote does not copy files to or from the remote PC (text and images work); Laurzya Boot cannot update itself from the app yet, so install the new package again. Laurzya Archive is not available for OpenBSD yet.",
              "Diferencias en OpenBSD: Laurzya Security ejecuta los controles incluidos en el sistema, porque no hay detector de rootkits en los paquetes; Laurzya Drive guarda una copia real de los archivos en el disco, sincronizada en ambos sentidos; Laurzya Capture funciona solo en una sesión X11; Laurzya Remote no copia archivos con el PC remoto (texto e imágenes sí); Laurzya Boot todavía no se actualiza desde la aplicación, hay que instalar el nuevo paquete. Laurzya Archive todavía no existe para OpenBSD."),
 "drive.f7": ("Disponible pour Linux (Debian, Ubuntu, Mint et Fedora), FreeBSD 15.1, OpenBSD 8.0 et Mac.", "Available for Linux (Debian, Ubuntu, Mint and Fedora), FreeBSD 15.1, OpenBSD 8.0 and Mac.", "Disponible para Linux (Debian, Ubuntu, Mint y Fedora), FreeBSD 15.1, OpenBSD 8.0 y Mac."),
 "drive.lead": ("Retrouve OneDrive, Proton Drive, Nextcloud et GitHub comme de simples dossiers sur ton ordinateur Linux, FreeBSD, OpenBSD ou Mac.", "Get OneDrive, Proton Drive, Nextcloud and GitHub as simple folders on your Linux, FreeBSD, OpenBSD or Mac computer.", "Encuentra OneDrive, Proton Drive, Nextcloud y GitHub como simples carpetas en tu ordenador Linux, FreeBSD, OpenBSD o Mac."),
 "boot.bsd": ("Attention : la préparation efface tout le contenu de la clé USB choisie.", "Warning: preparation erases everything on the chosen USB stick.", "Atención: la preparación borra todo el contenido de la memoria USB elegida."),
 "title.scan": ("Laurzya Security — rootkits, virus, pare-feu et audit de sécurité", "Laurzya Security — rootkits, viruses, firewall and security audit", "Laurzya Security — rootkits, virus, cortafuegos y auditoría de seguridad"),
 "scan.f7": ("Disponible pour Linux (Debian et Fedora) et OpenBSD 8.0. Sous FreeBSD 15.1, l'application porte encore son ancien nom, Laurzya Scan.",
             "Available for Linux (Debian and Fedora) and OpenBSD 8.0. On FreeBSD 15.1, the app still has its former name, Laurzya Scan.",
             "Disponible para Linux (Debian y Fedora) y OpenBSD 8.0. En FreeBSD 15.1, la aplicación conserva su antiguo nombre, Laurzya Scan."),
 "app.rootcheck": ("Recherche de rootkits (rkhunter, ou chkrootkit sur FreeBSD ; contrôles du système sur OpenBSD), de virus (ClamAV) et audit de sécurité (Lynis), résultats expliqués simplement. Sous Debian et OpenBSD, un onglet « Sécurité » vérifie aussi le pare-feu et les correctifs. Avant : Laurzya Scan.",
                   "Scans for rootkits (rkhunter, or chkrootkit on FreeBSD; system checks on OpenBSD), viruses (ClamAV) and runs a security audit (Lynis), with results explained simply. On Debian and OpenBSD, a “Security” tab also checks the firewall and security fixes. Formerly Laurzya Scan.",
                   "Búsqueda de rootkits (rkhunter, o chkrootkit en FreeBSD; controles del sistema en OpenBSD), de virus (ClamAV) y auditoría de seguridad (Lynis), con resultados explicados con sencillez. En Debian y OpenBSD, una pestaña «Seguridad» comprueba también el cortafuegos y las correcciones. Antes: Laurzya Scan."),
 "scan.bsd": ("Sous FreeBSD, l'application s'appelle encore Laurzya Scan et n'a pas l'onglet « Sécurité ». La recherche de rootkits se fait avec chkrootkit, car rkhunter n'existe pas sur FreeBSD. L'audit vérifie en plus les failles connues des logiciels installés (pkg audit).",
              "On FreeBSD, the app is still called Laurzya Scan and has no “Security” tab. The rootkit search uses chkrootkit, because rkhunter does not exist on FreeBSD. The audit also checks installed software for known vulnerabilities (pkg audit).",
              "En FreeBSD, la aplicación todavía se llama Laurzya Scan y no tiene la pestaña «Seguridad». La búsqueda de rootkits se hace con chkrootkit, porque rkhunter no existe en FreeBSD. La auditoría comprueba además las vulnerabilidades conocidas del software instalado (pkg audit)."),
}
# phrases où seul le nom change (remplacement exact, une fois par langue)
NOM = [("bsd.1", "Scan", "Security (encore appelée Laurzya Scan)", "Security (still called Laurzya Scan)", "Security (todavía llamada Laurzya Scan)"),
       ("bsd.1", "Capture, Boot", *["Capture, Archive, Boot"] * 3), ("obsd.7", "Laurzya Scan", *["Laurzya Security"] * 3),
       ("bsd.3", " Laurzya Archive n'existe pas encore pour FreeBSD.", "", None, None), ("bsd.3", " Laurzya Archive is not available for FreeBSD yet.", None, "", None),
       ("bsd.3", " Laurzya Archive todavía no existe para FreeBSD.", None, None, ""),
       ("scan.obsd", "Laurzya Scan", *["Laurzya Security"] * 3)]
NEW = {
 "archive.bsd": ("Sous FreeBSD et OpenBSD, il n'y a pas de clic droit « Compresser » dans le gestionnaire de fichiers : utilise le bouton « Compresser » de l'application.",
                 "On FreeBSD and OpenBSD, there is no right-click “Compress” in the file manager: use the “Compress” button in the app.",
                 "En FreeBSD y OpenBSD, no hay clic derecho «Comprimir» en el gestor de archivos: usa el botón «Comprimir» de la aplicación."),
 "scan.sec": ("Onglet « Sécurité » (Debian et OpenBSD seulement) : pare-feu, programmes ouverts sur le réseau, connexions ratées et correctifs à installer, avec ce qu'il faut faire. Il ne change aucun réglage.",
              "“Security” tab (Debian and OpenBSD only): firewall, programs open on the network, failed logins and fixes to install, with what to do. It changes no setting.",
              "Pestaña «Seguridad» (solo Debian y OpenBSD): cortafuegos, programas abiertos en la red, accesos fallidos y correcciones por instalar, con lo que hay que hacer. No cambia ningún ajuste."),
 "scan.old": ("Laurzya Security est le nouveau nom de Laurzya Scan. Si elle est déjà installée, l'application propose elle-même la mise à jour.",
              "Laurzya Security is the new name of Laurzya Scan. If it is already installed, the app offers the update by itself.",
              "Laurzya Security es el nuevo nombre de Laurzya Scan. Si ya está instalada, la propia aplicación propone la actualización."),
 # Archive pour OpenBSD : textes « .o » affichés à la place des autres quand le paquet est sur le site
 "bsd.4.o": ("Laurzya Mail, Remote, Capture, Archive, Boot, Security et Drive existent aussi pour OpenBSD 8.0 (64 bits), avec un bureau graphique comme MATE ou Xfce. Après le téléchargement, installez le paquet en root, sans renommer le fichier (exemple avec Laurzya Capture) :",
             "Laurzya Mail, Remote, Capture, Archive, Boot, Security and Drive are also available for OpenBSD 8.0 (64-bit), with a graphical desktop such as MATE or Xfce. After downloading, install the package as root, without renaming the file (example with Laurzya Capture):",
             "Laurzya Mail, Remote, Capture, Archive, Boot, Security y Drive también existen para OpenBSD 8.0 (64 bits), con un escritorio gráfico como MATE o Xfce. Tras la descarga, instala el paquete como root, sin cambiar el nombre del archivo (ejemplo con Laurzya Capture):"),
 "obsd.6.o": ("Différences sous OpenBSD : Laurzya Security lance les contrôles fournis avec le système, car il n'y a pas de détecteur de rootkits dans les paquets ; Laurzya Drive garde une vraie copie des fichiers sur le disque, synchronisée dans les deux sens ; Laurzya Capture fonctionne en session X11 seulement ; Laurzya Remote ne copie pas de fichiers avec le PC distant (le texte et les images, oui) ; Laurzya Boot ne se met pas encore à jour depuis l'application, il faut réinstaller le nouveau paquet.",
              "Differences on OpenBSD: Laurzya Security runs the checks that come with the system, because there is no rootkit detector in the packages; Laurzya Drive keeps a real copy of the files on the disk, synced both ways; Laurzya Capture works in an X11 session only; Laurzya Remote does not copy files to or from the remote PC (text and images work); Laurzya Boot cannot update itself from the app yet, so install the new package again.",
              "Diferencias en OpenBSD: Laurzya Security ejecuta los controles incluidos en el sistema, porque no hay detector de rootkits en los paquetes; Laurzya Drive guarda una copia real de los archivos en el disco, sincronizada en ambos sentidos; Laurzya Capture funciona solo en una sesión X11; Laurzya Remote no copia archivos con el PC remoto (texto e imágenes sí); Laurzya Boot todavía no se actualiza desde la aplicación, hay que instalar el nuevo paquete."),
 "drive.obsd": ("Sous OpenBSD, tes dossiers sont de vraies copies : elles prennent de la place sur le disque et sont synchronisées dans les deux sens toutes les quelques minutes. Rien n'est jamais effacé automatiquement, ni sur l'ordinateur, ni en ligne. Tout le contenu du drive est copié : prévois assez de place libre (sa taille, plus 1 Go). Un coffre-fort OneDrive verrouillé est laissé de côté.",
                "On OpenBSD, your folders are real copies: they use disk space and are synced both ways every few minutes. Nothing is ever deleted automatically, neither on the computer nor online. The whole drive is copied: make sure you have enough free space (its size, plus 1 GB). A locked OneDrive vault is skipped.",
                "En OpenBSD, tus carpetas son copias reales: ocupan espacio en el disco y se sincronizan en ambos sentidos cada pocos minutos. Nunca se borra nada automáticamente, ni en el ordenador ni en línea. Se copia todo el contenido del drive: prevé suficiente espacio libre (su tamaño, más 1 GB). Un almacén de OneDrive bloqueado se omite."),
}
js = rd("js/site.js")
if '"scan.sec"' in js: sys.exit("deja applique")
st = [m.start() for m in re.finditer(r"\n(fr|en|es):\{", js)] + [len(js)]
if len(st) != 4: sys.exit("dictionnaire inattendu")
q = lambda t: json.dumps(t, ensure_ascii=False); parts = [js[:st[0]]]; FR = {k: v[0] for k, v in {**SET, **NEW}.items()}
for li in range(3):
    p = js[st[li]:st[li+1]]
    for k, v in SET.items():
        p, n = re.subn(r'"%s":"(?:[^"\\]|\\.)*"' % re.escape(k), lambda m: f'"{k}":{q(v[li])}', p)
        if n != 1: sys.exit(f"{k} : {n}")
    for k, a, *b in NOM:
        if b[li] is None: continue
        m = re.search(r'"%s":("(?:[^"\\]|\\.)*")' % re.escape(k), p); old = json.loads(m[1]); new = un(old, a, b[li])
        p = p[:m.start(1)] + q(new) + p[m.end(1):]
        if li == 0: FR[k] = new
    p = re.sub(r"^(\n(?:fr|en|es):\{)", lambda m: m[1] + ",".join(f"{q(k)}:{q(v[li])}" for k, v in NEW.items()) + ",", p)
    parts.append(p)
js = re.sub(r'"boot\.mac":"(?:[^"\\]|\\.)*",?', "", "".join(parts))
a = ' document.querySelectorAll("[data-obsdnote]")'
js = un(js, a, ' document.querySelectorAll("[data-obsdsans]").forEach(function(a){if((j[a.getAttribute("data-obsdsans")]||{}).tgz)a.style.display="none"});\n' + a)
wr("js/site.js", js)
def deux(s, k):  # deux versions du même paragraphe : sans, puis avec Archive pour OpenBSD
    m = re.search(r'<(p|li)([^>]*) data-i18n="%s">[^<]*</\1>' % re.escape(k), s)
    if not m: sys.exit("absent : " + k)
    return s[:m.start()] + f'<{m[1]}{m[2]} data-obsdsans="archive" data-i18n="{k}">{FR.get(k) or re.sub("<[^>]*>", "", m[0])}</{m[1]}><{m[1]}{m[2]} data-obsdnote="archive" style="display:none" data-i18n="{k}.o">{FR[k + ".o"]}</{m[1]}>' + s[m.end():]
for f in glob.glob(f"{W}/*.html"):
    f = f.rsplit("/", 1)[1]; s = rd(f).replace(V_OLD, V)
    for k, v in FR.items(): s = re.sub(r'(data-i18n="%s"[^>]*>)[^<]*' % re.escape(k), lambda m: m[1] + v, s)
    s = s.replace("<title>Laurzya Scan — rootkits, virus et audit de sécurité</title>", f"<title>{FR['title.scan']}</title>")
    for x in (">Laurzya Scan<", 'alt="Laurzya Scan"'): s = s.replace(x, x.replace("Scan", "Security"))
    if f == "scan.html":
        s = un(s, '<li data-i18n="scan.f4">', f'<li data-i18n="scan.sec">{FR["scan.sec"]}</li><li data-i18n="scan.f4">')
        s = un(s, '<h2 data-i18n="app.hdl">', f'<p class="dlnote" data-i18n="scan.old">{FR["scan.old"]}</p><h2 data-i18n="app.hdl">')
    if f in ("telechargements.html", "archive.html"):  # boutons BSD de Laurzya Archive (celui d'OpenBSD est caché tant que son paquet n'est pas sur le site)
        c = "btn" if f == "telechargements.html" else "btn primary"
        a = 'href="telechargements/laurzya-archive_latest_x64-setup.exe">Windows 11 · .exe</a>'
        s = un(s, a, f'{a}<a class="{c} bsd" href="telechargements/laurzya-archive-latest-freebsd-amd64.pkg">FreeBSD · .pkg</a><a class="{c} bsd" data-obsd="archive" href="telechargements.html#openbsd" style="display:none">OpenBSD · .tgz</a>')
    if f == "archive.html":
        h = '<h2 data-i18n="mail.hc">'
        s = un(s, h, '<p class="dlnote"><span data-i18n="app.bsdnote">FreeBSD : FreeBSD 15.1 (64 bits), avec un bureau graphique.</span> <a href="telechargements.html#freebsd" data-i18n="app.bsdhelp">Installer sous FreeBSD</a></p>'
          '<p class="dlnote obsd" data-obsdnote="archive" style="display:none"><span data-i18n="app.obsd">OpenBSD : OpenBSD 8.0 (64 bits), avec un bureau graphique.</span> <a href="telechargements.html#openbsd" data-i18n="app.obsdmore">Installer sous OpenBSD</a></p>'
          f'<p class="dlnote" data-i18n="archive.bsd">{FR["archive.bsd"]}</p>' + h)
    if f == "telechargements.html": s = deux(deux(s, "bsd.4"), "obsd.6")
    if f in ("boot.html", "telechargements.html"):  # une seule phrase, pour tous les systèmes
        s = un(s, '<p class="dlnote"><b>FreeBSD, OpenBSD :</b> <span data-i18n="boot.bsd">', '<p class="dlnote"><span data-i18n="boot.bsd">')
        s, n = re.subn(r'<p class="dlnote"[^>]*data-i18n="boot\.mac">[^<]*</p>', "", s)
        if n != 1: sys.exit(f"boot.mac : {n}")
    if f == "drive.html":
        s = un(s, '<h2 data-i18n="mail.hc">', f'<p class="dlnote" data-obsdnote="drive" style="display:none" data-i18n="drive.obsd">{FR["drive.obsd"]}</p><h2 data-i18n="mail.hc">')
    wr(f, s)
shutil.copyfile(SHOT, f"{W}/img/shot-rootcheck.webp")
print("ok")
