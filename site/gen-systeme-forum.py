#!/usr/bin/python3 -I
# Page de confidentialité : système affiché sur le forum, à appliquer sur laurzya-site-20270101-c.
# Usage : gen-systeme-forum.py <dossier du site>
import re, json, glob, sys
W, V = sys.argv[1], "20270101d"
T = {
"priv.upd": ("Dernière mise à jour : 1er janvier 2027", "Last updated: 1 January 2027", "Última actualización: 1 de enero de 2027"),
"priv.pf2": ("Quand vous écrivez sur le forum, votre système (par exemple Linux ou Windows 11) est détecté et affiché à côté de votre message. Tout le monde peut le voir. Cette information reste aussi longtemps que le message. Pour faire effacer les deux, écrivez à contact@laurzya.com.",
 "When you write on the forum, your system (for example Linux or Windows 11) is detected and shown next to your message. Everyone can see it. This information stays for as long as the message. To have both deleted, write to contact@laurzya.com.",
 "Cuando usted escribe en el foro, su sistema (por ejemplo, Linux o Windows 11) se detecta y se muestra junto a su mensaje. Todo el mundo puede verlo. Esta información permanece mientras exista el mensaje. Para que se borren ambos, escriba a contact@laurzya.com."),
"priv.pf3": ("Dans votre profil, vous pouvez aussi choisir le système que vous utilisez. Tout le monde peut le voir aussi. Ce n'est pas obligatoire, et vous pouvez l'enlever quand vous voulez.",
 "In your profile, you can also choose the system you use. Everyone can see it too. This is not required, and you can remove it whenever you like.",
 "En su perfil, también puede elegir el sistema que utiliza. Todo el mundo puede verlo también. No es obligatorio, y puede quitarlo cuando quiera."),
}
def lire(p): return open(p, encoding="utf-8").read()
def ecrire(p, s): open(p, "w", encoding="utf-8").write(s)
j = lire(f"{W}/js/site.js")
for k, v in T.items():
    it = iter(v)
    if f'"{k}":"' in j: j, n = re.subn(r'"%s":"(?:[^"\\]|\\.)*"' % re.escape(k), lambda m: json.dumps(k) + ":" + json.dumps(next(it), ensure_ascii=False), j)
    else: j, n = re.subn(r'(?m)^((?:fr|en|es):\{)', lambda m: m[1] + json.dumps(k) + ":" + json.dumps(next(it), ensure_ascii=False) + ",", j)
    assert n == 3, (k, n)
ecrire(f"{W}/js/site.js", j)
h = lire(f"{W}/confidentialite.html")
h, n = re.subn(r'(data-i18n="priv\.upd">)[^<]*', lambda m: m[1] + T["priv.upd"][0], h); assert n == 1, n
h = re.sub(r'<p data-i18n="priv\.pf[23]">[^<]*</p>', "", h)
h, n = re.subn(r'(<p data-i18n="priv\.pf">[^<]*</p>)', lambda m: m[1] + "".join(f'<p data-i18n="{k}">{T[k][0]}</p>' for k in ("priv.pf2", "priv.pf3")), h); assert n == 1, n
ecrire(f"{W}/confidentialite.html", h)
for f in glob.glob(f"{W}/*.html"): ecrire(f, re.sub(r"\?v=[0-9a-z]+", "?v=" + V, lire(f)))
