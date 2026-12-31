#!/usr/bin/env python3
"""swap-live.py ISO LIVE.raw OUT.qcow2: OUT is ISO with LIVE.raw as its last partition (KDELinuxLiveExt), stored as the difference
from ISO, which isn't touched. Rewrites the GPT for the partition's new size."""
import os, struct, subprocess, sys, tempfile, zlib
iso, live, out = sys.argv[1:]; S = 512
f = open(iso, 'rb'); f.seek(S); h = bytearray(f.read(S))
assert h[:8] == b'EFI PART'
lba, n, sz = struct.unpack('<QII', h[72:88]); f.seek(lba * S); e = bytearray(f.read(n * sz))
used = [i for i in range(n) if e[i * sz:i * sz + 16] != bytes(16)]
p = max(used, key=lambda i: struct.unpack('<Q', e[i * sz + 32:i * sz + 40])[0]) * sz
assert e[p + 56:p + 128].decode('utf-16le').rstrip('\0') == 'KDELinuxLiveExt'
first = struct.unpack('<Q', e[p + 32:p + 40])[0]
last = first + (os.path.getsize(live) + S - 1) // S - 1
tail = (n * sz + S - 1) // S
total = max((last + 1 + tail + 1 + 2047) // 2048 * 2048, os.path.getsize(iso) // S)      # 1 MiB steps
e[p + 40:p + 48] = struct.pack('<Q', last)
def header(own, other, entries):
    x = bytearray(h); x[24:56] = struct.pack('<QQQQ', own, other, struct.unpack('<Q', h[40:48])[0], total - tail - 2)
    x[72:80] = struct.pack('<Q', entries); x[88:92] = struct.pack('<I', zlib.crc32(e)); x[16:20] = bytes(4)
    x[16:20] = struct.pack('<I', zlib.crc32(x[:struct.unpack('<I', h[12:16])[0]])); return bytes(x)
subprocess.run(['qemu-img', 'create', '-q', '-f', 'qcow2', '-b', iso, '-F', 'raw', out, str(total * S)], check=True)
with tempfile.TemporaryDirectory(dir=os.path.dirname(os.path.abspath(out))) as t:
    cmds = []
    def put(at, data=None, path=None):
        if path is None:
            path = f'{t}/{at}'; open(path, 'wb').write(data)
        l = os.path.getsize(path); cmds.extend(['-c', f'write -q -s {path} {at * S} {(l + S - 1) // S * S}'])
    put(1, header(1, total - 1, lba)); put(lba, bytes(e)); put(first, path=os.path.abspath(live))
    put(total - 1 - tail, bytes(e).ljust(tail * S, b'\0')); put(total - 1, header(total - 1, 1, total - 1 - tail))
    subprocess.run(['qemu-io', '-f', 'qcow2', *cmds, out], check=True)
