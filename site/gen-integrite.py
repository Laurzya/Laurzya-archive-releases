#!/usr/bin/python3 -I
# Deuxième série de remarques : mêmes mots d'état partout, vérification des fichiers (SHA-256, dépôt Debian signé), accès à Laurzya Mail, pages Remote et Security (FR / EN / ES).
# Usage : gen-integrite.py <dossier du site 20261231-g> <nouvelle étiquette>
import sys, glob, re, json
W, V = sys.argv[1], sys.argv[2]
def lire(p): return open(p, encoding="utf-8").read()
def ecrire(p, s): open(p, "w", encoding="utf-8").write(s)
def change(s, a, b, n=1):
    if s.count(a) != n: sys.exit(f"{s.count(a)} fois au lieu de {n} : {a[:90]}")
    return s.replace(a, b)
T = {
 "dispo": ("Disponible", "Available", "Disponible"),
 "dl.soon": ("En construction", "Under construction", "En construcción"),
 "first.d": ("Accès limité à 100 places pendant la validation par Google. Il faut un compte Gmail. Écrivez-nous en indiquant votre système (Laurzya Linux, Debian, Windows, Mac…) : les utilisateurs de Laurzya Linux passent en priorité.",
             "Access is limited to 100 spots during Google's review. You need a Gmail account. Write to us stating your system (Laurzya Linux, Debian, Windows, Mac…): Laurzya Linux users have priority.",
             "Acceso limitado a 100 plazas durante la verificación de Google. Se necesita una cuenta de Gmail. Escríbanos indicando su sistema (Laurzya Linux, Debian, Windows, Mac…): los usuarios de Laurzya Linux tienen prioridad."),
 "chk.t": ("Fichiers vérifiables", "Files you can check", "Archivos verificables"),
 "chk.d": ("L'empreinte SHA-256 de chaque fichier en téléchargement libre est publiée. Pour Debian, un dépôt signé vérifie tout automatiquement.",
           "The SHA-256 checksum of every freely downloadable file is published. For Debian, a signed repository checks everything automatically.",
           "Se publica la huella SHA-256 de cada archivo de descarga libre. Para Debian, un repositorio firmado lo comprueba todo automáticamente."),
 "chk.a": ("Vérifier un fichier", "Check a file", "Verificar un archivo"),
 "ver.t": ("Vérifier un fichier téléchargé", "Check a downloaded file", "Verificar un archivo descargado"),
 "ver.1": ("La liste des empreintes SHA-256 permet de confirmer que votre fichier est complet et identique à celui du site. Sous Linux, placez-la dans le même dossier que le fichier, puis lancez :",
           "The list of SHA-256 checksums lets you confirm that your file is complete and identical to the one on the site. On Linux, put it in the same folder as the file, then run:",
           "La lista de huellas SHA-256 permite confirmar que su archivo está completo y es idéntico al del sitio. En Linux, colóquela en la misma carpeta que el archivo y ejecute:"),
 "ver.b": ("Liste des empreintes SHA-256", "List of SHA-256 checksums", "Lista de huellas SHA-256"),
 "ver.2": ("Sous Windows puis sur Mac, affichez l'empreinte du fichier et comparez-la à celle de la liste (exemple avec Laurzya Remote) :",
           "On Windows, then on Mac, display the file's checksum and compare it with the one in the list (example with Laurzya Remote):",
           "En Windows y luego en Mac, muestre la huella del archivo y compárela con la de la lista (ejemplo con Laurzya Remote):"),
 "ver.3": ("Une empreinte ne remplace pas une signature : elle vient du même site que le fichier.",
           "A checksum does not replace a signature: it comes from the same site as the file.",
           "Una huella no sustituye a una firma: procede del mismo sitio que el archivo."),
 "rep.t": ("Debian 13 : dépôt signé (conseillé)", "Debian 13: signed repository (recommended)", "Debian 13: repositorio firmado (recomendado)"),
 "rep.1": ("Avec notre dépôt, Debian vérifie lui-même la signature de Laurzya avant chaque installation, et les mises à jour arrivent avec celles du système. À faire une seule fois :",
           "With our repository, Debian itself checks Laurzya's signature before each installation, and updates arrive with those of the system. To do only once:",
           "Con nuestro repositorio, Debian comprueba por sí mismo la firma de Laurzya antes de cada instalación, y las actualizaciones llegan con las del sistema. Solo hay que hacerlo una vez:"),
 "rep.2": ("Ensuite, installez l'application voulue. Noms possibles : laurzya-remote, laurzya-capture, laurzya-archive, laurzya-studio, laurzya-mobile, laurzya-boot, laurzya-drive et laurzya-root-check (Laurzya Security). Exemple :",
           "Then install the app you want. Possible names: laurzya-remote, laurzya-capture, laurzya-archive, laurzya-studio, laurzya-mobile, laurzya-boot, laurzya-drive and laurzya-root-check (Laurzya Security). Example:",
           "Después, instale la aplicación deseada. Nombres posibles: laurzya-remote, laurzya-capture, laurzya-archive, laurzya-studio, laurzya-mobile, laurzya-boot, laurzya-drive y laurzya-root-check (Laurzya Security). Ejemplo:"),
 "rep.3": ("Empreinte de la clé de signature :", "Signing key fingerprint:", "Huella de la clave de firma:"),
 "app.linnote": ("Linux (64 bits) : essayée sur Debian 13 (.deb) et Fedora 45 (.rpm).", "Linux (64-bit): tried on Debian 13 (.deb) and Fedora 45 (.rpm).", "Linux (64 bits): probada en Debian 13 (.deb) y Fedora 45 (.rpm)."),
 "app.why": ("Ce qu'elle apporte", "What it adds", "Lo que aporta"),
 "remote.why": ("La connexion repose sur FreeRDP, un logiciel libre reconnu (sous Windows, sur l'outil de connexion fourni avec le système). Laurzya Remote évite les lignes de commande : vos ordinateurs sont rangés en cartes, vos appareils Tailscale apparaissent tout seuls et vos mots de passe restent dans le trousseau du système.",
                "The connection relies on FreeRDP, a well-known open-source program (on Windows, on the connection tool that comes with the system). Laurzya Remote spares you the command line: your computers are arranged as cards, your Tailscale devices appear by themselves and your passwords stay in the system keychain.",
                "La conexión se basa en FreeRDP, un software libre reconocido (en Windows, en la herramienta de conexión incluida en el sistema). Laurzya Remote evita la línea de comandos: sus ordenadores se organizan en tarjetas, sus dispositivos Tailscale aparecen solos y sus contraseñas permanecen en el llavero del sistema."),
 "scan.why": ("Laurzya Security ne remplace pas les outils libres reconnus que sont rkhunter, chkrootkit, ClamAV et Lynis : elle les lance pour vous, réunit leurs résultats et explique chaque alerte en mots simples.",
              "Laurzya Security does not replace the well-known open-source tools rkhunter, chkrootkit, ClamAV and Lynis: it runs them for you, brings their results together and explains each alert in plain words.",
              "Laurzya Security no sustituye a las herramientas libres reconocidas rkhunter, chkrootkit, ClamAV y Lynis: las ejecuta por usted, reúne sus resultados y explica cada alerta con palabras sencillas."),
}
j = lire(f"{W}/js/site.js")
for k, v in T.items():
    it = iter(v)
    if re.search(r'"%s":"' % re.escape(k), j): j, n = re.subn(r'"%s":"(?:[^"\\]|\\.)*"' % re.escape(k), lambda m: json.dumps(k) + ":" + json.dumps(next(it), ensure_ascii=False), j)
    else: j, n = re.subn(r'(?m)^((?:fr|en|es):\{)', lambda m: m[1] + json.dumps(k) + ":" + json.dumps(next(it), ensure_ascii=False) + ",", j)
    if n != 3: sys.exit(f"{k} : {n}")
# .exe et .dmg : le numéro dans l'adresse évite de recevoir l'ancien fichier gardé en mémoire par Cloudflare
j = change(j, ' document.querySelectorAll("[data-mac]")', ''' dl.forEach(function(a){var m=a.getAttribute("href").match(/laurzya-([a-z]+)_latest_(?:x64-setup\\.(exe)|universal\\.(dmg))$/);if(!m)return;var n=(j[m[1]]||{})[m[2]||m[3]];if(n)a.href=a.getAttribute("href")+"?v="+n});
 document.querySelectorAll("[data-mac]")''')
ecrire(f"{W}/js/site.js", j)
P = lambda k: f'<p data-i18n="{k}"></p>'
for f in glob.glob(f"{W}/*.html"):
    h, nom = lire(f), f.rsplit("/", 1)[1]
    if nom == "index.html":
        h = change(h, 'Laurzya PDF <em data-i18n="soon">En construction</em></span>', 'Laurzya PDF</span><b class="pill" data-i18n="soon"></b>')
        h, n = re.subn(r'(<a class="mini" href="[^"]*"><img[^>]*><span>[^<]*</span>)</a>', r'\1<b class="pill ok" data-i18n="dispo"></b></a>', h)
        if n != 9: sys.exit(f"tuiles : {n}")
        h, n = re.subn(r'(<p data-i18n="v3\.d">[^<]*</p></div>)', lambda m: m[1] + f'<div class="card"><h3 data-i18n="chk.t"></h3>{P("chk.d")}<p><a class="more" href="telechargements.html#verifier" data-i18n="chk.a"></a></p></div>', h)
        if n != 1: sys.exit("cartes")
        h = change(h, '<section class="three">', '<section class="three quatre">')
    if nom == "telechargements.html":
        h = change(h, '<section class="card help warn" id="signature">',
          f'<section class="card help" id="debian"><h3 data-i18n="rep.t"></h3>{P("rep.1")}<pre>sudo wget -O /etc/apt/sources.list.d/laurzya.sources https://laurzya.com/debian/laurzya.sources\nsudo apt update</pre>{P("rep.2")}<pre>sudo apt install laurzya-remote</pre>{P("rep.3")}<pre class="sha">E364 226A 7E04 7C05 18B4  5D12 57AF B5C3 73A9 7225</pre></section>'
          f'<section class="card help" id="verifier"><h3 data-i18n="ver.t"></h3><p><a class="btn" href="SHA256SUMS.txt" download data-i18n="ver.b"></a></p>{P("ver.1")}<pre>sha256sum -c --ignore-missing SHA256SUMS.txt</pre>{P("ver.2")}<pre>certutil -hashfile laurzya-remote_latest_x64-setup.exe SHA256\nshasum -a 256 laurzya-remote_latest_universal.dmg</pre>{P("ver.3")}</section><section class="card help warn" id="signature">')
        h = change(h, '<section class="card help"><h3 data-i18n="dl.how">', '<section class="card help" id="installer"><h3 data-i18n="dl.how">')
        h, n = re.subn(r'(<h3>Laurzya Mail)(</h3>)', r'\1 <span class="pill" data-i18n="first.pill"></span>\2', h)
        if n != 1: sys.exit("mail")
    if nom == "mail.html": h = change(h, "<h1>Laurzya Mail</h1>", '<h1>Laurzya Mail <span class="pill" data-i18n="first.pill"></span></h1>')
    if 'data-i18n="app.hdl"' in h and nom != "pdf.html":
        h, n = re.subn(r'(data-i18n="app\.hdl">[^<]*</h2><div class="btns">.*?</div>)', r'\1<p class="dlnote" data-i18n="app.linnote"></p>', h, flags=re.S)
        if n != 1: sys.exit("prérequis " + nom)
    h = re.sub(r'(data-i18n="app\.nowin">[^<]*</span> <a href="telechargements\.html)#windows"', r'\1#installer"', h)
    for page, k in (("remote.html", "remote.why"), ("scan.html", "scan.why")):
        if nom == page: h = change(h, '<h2 data-i18n="app.hdl">', f'<h2 data-i18n="app.why"></h2>{P(k)}<h2 data-i18n="app.hdl">')
    for k, v in T.items():
        h = re.sub(r'(data-i18n="%s"[^>]*>)[^<]*' % re.escape(k), lambda m: m[1] + v[0].replace("&", "&amp;"), h)
    ecrire(f, re.sub(r"\?v=[0-9a-z]+", "?v=" + V, h))
c = lire(f"{W}/css/site.css")
ecrire(f"{W}/css/site.css", c + ".pill.ok{background:#e3f5e1;color:#1d6b17}h1 .pill{font-size:.9rem;vertical-align:middle}.mini.soon{opacity:1}.quatre{grid-template-columns:repeat(2,1fr)}@media(max-width:800px){.quatre{grid-template-columns:1fr}}\n")
print("ok")
