#!/usr/bin/python3 -I
# Tout le site au vouvoiement, français (vous) et espagnol (usted) (31/12/2026).
# Usage : gen-vouvoiement.py <dossier du site 20261231-a>. L'anglais ne change pas. S'arrête si un texte attendu manque.
import sys, glob, re, html
W = sys.argv[1]; V_OLD, V = "v=20261231", "v=20261231b"
def lire(p): return open(p, encoding="utf-8").read()
def ecrire(p, s): open(p, "w", encoding="utf-8").write(s)

# Verbes et pronoms : clé du texte -> (avant, après). Les possessifs (ton, ta, tes / tu, tus) sont remplacés partout ensuite.
FR = {
 "studio.obsd": [("lance une fois", "lancez une fois")],
 "archive.bsd": [("utilise le bouton", "utilisez le bouton")],
 "drive.obsd": [("prévois", "prévoyez")],
 "remote.mac": [("utilise ton", "utilisez ton")],
 "capture.mac": [("autorise Laurzya", "autorisez Laurzya"), ("rouvre l'", "rouvrez l'")],
 "studio.lead": [("Monte tes", "Montez tes"), ("change leur", "changez leur"), ("retouche tes", "retouchez tes")],
 "mobile.lead": [("Récupère", "Récupérez"), ("sauvegarde ton", "sauvegardez ton")],
 "mobile.f1": [("si tu veux", "si vous voulez")],
 "mobile.f3": [("si tu veux", "si vous voulez")],
 "mobile.new": [("Garde une", "Gardez une")],
 "drive.lead": [("Retrouve ", "Retrouvez ")],
 "remote.lead": [("Connecte-toi", "Connectez-vous")],
 "remote.f1": [("pour te connecter", "pour vous connecter")],
 "capture.lead": [("Fais des", "Faites des"), ("annote-les", "annotez-les")],
 "archive.lead": [("Ouvre, crée et protège", "Ouvrez, créez et protégez")],
 "boot.lead": [("Prépare une", "Préparez une"), ("tu choisis", "vous choisissez"), ("tu allumes", "vous allumez")],
 "scan.lead": [("Vérifie que", "Vérifiez que")],
 "scan.f4": [("tu peux", "vous pouvez")],
 "priv.pu": [("tu utilises", "vous utilisez"), ("tu as bloqués", "vous avez bloqués")],
 "priv.pr": [("tu supprimes", "vous supprimez")],
 "mail.c": [("Écris à", "Écrivez à")],
 "priv.p0": [("sur toi", "sur vous"), ("nous ne te suivons", "nous ne vous suivons")],
 "priv.p1": [("tu ajoutes", "vous ajoutez"), ("te demande", "vous demande")],
 "priv.p3": [("tu demandes", "vous demandez")],
 "priv.p5": [("tu as choisi", "vous avez choisi"), ("sur toi", "sur vous"), ("Si tu actives PGP et demandes", "Si vous activez PGP et demandez")],
 "priv.p6": [("Tu gardes", "Vous gardez"), ("supprime le compte", "supprimez le compte"), ("puis retire ", "puis retirez ")],
}
ES = {
 "studio.obsd": [("ejecuta una", "ejecute una")],
 "archive.bsd": [("usa el botón", "use el botón")],
 "bsd.4.o": [("instala el", "instale el")], "bsd.4": [("instala el", "instale el")], "bsd.1": [("instala el", "instale el")],
 "bsd.2": [("instálalo", "instálelo")], "bsd.3": [("ejecuta una", "ejecute una")],
 "drive.obsd": [("prevé ", "prevea ")],
 "remote.mac": [("usa tu", "use tu")],
 "obsd.7": [("Activa primero", "Active primero")],
 "obsd.8": [("Después cierra", "Después cierre"), ("vuelve a", "vuelva a"), ("sustituye", "sustituya")],
 "obsd.5": [("Si instalaste", "Si ha instalado"), ("descarga la", "descargue la"), ("repite el", "repita el")],
 "dl.how3": [("haz doble", "haga doble"), ("sigue el", "siga el"), ("Sustituye", "Sustituya"), ("que has descargado", "que ha descargado")],
 "mac.1": [("Ábrelo y arrastra", "Ábralo y arrastre")],
 "mac.2": [("Abre la", "Abra la"), ("cierra el", "cierre el"), ("ve a Ajustes", "vaya a Ajustes"), ("baja hasta", "baje hasta"), ("haz clic", "haga clic")],
 "mac.3": [("te avisa", "le avisa")], "v3.d": [("te avisan", "le avisan")],
 "capture.mac": [("autoriza Laurzya", "autorice Laurzya"), ("vuelve a", "vuelva a")],
 "app.studio": [("Monta ", "Monte "), ("cambia ", "cambie "), ("retoca ", "retoque ")],
 "studio.lead": [("Monta ", "Monte "), ("cambia ", "cambie "), ("retoca ", "retoque ")],
 "studio.f1": [("Corta, une, ralentiza o acelera", "Corte, una, ralentice o acelere")],
 "studio.f2": [("Añade ", "Añada ")],
 "studio.f3": [("Retoca una foto: recorta, ajusta la luz, aplica un filtro, escribe encima, desenfoca", "Retoque una foto: recorte, ajuste la luz, aplique un filtro, escriba encima, desenfoque")],
 "studio.f4": [("Convierte ", "Convierta ")], "studio.f5": [("Abre ", "Abra ")],
 "app.mobile": [("Recupera ", "Recupere "), ("haz copias", "haga copias")],
 "mobile.lead": [("Recupera ", "Recupere "), ("guarda una", "guarde una")],
 "mobile.f1": [("Importa ", "Importe "), ("si quieres", "si quiere")],
 "mobile.f2": [("Copia archivos", "Copie archivos")],
 "mobile.f3": [("si quieres", "si quiere")], "mobile.f4": [("Consulta ", "Consulte ")],
 "mobile.new": [("Guarda otra", "Guarde otra")],
 "drive.lead": [("Encuentra ", "Encuentre ")],
 "remote.lead": [("Conéctate", "Conéctese")], "remote.f1": [("para conectarte", "para conectarse")],
 "capture.lead": [("Haz capturas", "Haga capturas"), ("anótalos", "anótelos")],
 "archive.lead": [("Abre, crea y protege", "Abra, cree y proteja")], "app.archive": [("Abre, crea y protege", "Abra, cree y proteja")],
 "app.capture": [("anota, resalta, guarda", "anote, resalte, guarde")],
 "app.boot": [("Crea una", "Cree una")],
 "boot.lead": [("Prepara una", "Prepare una"), ("eliges cuál", "usted elige cuál")],
 "boot.f3": [("ya tienes", "ya tiene")],
 "scan.lead": [("Comprueba que", "Compruebe que")], "scan.f4": [("puedes detenerlo", "puede detenerlo")],
 "priv.pu": [("que usas, cuando lo pides", "que usted usa, cuando lo pide"), ("que has bloqueado", "que usted ha bloqueado")],
 "priv.pr": [("Cuando eliminas", "Cuando usted elimina")],
 "mail.c": [("Escribe a", "Escriba a")],
 "priv.p0": [("sobre ti", "sobre usted"), ("no te rastreamos", "no le rastreamos")],
 "priv.p1": [("Cuando añades", "Cuando usted añade"), ("te pide", "le pide")],
 "priv.p2": [("tu clave privada PGP", "la clave privada PGP de usted")],
 "priv.p3": [("que pides", "que usted pide")],
 "priv.p5": [("que elegiste", "que usted ha elegido"), ("sobre ti", "sobre usted"), ("Si activas PGP y pides", "Si usted activa PGP y pide"), ("a petición tuya", "cuando usted lo pide")],
 "priv.p6": [("Mantienes", "Usted mantiene"), ("elimina la cuenta", "elimine la cuenta"), ("y retira Laurzya", "y retire Laurzya")],
 "dl.how1": [("abre un", "abra un")], "dl.lead": [("Elige una", "Elija una")],
 "win.2": [("Haz clic", "Haga clic")],
}
POSS = {"fr": {"ton": "votre", "ta": "votre", "tes": "vos"}, "es": {"tu": "su", "tus": "sus"}}
RESTE = {"fr": r"\b(tu|te|toi|ton|ta|tes|tien|tienne)\b|\bt['’]", "es": r"\b(tu|tus|te|ti|tú|tuy[oa]s?|contigo)\b"}

js = lire(f"{W}/js/site.js")
debut = {l: js.index(f"\n{l}:{{") for l in ("fr", "en", "es")}
fin = {"fr": debut["en"], "es": js.index("\nfunction pick")}
textes = {}
def langue(l, regles):
    bloc = js[debut[l]:fin[l]]; vus = set()
    def un(m):
        k, v = m[1], m[2]
        for a, b in regles.get(k, []):
            if v.count(a) < 1: sys.exit(f"{l} {k} : absent : {a}")
            v = v.replace(a, b)
        vus.add(k)
        def p(x):
            r = POSS[l][x[0].lower()]
            return r.capitalize() if x[0][0].isupper() else r
        v = re.sub(r"\b(" + "|".join(POSS[l]) + r")\b", p, v, flags=re.I)
        if r := re.search(RESTE[l], v, re.I): sys.exit(f"{l} {k} : il reste « {r[0]} »")
        if l == "fr": textes[k] = (m[2], v)
        return f'"{k}":"{v}"'
    bloc = re.sub(r'"([a-z0-9.]+)":"((?:[^"\\]|\\.)*)"', un, bloc)
    if m := set(regles) - vus: sys.exit(f"{l} : clés absentes {m}")
    return bloc
fr, es = langue("fr", FR), langue("es", ES)
ecrire(f"{W}/js/site.js", js[:debut["fr"]] + fr + js[debut["en"]:debut["es"]] + es + js[fin["es"]:])

# Pages : mêmes textes que le français de site.js
for f in glob.glob(f"{W}/*.html"):
    s = lire(f)
    for k, (a, b) in textes.items():
        if a == b: continue
        for x, y in {(a, b), (html.escape(a, False), html.escape(b, False))}:
            s = s.replace(f">{x}<", f">{y}<")
    s = s.replace(V_OLD, V)
    vu = re.sub(r"<script.*?</script>", "", s, flags=re.S)
    if r := re.search(RESTE["fr"], vu, re.I): sys.exit(f"{f} : il reste « {vu[r.start()-40:r.end()+20]} »")
    ecrire(f, s)
print("ok")
