#!/usr/bin/python3 -I
# Page Laurzya Linux : cadre de téléchargement avec l'ananas, en haut de la page, et mention « Debian 13 Stable » (FR / EN / ES).
# Usage : gen-ananas-stable.py <dossier du site 20261231-d> <nouvelle étiquette>
import sys, glob, re
W, V = sys.argv[1], sys.argv[2]
def lire(p): return open(p, encoding="utf-8").read()
def ecrire(p, s): open(p, "w", encoding="utf-8").write(s)
def change(s, a, b, n=1):
    if s.count(a) != n: sys.exit(f"{s.count(a)} fois au lieu de {n} : {a[:90]}")
    return s.replace(a, b)
TEXTES = [("exploitation basé sur Debian, avec", "exploitation basé sur Debian 13 Stable, avec"),
 ("Basé sur Debian 13, réputé", "Basé sur Debian 13 Stable, réputé"),
 ("Notre système basé sur Debian, avec", "Notre système basé sur Debian 13 Stable, avec"),
 ("Our operating system based on Debian, with", "Our operating system based on Debian 13 Stable, with"),
 ("Based on Debian 13, known", "Based on Debian 13 Stable, known"),
 ("Our Debian-based system, with", "Our system based on Debian 13 Stable, with"),
 ("sistema operativo basado en Debian, con", "sistema operativo basado en Debian 13 Stable, con"),
 ("Basado en Debian 13, conocido", "Basado en Debian 13 Stable, conocido"),
 ("Nuestro sistema basado en Debian, con", "Nuestro sistema basado en Debian 13 Stable, con")]
j = lire(f"{W}/js/site.js")
for a, b in TEXTES: j = change(j, a, b)
ecrire(f"{W}/js/site.js", j)
for p, k in (("linux", (0, 1)), ("telechargements", (2,))):
    h = lire(f"{W}/{p}.html")
    for i in k: h = change(h, *TEXTES[i])
    ecrire(f"{W}/{p}.html", h)
h = lire(f"{W}/linux.html")
m = re.search(r'<div class="btns" id="telecharger">(<a .*?</a>)</div>', h)
h = change(h, m[0], "")
bloc = f'<div class="isobox" id="telecharger"><img src="img/ananas.svg?v={V}" alt="" width="84" height="84"><div>{m[1]}<p>Laurzya Linux 1.0 Ananas · Debian 13 Stable</p></div></div>'
h = change(h, '<img class="bigshot"', bloc + '<img class="bigshot"')
ecrire(f"{W}/linux.html", h)
c = lire(f"{W}/css/site.css")
ecrire(f"{W}/css/site.css", c + ".isobox{display:flex;align-items:center;gap:20px;margin:22px 0;padding:18px 22px;border:1px solid #b9cdf7;border-radius:16px;background:linear-gradient(135deg,#fff,#eef3ff)}.isobox img{flex:none}.isobox .btn{font-size:1.15rem;padding:14px 28px}.isobox p{margin:.6em 0 0;color:var(--muted);font-weight:600;font-size:.92rem}@media(max-width:560px){.isobox{gap:12px;padding:14px}.isobox img{width:56px;height:56px}.isobox .btn{font-size:1rem;padding:12px 16px}}\n")
for f in glob.glob(f"{W}/*.html"): ecrire(f, re.sub(r"\?v=[0-9a-z]+", "?v=" + V, lire(f)))
print("ok")
