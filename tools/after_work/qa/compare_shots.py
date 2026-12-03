#!/usr/bin/env python3
"""WRR-QA-001 step 3c: compare BEFORE and AFTER screenshot folders (same names). Read-only on both folders;
writes only diff images + report.json into the --out folder. Never updates a baseline: an intentional change is
reviewed by a person looking at the before/after/diff images. Exit 1 if anything changed or is missing.
Pure Python + zlib PNG reader (RGB/RGBA 8-bit, as Godot saves). partial QA, not full-day play."""
import json, struct, sys, zlib, argparse
from pathlib import Path

def read_png(p):
    data = Path(p).read_bytes(); assert data[:8] == b'\x89PNG\r\n\x1a\n', p
    pos, idat, w = 8, b'', 0
    while pos < len(data):
        ln, typ = struct.unpack('>I4s', data[pos:pos+8]); body = data[pos+8:pos+8+ln]; pos += 12 + ln
        if typ == b'IHDR': w, h, depth, ctype = struct.unpack('>IIBB', body[:10]); assert depth == 8 and ctype in (2, 6), (p, depth, ctype)
        elif typ == b'IDAT': idat += body
    bpp = 4 if ctype == 6 else 3; raw = zlib.decompress(idat); stride = w * bpp; rows, prev = [], bytearray(stride)
    for y in range(h):
        f = raw[y*(stride+1)]; line = bytearray(raw[y*(stride+1)+1:(y+1)*(stride+1)])
        for x in range(stride):
            a = line[x-bpp] if x >= bpp else 0; b = prev[x]; c = prev[x-bpp] if x >= bpp else 0
            if f == 1: line[x] = (line[x] + a) & 255
            elif f == 2: line[x] = (line[x] + b) & 255
            elif f == 3: line[x] = (line[x] + (a + b) // 2) & 255
            elif f == 4:
                pa, pb, pc = abs(b - c), abs(a - c), abs(a + b - 2*c)
                line[x] = (line[x] + (a if pa <= pb and pa <= pc else b if pb <= pc else c)) & 255
        rows.append(bytes(line)); prev = line
    return w, h, bpp, rows

def write_png(p, w, h, rows):
    raw = b''.join(b'\x00' + r for r in rows)
    def chunk(t, b): return struct.pack('>I', len(b)) + t + b + struct.pack('>I', zlib.crc32(t + b) & 0xffffffff)
    Path(p).write_bytes(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 2, 0, 0, 0)) + chunk(b'IDAT', zlib.compress(raw, 6)) + chunk(b'IEND', b''))

def main():
    ap = argparse.ArgumentParser(); ap.add_argument('before'); ap.add_argument('after'); ap.add_argument('--out', required=True)
    ap.add_argument('--tolerance', type=int, default=8, help='per-channel difference ignored as render noise')
    a = ap.parse_args(); out = Path(a.out); out.mkdir(parents=True, exist_ok=True)
    names = sorted({p.name for p in Path(a.before).glob('*.png')} | {p.name for p in Path(a.after).glob('*.png')})
    report, changed = [], 0
    for n in names:
        b, f = Path(a.before) / n, Path(a.after) / n
        if not b.exists() or not f.exists():
            report.append({'shot': n, 'status': 'missing-before' if not b.exists() else 'missing-after'}); changed += 1; continue
        w1, h1, bpp1, r1 = read_png(b); w2, h2, bpp2, r2 = read_png(f)
        if (w1, h1) != (w2, h2):
            report.append({'shot': n, 'status': 'size-changed', 'before': [w1, h1], 'after': [w2, h2]}); changed += 1; continue
        diff_rows, bad = [], 0
        for y in range(h1):
            row = bytearray()
            for x in range(w1):
                p1 = r1[y][x*bpp1:x*bpp1+3]; p2 = r2[y][x*bpp2:x*bpp2+3]
                d = max(abs(p1[i] - p2[i]) for i in range(3))
                if d > a.tolerance: bad += 1; row += b'\xff\x00\xff'
                else: g = sum(p2) // 9; row += bytes((g, g, g))
            diff_rows.append(bytes(row))
        st = 'same' if bad == 0 else 'changed'
        if bad: changed += 1; write_png(out / ('diff-' + n), w1, h1, diff_rows)
        report.append({'shot': n, 'status': st, 'changed_pixels': bad, 'changed_pct': round(100.0 * bad / (w1 * h1), 3)})
    (out / 'report.json').write_text(json.dumps({'label': 'partial QA, not full-day play', 'tolerance': a.tolerance, 'shots': report}, indent=2))
    for r in report: print('SHOT', r['shot'], r['status'], r.get('changed_pct', ''))
    print('COMPARE %d shots, %d changed or missing (baselines are never rewritten)' % (len(report), changed))
    return 1 if changed else 0

if __name__ == '__main__': sys.exit(main())
