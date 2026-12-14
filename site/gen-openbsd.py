#!/usr/bin/python3 -I
# Mention « Fonctionne sous OpenBSD · paquet bientôt » (Mail, Remote, Capture). Usage : gen-openbsd.py <dossier du site>
import re, sys, json, glob, os
W = sys.argv[1]
V_OLD, V = "20261214-1400", "20261214-1600"
APPS = ["mail", "remote", "capture"]
def rd(p): return open(f"{W}/{p}", encoding="utf-8").read()
def wr(p, s): open(f"{W}/{p}", "w", encoding="utf-8").write(s)
T = {
 "app.obsd": ("Fonctionne sous OpenBSD · paquet bientôt", "Works on OpenBSD · package coming soon", "Funciona en OpenBSD · paquete próximamente"),
 "app.obsdmore": ("En savoir plus", "Learn more", "Más información"),
}
CHG = {
 "bsd.4": ("OpenBSD 8.0 : Laurzya Mail, Remote et Capture fonctionnent sous OpenBSD (essais réussis). Le paquet OpenBSD arrive bientôt : rien n'est encore proposé au téléchargement. Laurzya Scan et Laurzya Drive sont encore en cours d'essai.",
           "OpenBSD 8.0: Laurzya Mail, Remote and Capture work on OpenBSD (successful tests). The OpenBSD package is coming soon: nothing is available for download yet. Laurzya Scan and Laurzya Drive are still being tested.",
           "OpenBSD 8.0: Laurzya Mail, Remote y Capture funcionan en OpenBSD (pruebas superadas). El paquete para OpenBSD llegará pronto: todavía no hay nada para descargar. Laurzya Scan y Laurzya Drive siguen en pruebas."),
}
q = lambda t: json.dumps(t, ensure_ascii=False)
js = rd("js/site.js")
if '"app.obsd"' in js: sys.exit("deja applique")
starts = [m.start() for m in re.finditer(r"\n(fr|en|es):\{", js)] + [len(js)]
if len(starts) != 4: sys.exit("dictionnaire inattendu")
parts = [js[:starts[0]]] + [js[starts[i]:starts[i+1]] for i in range(3)] + [js[starts[3]:]]
for li in range(3):
    p = parts[1+li]
    for k, v in CHG.items():
        r = re.compile(r'"%s":"(?:[^"\\]|\\.)*"' % re.escape(k))
        if not r.search(p): sys.exit(f"clé absente {k}")
        p = r.sub(lambda m: f'"{k}":{q(v[li])}', p, count=1)
    head = re.match(r"\n(fr|en|es):\{", p).group(0)
    p = head + ",".join(f'"{k}":{q(v[li])}' for k, v in T.items()) + "," + p[len(head):]
    parts[1+li] = p
wr("js/site.js", "".join(parts))

note = (f'<p class="dlnote obsd"><span data-i18n="app.obsd">{T["app.obsd"][0]}</span> '
        f'<a href="telechargements.html#openbsd" data-i18n="app.obsdmore">{T["app.obsdmore"][0]}</a></p>')
# Téléchargements : sous les boutons des 3 cartes + ancre sur le paragraphe OpenBSD
s = rd("telechargements.html")
for a in APPS:
    m = re.search(r'(<article class="card app" id="%s">.*?<div class="btns">.*?</div>)(</article>)' % a, s, re.S)
    if not m: sys.exit(f"carte {a} introuvable")
    s = s[:m.start()] + m.group(1) + note + m.group(2) + s[m.end():]
if s.count('<p data-i18n="bsd.4">') != 1: sys.exit("paragraphe bsd.4 introuvable")
s = s.replace('<p data-i18n="bsd.4">', '<p id="openbsd" data-i18n="bsd.4">')
s = re.sub(r'(data-i18n="bsd.4">)[^<]*', lambda m: m.group(1) + CHG["bsd.4"][0], s)
wr("telechargements.html", s)
# pages des applis : après la note FreeBSD propre à l'appli
for a in APPS:
    f = a + ".html"; s = rd(f)
    k = f'<p class="dlnote" data-i18n="{a}.bsd">'
    if s.count(k) != 1: sys.exit(f"note FreeBSD introuvable dans {f}")
    j = s.index("</p>", s.index(k)) + 4
    wr(f, s[:j] + note + s[j:])
# style + numéro anti-cache
for f in sorted(glob.glob(f"{W}/*.html")):
    n = os.path.basename(f); s = rd(n); wr(n, s.replace("?v=" + V_OLD, "?v=" + V))
print("OK")
