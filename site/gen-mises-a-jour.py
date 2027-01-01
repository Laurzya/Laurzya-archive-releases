#!/usr/bin/python3 -I
# Page Laurzya Linux : les mises à jour, à appliquer sur laurzya-site-20261231-j.
# Usage : gen-mises-a-jour.py <dossier du site> [--menu]
# --menu ajoute la phrase sur le menu de démarrage : seulement quand elle est vérifiée.
import re, json, glob, sys
W, V, MENU = sys.argv[1], "20270101c", "--menu" in sys.argv
T = {
"maj.h": ("Une installation, puis des mises à jour", "Install once, then just update", "Una instalación y después actualizaciones"),
"maj.p1": ("Une seule installation suffit. Les mises à jour signées se font toutes seules, peu après le démarrage, ou dès que vous tapez « zya update ». Un fond d'écran que vous avez choisi n'est jamais remplacé.",
 "You only install it once. Signed updates run on their own, shortly after startup, or as soon as you type “zya update”. A wallpaper you have chosen is never replaced.",
 "Basta con una sola instalación. Las actualizaciones firmadas se hacen solas, poco después del arranque, o en cuanto usted escribe «zya update». Un fondo de pantalla que usted haya elegido nunca se reemplaza."),
"maj.p2": ("Laurzya Linux suit le rythme de Debian 13 : à chaque nouvelle version intermédiaire, son numéro change et le fruit reste le même. Après la 1.0 Ananas viendront la 1.1, la 1.2, et ainsi de suite. Une nouvelle ISO ne sera proposée que pour de gros changements.",
 "Laurzya Linux follows the pace of Debian 13: with each new point release, its number changes and the fruit stays the same. After 1.0 Ananas (pineapple) come 1.1, 1.2 and so on. A new ISO will only be offered for major changes.",
 "Laurzya Linux sigue el ritmo de Debian 13: con cada nueva versión intermedia, su número cambia y la fruta sigue siendo la misma. Después de la 1.0 Ananas (piña) vendrán la 1.1, la 1.2, y así sucesivamente. Solo se ofrecerá una nueva ISO cuando haya grandes cambios."),
"linux.nom": ("Les grandes versions suivantes porteront le nom d'autres fruits exotiques.",
 "The next major versions will be named after other exotic fruits.",
 "Las siguientes versiones principales llevarán el nombre de otras frutas exóticas."),
# Sans répéter l'introduction ni la partie sur les mises à jour
"linux.f1": ("Une base réputée pour sa stabilité et sa sécurité.", "A foundation known for its stability and security.", "Una base reconocida por su estabilidad y su seguridad."),
"linux.f2": ("Un bureau familier, proche de celui de Windows. Plus léger : MATE s'ajoute avec « zya install mate ».", "A familiar desktop, close to the Windows one. Lighter option: add MATE with “zya install mate”.", "Un escritorio familiar, parecido al de Windows. Más ligero: MATE se añade con «zya install mate»."),
"linux.f6": ("Pare-feu actif dès l'installation.", "Firewall on from the start.", "Cortafuegos activo desde la instalación."),
}
if MENU: T["maj.p3"] = ("Dès la première mise à jour, le menu de démarrage affiche le numéro de votre version.", "From the first update on, the boot menu shows your version number.", "Desde la primera actualización, el menú de arranque muestra el número de su versión.")
def lire(p): return open(p, encoding="utf-8").read()
def ecrire(p, s): open(p, "w", encoding="utf-8").write(s)
j = lire(f"{W}/js/site.js")
for k, v in T.items():
    it = iter(v)
    if f'"{k}":"' in j: j, n = re.subn(r'"%s":"(?:[^"\\]|\\.)*"' % re.escape(k), lambda m: json.dumps(k) + ":" + json.dumps(next(it), ensure_ascii=False), j)
    else: j, n = re.subn(r'(?m)^((?:fr|en|es):\{)', lambda m: m[1] + json.dumps(k) + ":" + json.dumps(next(it), ensure_ascii=False) + ",", j)
    assert n == 3, (k, n)
ecrire(f"{W}/js/site.js", j)
h = lire(f"{W}/linux.html")
# Le nom des versions descend dans la partie sur les mises à jour ; l'icône d'installation est déjà dans les étapes
h, n = re.subn(r'<li[^>]*data-i18n="linux\.nom">[^<]*</li>', "", h); assert n == 1, n
h, n = re.subn(r'<li[^>]*data-i18n="linux\.f5">[^<]*</li>', "", h); assert n == 1, n
bloc = f'<h2 data-i18n="maj.h">{T["maj.h"][0]}</h2>' + "".join(f'<p data-i18n="{k}">{T[k][0]}</p>' for k in ("maj.p1", "maj.p2", "maj.p3", "linux.nom") if k in T)
h, n = re.subn(r'(?=<h2 data-i18n="iso\.g">)', lambda m: bloc, h); assert n == 1, n
for k in ("linux.f1", "linux.f2", "linux.f6"):
    h, n = re.subn(r'(data-i18n="%s">)[^<]*' % re.escape(k), lambda m: m[1] + T[k][0], h); assert n == 1, (k, n)
ecrire(f"{W}/linux.html", h)
for f in glob.glob(f"{W}/*.html"): ecrire(f, re.sub(r"\?v=[0-9a-z]+", "?v=" + V, lire(f)))
