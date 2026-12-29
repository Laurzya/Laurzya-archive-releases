#!/usr/bin/python3 -I
# Laurzya Security sur les quatre systèmes et Laurzya Studio pour Windows (29/12/2026). Usage : gen-windows-security.py <dossier du site 20261229-b>
import sys, glob
W = sys.argv[1]; V_OLD, V = "v=20261229-b", "v=20261229-c"
def edit(p, T):
    s = open(p, encoding="utf-8").read()
    for a, b in T:
        if s.count(a) != 1: sys.exit(f"{s.count(a)} fois dans {p} : {a[:60]}")
        s = s.replace(a, b)
    open(p, "w", encoding="utf-8").write(s)
bsd = ("Sous FreeBSD, l'application s'appelle encore Laurzya Scan et n'a pas l'onglet « Sécurité ».", "Sous FreeBSD, l'application n'a pas l'onglet « Sécurité ».")
f7 = ("Disponible pour Linux (Debian et Fedora) et OpenBSD 8.0. Sous FreeBSD 15.1, l'application porte encore son ancien nom, Laurzya Scan.", "Disponible pour Linux (Debian et Fedora), FreeBSD 15.1 et OpenBSD 8.0.")
b1 = ("Security (encore appelée Laurzya Scan) et Drive", "Security et Drive")
b3 = ("Laurzya Scan utilise chkrootkit au lieu", "Laurzya Security utilise chkrootkit au lieu")
edit(f"{W}/js/site.js", [bsd, f7, b1, b3,
 ("On FreeBSD, the app is still called Laurzya Scan and has no “Security” tab.", "On FreeBSD, the app has no “Security” tab."),
 ("Available for Linux (Debian and Fedora) and OpenBSD 8.0. On FreeBSD 15.1, the app still has its former name, Laurzya Scan.", "Available for Linux (Debian and Fedora), FreeBSD 15.1 and OpenBSD 8.0."),
 ("Security (still called Laurzya Scan) and Drive", "Security and Drive"), ("Laurzya Scan uses chkrootkit instead", "Laurzya Security uses chkrootkit instead"),
 ("En FreeBSD, la aplicación todavía se llama Laurzya Scan y no tiene la pestaña «Seguridad».", "En FreeBSD, la aplicación no tiene la pestaña «Seguridad»."),
 ("Disponible para Linux (Debian y Fedora) y OpenBSD 8.0. En FreeBSD 15.1, la aplicación conserva su antiguo nombre, Laurzya Scan.", "Disponible para Linux (Debian y Fedora), FreeBSD 15.1 y OpenBSD 8.0."),
 ("Security (todavía llamada Laurzya Scan) y Drive", "Security y Drive"), ("Laurzya Scan usa chkrootkit en lugar", "Laurzya Security usa chkrootkit en lugar"),
])
edit(f"{W}/scan.html", [bsd, f7])
mac = '<a class="btn%s mac" data-mac="studio" href="telechargements/laurzya-studio_latest_universal.dmg" style="display:none">Mac · .dmg</a>'
win = '<a class="btn%s win" href="telechargements/laurzya-studio_latest_x64-setup.exe">Windows 11 · .exe</a>'
edit(f"{W}/telechargements.html", [b1, b3, (mac % "", (mac + win) % ("", ""))])
edit(f"{W}/studio.html", [(mac % " primary", (mac + win) % (" primary", " primary")),
 ('<p class="dlnote" data-i18n="app.nowin">Pas de version Windows.</p>', '<p class="dlnote"><span data-i18n="app.winnote">Windows : Windows 10 LTS et Windows 11 (64 bits).</span> <a href="telechargements.html#windows" data-i18n="app.help">Aide à l\'installation</a></p>')])
for f in glob.glob(f"{W}/*.html"):
    s = open(f, encoding="utf-8").read(); open(f, "w", encoding="utf-8").write(s.replace(V_OLD, V))
print("ok")
