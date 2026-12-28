#!/usr/bin/python3 -I
# Boutons FreeBSD et OpenBSD de Laurzya Boot 1.3.0, et mises à jour intégrées sous OpenBSD.
# Usage : gen-boot-bsd.py <dossier du site 20261227-openbsd>
import re, sys, json, glob, os
W = sys.argv[1]
V_OLD, V = "20261227-1600", "20261228-1500"
def rd(p): return open(f"{W}/{p}", encoding="utf-8").read()
def wr(p, s): open(f"{W}/{p}", "w", encoding="utf-8").write(s)
# Remplacements dans les textes existants : (clé, avant, après) pour chaque langue
SUB = {
 "bsd.1": (("Capture, Scan et Drive", "Capture, Boot, Scan et Drive"), ("Capture, Scan and Drive", "Capture, Boot, Scan and Drive"), ("Capture, Scan y Drive", "Capture, Boot, Scan y Drive")),
 "bsd.4": (("Mail, Remote et Capture sont", "Mail, Remote, Capture et Boot sont"), ("Mail, Remote and Capture are", "Mail, Remote, Capture and Boot are"), ("Mail, Remote y Capture están", "Mail, Remote, Capture y Boot están")),
 "bsd.3": ((" Laurzya Archive et Laurzya Boot n'existent pas encore pour FreeBSD.", " Laurzya Archive n'existe pas encore pour FreeBSD."),
           None, None),
}
FIN3 = (None, "Laurzya Archive is not available for FreeBSD yet.", "Laurzya Archive todavía no existe para FreeBSD.")
SET = {
 "obsd.5": ("L'option « -D unsigned » est nécessaire car nos paquets ne sont pas encore signés. Les programmes nécessaires sont installés automatiquement. Ensuite, les mises à jour se font depuis l'application. Si vous avez installé Laurzya Mail 0.19.0, Remote 3.5.0 ou Capture 2.5.1, téléchargez la nouvelle version et relancez la même commande une seule fois.",
            "The “-D unsigned” option is needed because our packages are not signed yet. Required programs are installed automatically. After that, updates are made from the application. If you installed Laurzya Mail 0.19.0, Remote 3.5.0 or Capture 2.5.1, download the new version and run the same command again, just once.",
            "La opción «-D unsigned» es necesaria porque nuestros paquetes todavía no están firmados. Los programas necesarios se instalan automáticamente. Después, las actualizaciones se hacen desde la aplicación. Si instalaste Laurzya Mail 0.19.0, Remote 3.5.0 o Capture 2.5.1, descarga la nueva versión y repite el mismo comando una sola vez."),
}
NEW = {
 "boot.bsd": ("Pas encore essayé avec une vraie clé USB ni une vraie ISO Windows : utilise une clé que tu peux effacer.",
              "Not yet tested with a real USB stick or a real Windows ISO: use a stick you can erase.",
              "Aún no se ha probado con una memoria USB real ni con una ISO de Windows real: usa una memoria que puedas borrar."),
}
q = lambda t: json.dumps(t, ensure_ascii=False)
js = rd("js/site.js")
if '"boot.bsd"' in js: sys.exit("deja applique")
starts = [m.start() for m in re.finditer(r"\n(fr|en|es):\{", js)] + [len(js)]
if len(starts) != 4: sys.exit("dictionnaire inattendu")
parts = [js[:starts[0]]] + [js[starts[i]:starts[i+1]] for i in range(3)]
FR = {}
def valeur(p, k):
    m = re.findall(r'"%s":("(?:[^"\\]|\\.)*")' % re.escape(k), p)
    if len(m) != 1: sys.exit(f"clé {k} : {len(m)}")
    return json.loads(m[0])
for li in range(3):
    p = parts[1+li]
    new = {}
    for k, v in SUB.items():
        t = valeur(p, k)
        if v[li]:
            if t.count(v[li][0]) != 1: sys.exit(f"{k} langue {li} : {t}")
            t = t.replace(*v[li])
        else:  # dernière phrase remplacée
            t, n = re.subn(r"[^.;]*Laurzya Archive[^.]*Boot[^.]*\.$", " " + FIN3[li], t)
            if n != 1: sys.exit(f"{k} langue {li} : {t}")
        new[k] = t
    new.update({k: v[li] for k, v in SET.items()})
    for k, t in new.items():
        valeur(p, k)
        p = re.sub(r'"%s":"(?:[^"\\]|\\.)*"' % re.escape(k), lambda m: f'"{k}":{q(t)}', p)
    head = re.match(r"\n(fr|en|es):\{", p).group(0)
    p = head + "".join(f'"{k}":{q(v[li])},' for k, v in NEW.items()) + p[len(head):]
    parts[1+li] = p
    if li == 0: FR = {**new, **{k: v[0] for k, v in NEW.items()}}
wr("js/site.js", "".join(parts))
def boutons(cls): return (f'<a class="{cls} bsd" href="telechargements/laurzya-boot-latest-freebsd-amd64.pkg">FreeBSD · .pkg</a>'
    f'<a class="{cls} bsd" data-obsd="boot" href="telechargements.html#openbsd" style="display:none">OpenBSD · .tgz</a>')
AVIS = f'<p class="dlnote"><b>FreeBSD, OpenBSD :</b> <span data-i18n="boot.bsd">{NEW["boot.bsd"][0]}</span></p>'
notes = re.search(r'<p class="dlnote"><span data-i18n="app\.bsdnote">.*?</p>', rd("capture.html")).group(0) \
      + re.search(r'<p class="dlnote obsd">.*?</p>', rd("capture.html")).group(0)
for f in ("boot.html", "telechargements.html"):
    s = rd(f)
    s, n = re.subn(r'(<a class="(btn[^"]*) win" href="telechargements/laurzya-boot_latest_x64-setup\.exe">[^<]*</a>)</div>',
                   lambda m: m.group(1) + boutons(m.group(2)) + "</div>" + AVIS, s)
    if n != 1: sys.exit(f"bouton Windows de Boot dans {f} : {n}")
    if f == "boot.html":
        s, n = re.subn(r'(<p class="dlnote"><span data-i18n="app\.winnote">.*?</p>)', lambda m: m.group(1) + notes, s)
        if n != 1: sys.exit("notes boot")
    for k, t in FR.items(): s = re.sub(r'(data-i18n="%s">)[^<]*' % re.escape(k), lambda m: m.group(1) + t, s)
    s = s.replace("./laurzya-capture-2.5.1.tgz", "./laurzya-capture-2.5.2.tgz")
    wr(f, s)
for f in sorted(glob.glob(f"{W}/*.html")):
    n = os.path.basename(f); s = rd(n); wr(n, s.replace("?v=" + V_OLD, "?v=" + V))
print("OK")
