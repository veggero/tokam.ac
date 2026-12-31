#!/usr/bin/env python3
"""release.py: Tokamak's updates on the server, for systems installed from the ISO or with install.sh (README, "Updates").
  add V [--channel test] [--notes TEXT]   out/V/tokamak_V.raw becomes a release (its number is inside it), with small downloads (deltas) from the
                                          releases before it for the same image
  promote [R]      the newest release (or R) of the test channel goes to stable too
  pull R           take a release back: nobody gets it any more, and who has it gets the one before it again, under a new number
  status           what is where, and how much space it takes
  clean            delete what no list mentions (add, promote and pull do it too)
On the server, under updates_url:
  v1/files/R/tokamak-V.raw, v1/files/R/tokamak-V.from-R0.delta     never change
  v1/CHANNEL/os.sha256       for each KDE Linux image V the newest R: systems move to an image only when it is here
  v1/CHANNEL/tokamak.sha256  the same and the deltas, for systems that stay on V
  v1/CHANNEL/tokamak.metainfo.xml (Discover), updater.tar.gz (install.sh); the lists are signed (.gpg) with ~/.config/tokamak/gnupg
The truth is state/releases.json (releases, channels, pulled); the lists are made from it. The last files stay in releases/ here, for deltas and
pull. TOKAMAK_UPDATES=DIR or REMOTE:PATH, TOKAMAK_UPDATES_URL and TOKAMAK_RELEASES (a folder, instead of state/ and releases/) for tests."""
import argparse, datetime, html, json, os, pathlib, re, shutil, subprocess, sys, tempfile
T = pathlib.Path(__file__).absolute().parent.parent
CONF = json.load(open(T / 'config.json'))
URL = os.environ.get('TOKAMAK_UPDATES_URL') or CONF['updates_url']
DEST = os.environ.get('TOKAMAK_UPDATES') or 'r2:tokamak/' + URL.removeprefix(CONF['download_url']).strip('/')
STACK = pathlib.Path.home() / 'kde/tokamak-stack'      # tokamak-style/build is a link to the one there: one list of releases
ALT = os.environ.get('TOKAMAK_RELEASES')
FILES = pathlib.Path(ALT) if ALT else STACK / 'releases'
STATE = (FILES if ALT else STACK / 'state') / 'releases.json'
GPG = ['gpg', '--homedir', str(pathlib.Path.home() / '.config/tokamak/gnupg'), '--batch', '--yes', '--quiet']
MAX = CONF.get('updates_max_gb', 1.2) * 1e9     # R2's free 10 GB minus the ISO
KEEP_IMAGES, KEEP_LOCAL, DELTAS = 3, 4, 3
CHANNELS = ('test', 'stable')

def run(*a, **k): return subprocess.run([str(x) for x in a], check=True, **k)
def rclone(*a, **k): return run('rclone', '--config', pathlib.Path.home() / '.config/tokamak/rclone.conf', '--retries', 5, '--low-level-retries', 20,
                                '--s3-chunk-size', '64M', '--s3-no-check-bucket', *a, **k)
def upload(src, name): rclone('copyto', src, f'{DEST}/{name}', '--header-upload', 'Cache-Control: ' + ('max-age=31536000' if '/files/' in f'/{name}' else 'no-cache'))
def sha(p): return run('sha256sum', p, capture_output=True, text=True).stdout.split()[0]
def now(): return datetime.datetime.now(datetime.timezone.utc)
def load(): return json.load(open(STATE)) if STATE.exists() else {}
def save(rel):
    STATE.parent.mkdir(parents=True, exist_ok=True); t = STATE.with_suffix('.tmp'); t.write_text(json.dumps(rel, indent=1)); t.replace(STATE)
def raw(r, v): return FILES / r / f'tokamak-{v}.raw'

def number(img):
    """The TOKAMAK_RELEASE and VERSION_ID inside a sysext"""
    with tempfile.TemporaryDirectory(dir=FILES) as t:
        env(img, 'fsck.erofs', f'--extract={t}/x', '--path=/usr/lib/extension-release.d', img, rw=t)
        s = next(pathlib.Path(t).rglob('extension-release.tokamak')).read_text()
    return re.search(r'^TOKAMAK_RELEASE=(\d{12})$', s, re.M)[1], re.search(r'^VERSION_ID=(\d+)$', s, re.M)[1]

def env(img, *cmd, rw):
    """The erofs tools of a KDE Linux image (for computers without them): the newest one that is here"""
    m = sorted((T / 'images').glob('mnt-*/usr/bin/mkfs.erofs'))[-1].parents[2]
    d = pathlib.Path(img).absolute().parent
    run('bwrap', '--ro-bind', m, '/', '--dev', '/dev', '--proc', '/proc', '--tmpfs', '/tmp', '--tmpfs', '/home', '--ro-bind', d, d, '--bind', rw, rw, *cmd,
        stdout=subprocess.DEVNULL)

def newest(rel, channel, v=None):
    """{V: newest R} of a channel"""
    out = {}
    for r in sorted(rel):
        x = rel[r]
        if channel in x['channels'] and not x.get('pulled') and v in (None, x['image']): out[x['image']] = r
    return out

def lists(rel):
    """Per channel: the entries of os.sha256 and tokamak.sha256. Older images give way when the files take more than MAX."""
    keep = {c: dict(sorted(newest(rel, c).items())[-KEEP_IMAGES:]) for c in CHANNELS}
    def files(): return {(r, d) for c in CHANNELS for r in keep[c].values() for d in [None, *rel[r]['deltas']]}
    size = lambda: sum(rel[r]['size'] if d is None else rel[r]['deltas'][d]['size'] for r, d in files())
    while size() > MAX:
        old = [(v, c) for c in CHANNELS for v in keep[c] if v != max(keep[c])]
        if not old: print(f'the files take {size() / 1e9:.2f} GB, more than updates_max_gb'); break
        v, c = min(old); print(f'no room for the Tokamak of KDE Linux {v} on {c}'); del keep[c][v]
    out = {}
    for c in CHANNELS:
        os_, tk = [], []
        for v, r in keep[c].items():
            line = f"{rel[r]['sha256']} *{r}/tokamak-{v}.raw\n"
            os_.append(line); tk.append(line)
            tk += [f"{d['sha256']} *{r}/tokamak-{v}.from-{r0}.delta\n" for r0, d in rel[r]['deltas'].items()]
        out[c] = ''.join(os_), ''.join(tk)
    return out, files()

def metainfo(rel, c):
    rows = [r for r in sorted(rel, reverse=True) if c in rel[r]['channels'] and not rel[r].get('pulled')][:10]
    items = ''.join(f'''    <release version="{r}" date="{r[:4]}-{r[4:6]}-{r[6:8]}">
      <description>{''.join(f"<p>{html.escape(l)}</p>" for l in (rel[r]['notes'] or 'Newest fixes.').splitlines() if l.strip())}</description>
    </release>\n''' for r in rows)
    return f'''<?xml version="1.0" encoding="utf-8"?>
<component type="operating-system">
  <id>love.nicco.tokamak</id>
  <name>Tokamak</name>
  <summary>The Tokamak desktop</summary>
  <description><p>Plasma with the Tokamak fixes and design. Used after the next restart.</p></description>
  <url type="homepage">https://tokam.ac/</url>
  <metadata_license>CC0-1.0</metadata_license>
  <releases>
{items}  </releases>
</component>
'''

def publish(rel):
    """Lists, signatures and the rest from the state; then delete what nothing mentions"""
    save(rel); entries, files = lists(rel)
    with tempfile.TemporaryDirectory(dir=FILES) as t:
        t = pathlib.Path(t)
        shutil.copytree(T / 'build/updater', t / 'updater'); p = t / 'updater/defaults'; p.write_text(p.read_text().replace('@URL@', URL + '/v1'))
        run('tar', '-C', t, '--owner=0', '--group=0', '-czf', t / 'updater.tar.gz', 'updater')
        for c in CHANNELS:
            if not any(c in x['channels'] for x in rel.values()): continue      # after a pull the lists can be empty, and have to say so
            (t / 'tokamak.metainfo.xml').write_text(metainfo(rel, c)); upload(t / 'tokamak.metainfo.xml', f'v1/{c}/tokamak.metainfo.xml')
            upload(t / 'updater.tar.gz', f'v1/{c}/updater.tar.gz')
            for n, text in zip(('os.sha256', 'tokamak.sha256'), entries[c]):
                (t / n).write_text(text); run(*GPG, '--detach-sign', '-o', t / f'{n}.gpg', t / n)
                run('gpgv', '-q', '--keyring', T / 'build/updater/keyring.pgp', t / f'{n}.gpg', t / n, capture_output=True)    # what the clients will do
                upload(t / n, f'v1/{c}/{n}'); upload(t / f'{n}.gpg', f'v1/{c}/{n}.gpg')
    want = {f"{r}/tokamak-{rel[r]['image']}" + ('.raw' if d is None else f'.from-{d}.delta') for r, d in files}
    try: have = rclone('lsf', '-R', '--files-only', f'{DEST}/v1/files', capture_output=True, text=True).stdout.split()
    except subprocess.CalledProcessError: have = []
    for f in have:
        if f not in want: print('deleting', f); rclone('deletefile', f'{DEST}/v1/files/{f}')
    if want - set(have): sys.exit(f'missing on the server: {sorted(want - set(have))}')
    # Here: the newest files, and what a pull could need
    good = [r for r in sorted(rel) if raw(r, rel[r]['image']).exists()]
    for r in good[:-KEEP_LOCAL]:
        if (r, None) not in files: shutil.rmtree(FILES / r)

def add(rel, img, channels, notes):
    FILES.mkdir(parents=True, exist_ok=True)
    r, v = number(img)
    if r in rel: print(f'{r} is a release already'); return r      # publish.sh again after an error: only the lists
    if rel and r < max(rel): sys.exit(f'{r} is older than {max(rel)}')
    f = raw(r, v); f.parent.mkdir(exist_ok=True)
    if not f.exists(): run('cp', '--reflink=auto', img, f)
    x = {'image': v, 'size': f.stat().st_size, 'sha256': sha(f), 'channels': channels, 'notes': notes, 'deltas': {},
         'commit': run('git', '-C', STACK, 'rev-parse', '--short', 'HEAD', capture_output=True, text=True).stdout.strip()}
    upload(f, f'v1/files/{r}/{f.name}')
    old = [o for o in sorted(rel, reverse=True) if rel[o]['image'] == v and raw(o, v).exists()][:DELTAS]
    for o in old:
        d = f.parent / f'tokamak-{v}.from-{o}.delta'
        run(sys.executable, '-I', T / 'build/updater/delta', 'make', raw(o, v), f, d)
        with tempfile.NamedTemporaryFile(dir=FILES) as t:       # what the clients will do
            run(sys.executable, '-c', f'import importlib.machinery as m, sys; d = m.SourceFileLoader("d", {str(T / "build/updater/delta")!r}).load_module(); '
                f'sys.exit(d.apply({str(raw(o, v))!r}, {str(d)!r}, open({t.name!r}, "wb")) != {x["sha256"]!r})')
        n = d.stat().st_size
        if n < 0.4 * x['size']:
            upload(d, f'v1/files/{r}/{d.name}'); x['deltas'][o] = {'size': n, 'sha256': sha(d)}
        d.unlink()
    rel[r] = x
    print(f"release {r} for KDE Linux {v}: {x['size'] / 1e6:.0f} MB" + ''.join(f", {d['size'] / 1e6:.1f} MB from {o}" for o, d in x['deltas'].items()))
    return r

def pull(rel, r):
    v = rel[r]['image']; rel[r]['pulled'] = now().isoformat(timespec='minutes')
    was = rel[r]['channels']
    before = [o for o in sorted(rel) if o < r and rel[o]['image'] == v and not rel[o].get('pulled') and raw(o, v).exists()]
    later = [o for o in rel if o > r and rel[o]['image'] == v and not rel[o].get('pulled') and set(was) <= set(rel[o]['channels'])]
    if later: print('a newer one is out already'); return
    if not before:
        print(f'no release before it for KDE Linux {v}: nobody moves to {v} any more, who is on it keeps this Tokamak until the next one'); return
    o = before[-1]; n = max(now(), datetime.datetime.strptime(max(rel) + '+0000', '%Y%m%d%H%M%z') + datetime.timedelta(minutes=1))
    date = str(int(n.timestamp()) // 60 * 60); n = n.strftime('%Y%m%d%H%M')
    with tempfile.TemporaryDirectory(dir=FILES) as t:
        env(raw(o, v), 'fsck.erofs', f'--extract={t}/x', raw(o, v), rw=t)
        p = pathlib.Path(t) / 'x/usr/lib/extension-release.d/extension-release.tokamak'; p.chmod(0o644)
        p.write_text(re.sub(r'^TOKAMAK_RELEASE=.*$', f'TOKAMAK_RELEASE={n}', p.read_text(), flags=re.M))
        img = f'{t}/new.raw'; mkfs = re.search(r'mkfs\.erofs (-.*?) "', (T / 'build/make-sysext.sh').read_text())[1]
        mkfs = mkfs.replace('$DATE', date).split()
        env(img, 'mkfs.erofs', *mkfs, img, f'{t}/x', rw=t)
        add(rel, img, was, rel[o]['notes'])
        run('chmod', '-R', 'u+w', f'{t}/x')
    print(f'{r} is out, {n} is {o} again')

def main():
    a = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter); s = a.add_subparsers(dest='cmd', required=True)
    p = s.add_parser('add'); p.add_argument('v'); p.add_argument('--channel', choices=CHANNELS, default='test'); p.add_argument('--notes', default='')
    p = s.add_parser('promote'); p.add_argument('r', nargs='?')
    p = s.add_parser('pull'); p.add_argument('r')
    s.add_parser('status'); s.add_parser('clean'); a = a.parse_args()
    rel = load()
    if a.cmd == 'status':
        for r, x in rel.items(): print(r, 'KDE Linux', x['image'], f"{x['size'] / 1e6:.0f} MB", '+'.join(x['channels']), 'pulled' if x.get('pulled') else '',
                                       ' '.join(f"from {o}: {d['size'] / 1e6:.1f} MB" for o, d in x['deltas'].items()))
        return print(f'at {DEST}:', rclone('size', DEST, capture_output=True, text=True).stdout.replace('\n', ' '))
    if a.cmd == 'add': add(rel, a.v if os.sep in a.v else T / f'out/{a.v}/tokamak_{a.v}.raw', ['test'] if a.channel == 'test' else ['test', 'stable'], a.notes)
    elif a.cmd == 'promote':
        r = a.r or max((r for r in rel if not rel[r].get('pulled')), default=None)
        if not r or rel[r].get('pulled'): sys.exit('nothing to promote')
        rel[r]['channels'] = ['test', 'stable']; print(r, 'is stable')
    elif a.cmd == 'pull': pull(rel, a.r)
    publish(rel)

if __name__ == '__main__': main()
