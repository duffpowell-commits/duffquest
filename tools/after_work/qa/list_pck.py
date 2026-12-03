#!/usr/bin/env python3
"""WRR-QA-001: list the files inside a Godot 4 .pck (pack format 2 or 3). Read-only. Usage: list_pck.py file.pck"""
import struct, sys
def entries(path):
    d = open(path, 'rb').read()
    assert d[:4] == b'GDPC', 'not a Godot pack'
    fmt, ma, mi, pa = struct.unpack_from('<4I', d, 4); pos = 20
    flags = struct.unpack_from('<I', d, pos)[0]; pos += 4
    assert not flags & 1, 'encrypted directory: cannot list'
    pos += 8  # file base
    if fmt >= 3: dir_off = struct.unpack_from('<Q', d, pos)[0]; pos = dir_off
    else: pos += 16 * 4
    n = struct.unpack_from('<I', d, pos)[0]; pos += 4; out = []
    for _ in range(n):
        ln = struct.unpack_from('<I', d, pos)[0]; pos += 4
        name = d[pos:pos+ln].rstrip(b'\0').decode(); pos += ln
        pos += 8 + 8 + 16 + 4
        out.append(name)
    return fmt, (ma, mi, pa), out
if __name__ == '__main__':
    fmt, ver, names = entries(sys.argv[1])
    print('# pack format %d, Godot %d.%d.%d, %d files' % (fmt, *ver, len(names)))
    for n in names: print(n)
