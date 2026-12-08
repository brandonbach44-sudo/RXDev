#!/usr/bin/env bash
# Runs the CLAUDE.md check loop. Usage: bash tools/check.sh  (from anywhere)
set -euo pipefail
cd "$(dirname "$0")/.."

if [ ! -f globalTypes.d.luau ]; then
  curl -sL -o globalTypes.d.luau https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/main/scripts/globalTypes.d.luau
fi
if [ ! -d ServerPackages ]; then
  wally install
fi

rojo sourcemap default.project.json -o sourcemap.json
luau-lsp analyze --definitions=globalTypes.d.luau --sourcemap=sourcemap.json src tests
selene src tests
stylua src tests
echo "CHECKS PASSED"
