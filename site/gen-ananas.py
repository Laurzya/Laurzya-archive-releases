#!/usr/bin/python3 -I
# Nom « Laurzya Linux 1.0 Ananas » et son dessin (31/12/2026). Usage : gen-ananas.py <dossier du site 20261230-b> <ananas.svg>
import sys, glob, re, shutil
W = sys.argv[1]; V_OLD, V = "v=20261230", "v=20261231"
def lire(p): return open(p, encoding="utf-8").read()
def ecrire(p, s): open(p, "w", encoding="utf-8").write(s)
def change(s, a, b):
    if s.count(a) != 1: sys.exit(f"{s.count(a)} fois : {a}")
    return s.replace(a, b)
N = ("La première version s'appelle 1.0 Ananas. Les suivantes porteront le nom d'autres fruits exotiques.",
     "The first version is called 1.0 Ananas (pineapple). The next ones will be named after other exotic fruits.",
     "La primera versión se llama 1.0 Ananas (piña). Las siguientes llevarán el nombre de otras frutas exóticas.")
js = lire(f"{W}/js/site.js"); i = iter(N)
js, n = re.subn(r'"linux.f1":"', lambda m: '"linux.nom":"%s",' % next(i) + m.group(0), js)
if n != 3: sys.exit(f"linux.nom : {n}")
ecrire(f"{W}/js/site.js", js)
IMG = '<img class="fruit" src="img/ananas.svg?%s" alt="" width="%d" height="%d">'
NOM = 'Laurzya Linux <span class="vlinux">1.0 <b>Ananas</b></span>'
h = lire(f"{W}/linux.html")
h = change(h, "<h1>Laurzya Linux</h1>", "<h1>" + NOM + IMG % (V_OLD, 44, 44) + "</h1>")
h = change(h, '<ul class="feat"><li data-i18n="linux.f1">', '<ul class="feat"><li data-i18n="linux.nom">%s</li><li data-i18n="linux.f1">' % N[0])
ecrire(f"{W}/linux.html", h)
t = lire(f"{W}/telechargements.html")
ecrire(f"{W}/telechargements.html", change(t, "<h3>Laurzya Linux</h3>", "<h3>" + NOM + IMG % (V_OLD, 26, 26) + "</h3>"))
c = lire(f"{W}/css/site.css")
ecrire(f"{W}/css/site.css", c + "\n.vlinux{white-space:nowrap}.vlinux b{color:#2f8a22}.fruit{display:inline-block;vertical-align:-.2em;margin-left:.3em}\n")
shutil.copy(sys.argv[2], f"{W}/img/ananas.svg")
for f in glob.glob(f"{W}/*.html"): ecrire(f, lire(f).replace(V_OLD, V))
print("ok")
