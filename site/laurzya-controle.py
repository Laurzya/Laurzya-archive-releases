#!/usr/bin/python3 -I
# Compare chaque appli et chaque système du site à la dernière version publiée, et dit clairement ce qui manque ou est en retard.
# Lancé à la fin de laurzya-site-mac.sh. Ne change rien. Sort en erreur seulement si un fichier publié n'est pas (ou mal) sur le site.
import re, json, os, sys, urllib.request
WEB = os.environ.get("WEB", "/var/www/laurzya")
G = "https://raw.githubusercontent.com/Laurzya/"
DEPOTS = {"mail": "Laurzya-mail", "remote": "Laurzya-remote", "capture": "Laurzya-capture", "archive": "Laurzya-archive", "studio": "laurzya-studio",
          "mobile": "laurzya-iphone", "boot": "Laurzya-boot", "rootcheck": "Laurzya-rootcheck", "drive": "laurzya-drive"}
NOMS = {"rootcheck": "Security"}
PAGES = {"rootcheck": "scan"}
SUR_DEMANDE = ("mail",)  # pas de bouton de téléchargement, seulement « Demander l'accès »
SYSTEMES = [("deb", "Debian"), ("rpm", "Fedora"), ("dmg", "Mac"), ("exe", "Windows"), ("pkg", "FreeBSD"), ("tgz", "OpenBSD")]
def lit(u):
    for i in range(3):
        try: return json.loads(urllib.request.urlopen(urllib.request.Request(u, headers={"Cache-Control": "no-cache"}), timeout=30).read())
        except urllib.error.HTTPError as e:
            if e.code == 404: return {}
        except Exception: pass
    raise SystemExit("PROBLEME : versions publiées illisibles (" + u + "), relance le contrôle dans une minute")
site = json.load(open(f"{WEB}/versions.json"))
mac, obsd = ((os.environ.get(x) or "").split() for x in ("MAC", "OBSD"))  # confirmées par un essai réel
mauvais, attente = 0, []
def numero(m, k):  # un paquet peut être plus récent que le numéro général : le dossier du fichier fait foi
    v = (m[k].get("file") or "").split("/")[0] if isinstance(m[k], dict) else ""
    return v if re.fullmatch(r"[0-9]+(\.[0-9]+)+", v) else m["version"]
num = lambda v: [int(x) for x in v.split(".")]
for a, d in DEPOTS.items():
    b, pub = f"{G}{d}-releases/main/", {}
    if a == "mail":
        v = os.environ["MAIL"]; pub = {"deb": v, "rpm": v, "pkg": v, "dmg": v, "exe": os.environ["MAIL_WIN"]}
    else:
        m = lit(b + "latest.json"); pub = {k: numero(m, k) for k in ("deb", "rpm", "dmg") if k in m}
        if "exe" in m: pub["exe"] = m["exe"]["file"].split("/")[0]  # Windows : son propre numéro
    for k, f in (("pkg", "latest-freebsd.json"), ("tgz", "latest-openbsd.json")):
        if a == "mail" and k == "pkg": continue
        m = lit(b + f)
        if k in m: pub[k] = m["version"]
    page = open(f"{WEB}/{PAGES.get(a, a)}.html", encoding="utf-8").read(); dl = open(f"{WEB}/telechargements.html", encoding="utf-8").read()
    neuf = max(pub.values(), key=num); ligne = []
    nom = NOMS.get(a, a.capitalize())
    for k, s in SYSTEMES:
        ici, p = site.get(a, {}).get(k), pub.get(k)
        if k == "dmg" and p and a not in mac: attente.append(f"{nom} pour Mac : publié ({p}), bouton caché en attendant ton essai"); continue
        if k == "tgz" and p and a not in obsd: attente.append(f"{nom} pour {s} : publié ({p}), pas encore sur le site en attendant ton essai"); continue
        if p and ici != p: ligne.append(f"{s} PROBLEME (site {ici or 'absent'}, publié {p})"); mauvais += 1; continue
        if not ici: continue
        marque = {"dmg": f'data-mac="{a}"', "tgz": f'data-obsd="{a}"', "deb": f"laurzya-{a}_latest_amd64.deb", "rpm": f"laurzya-{a}-latest.x86_64.rpm",
                  "exe": f"laurzya-{a}_latest_x64-setup.exe", "pkg": f"laurzya-{a}-latest-freebsd-amd64.pkg"}[k]
        if a not in SUR_DEMANDE and (marque not in page or marque not in dl): ligne.append(f"{s} PROBLEME (bouton absent)"); mauvais += 1; continue
        ligne.append(f"{s} {ici}")
        if num(ici) < num(neuf): attente.append(f"{nom} pour {s} : {ici}, plus ancien que la {neuf}")
    print(f"  {nom:9s}", " | ".join(ligne) + (" | sur demande" if a in SUR_DEMANDE else ""))
print("  PDF       « En construction » sur le site (ton choix)")
if attente: print("En retard ou en attente, rien à faire pour toi :"); [print("  -", x) for x in attente]
print("COMPARAISON OK : tout ce qui est publié est sur le site" if not mauvais else f"COMPARAISON : {mauvais} PROBLEME(S) ci-dessus")
sys.exit(1 if mauvais else 0)
