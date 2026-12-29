#!/usr/bin/python3 -I
# Laurzya Studio et Laurzya Mobile pour FreeBSD et OpenBSD. Usage : gen-studio-mobile-bsd.py <dossier du site 20261228-security>
import re, sys, json, glob
W = sys.argv[1]; V_OLD, V = "v=20261228-security", "v=20261229-studio-mobile"
rd = lambda p: open(f"{W}/{p}", encoding="utf-8").read()
def wr(p, s): open(f"{W}/{p}", "w", encoding="utf-8").write(s)
def un(s, a, b):
    if s.count(a) != 1: sys.exit(f"{s.count(a)} fois : {a[:80]}")
    return s.replace(a, b)
# listes d'applis : Archive (sans / avec), même remplacement dans les trois langues
LISTES = [("bsd.1", "Capture, Archive, Boot", "Capture, Archive, Studio, Mobile, Boot"), ("bsd.4", "Capture, Boot", "Capture, Studio, Mobile, Boot"),
          ("bsd.4.o", "Capture, Archive, Boot", "Capture, Archive, Studio, Mobile, Boot")]
FIN = {  # phrase ajoutée à la fin d'un paragraphe
 "bsd.3": (" Pour Laurzya Mobile, lancez une seule fois « service devd restart » en root après la première installation, pour que le téléphone soit reconnu.",
           " For Laurzya Mobile, run “service devd restart” once as root after the first installation, so that the phone is recognised.",
           " Para Laurzya Mobile, ejecuta una sola vez «service devd restart» como root tras la primera instalación, para que se reconozca el teléfono."),
}
NEW = {
 "studio.obsd": ("Sous OpenBSD, le micro est coupé par le système. Pour enregistrer ta voix, lance une fois en root : sysctl kern.audio.record=1",
                 "On OpenBSD, the system turns the microphone off. To record your voice, run once as root: sysctl kern.audio.record=1",
                 "En OpenBSD, el sistema desactiva el micrófono. Para grabar tu voz, ejecuta una vez como root: sysctl kern.audio.record=1"),
 "mobile.obsd": ("Sous OpenBSD, le système prend l'iPhone pour un casque USB. La première fois, l'application propose de préparer l'ordinateur, puis il faut le redémarrer. Le son des casques et des micros USB est alors coupé ; les haut-parleurs et la prise casque ne changent pas. Pour Android, ton compte doit faire partie du groupe wheel.",
                 "On OpenBSD, the system takes the iPhone for a USB headset. The first time, the app offers to prepare the computer, which must then be restarted. Sound from USB headsets and microphones is then turned off; speakers and the headphone jack do not change. For Android, your account must be in the wheel group.",
                 "En OpenBSD, el sistema toma el iPhone por unos auriculares USB. La primera vez, la aplicación propone preparar el ordenador y después hay que reiniciarlo. El sonido de los auriculares y micrófonos USB queda desactivado; los altavoces y la toma de auriculares no cambian. Para Android, tu cuenta debe pertenecer al grupo wheel."),
 "mobile.bsd": ("Sous FreeBSD et OpenBSD, l'application a été essayée avec des téléphones simulés, pas encore avec de vrais, et la mise à jour d'iOS n'y est pas disponible.",
                "On FreeBSD and OpenBSD, the app was tested with simulated phones, not yet with real ones, and the iOS update is not available there.",
                "En FreeBSD y OpenBSD, la aplicación se ha probado con teléfonos simulados, todavía no con reales, y la actualización de iOS no está disponible."),
}
js = rd("js/site.js")
if '"mobile.obsd"' in js: sys.exit("deja applique")
st = [m.start() for m in re.finditer(r"\n(fr|en|es):\{", js)] + [len(js)]
if len(st) != 4: sys.exit("dictionnaire inattendu")
q = lambda t: json.dumps(t, ensure_ascii=False); parts = [js[:st[0]]]; FR = {k: v[0] for k, v in NEW.items()}
for li in range(3):
    p = js[st[li]:st[li+1]]
    for k, f in [(k, lambda o, a=a, b=b: un(o, a, b)) for k, a, b in LISTES] + [(k, lambda o, v=v: o + v[li]) for k, v in FIN.items()]:
        m = re.search(r'"%s":("(?:[^"\\]|\\.)*")' % re.escape(k), p)
        if not m: sys.exit("absent : " + k)
        new = f(json.loads(m[1])); p = p[:m.start(1)] + q(new) + p[m.end(1):]
        if li == 0: FR[k] = new
    parts.append(re.sub(r"^(\n(?:fr|en|es):\{)", lambda m: m[1] + ",".join(f"{q(k)}:{q(v[li])}" for k, v in NEW.items()) + ",", p))
wr("js/site.js", "".join(parts))
for f in glob.glob(f"{W}/*.html"):
    f = f.rsplit("/", 1)[1]; s = rd(f).replace(V_OLD, V)
    for k, v in FR.items(): s = re.sub(r'(data-i18n="%s"[^>]*>)[^<]*' % re.escape(k), lambda m: m[1] + v, s)
    for a in ("studio", "mobile"):
        if f not in ("telechargements.html", a + ".html"): continue
        c = "btn" if f == "telechargements.html" else "btn primary"
        x = f'href="telechargements/laurzya-{a}_latest_universal.dmg" style="display:none">Mac · .dmg</a>'
        s = un(s, x, f'{x}<a class="{c} bsd" href="telechargements/laurzya-{a}-latest-freebsd-amd64.pkg">FreeBSD · .pkg</a><a class="{c} bsd" data-obsd="{a}" href="telechargements.html#openbsd" style="display:none">OpenBSD · .tgz</a>')
        if f == a + ".html":
            h = '<p class="dlnote" data-i18n="app.nowin">'
            s = un(s, h, '<p class="dlnote"><span data-i18n="app.bsdnote">FreeBSD : FreeBSD 15.1 (64 bits), avec un bureau graphique.</span> <a href="telechargements.html#freebsd" data-i18n="app.bsdhelp">Installer sous FreeBSD</a></p>'
              f'<p class="dlnote obsd" data-obsdnote="{a}" style="display:none"><span data-i18n="app.obsd">OpenBSD : OpenBSD 8.0 (64 bits), avec un bureau graphique.</span> <a href="telechargements.html#openbsd" data-i18n="app.obsdmore">Installer sous OpenBSD</a></p>'
              f'<p class="dlnote" data-obsdnote="{a}" style="display:none" data-i18n="{a}.obsd">{NEW[a + ".obsd"][0]}</p>'
              + (f'<p class="dlnote" data-i18n="mobile.bsd">{NEW["mobile.bsd"][0]}</p>' if a == "mobile" else "") + h)
    wr(f, s)
print("ok")
