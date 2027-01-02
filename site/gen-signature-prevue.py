#!/usr/bin/python3 -I
# Téléchargements : la signature pour Windows et macOS est prévue. À appliquer sur laurzya-site-20270101-g.
# Usage : gen-signature-prevue.py <dossier du site>
import re, json, glob, sys
W, V = sys.argv[1], "20270102a"
T = ("La signature des applications pour Windows et macOS est prévue prochainement.",
 "Signing of the Windows and macOS apps is planned soon.",
 "La firma de las aplicaciones para Windows y macOS está prevista próximamente.")
def lire(p): return open(p, encoding="utf-8").read()
def ecrire(p, s): open(p, "w", encoding="utf-8").write(s)
it = iter(T)
j, n = re.subn(r'(?m)^((?:fr|en|es):\{)', lambda m: m[1] + '"sig.3":' + json.dumps(next(it), ensure_ascii=False) + ",", lire(f"{W}/js/site.js")); assert n == 3, n
ecrire(f"{W}/js/site.js", j)
t, n = re.subn(r'<p data-i18n="sig\.2">[^<]*</p>', lambda m: m[0] + f'<p data-i18n="sig.3">{T[0]}</p>', lire(f"{W}/telechargements.html")); assert n == 1, n
ecrire(f"{W}/telechargements.html", t)
for f in glob.glob(f"{W}/*.html"): ecrire(f, re.sub(r"\?v=[0-9a-z]+", "?v=" + V, lire(f)))
