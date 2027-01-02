#!/usr/bin/env bash
# ============================================================================
# scripts/check-no-skiptests.sh — guard skipTests (SPEC-017, norma #2, FR-2.3/2.4)
#
# Fa fallar si `skipTests` o `maven.test.skip` apareixen als Dockerfiles o
# POM de build: el CI d'un repositori Java no ha de poder construir la
# imatge variant-se les proves de manera silenciosa (FR-2.2/FR-2.3).
# Limitació documentada (FR-2.3): la detecció és per patró de text, no
# semàntica — el complement real és `mvn verify` al ci.yml de cada repo.
#
# Abast (FR-2.4): services/*/Dockerfile i services/*/pom.xml. Conscient de
# submòduls: un submodule no checkejat (directori sense els dos fitxers)
# és avís, no error — al CI els submòduls s'inicialen de manera
# explícita (`SUBMODULE_TOKEN`), però un clone local pot anar parcial.
#
# Ús:  scripts/check-no-skiptests.sh [root]   (per defecta: arrel del repo)
# Eix: 0 = net · 1 = almenys una violació (fitxer:línia al report)
# ============================================================================
set -u

ROOT="${1:-$(cd "$(dirname "$0")/.." && pwd)}"
if ! cd "$ROOT"; then
  echo "check-no-skiptests: arrel no accessible: $ROOT" >&2
  exit 1
fi

PATTERN='skipTests|maven\.test\.skip'

services=0
scanned=0
violations=0

for dir in services/*/; do
  [ -d "$dir" ] || continue
  services=$((services + 1))
  found=0
  for f in "$dir"Dockerfile "$dir"pom.xml; do
    [ -f "$f" ] || continue
    found=1
    scanned=$((scanned + 1))
    if hits="$(grep -nE "$PATTERN" "$f")"; then
      violations=$((violations + 1))
      echo "violation  $f"
      printf '%s\n' "$hits" | sed 's/^/  /'
    fi
  done
  if [ "$found" -eq 0 ]; then
    echo "avís  $(basename "$dir") — sense Dockerfile/pom.xml (submodule no checkejat?; s'omet)"
  fi
done

if [ "$violations" -gt 0 ]; then
  echo ""
  echo "check-no-skiptests: $violations violacions ($scanned fitxer(s) de $services servei(s))" >&2
  exit 1
fi

echo "check-no-skiptests: net ($scanned fitxer(s) de $services servei(s), 0 violacions)"
