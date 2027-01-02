#!/usr/bin/python3 -I
# Accueil : « Pourquoi Laurzya ? » et l'hommage à Tux. À appliquer sur laurzya-site-20270102-a.
# Usage : gen-pourquoi.py <dossier du site> <pingouin.webp>
import re, json, glob, shutil, sys
W, IMG, V = sys.argv[1], sys.argv[2], "20270102b"
T = {
"why.t": ("Pourquoi Laurzya ?", "Why Laurzya?", "¿Por qué Laurzya?"),
"why.d": ("Tout est parti d'une envie : ne plus utiliser Windows, et être à l'aise au quotidien sur Linux Debian Stable et OpenBSD. Il manquait des applications simples, alors nous les avons créées. Nous avons ensuite décidé de les partager, et la plupart sont gratuites.",
 "It all started with a wish: to stop using Windows and feel at home every day on Linux Debian Stable and OpenBSD. Simple apps were missing, so we made them. We then decided to share them, and most of them are free.",
 "Todo empezó con un deseo: dejar de usar Windows y sentirse a gusto cada día en Linux Debian Stable y OpenBSD. Faltaban aplicaciones sencillas, así que las creamos. Después decidimos compartirlas, y la mayoría son gratuitas."),
"why.p": ("Et le pingouin ?", "And the penguin?", "¿Y el pingüino?"),
"why.p2": ("C'est un hommage à Tux, la mascotte de Linux, notre système principal.", "It is a tribute to Tux, the mascot of Linux, our main system.", "Es un homenaje a Tux, la mascota de Linux, nuestro sistema principal."),
}
def lire(p): return open(p, encoding="utf-8").read()
def ecrire(p, s): open(p, "w", encoding="utf-8").write(s)
j = lire(f"{W}/js/site.js")
for k, v in T.items():
    it = iter(v); j, n = re.subn(r'(?m)^((?:fr|en|es):\{)', lambda m: m[1] + json.dumps(k) + ":" + json.dumps(next(it), ensure_ascii=False) + ",", j); assert n == 3, n
ecrire(f"{W}/js/site.js", j)
shutil.copyfile(IMG, f"{W}/img/pingouin.webp")
ecrire(f"{W}/css/site.css", lire(f"{W}/css/site.css").rstrip("\n") + "\n/* Accueil : pourquoi Laurzya */\n.why{display:flex;align-items:center;gap:26px;margin:28px 0 20px}.why img{flex:none;width:138px;height:140px}.why h2{margin:0 0 .4em}.why p{margin:0;color:var(--muted);max-width:75ch}.why p+p{margin-top:.8em}.why strong{color:var(--text,#15202b)}@media(max-width:800px){.why{flex-direction:column;align-items:flex-start;gap:14px}.why img{width:99px;height:100px}}\n")
E_ = {k: f'data-i18n="{k}">{v[0]}' for k, v in T.items()}
b = f'<section class="card why" id="pourquoi"><img src="img/pingouin.webp?v={V}" alt="" width="138" height="140"><div><h2 {E_["why.t"]}</h2><p {E_["why.d"]}</p><p><strong {E_["why.p"]}</strong> <span {E_["why.p2"]}</span></p></div></section>'
h = lire(f"{W}/index.html"); a = '<section class="three quatre">'; assert h.count(a) == 1
ecrire(f"{W}/index.html", h.replace(a, b + a))
for f in glob.glob(f"{W}/*.html"): ecrire(f, re.sub(r"\?v=[0-9a-z]+", "?v=" + V, lire(f)))
