#!/usr/bin/python3 -I
# Page Laurzya Linux : Cinnamon à la place de MATE (30/12/2026). Usage : gen-linux-cinnamon.py <dossier du site 20261229-d> [capture.webp]
import sys, glob, re, shutil
W = sys.argv[1]; V_OLD, V = "v=20261229-d", "v=20261230"
def lire(p): return open(p, encoding="utf-8").read()
def ecrire(p, s): open(p, "w", encoding="utf-8").write(s)
T = {
 "linux.lead": ("Notre système d'exploitation basé sur Debian, avec le bureau Cinnamon et son menu en bas : simple, facile à prendre en main et prêt à l'emploi.",
                "Our operating system based on Debian, with the Cinnamon desktop and its menu at the bottom: simple, easy to learn and ready to use.",
                "Nuestro sistema operativo basado en Debian, con el escritorio Cinnamon y su menú abajo: sencillo, fácil de usar y listo para usar."),
 "linux.f2": ("Bureau Cinnamon, avec une barre et un menu en bas, comme sur Windows. Plus léger : MATE s'ajoute avec « zya install mate ».",
              "Cinnamon desktop, with a bar and a menu at the bottom, like Windows. Lighter option: add MATE with “zya install mate”.",
              "Escritorio Cinnamon, con una barra y un menú abajo, como en Windows. Más ligero: MATE se añade con «zya install mate»."),
 "linux.f6": ("Mises à jour du système et des applications en une seule commande : « zya update ». Pare-feu actif dès l'installation.",
              "System and app updates with a single command: “zya update”. Firewall on from the start.",
              "Actualizaciones del sistema y de las aplicaciones con un solo comando: «zya update». Cortafuegos activo desde la instalación."),
}
js = lire(f"{W}/js/site.js"); h = lire(f"{W}/linux.html")
for cle, v in T.items():
    i = iter(v); js, n = re.subn(r'"%s":"[^"]*"' % re.escape(cle), lambda m: '"%s":"%s"' % (cle, next(i)), js)
    h, k = re.subn(r'(?<=data-i18n="%s">)[^<]*' % re.escape(cle), lambda m: v[0], h)
    if (n, k) != (3, 1): sys.exit(f"{cle} : {n} et {k} fois")
ecrire(f"{W}/js/site.js", js); ecrire(f"{W}/linux.html", h)
# Page Téléchargements : même correction
for f in (f"{W}/js/site.js", f"{W}/telechargements.html"):
    t = lire(f); n = 0
    for a, b in (("avec le bureau MATE. Elle", "avec le bureau Cinnamon. Elle"), ("with the MATE desktop. Coming", "with the Cinnamon desktop. Coming"), ("con el escritorio MATE. Llega", "con el escritorio Cinnamon. Llega")):
        n += t.count(a); t = t.replace(a, b)
    if n != (3 if f.endswith("js") else 1): sys.exit(f"{f} : {n} fois")
    ecrire(f, t)
if len(sys.argv) > 2: shutil.copy(sys.argv[2], f"{W}/img/shot-linux.webp")
for f in glob.glob(f"{W}/*.html"): ecrire(f, lire(f).replace(V_OLD, V))
print("ok")
