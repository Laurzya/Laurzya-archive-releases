#!/usr/bin/python3 -I
# Lit la version de chaque fichier a telecharger et ecrit /var/www/laurzya/versions.json
import hashlib, json, os, re, struct, subprocess
WEB = os.environ.get("WEB", "/var/www/laurzya")
T = WEB + "/telechargements"
APPS = ["mail", "remote", "capture", "archive", "boot", "rootcheck", "drive", "studio", "mobile"]

def deb(p):
    try:
        return subprocess.run(["dpkg-deb", "-f", p, "Version"], capture_output=True, text=True, check=True).stdout.strip() or None
    except Exception:
        return None

def rpm(p):
    try:
        with open(p, "rb") as f:
            f.seek(96)
            for i in range(2):
                h = f.read(16)
                if h[:3] != b"\x8e\xad\xe8":
                    return None
                n, sz = struct.unpack(">II", h[8:16])
                idx = f.read(16 * n); data = f.read(sz)
                if i == 0:
                    f.read((8 - sz % 8) % 8); continue
                for k in range(n):
                    tag, typ, off, cnt = struct.unpack(">IIII", idx[16*k:16*k+16])
                    if tag == 1001:
                        return data[off:data.index(b"\0", off)].decode()
    except Exception:
        return None

def pkg(p):
    # paquet FreeBSD (.pkg = tar compresse zstd) : version lue dans +COMPACT_MANIFEST
    try:
        r = subprocess.run(["tar", "--zstd", "-xOf", p, "+COMPACT_MANIFEST"], capture_output=True, check=True, timeout=60)
        return json.loads(r.stdout).get("version") or None
    except Exception:
        return None

def exe(p):
    try:
        b = open(p, "rb").read()
        m = re.search("ProductVersion\0".encode("utf-16le") + rb"(?:\x00\x00)*((?:[0-9.]\x00)+)", b)
        return m.group(1).decode("utf-16le").strip(".") if m else None
    except Exception:
        return None

out = {}
for a in APPS:
    v = {}
    for key, name, fn in (("deb", f"laurzya-{a}_latest_amd64.deb", deb),
                          ("rpm", f"laurzya-{a}-latest.x86_64.rpm", rpm),
                          ("exe", f"laurzya-{a}_latest_x64-setup.exe", exe),
                          ("pkg", f"laurzya-{a}-latest-freebsd-amd64.pkg", pkg)):
        p = os.path.join(T, name)
        if os.path.isfile(p):
            r = fn(p)
            if r: v[key] = r
    # Mac : version écrite par laurzya-fichiers-maj.sh à côté de l'image disque
    try:
        n = open(f"{T}/.laurzya-{a}.dmg.version").read().strip()
        if re.fullmatch(r"\d+(\.\d+)+", n) and os.path.isfile(f"{T}/laurzya-{a}_latest_universal.dmg"): v["dmg"] = n
    except OSError:
        pass
    # OpenBSD : pkg_add exige le nom exact, la version est donc dans le nom (openbsd/laurzya-<appli>-X.Y.Z.tgz)
    try:
        t = [m.group(1) for m in (re.fullmatch(rf"laurzya-{a}-(\d+(?:\.\d+)+)\.tgz", n) for n in os.listdir(T + "/openbsd")) if m]
    except OSError:
        t = []
    if t: v["tgz"] = max(t, key=lambda x: [int(y) for y in x.split(".")])
    out[a] = v
tmp = WEB + "/.versions.json.tmp"
with open(tmp, "w") as f:
    json.dump(out, f, indent=1)
os.chmod(tmp, 0o644)
os.replace(tmp, WEB + "/versions.json")
# Empreintes SHA-256 des fichiers proposés, dans SHA256SUMS.txt (Mail est sur demande : pas dans la liste). Un fichier inchangé n'est pas recalculé.
CACHE = os.environ.get("CACHE", "/var/cache/laurzya-sha256.json")
try: vus = json.load(open(CACHE))
except (OSError, ValueError): vus = {}
neuf, lignes = {}, []
for d in (T, T + "/openbsd"):
    for n in sorted(os.listdir(d)) if os.path.isdir(d) else []:
        p = f"{d}/{n}"
        if not re.fullmatch(r"laurzya-[\w.-]+\.(deb|rpm|exe|dmg|pkg|tgz)", n) or re.match(r"laurzya-mail[_-]", n) or not os.path.isfile(p): continue
        s = os.stat(p); cle = f"{s.st_size}-{s.st_mtime_ns}-{s.st_ino}"
        h = vus[p][1] if vus.get(p, [""])[0] == cle else hashlib.file_digest(open(p, "rb"), "sha256").hexdigest()
        neuf[p] = [cle, h]; lignes.append(f"{h}  {n}\n")
for p, t in ((WEB + "/SHA256SUMS.txt", "".join(lignes)), (CACHE, json.dumps(neuf))):
    with open(p + ".tmp", "w") as f: f.write(t)
    os.chmod(p + ".tmp", 0o644); os.replace(p + ".tmp", p)
for a in APPS:
    print(f"  {a:10s}", "  ".join(f"{k}={v}" for k, v in out[a].items()) or "(aucun fichier)")
