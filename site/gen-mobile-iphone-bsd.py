#!/usr/bin/python3 -I
# Laurzya Mobile : essayée avec un vrai iPhone sous OpenBSD et FreeBSD (29/12/2026). Usage : gen-mobile-iphone-bsd.py <dossier du site 20261229-studio-mobile>
import sys, glob
W = sys.argv[1]; V_OLD, V = "v=20261229-studio-mobile", "v=20261229-b"
T = [
 ("Sous FreeBSD et OpenBSD, l'application a été essayée avec des téléphones simulés, pas encore avec de vrais, et la mise à jour d'iOS n'y est pas disponible.",
  "Sous FreeBSD et OpenBSD, l'application a été essayée avec un vrai iPhone, et seulement avec un téléphone Android simulé. La mise à jour d'iOS n'y est pas disponible."),
 ("On FreeBSD and OpenBSD, the app was tested with simulated phones, not yet with real ones, and the iOS update is not available there.",
  "On FreeBSD and OpenBSD, the app was tested with a real iPhone, and only with a simulated Android phone. The iOS update is not available there."),
 ("En FreeBSD y OpenBSD, la aplicación se ha probado con teléfonos simulados, todavía no con reales, y la actualización de iOS no está disponible.",
  "En FreeBSD y OpenBSD, la aplicación se ha probado con un iPhone real, y solo con un teléfono Android simulado. La actualización de iOS no está disponible."),
]
def edit(p, n):
    s = open(p, encoding="utf-8").read()
    for a, b in T[:n]:
        if s.count(a) != 1: sys.exit(f"{s.count(a)} fois dans {p} : {a[:60]}")
        s = s.replace(a, b)
    open(p, "w", encoding="utf-8").write(s)
edit(f"{W}/js/site.js", 3); edit(f"{W}/mobile.html", 1)
for f in glob.glob(f"{W}/*.html"):
    s = open(f, encoding="utf-8").read(); open(f, "w", encoding="utf-8").write(s.replace(V_OLD, V).replace("laurzya-capture-2.5.2.tgz", "laurzya-capture-2.5.3.tgz"))
print("ok")
