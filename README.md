# Laurzya Archive

Gestionnaire d'archives (RAR, ZIP, 7z, tar.gz) de la gamme [Laurzya](https://laurzya.com) : extraction, création,
mot de passe AES-256, conversion, test d'intégrité. Debian, Fedora, Windows, Mac, FreeBSD et OpenBSD.

Dernière version : **4.2.1** (français, English, español). L'application se met ensuite à jour toute seule.

**Debian / Laurzya Linux**
```
wget https://raw.githubusercontent.com/Laurzya/Laurzya-archive-releases/main/laurzya-archive_latest_amd64.deb
sudo apt install ./laurzya-archive_latest_amd64.deb
```

**Fedora**
```
wget https://raw.githubusercontent.com/Laurzya/Laurzya-archive-releases/main/laurzya-archive-latest.x86_64.rpm
sudo dnf install ./laurzya-archive-latest.x86_64.rpm
```

**FreeBSD 15.1** (en root)
```
fetch -o /tmp/laurzya-archive.pkg https://raw.githubusercontent.com/Laurzya/Laurzya-archive-releases/main/4.2.1/laurzya-archive-4.2.1-freebsd-amd64.pkg
pkg install -y webkit2-gtk_41 gtk3 xdg-utils polkit
pkg add -f /tmp/laurzya-archive.pkg
```

**OpenBSD 8.0** (en root ; le nom du fichier doit rester le même)
```
ftp -o /tmp/laurzya-archive-4.2.2.tgz https://raw.githubusercontent.com/Laurzya/Laurzya-archive-releases/main/4.2.2/laurzya-archive-4.2.2.tgz
pkg_add -r -D unsigned /tmp/laurzya-archive-4.2.2.tgz
```

**Windows 10 et 11**
[Télécharger l'installateur](https://raw.githubusercontent.com/Laurzya/Laurzya-archive-releases/main/laurzya-archive_latest_x64-setup.exe) et l'ouvrir. Il n'est pas signé :
si Windows affiche « Windows a protégé votre ordinateur », cliquer sur « Informations complémentaires », puis « Exécuter quand même ».

**Mac (macOS 12 et plus, Intel et Apple Silicon)**
[Télécharger l'image disque](https://raw.githubusercontent.com/Laurzya/laurzya-archive-releases/main/laurzya-archive_latest_universal.dmg), l'ouvrir et glisser Laurzya Archive dans Applications.
Elle n'est pas signée par Apple : si macOS la bloque, Réglages Système > Confidentialité et sécurité > « Ouvrir quand même ».

Moteur : 7-Zip 25.01 © Igor Pavlov (LGPL + restriction unRAR). © 2026 Laurzya.
