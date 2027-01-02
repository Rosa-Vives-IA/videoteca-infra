#!/usr/bin/env bash
# ============================================================================
# tests/b2/run.sh — runner de fixtures de la B2 (SPEC-017, TDD §RED/GREEN).
#
# Aresta: fixture plantada → exit 1; neta → exit 0. Els casos s'afigen:
# un cas per PR de la sèrie (PR 1: #2 guard skipTests).
#
# Ús:  tests/b2/run.sh          (fora del repo o hi dins, no importa)
# Eix: els scripts no muten res (NFR-1) — el runner monta arbres temporals
#      amb les fixtures plantades i els neteja en acabar.
# ============================================================================
set -u

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
PASS=0
FAIL=0

expect_exit() {
  local expected="$1" label="$2"
  shift 2
  local rc=0 out=""
  out="$("$@" 2>&1)" || rc=$?
  if [ "$rc" -eq "$expected" ]; then
    PASS=$((PASS + 1))
    printf 'PASS  %-24s (exit %s)\n' "$label" "$rc"
  else
    FAIL=$((FAIL + 1))
    printf 'FAIL  %-24s (esperava exit %s, ha tret %s)\n' "$label" "$expected" "$rc"
    printf '%s\n' "$out" | sed 's/^/        /'
  fi
}

# --------------------------------------------------------------------------
# #2 — guard skipTests d'infra (FR-2.4): scripts/check-no-skiptests.sh
#   [argument: arrel de l'escaneig; per defecta <arrel del repo>]
#   bad  = Dockerfile.skiptests plantat  → exit 1 (missatge amb línia)
#   ms   = pom amb maven.test.skip       → exit 1 (segon branch del pattern)
#   good = Dockerfile net + buides       → exit 0
# --------------------------------------------------------------------------
GUARD="$ROOT/scripts/check-no-skiptests.sh"
tmp_bad="$(mktemp -d)"
tmp_good="$(mktemp -d)"
tmp_ms="$(mktemp -d)"
mkdir -p "$tmp_bad/services/bad" "$tmp_good/services/good" "$tmp_good/services/empty" "$tmp_ms/services/ms"
cp "$ROOT/tests/b2/Dockerfile.skiptests" "$tmp_bad/services/bad/Dockerfile"
cp "$ROOT/tests/b2/pom.maven-skip.xml" "$tmp_ms/services/ms/pom.xml"
printf 'FROM eclipse-temurin:25-jre\nCOPY --from=build /app.jar /app.jar\n' \
  > "$tmp_good/services/good/Dockerfile"

expect_exit 1 "#2 bad (plantat)" bash "$GUARD" "$tmp_bad"
expect_exit 1 "#2 bad-maven-skip" bash "$GUARD" "$tmp_ms"
expect_exit 0 "#2 good (net)" bash "$GUARD" "$tmp_good"
rm -rf "$tmp_bad" "$tmp_good" "$tmp_ms"

# --------------------------------------------------------------------------
# #7 — compose segur (FR-7.1/7.2, AC-12/13): scripts/check-compose.sh --file
#   bad  = tests/b2/compose-ports-violation.yaml (port 9200:9200 sense
#          127.0.0.1, imatge :latest, healthcheck absent) → exit 1 (3 tipus)
#   good = compose viu → exit 0 (13 ports 127.0.0.1, 7 imatges pinades,
#          10 healthchecks + 5 excepcions — AC-12)
#   7c   = compose-longport-violation.yaml (long-syntax sense `published`:
#          DA N1 — el runtime el publica a port efímera) → exit 1
# Més 3 verificacions de resume (gate N2: l'exit 1 de bad sobreviuria a un
# check mort — M1/M2/M3 del DA —; el resume per tipus, no).
# --------------------------------------------------------------------------
COMPOSE_CHECK="$ROOT/scripts/check-compose.sh"
expect_exit 1 "#7 bad (3 violacions)" bash "$COMPOSE_CHECK" --file "$ROOT/tests/b2/compose-ports-violation.yaml"
expect_exit 0 "#7 good (compose viu)" bash "$COMPOSE_CHECK" --file "$ROOT/docker-compose.yaml"
expect_exit 1 "#7c longport (N1)" bash "$COMPOSE_CHECK" --file "$ROOT/tests/b2/compose-longport-violation.yaml"

OUT7="$(bash "$COMPOSE_CHECK" --file "$ROOT/tests/b2/compose-ports-violation.yaml" 2>&1)" || true
for tok in "ports 1" "imatges 1" "healthcheck 1"; do
  case "$OUT7" in
    *"$tok"*) PASS=$((PASS + 1)); printf 'PASS  %-24s (token "%s")\n' "#7 resume «$tok»" "$tok" ;;
    *)        FAIL=$((FAIL + 1)); printf 'FAIL  %-24s (no hi ha "%s" al resume)\n' "#7 resume «$tok»" "$tok" ;;
  esac
done

# --------------------------------------------------------------------------
# #8 — memory sync (FR-9.2, AC-14/15): scripts/check-memory-sync.sh
#   [--compose <f>] [--memory <f>].
#   bad  = compose viu amb frontend 3001→3002 (drift generat en calent del
#          compose, sense tocar el block) → exit 1 amb diff legible
#   good = compose viu + block de .memory/architecture.md → exit 0 (AC-14)
#   exit-2 = compose no resolgut (DA N3 del gate §3.5: els guards d'entorn
#           s'havien de veure al runner, no només a la bateria manual)
#   NFR-5: hash de .memory/architecture.md abans i després de cada execució
#          (l'script només el LLEIX; si l'escrigués el check no podria
#          fallar mai).
# --------------------------------------------------------------------------
MEMCHECK="$ROOT/scripts/check-memory-sync.sh"
MEMFILE="$ROOT/.memory/architecture.md"
H_BEFORE="$(md5sum "$MEMFILE" | cut -d' ' -f1)"
DRIFT="$(mktemp)"
sed 's/"127\.0\.0\.1:3001:3001"/"127.0.0.1:3002:3002"/' \
  "$ROOT/docker-compose.yaml" > "$DRIFT"
expect_exit 1 "#8 bad (drift 3001→3002)" bash "$MEMCHECK" --compose "$DRIFT" --memory "$MEMFILE"
H_BAD="$(md5sum "$MEMFILE" | cut -d' ' -f1)"

OUT8="$(bash "$MEMCHECK" --compose "$DRIFT" --memory "$MEMFILE" 2>&1)" || true
case "$OUT8" in
  *"3002"*) PASS=$((PASS + 1)); printf 'PASS  %-24s (token "3002")\n' "#8 diff legible" ;;
  *)        FAIL=$((FAIL + 1)); printf 'FAIL  %-24s (no hi ha "3002" al diff)\n' "#8 diff legible" ;;
esac

expect_exit 0 "#8 good (sync)" bash "$MEMCHECK" --compose "$ROOT/docker-compose.yaml" --memory "$MEMFILE"
H_GOOD="$(md5sum "$MEMFILE" | cut -d' ' -f1)"
expect_exit 2 "#8 exit-2 (compose mort)" bash "$MEMCHECK" --compose /nope.yaml --memory "$MEMFILE"
rm -f "$DRIFT"

if [ "$H_BEFORE" = "$H_BAD" ] && [ "$H_BAD" = "$H_GOOD" ]; then
  PASS=$((PASS + 1)); printf 'PASS  %-24s\n' "#8 NFR-5 (hash)"
else
  FAIL=$((FAIL + 1)); printf 'FAIL  %-24s (architecture.md mutat per l%s\\047script)\n' "#8 NFR-5 (hash)"
fi

# --------------------------------------------------------------------------
# #4 — sweep de credencials (FR-4.3/4.5, AC-7): scripts/check-secrets-sweep.sh
#   --extra sobre la fixture tests/b2/secrets. La font no té .git → el sweep
#   la cou (còpia mktemp + git init + commit) i l'escaneja com a repo propi:
#   els finding surten amb paths relatius a la font (aws.txt) i el filtre de
#   demo NO els menja → exit 1. ROOT = arrebúit buit (només s'escaneja la
#   font extreta). Binary: GITLEAKS= al PATH o al PATH (sinó SKIP).
# --------------------------------------------------------------------------
SWEEP="$ROOT/scripts/check-secrets-sweep.sh"
GBIN="${GITLEAKS:-$(command -v gitleaks 2>/dev/null || true)}"
if [ -n "$GBIN" ]; then
  SCRATCH="$(mktemp -d)"
  expect_exit 1 "#4 extra (fixture)" env GITLEAKS="$GBIN" bash "$SWEEP" \
    --extra "$ROOT/tests/b2/secrets" "$SCRATCH"
  rm -rf "$SCRATCH"
else
  printf 'SKIP  %-24s (gitleaks no és al PATH; GITLEAKS=/path/gitleaks)\n' "#4 extra"
fi

# --------------------------------------------------------------------------
# #4b — sweep crash-buit (DA N1, gate §3.5 PR 13): GITLEAKS stub amb rc≠0 i
#   stdout buit → violation, no PASS buit. Abans del tractament, la
#   normalització a [] davantera del guard jq cuïa el crash com a «0
#   troballes, exit 0» (falsa netesa). Stub autònom: cuina sense GITLEAKS
#   real (l'SKIP del #4 no el salta).
# --------------------------------------------------------------------------
STUBDIR="$(mktemp -d)"
printf '#!/bin/sh\nexit 3\n' > "$STUBDIR/gitleaks-stub"
chmod +x "$STUBDIR/gitleaks-stub"
SCRATCH4B="$(mktemp -d)"
expect_exit 1 "#4b crash-buit (N1)" env GITLEAKS="$STUBDIR/gitleaks-stub" bash "$SWEEP" \
  --extra "$ROOT/tests/b2/secrets" "$SCRATCH4B"
rm -rf "$STUBDIR" "$SCRATCH4B"

printf '\n%s\n' "Runner B2: $PASS pass / $FAIL fail"
[ "$FAIL" -eq 0 ] || exit 1
