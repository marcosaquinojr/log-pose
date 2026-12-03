#!/bin/zsh
# Prepara uma versão para os Releases do GitHub: monta o .app, compacta em .zip, assina com EdDSA e gera o appcast.xml.
# NÃO publica nada: no fim mostra os comandos para quem for publicar rodar à mão (tag, push e release).
# A chave privada EdDSA fica só no Keychain do Mac (conta "log-pose", criada com generate_keys --account log-pose).
set -euo pipefail
cd "$(dirname "$0")/.."

REPO="marcosaquinojr/log-pose"
VERSION="$(sed -n 's/^VERSION="\(.*\)"/\1/p' install.sh)"
OUT="dist/v$VERSION"
BIN=".build/artifacts/sparkle/Sparkle/bin"
fail() { print -u2 "\n✗ $1"; exit 1; }

[[ -n "$VERSION" ]] || fail "Não achei VERSION no install.sh."
grep -q "^## \[$VERSION\]" CHANGELOG.md || fail "O CHANGELOG.md não tem a seção [$VERSION]."
[[ -z "$(git status --porcelain)" ]] || print -u2 "! Há mudanças não commitadas: o pacote sai do código como está agora."

echo "→ Montando o Log Pose $VERSION…"
rm -rf "$OUT"; mkdir -p "$OUT"
STAGE_ONLY="$PWD/$OUT/LogPose.app" ./install.sh
[[ -x "$BIN/generate_appcast" ]] || fail "Ferramentas do Sparkle não encontradas em $BIN (rode o install.sh uma vez)."
"$BIN/generate_keys" --account log-pose -p >/dev/null 2>&1 \
  || fail "Sem a chave EdDSA no Keychain. Crie com: $BIN/generate_keys --account log-pose"

ZIP="$OUT/LogPose-$VERSION.zip"
ditto -c -k --sequesterRsrc --keepParent "$OUT/LogPose.app" "$ZIP"
rm -rf "$OUT/LogPose.app"

# Notas da versão: a seção do CHANGELOG em HTML, com o mesmo nome do .zip (o generate_appcast embute no feed).
NOTES_MD="$OUT/notas-$VERSION.md"
awk -v v="## [$VERSION]" 'index($0, v) == 1 {on=1; next} /^## \[/ {on=0} on && /^- / {print}' CHANGELOG.md > "$NOTES_MD"
{
  print "<h2>Log Pose $VERSION</h2><ul>"
  sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g' -e 's/^- \(.*\)/<li>\1<\/li>/' "$NOTES_MD"
  print "</ul>"
} > "$OUT/LogPose-$VERSION.html"

"$BIN/generate_appcast" --account log-pose --embed-release-notes \
  --download-url-prefix "https://github.com/$REPO/releases/download/v$VERSION/" \
  --link "https://github.com/$REPO" -o "$OUT/appcast.xml" "$OUT"
rm -f "$OUT/LogPose-$VERSION.html"
grep -q 'sparkle:edSignature' "$OUT/appcast.xml" || fail "O appcast saiu sem assinatura EdDSA."

cat <<MSG

✓ Pronto em $OUT (nada foi publicado):
  $(cd "$OUT" && ls -1 | tr '\n' ' ')

Para publicar (só com o OK de quem mantém o projeto):
  git tag v$VERSION && git push origin main v$VERSION
  gh release create v$VERSION "$ZIP" "$OUT/appcast.xml" --repo $REPO --title "Log Pose $VERSION" --notes-file "$NOTES_MD"

O app procura em https://github.com/$REPO/releases/latest/download/appcast.xml,
então a versão nova chega a todos assim que o release sair como "latest".
MSG
