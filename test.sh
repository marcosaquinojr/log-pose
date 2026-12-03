#!/bin/zsh
# Testes do Log Pose (primeira abertura, Novidades e cor principal), sem abrir o app.
set -euo pipefail
cd "$(dirname "$0")"
BIN="$(mktemp -d)/testes"
xcrun swiftc -swift-version 5 -target "$(uname -m)-apple-macos14.0" -o "$BIN" Sources/Novidades.swift Sources/Accent.swift Tests/main.swift
"$BIN" "$PWD"
