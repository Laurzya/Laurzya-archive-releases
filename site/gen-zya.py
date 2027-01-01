#!/usr/bin/python3 -I
# Téléchargements : la commande zya dans la partie Debian ; l'ancien nom de Laurzya Security disparaît. À appliquer sur laurzya-site-20270101-e.
# Usage : gen-zya.py <dossier du site>
import re, json, glob, sys
W, V = sys.argv[1], "20270101f"
REP = ("Sous Laurzya Linux, ce dépôt est déjà réglé et ces applications sont déjà installées. Pour en réinstaller une, puis pour tout mettre à jour :",
 "On Laurzya Linux, this repository is already set up and these apps are already installed. To reinstall one, then to update everything:",
 "En Laurzya Linux, este repositorio ya está configurado y estas aplicaciones ya están instaladas. Para reinstalar una y, después, para actualizarlo todo:")
def lire(p): return open(p, encoding="utf-8").read()
def ecrire(p, s): open(p, "w", encoding="utf-8").write(s)
ANCIEN = r" (?:Avant :|Formerly|Antes:) Laurzya Scan\."
j = lire(f"{W}/js/site.js")
it = iter(REP); j, n = re.subn(r'(?m)^((?:fr|en|es):\{)', lambda m: m[1] + '"rep.z":' + json.dumps(next(it), ensure_ascii=False) + ",", j); assert n == 3, n
j, n = re.subn(ANCIEN, "", j); assert n == 3, n
j, n = re.subn(r'"scan\.old":"(?:[^"\\]|\\.)*",', "", j); assert n == 3, n
ecrire(f"{W}/js/site.js", j)
t = lire(f"{W}/telechargements.html")
t, n = re.subn(ANCIEN, "", t); assert n == 1, n
a = "<pre>sudo apt install laurzya-remote</pre>"; assert t.count(a) == 1
ecrire(f"{W}/telechargements.html", t.replace(a, a + f'<p data-i18n="rep.z">{REP[0]}</p><pre>zya install laurzya-remote\nzya update</pre>'))
s = lire(f"{W}/scan.html"); s, n = re.subn(r'<p class="dlnote" data-i18n="scan\.old">[^<]*</p>', "", s); assert n == 1, n
ecrire(f"{W}/scan.html", s)
for f in glob.glob(f"{W}/*.html"): ecrire(f, re.sub(r"\?v=[0-9a-z]+", "?v=" + V, lire(f)))
