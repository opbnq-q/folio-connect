#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT
for arch in arm64 x86_64; do
  swiftc -O -target "$arch-apple-macosx26.0" -file-prefix-map "$PWD"=. Server.swift -o "$temp/$arch"
done
mkdir -p plugins/folio-connect/bin
lipo -create "$temp/arm64" "$temp/x86_64" -output plugins/folio-connect/bin/folio-mcp
codesign --force --sign - --identifier dev.folio.connect plugins/folio-connect/bin/folio-mcp
