#!/usr/bin/env bash
# ============================================================================
# scripts/check-no-skiptests.sh — guard skipTests (SPEC-017, norma #2, FR-2.3/2.4)
#
# Fa fallar si `skipTests` o `maven.test.skip` apareixen als Dockerfiles o
# POM de build: el CI d'un repo Java no ha de poder construir la imatge
# variant-se les proves de manera silenciosa (FR-2.2/FR-2.3).
#
# Abast (FR-2.4): services/*/Dockerfile i services/*/pom.xml. Conscient de
# submòduls: un submodule no checkejat (directori buit) és avís, no error —
# al CI el checkout va amb `submodules: recursive`, però un clone local
# pot anar parcial.
#
# Ús:  scripts/check-no-skiptests.sh [root]   (per defecta: arrel del repo)
# Eix: 0 = net · 1 = almenys una violació
# ============================================================================
set -u

ROOT="${1:-$(cd "$(dirname "$0")/.." && pwd)}"
if ! cd "$ROOT"; then
  echo "check-no-skiptests: arrel no accessible: $ROOT" >&2
  exit 1
fi

PATTERN='skipTests|maven\.test\.skip'

for f in services/*/Dockerfile services/*/pom.xml; do
  [ -f "$f" ] || continue
  if hits="$(grep -nE "$PATTERN" "$f")"; then
    echo "violation:"
    echo "$hits"
    exit 1
  fi
done

echo "check-no-skiptests: 0 violacions"
exit 0
