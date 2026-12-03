# Junta os PNGs de um .iconset num .icns sem passar pelo iconutil (que grava EXIF de novo).
# Uso: python3 empacotar-icns.py <pasta.iconset> <saida.icns>
import sys, struct, os
TYPES = [("icp4", "16x16"), ("ic11", "16x16@2x"), ("icp5", "32x32"), ("ic12", "32x32@2x"), ("ic07", "128x128"),
         ("ic13", "128x128@2x"), ("ic08", "256x256"), ("ic14", "256x256@2x"), ("ic09", "512x512"), ("ic10", "512x512@2x")]
src, out = sys.argv[1], sys.argv[2]
body = b""
for t, name in TYPES:
    png = open(os.path.join(src, f"icon_{name}.png"), "rb").read()
    body += t.encode() + struct.pack(">I", len(png) + 8) + png
open(out, "wb").write(b"icns" + struct.pack(">I", len(body) + 8) + body)
