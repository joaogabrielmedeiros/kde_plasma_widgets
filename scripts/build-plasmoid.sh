#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

VERSION="$(python3 -c 'import json; print(json.load(open("metadata.json"))["KPlugin"]["Version"])')"
PKG_ID="$(python3 -c 'import json; print(json.load(open("metadata.json"))["KPlugin"]["Id"])')"
OUT_FILE="${PKG_ID}-${VERSION}.plasmoid"

echo "==> Compiling translations..."
python3 scripts/compile-mo.py

echo "==> Running unit tests..."
python3 -m unittest discover -s tests -v

echo "==> Packaging ${OUT_FILE}..."
rm -f "$OUT_FILE"
zip -r "$OUT_FILE" contents metadata.json LICENSE README.md CHANGELOG.md -x '*/__pycache__/*' '*.pyc'

echo "==> Built ${OUT_FILE} successfully."
