#!/usr/bin/python3 -I
# Téléchargements : la commande zya dans la partie Debian ; l'ancien nom de Laurzya Security disparaît. À appliquer sur laurzya-site-20270101-e.
# Usage : gen-zya.py <dossier du site>
import re, json, glob, sys
W, V = sys.argv[1], "20270101g"
REP = {
"rep.z": ("Vous êtes sous Laurzya Linux ?", "Using Laurzya Linux?", "¿Usa Laurzya Linux?"),
"rep.z0": ("Les applications sont déjà installées.", "The apps are already installed.", "Las aplicaciones ya están instaladas."),
"rep.z1": ("Pour tout mettre à jour :", "To update everything:", "Para actualizarlo todo:"),
"rep.z2": ("Pour installer une application :", "To install an app:", "Para instalar una aplicación:"),
}
def lire(p): return open(p, encoding="utf-8").read()
def ecrire(p, s): open(p, "w", encoding="utf-8").write(s)
ANCIEN = r" (?:Avant :|Formerly|Antes:) Laurzya Scan\."
j = lire(f"{W}/js/site.js")
for k, v in REP.items():
    it = iter(v); j, n = re.subn(r'(?m)^((?:fr|en|es):\{)', lambda m: m[1] + json.dumps(k) + ":" + json.dumps(next(it), ensure_ascii=False) + ",", j); assert n == 3, n
j, n = re.subn(ANCIEN, "", j); assert n == 3, n
j, n = re.subn(r'"scan\.old":"(?:[^"\\]|\\.)*",', "", j); assert n == 3, n
ecrire(f"{W}/js/site.js", j)
t = lire(f"{W}/telechargements.html")
t, n = re.subn(ANCIEN, "", t); assert n == 1, n
a = "<pre>sudo apt install laurzya-remote</pre>"; assert t.count(a) == 1
T = {k: f'data-i18n="{k}">{v[0]}' for k, v in REP.items()}
ecrire(f"{W}/telechargements.html", t.replace(a, a + f'<p><strong {T["rep.z"]}</strong> <span {T["rep.z0"]}</span></p><p {T["rep.z1"]}</p><pre>zya update</pre><p {T["rep.z2"]}</p><pre>zya install laurzya-remote</pre>'))
s = lire(f"{W}/scan.html"); s, n = re.subn(r'<p class="dlnote" data-i18n="scan\.old">[^<]*</p>', "", s); assert n == 1, n
ecrire(f"{W}/scan.html", s)
for f in glob.glob(f"{W}/*.html"): ecrire(f, re.sub(r"\?v=[0-9a-z]+", "?v=" + V, lire(f)))
