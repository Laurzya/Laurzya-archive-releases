#!/usr/bin/python3 -I
# Lit la version de chaque fichier a telecharger et ecrit /var/www/laurzya/versions.json
import json, os, re, struct, subprocess
WEB = "/var/www/laurzya"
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
for a in APPS:
    print(f"  {a:10s}", "  ".join(f"{k}={v}" for k, v in out[a].items()) or "(aucun fichier)")
