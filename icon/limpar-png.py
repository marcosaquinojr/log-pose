# Remove metadados de PNG (eXIf, iTXt, tEXt, zTXt, iCCP, tIME...); mantém só o necessário para desenhar.
import sys, struct, zlib
KEEP = {b'IHDR', b'PLTE', b'IDAT', b'IEND', b'tRNS', b'sRGB', b'gAMA', b'cHRM', b'pHYs'}
def chunk(t, d): return struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d) & 0xffffffff)
for p in sys.argv[1:]:
    d = open(p, 'rb').read(); assert d[:8] == b'\x89PNG\r\n\x1a\n', p
    out, i, srgb, had_icc = [d[:8]], 8, False, False
    while i < len(d):
        n, = struct.unpack('>I', d[i:i+4]); t = d[i+4:i+8]; body = d[i+8:i+8+n]; i += 12 + n
        if t == b'iCCP': had_icc = True; continue
        if t == b'sRGB': srgb = True
        if t in KEEP:
            if t == b'IDAT' and had_icc and not srgb: out.append(chunk(b'sRGB', b'\x00')); srgb = True
            out.append(chunk(t, body))
    open(p, 'wb').write(b''.join(out))
