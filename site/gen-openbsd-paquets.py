#!/usr/bin/python3 -I
# Boutons OpenBSD · .tgz (Mail, Remote, Capture). Usage : gen-openbsd-paquets.py <dossier du site 20261214-openbsd>
# pkg_add refuse un fichier renommé : l'adresse contient donc la version, lue dans versions.json (clé « tgz »).
import re, sys, json, glob, os
W = sys.argv[1]
V_OLD, V = "20261214-1600", "20261227-1600"
APPS = ["mail", "remote", "capture"]
def rd(p): return open(f"{W}/{p}", encoding="utf-8").read()
def wr(p, s): open(f"{W}/{p}", "w", encoding="utf-8").write(s)
CHG = {
 "app.obsd": ("OpenBSD : OpenBSD 8.0 (64 bits), avec un bureau graphique.", "OpenBSD: OpenBSD 8.0 (64-bit), with a graphical desktop.", "OpenBSD: OpenBSD 8.0 (64 bits), con un escritorio gráfico."),
 "app.obsdmore": ("Installer sous OpenBSD", "Install on OpenBSD", "Instalar en OpenBSD"),
 "bsd.4": ("OpenBSD 8.0 (64 bits) : Laurzya Mail, Remote et Capture sont disponibles, avec un bureau graphique comme MATE ou Xfce. Après le téléchargement, installez le paquet en root, sans renommer le fichier (exemple avec Laurzya Capture) :",
           "OpenBSD 8.0 (64-bit): Laurzya Mail, Remote and Capture are available, with a graphical desktop such as MATE or Xfce. After downloading, install the package as root, without renaming the file (example with Laurzya Capture):",
           "OpenBSD 8.0 (64 bits): Laurzya Mail, Remote y Capture están disponibles, con un escritorio gráfico como MATE o Xfce. Tras la descarga, instala el paquete como root, sin cambiar el nombre del archivo (ejemplo con Laurzya Capture):"),
}
NEW = {
 "obsd.5": ("L'option « -D unsigned » est nécessaire car nos paquets ne sont pas encore signés. Les programmes nécessaires sont installés automatiquement. Pour une nouvelle version, téléchargez le nouveau fichier et relancez la même commande : l'application ne se met pas encore à jour toute seule sous OpenBSD.",
            "The “-D unsigned” option is needed because our packages are not signed yet. Required programs are installed automatically. For a new version, download the new file and run the same command again: the application does not update itself on OpenBSD yet.",
            "La opción «-D unsigned» es necesaria porque nuestros paquetes todavía no están firmados. Los programas necesarios se instalan automáticamente. Para una nueva versión, descarga el nuevo archivo y repite el mismo comando: la aplicación todavía no se actualiza sola en OpenBSD."),
 "obsd.6": ("Différences sous OpenBSD : Laurzya Remote ne copie pas de fichiers avec le PC distant (le texte et les images, oui) ; Laurzya Capture fonctionne en session X11 seulement. Laurzya Scan et Laurzya Drive n'existent pas encore pour OpenBSD.",
            "Differences on OpenBSD: Laurzya Remote does not copy files to or from the remote PC (text and images work); Laurzya Capture works in X11 sessions only. Laurzya Scan and Laurzya Drive are not available for OpenBSD yet.",
            "Diferencias en OpenBSD: Laurzya Remote no copia archivos con el PC remoto (texto e imágenes sí); Laurzya Capture solo funciona en sesión X11. Laurzya Scan y Laurzya Drive todavía no existen para OpenBSD."),
}
q = lambda t: json.dumps(t, ensure_ascii=False)
js = rd("js/site.js")
if '"obsd.5"' in js: sys.exit("deja applique")
starts = [m.start() for m in re.finditer(r"\n(fr|en|es):\{", js)] + [len(js)]
if len(starts) != 4: sys.exit("dictionnaire inattendu")
parts = [js[:starts[0]]] + [js[starts[i]:starts[i+1]] for i in range(3)]
for li in range(3):
    p = parts[1+li]
    for k, v in CHG.items():
        p, n = re.subn(r'"%s":"(?:[^"\\]|\\.)*"' % re.escape(k), lambda m: f'"{k}":{q(v[li])}', p)
        if n != 1: sys.exit(f"clé {k} : {n}")
    head = re.match(r"\n(fr|en|es):\{", p).group(0)
    parts[1+li] = head + ",".join(f'"{k}":{q(v[li])}' for k, v in NEW.items()) + "," + p[len(head):]
js = "".join(parts)
def un(s, a, b):
    if s.count(a) != 1: sys.exit(f"{s.count(a)} fois : {a[:60]}")
    return s.replace(a, b)
js = un(js, '["pkg","FreeBSD"]]', '["pkg","FreeBSD"],["tgz","OpenBSD"]]')
js = un(js, " els.forEach(function(p){var a=j[p", """ document.querySelectorAll("[data-obsd]").forEach(function(a){var v=(j[a.getAttribute("data-obsd")]||{}).tgz;if(!v)return;var f="laurzya-"+a.getAttribute("data-obsd")+"-"+v+".tgz";
  if(a.tagName==="A")a.href="telechargements/openbsd/"+f;else a.textContent="pkg_add -r -D unsigned ./"+f;a.style.display=""});
 els.forEach(function(p){var a=j[p""")
wr("js/site.js", js)
fr = lambda k: (CHG.get(k) or NEW[k])[0]
for f in ["telechargements.html"] + [a + ".html" for a in APPS]:
    s = rd(f)
    for a in (APPS if f.startswith("tele") else [f[:-5]]):
        r = re.compile(r'(<a class="(btn[^"]*) bsd" href="telechargements/laurzya-%s-latest-freebsd-amd64\.pkg">[^<]*</a>)' % a)
        s, n = r.subn(lambda m: m.group(1) + f'<a class="{m.group(2)} bsd" data-obsd="{a}" href="telechargements.html#openbsd" style="display:none">OpenBSD · .tgz</a>', s)
        if n != 1: sys.exit(f"bouton FreeBSD {a} dans {f} : {n}")
    for k in ("app.obsd", "app.obsdmore", "bsd.4"):
        s = re.sub(r'(data-i18n="%s">)[^<]*' % re.escape(k), lambda m: m.group(1) + fr(k), s)
    if f.startswith("tele"):
        s, n = re.subn(r'(<p id="openbsd" data-i18n="bsd\.4">[^<]*</p>)', lambda m: m.group(1)
            + '<pre data-obsd="capture">pkg_add -r -D unsigned ./laurzya-capture-2.5.1.tgz</pre>'
            + "".join(f'<p data-i18n="{k}">{fr(k)}</p>' for k in NEW), s)
        if n != 1: sys.exit("paragraphe openbsd")
    wr(f, s)
for f in sorted(glob.glob(f"{W}/*.html")):
    n = os.path.basename(f); s = rd(n); wr(n, s.replace("?v=" + V_OLD, "?v=" + V))
print("OK")
