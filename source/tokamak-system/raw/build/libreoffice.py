#!/usr/bin/env python3
"""libreoffice.py V: the LibreOffice of this computer, for Tokamak Office in the image of KDE Linux V (which has none).

out/V/opt/tokamak/lib/libreoffice   what the engine of Tokamak Office runs, with the libraries that image V lacks beside its own
out/V/office-usr                    the hyphenation, the thesaurus and what tells languages apart, for /usr/share (make-sysext.sh)
work/build-V/libreoffice-sdk        what Tokamak Office is built with
Run by build-all.sh; does nothing when both are of the same versions as last time."""
import glob, os, re, shutil, subprocess, sys
V = sys.argv[1]; T = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LO = '/usr/lib/libreoffice'; IMAGE = f'{T}/images/mnt-{V}/usr/lib'
OUT = f'{T}/out/{V}/opt/tokamak/lib/libreoffice'; USR = f'{T}/out/{V}/office-usr'; SDK = f'{T}/work/build-{V}/libreoffice-sdk'
# Windows, icons, languages and wizards of LibreOffice's own interface: the engine draws documents only.
NO_PROGRAM = re.compile(r'gtk|gnome|gio|vclplug_gen|^gdbtrace|^intro|^java|^classes$|^__pycache__$|pyuno|python|gdb|^wizards$|\.py$|^dotnet$|^shell$|splash|gengal')
NO_SHARE = re.compile(r'^(gnome.xcd|wizards|xdg|glade|fonts|tipoftheday|uno_packages|prereg|psprint)$')
NO_IMAGES = re.compile(r'images_(?!colibre)')

if not os.path.isdir(IMAGE): sys.exit(f'image {V} is not mounted (env.sh {V} true)')
same = subprocess.run(['dpkg-query', '-W', 'libreoffice-core', 'libreoffice-dev', 'hyphen-en-us', 'mythes-en-us', 'libexttextcat-data', 'liblangtag-common', 'fonts-opensymbol'], capture_output=True, text=True, check=True).stdout + open(__file__).read()
mark = f'{OUT}/.made'
if os.path.exists(mark) and open(mark).read() == same and os.path.isdir(SDK): sys.exit(0)
for d in (OUT, USR, SDK): shutil.rmtree(d, ignore_errors=True)

def copy(src, dst, skip=lambda folder, name: False):
    shutil.copytree(src, dst, ignore=lambda d, names: [n for n in names if skip(d, n) or not os.path.exists(f'{d}/{n}')])
copy(f'{LO}/program', f'{OUT}/program', lambda d, n: d == f'{LO}/program' and NO_PROGRAM.search(n))
copy(f'{LO}/share', f'{OUT}/share', lambda d, n: (d in (f'{LO}/share', f'{LO}/share/registry') and NO_SHARE.search(n)) or NO_IMAGES.match(n))
copy(f'{LO}/presets', f'{OUT}/presets')
for f in ('LICENSE.html', 'NOTICE', 'CREDITS.fodt'): shutil.copy(f'{LO}/{f}', OUT)
# The signs of bullets in documents of Word and LibreOffice; for the engine, and for who else shows such a document
for d in (f'{OUT}/share/fonts/truetype', f'{USR}/share/fonts/opensymbol'): copy('/usr/share/fonts/truetype/libreoffice', d)
for d in ('uno_packages/cache', 'prereg/bundled', 'extensions'): os.makedirs(f'{OUT}/share/{d}', exist_ok=True)

def edit(f, was, now):
    s = open(f).read(); assert was in s, (f, was); open(f, 'w').write(s.replace(was, now))
edit(f'{OUT}/program/fundamentalrc', f'BRAND_BASE_DIR=file://{LO}', 'BRAND_BASE_DIR=${ORIGIN}/..')
edit(f'{OUT}/program/sofficerc', 'FHS_CONFIG_FILE=file:///etc/libreoffice/sofficerc', 'FHS_CONFIG_FILE=${ORIGIN}/systemrc')
shutil.copy('/etc/libreoffice/sofficerc', f'{OUT}/program/systemrc')

def needed(f): return re.findall(r'\(NEEDED\).*\[(.+)\]', subprocess.run(['readelf', '-dW', f], capture_output=True, text=True).stdout)
cache = dict(re.findall(r'^\s+(\S+) \(libc6,x86-64[^)]*\) => (\S+)$', subprocess.run(['/usr/sbin/ldconfig', '-p'], capture_output=True, text=True).stdout, re.M))
# They find each other by the RPATH of the engine (cmake-args/tokamak-office).
P = f'{OUT}/program'; todo = [f for f in glob.glob(f'{P}/*') if os.path.isfile(f) and open(f, 'rb').read(4) == b'\x7fELF']; ours = []
while todo:
    for n in needed(todo.pop()):
        if os.path.exists(f'{P}/{n}') or os.path.exists(f'{IMAGE}/{n}'): continue
        assert n in cache, n
        shutil.copy(os.path.realpath(cache[n]), f'{P}/{n}')
        ours.append(n); todo.append(f'{P}/{n}')

copy('/usr/share/hyphen', f'{USR}/share/hyphen'); copy('/usr/share/mythes', f'{USR}/share/mythes'); copy('/usr/share/libexttextcat', f'{USR}/share/libexttextcat'); copy('/usr/share/liblangtag', f'{USR}/share/liblangtag')
copy(f'{LO}/sdk/bin', f'{SDK}/bin'); copy(f'{LO}/sdk/include', f'{SDK}/include/libreoffice', lambda d, n: n == 'LibreOfficeKit')
open(f'{SDK}/bin/cppumaker', 'w').write('#!/bin/sh\nLD_LIBRARY_PATH=/opt/tokamak/lib/libreoffice/program exec "$0.bin" "$@"\n')
copy('/usr/include/LibreOfficeKit', f'{SDK}/include/LibreOfficeKit')
open(mark, 'w').write(same)
print(f'== LibreOffice for Tokamak Office, with {len(ours)} libraries the image lacks:', *sorted(ours))
