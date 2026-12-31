#!/usr/bin/python3 -I
# Laurzya Linux devient téléchargeable (page Laurzya Linux, accueil, Téléchargements), FR / EN / ES, vouvoiement.
# Usage : gen-telechargement-iso.py <dossier du dernier site> <nouvelle étiquette, par ex. 20270105>
# Le téléchargement devient public quand Laurent retire la règle de blocage du site.
# Nouvelle ISO plus tard : changer NOM, OCTETS et SHA (mêmes valeurs que dans envoyer-iso.sh).
import sys, glob, re
W, V = sys.argv[1], sys.argv[2]
NOM = "laurzya-linux-1.0-ananas-amd64.iso"
OCTETS = 2640445440
SHA = "6f5c04b8fc54b018087a9ccdd63ebb085be42b15c19b56188f025b91249dd07a"
URL = "https://iso.laurzya.com/" + NOM
GO = "%.1f" % (OCTETS / 1e9)
def lire(p): return open(p, encoding="utf-8").read()
def ecrire(p, s): open(p, "w", encoding="utf-8").write(s)
def change(s, a, b, n=1):
    if s.count(a) != n: sys.exit(f"{s.count(a)} fois au lieu de {n} : {a[:90]}")
    return s.replace(a, b)
T = {
 "iso.h": ("Télécharger", "Download", "Descargar"),
 "iso.b": ("Télécharger l'ISO", "Download the ISO", "Descargar la ISO"),
 "iso.i": (f"Gratuit · {GO.replace('.', ',')} Go · ordinateurs 64 bits Intel ou AMD", f"Free · {GO} GB · 64-bit Intel or AMD computers", f"Gratis · {GO.replace('.', ',')} GB · ordenadores de 64 bits Intel o AMD"),
 "iso.g": ("Installer en 4 étapes", "Install in 4 steps", "Instalar en 4 pasos"),
 "iso.1": ("Téléchargez l'ISO, puis copiez-la sur une clé USB d'au moins 4 Go, avec Rufus (Windows) ou balenaEtcher (Windows, Mac, Linux). Tout le contenu de la clé sera effacé.",
           "Download the ISO, then write it to a USB stick of at least 4 GB with Rufus (Windows) or balenaEtcher (Windows, Mac, Linux). Everything on the stick will be erased.",
           "Descargue la ISO y cópiela en una memoria USB de al menos 4 GB con Rufus (Windows) o balenaEtcher (Windows, Mac, Linux). Se borrará todo el contenido de la memoria."),
 "iso.2": ("Démarrez l'ordinateur sur la clé USB. Vous pouvez essayer Laurzya Linux sans rien installer.",
           "Start the computer from the USB stick. You can try Laurzya Linux without installing anything.",
           "Arranque el ordenador desde la memoria USB. Puede probar Laurzya Linux sin instalar nada."),
 "iso.3": ("Avant d'installer, sauvegardez vos fichiers : selon votre choix, l'installation peut effacer tout le disque.",
           "Before installing, back up your files: depending on your choice, the installation can erase the whole disk.",
           "Antes de instalar, haga una copia de sus archivos: según su elección, la instalación puede borrar todo el disco."),
 "iso.4": ("Si le système vous convient, cliquez sur « Installer Laurzya Linux » sur le bureau.",
           "If you are happy with the system, click “Install Laurzya Linux” on the desktop.",
           "Si el sistema le convence, haga clic en «Instalar Laurzya Linux» en el escritorio."),
 "iso.v": ("Vérifier le fichier (facultatif)", "Check the file (optional)", "Comprobar el archivo (opcional)"),
 "iso.vt": ("L'empreinte SHA-256 du fichier téléchargé doit être exactement celle-ci :", "The SHA-256 checksum of the downloaded file must be exactly this one:", "La huella SHA-256 del archivo descargado debe ser exactamente esta:"),
 "iso.vc": ("Pour l'afficher, sous Linux puis sous Windows :", "To display it, on Linux, then on Windows:", "Para mostrarla, en Linux y luego en Windows:"),
 "dl.sys": ("Système d'exploitation", "Operating system", "Sistema operativo"),
}
APP = ("Notre système basé sur Debian, avec le bureau Cinnamon et les applications Laurzya déjà installées.",
       "Our Debian-based system, with the Cinnamon desktop and the Laurzya apps already installed.",
       "Nuestro sistema basado en Debian, con el escritorio Cinnamon y las aplicaciones Laurzya ya instaladas.")
MAIL = ((" Priorité aux utilisateurs de Laurzya Linux, en construction.", " Priorité aux utilisateurs de Laurzya Linux."),
        (" Priority goes to users of Laurzya Linux, under construction.", " Priority goes to users of Laurzya Linux."),
        (" Prioridad para los usuarios de Laurzya Linux, en construcción.", " Prioridad para los usuarios de Laurzya Linux."))
s = lambda c: f'data-i18n="{c}">{T[c][0]}'

js = lire(f"{W}/js/site.js")
i = iter(range(3)); js, n = re.subn(r'"linux\.note":"[^"]*"', lambda m, i=i: (lambda k: ",".join('"%s":"%s"' % (c, v[k]) for c, v in T.items()))(next(i)), js)
a = iter(APP); js, m = re.subn(r'"app\.linux":"[^"]*"', lambda _: '"app.linux":"%s"' % next(a), js)
if (n, m) != (3, 3): sys.exit(f"textes : {n} et {m}")
for x, y in MAIL: js = change(js, x, y)
ecrire(f"{W}/js/site.js", js)

h = lire(f"{W}/linux.html")
h = change(h, '<p class="ver"><span class="pill" data-i18n="soon">En construction</span></p>', f'<p class="ver"><span {s("iso.i")}</span></p>')
h, n = re.subn(r'<p class="soonnote" data-i18n="linux\.note">[^<]*</p>',
    f'<div class="btns" id="telecharger"><a class="btn primary" href="{URL}" {s("iso.b")}</a></div>', h)
if n != 1: sys.exit("note de la page Laurzya Linux")
bloc = (f'<h2 {s("iso.g")}</h2><ol class="feat etapes">' + "".join(f'<li {s("iso.%d" % k)}</li>' for k in (1, 2, 3, 4)) + "</ol>"
        f'<h2 {s("iso.v")}</h2><p {s("iso.vt")}</p><pre class="sha">{SHA}</pre><p {s("iso.vc")}</p>'
        f'<pre class="sha">sha256sum {NOM}\ncertutil -hashfile {NOM} SHA256</pre>')
h = change(h, '<p class="credit">', bloc + '<p class="credit">')
ecrire(f"{W}/linux.html", h)

t = lire(f"{W}/telechargements.html")
art = re.findall(r'<article class="card app soon"><div class="ah"><img src="img/logo-laurzya\.svg.*?</article>', t, re.S)
if len(art) != 1: sys.exit("carte Laurzya Linux")
c = change(art[0], 'card app soon', 'card app')
c = change(c, '<span class="pill" data-i18n="soon">En construction</span>', f'<span {s("iso.i")}</span>')
c = re.sub(r'(data-i18n="app\.linux">)[^<]*', lambda m: m[1] + APP[0], c)
c = change(c, "</article>", f'<div class="btns"><a class="btn primary" href="{URL}" {s("iso.b")}</a></div></article>')
t = change(t, art[0], "")
t = change(t, '<section id="soon">', f'<section id="linux"><h2 {s("dl.sys")}</h2><div class="grid">{c}</div></section><section id="soon">')
ecrire(f"{W}/telechargements.html", t)

x = lire(f"{W}/index.html")
x = re.sub(r'<a class="mini soon" href="linux\.html">(.*?) <em data-i18n="soon">En construction</em></span>', r'<a class="mini" href="linux.html">\1</span>', x)
if 'class="mini" href="linux.html"' not in x: sys.exit("accueil")
ecrire(f"{W}/index.html", x)

css = lire(f"{W}/css/site.css")
ecrire(f"{W}/css/site.css", css + "\n.etapes{counter-reset:e}.etapes li{counter-increment:e}.etapes li::before{content:counter(e);width:20px;height:20px;left:11px;top:11px;color:#fff;font-size:.75rem;font-weight:700;display:flex;align-items:center;justify-content:center}"
       ".sha{background:#0f1724;color:#e6ecf3;padding:12px 16px;border-radius:10px;font-size:.85rem;white-space:pre-wrap;overflow-wrap:anywhere;max-width:75ch}\n")
for f in glob.glob(f"{W}/*.html"):
    p = lire(f)
    for a, b in MAIL[:1]: p = p.replace(a, b)
    ecrire(f, re.sub(r"\?v=[0-9a-z]+", "?v=" + V, p))
print("ok")
