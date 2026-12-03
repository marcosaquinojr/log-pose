#!/bin/zsh
# Compila o Log Pose a partir do código e instala em /Applications/LogPose.app.
# Precisa só das Command Line Tools da Apple (ou do Xcode). Outro destino: DEST=~/Applications ./install.sh
set -euo pipefail
cd "$(dirname "$0")"

VERSION="1.0.0"
BUILD_NUMBER="1"
BUNDLE_ID="io.github.logpose.app"
DEST="${DEST:-/Applications}"
APP="$DEST/LogPose.app"

fail() { print -u2 "\n✗ $1"; exit 1; }

# ---------- requisitos ----------
MACOS="$(sw_vers -productVersion)"
[[ "${MACOS%%.*}" -ge 14 ]] || fail "O Log Pose precisa do macOS 14 (Sonoma) ou mais novo. Este Mac está no $MACOS."

if ! xcrun --find swiftc >/dev/null 2>&1; then
  fail "Falta o compilador Swift. Instale as ferramentas de linha de comando da Apple com:
    xcode-select --install
  e rode ./install.sh de novo. (Se já usa o Xcode, abra-o uma vez e aceite a licença.)"
fi
xcrun swiftc --version >/dev/null 2>&1 || fail "O swiftc não rodou. Se usa o Xcode, aceite a licença com: sudo xcodebuild -license accept"

[[ -w "$DEST" ]] || fail "Sem permissão para escrever em $DEST. Use uma conta de administrador ou instale na sua pasta:
    DEST=~/Applications ./install.sh"

ARCH="$(uname -m)"
echo "→ Compilando o Log Pose $VERSION para $ARCH (macOS $MACOS)…"
BUILD="$(mktemp -d)"
trap 'rm -rf "$BUILD"' EXIT

xcrun swiftc -O -swift-version 5 -parse-as-library -target "$ARCH-apple-macos14.0" \
  -o "$BUILD/LogPose" Sources/*.swift \
  -framework SwiftUI -framework AppKit -framework Charts -framework IOKit -framework ServiceManagement \
  || fail "A compilação falhou. Veja as mensagens acima."

# ---------- pacote .app ----------
STAGE="$BUILD/LogPose.app"
mkdir -p "$STAGE/Contents/MacOS" "$STAGE/Contents/Resources"
cp "$BUILD/LogPose" "$STAGE/Contents/MacOS/LogPose"
cp Resources/AppIcon.icns CHANGELOG.md "$STAGE/Contents/Resources/"
cp -R Resources/Fonts "$STAGE/Contents/Resources/Fonts"

cat > "$STAGE/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>Log Pose</string>
  <key>CFBundleDisplayName</key><string>Log Pose</string>
  <key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
  <key>CFBundleExecutable</key><string>LogPose</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$BUILD_NUMBER</string>
  <key>CFBundleDevelopmentRegion</key><string>pt-BR</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.utilities</string>
  <key>ATSApplicationFontsPath</key><string>Fonts</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSAppleEventsUsageDescription</key><string>O Log Pose pede ao Finder para esvaziar a Lixeira.</string>
</dict>
</plist>
PLIST

# Assinatura local (ad hoc): sem conta de desenvolvedor e sem notarização.
codesign --force --sign - "$STAGE" >/dev/null 2>&1 || fail "O codesign falhou."

# ---------- instalação ----------
pkill -x LogPose 2>/dev/null && sleep 1 || true
rm -rf "$APP"
cp -R "$STAGE" "$APP"
touch "$APP"
echo "✓ Instalado em $APP"
echo "  Abra com: open \"$APP\""
