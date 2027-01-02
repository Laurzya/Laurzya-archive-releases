#!/usr/bin/python3 -I
# Accueil : le forum est ouvert, plus de « en construction » sur son bouton. À appliquer sur laurzya-site-20270102-b.
# Usage : gen-forum-ouvert.py <dossier du site>
import re, glob, sys
W, V = sys.argv[1], "20270102c"
def lire(p): return open(p, encoding="utf-8").read()
def ecrire(p, s): open(p, "w", encoding="utf-8").write(s)
j = lire(f"{W}/js/site.js")
for a, b in (("Voir le forum (en construction)", "Voir le forum"), ("See the forum (under construction)", "See the forum"), ("Ver el foro (en construcción)", "Ver el foro")):
    assert j.count(a) == 1, a; j = j.replace(a, b)
ecrire(f"{W}/js/site.js", j)
h = lire(f"{W}/index.html"); h, n = re.subn(r'(data-i18n="hero\.forum">)[^<]*', r"\1Voir le forum", h); assert n == 1, n
ecrire(f"{W}/index.html", h)
for f in glob.glob(f"{W}/*.html"): ecrire(f, re.sub(r"\?v=[0-9a-z]+", "?v=" + V, lire(f)))
