#!/usr/bin/python3 -I
# Confidentialité (statistiques générales de Cloudflare), FreeBSD 15.1 et 15.2, année 2027. À appliquer sur laurzya-site-20270101-d.
# Usage : gen-freebsd-152.py <dossier du site>
import re, glob, sys
W, V = sys.argv[1], "20270101e"
SUIVI = (
 ("Ce site n'utilise ni cookie de suivi, ni outil de statistiques, ni publicité.", "Ce site n'utilise ni cookie de suivi, ni publicité, et ne crée aucun profil des visiteurs. Cloudflare, qui protège le site, nous fournit des statistiques générales, comme le nombre de visites ou les pays."),
 ("This website uses no tracking cookies, no analytics tools and no advertising.", "This website uses no tracking cookies and no advertising, and builds no visitor profiles. Cloudflare, which protects the site, gives us general statistics, such as the number of visits or the countries."),
 ("Este sitio no usa cookies de rastreo, herramientas de estadísticas ni publicidad.", "Este sitio no usa cookies de rastreo ni publicidad, y no crea ningún perfil de los visitantes. Cloudflare, que protege el sitio, nos facilita estadísticas generales, como el número de visitas o los países."),
)
def lire(p): return open(p, encoding="utf-8").read()
def ecrire(p, s): open(p, "w", encoding="utf-8").write(s)
def bsd(s, et):
    s = re.sub(r"(Debian[^()<\"]*\), )FreeBSD 15\.1(?! (?:et|and|y) 15)", lambda m: f"{m[1]}FreeBSD (15.1 {et} 15.2)", s)  # dans une liste de systèmes
    return re.sub(r"FreeBSD 15\.1(?! (?:et|and|y) 15)", f"FreeBSD 15.1 {et} 15.2", s)
j = lire(f"{W}/js/site.js").split("\n"); vu = 0
for i, l in enumerate(j):
    m = re.match(r"(fr|en|es):\{", l)
    if not m: continue
    n = ("fr", "en", "es").index(m[1]); a, b = SUIVI[n]
    assert l.count(a) == 1, m[1]
    j[i] = bsd(l.replace(a, b), ("et", "and", "y")[n]); vu += 1
assert vu == 3; ecrire(f"{W}/js/site.js", "\n".join(j))
for f in glob.glob(f"{W}/*.html"):
    s = bsd(lire(f), "et")
    if f.endswith("/confidentialite.html"): assert s.count(SUIVI[0][0]) == 1; s = s.replace(*SUIVI[0])
    assert "© 2026 Laurzya" in s, f
    s = s.replace("© 2026 Laurzya", "© 2027 Laurzya")
    ecrire(f, re.sub(r"\?v=[0-9a-z]+", "?v=" + V, s))
