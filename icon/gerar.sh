#!/bin/zsh
# Regera Resources/AppIcon.icns a partir do desenho em código (icon/desenhar-icone.swift).
set -euo pipefail
cd "$(dirname "$0")"
TMP="$(mktemp -d)"
swift desenhar-icone.swift "$TMP/icon-1024.png"
mkdir -p "$TMP/AppIcon.iconset"
for s in 16 32 128 256 512; do
  sips -z $s $s "$TMP/icon-1024.png" --out "$TMP/AppIcon.iconset/icon_${s}x${s}.png" >/dev/null
  sips -z $((s * 2)) $((s * 2)) "$TMP/icon-1024.png" --out "$TMP/AppIcon.iconset/icon_${s}x${s}@2x.png" >/dev/null
done
python3 limpar-png.py "$TMP/icon-1024.png" "$TMP"/AppIcon.iconset/*.png   # sem EXIF/XMP do sips
python3 empacotar-icns.py "$TMP/AppIcon.iconset" ../Resources/AppIcon.icns
cp "$TMP/icon-1024.png" icon-1024.png
rm -rf "$TMP"
echo "Ícone gerado em Resources/AppIcon.icns"
