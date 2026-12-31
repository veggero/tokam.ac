# Tokamak system

What makes a KDE Linux system a Tokamak system, besides the changed KDE code.

| | |
|---|---|
| `session/` | the login session, the login screen, its defaults and services |
| `installer/` | the installer of the ISO, and `install.sh` for a KDE Linux that is already installed |
| `updates/` | what looks for updates, installs them and goes back when one doesn't start, and `release.py`, which puts releases on the server |
| `build/` | compiles everything inside the KDE Linux image and packs it as a system extension and as an ISO |

Tokamak is a [system extension](https://www.freedesktop.org/software/systemd/man/latest/systemd-sysext.html): one file with everything in `/opt/tokamak`,
made for one version of KDE Linux. Each update of KDE Linux comes with the Tokamak made for it.

## Building

    build/env.sh VERSION /bin/bash /mnt/tokamak/build-tree.sh    compiles the repositories
    build/make-sysext.sh VERSION                                  packs the extension
    build/make-iso.sh VERSION                                     packs the ISO

`VERSION` is that of a KDE Linux image, such as 202612310254. The repositories are in `repos/`, with the patches of this site applied, and the image is in `images/`.
