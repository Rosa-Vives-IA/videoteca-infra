#!/usr/bin/env bash
# ============================================================================
# scripts/check-compose.sh — Docker Compose segur (SPEC-017, norma #7, FR-7)
#
# Avalua el compose un cop normalitzat (`docker compose config`) i emet una
# línia per violació (exit 1) o exit 0 si està impecable (AC-12). Tres
# mirades (FR-7.1):
#
#   1. ports (FR-7.1.2): tota entrada de port publicat ha de tindre
#      host_ip == "127.0.0.1". Un port sense host_ip (publicat a tots les
#      interfícies) o amb 0.0.0.0/una altra IP = violació. Sense filtre per
#      `published` (gate §3.5, DA N1): la long-syntax sense `published`
#      normalitza {mode, target, protocol} — sense host_ip — però el runtime
#      el publica a port efímera (0.0.0.0:32768->80/tcp, probe DA); i
#      l'expose-only no consta a ports (v5.8.1: `ports: null`). Tota
#      entrada de `ports` és, per tant, un mapping de port real.
#   2. imatges (FR-7.1.3): tot camp `image` porta `:<tag>`; el tag no pot
#      ser `latest` ni buit. Els serveis `build:`-only no s'avaluen: el
#      compose normalitzat (v5.8.1) no els sintetitza `image` (verificat —
#      els 8 build-only d'infra no en tenen). El pin per digest
#      (`@sha256:…`) és més fort pero NO obligatori (FR-7.2). La comparació
#      de tag és literal: `LATEST` és un tag distint de `latest` (DA N4).
#   3. healthchecks (FR-7.1.4): tot servei té `healthcheck` o consta a la
#      llista d'excepcions (FR-7.2, justificades al script).
#
# Què significa «saú» per a cada classe (FR-7.2): serveis llargs tenen
# probe real (readiness d'actuator o `/dev/tcp` segons la imatge); els
# sidecars `restart: "no"` (kafka-topics-init) exiten 0 per disseny; els
# productors sense port a l'host (actors) no tenen res que probejar.
#
# Resolució (FR-7.1.1): `docker compose -f <file> config --format json`.
# Fallback (NFR-2): compose que no suport `--format json` → `config` YAML
# → python3/PyYAML → JSON; els dos camins passen per jq (la conversió és
# la única depència addicional, i només al camí degradat).
#
# Ús:  scripts/check-compose.sh --file <compose>
#      (sense --file: docker-compose.yaml de l'arrel del repo)
# Eix: 0 = impecable · 1 = violacions (una línia per violació) · 2 = entorn
# ============================================================================
set -u

FILE=""
while [ $# -gt 0 ]; do
  case "$1" in
    --file)
      [ -n "${2:-}" ] || { echo "check-compose: --file exigeix un path" >&2; exit 2; }
      FILE="$2"; shift 2 ;;
    -h|--help)
      echo "Ús: $(basename "$0") [--file <compose>]"
      echo "  --file  compose a avaluar (per defecte: docker-compose.yaml del repo)"
      exit 0 ;;
    *) FILE="$1"; shift ;;
  esac
done
[ -n "$FILE" ] || FILE="$(cd "$(dirname "$0")/.." && pwd)/docker-compose.yaml"

command -v jq >/dev/null 2>&1 || { echo "check-compose: jq no és al PATH" >&2; exit 2; }
command -v docker >/dev/null 2>&1 || { echo "check-compose: docker compose v2 no és al PATH" >&2; exit 2; }
[ -f "$FILE" ] || { echo "check-compose: compose no trobat: $FILE" >&2; exit 2; }

# --- Resolució del compose (FR-7.1.1 + fallback NFR-2) ----------------------
JSON=""
if JSON="$(docker compose -f "$FILE" config --format json 2>/dev/null)"; then
  :
else
  YAML=""
  if YAML="$(docker compose -f "$FILE" config 2>/dev/null)"; then
    JSON="$(printf '%s\n' "$YAML" | python3 -c 'import sys, yaml, json; json.dump(yaml.safe_load(sys.stdin.read()), sys.stdout)' 2>/dev/null)" || JSON=""
  fi
fi
[ -n "$JSON" ] || { echo "check-compose: compose no resolgut: $FILE (ni --format json ni fallback YAML→python3)" >&2; exit 2; }
jq -e '.services' >/dev/null 2>&1 <<<"$JSON" || { echo "check-compose: JSON del compose sense clau .services" >&2; exit 2; }

# --- Llista d'excepcions de healthcheck (FR-7.2) ----------------------------
# Cada alta s'hi justifia (regra FR-7.2):
#   phpmyadmin        — UI administrativa (dev-only; no té probe)
#   frontend          — Nuxt dev server (node:22-alpine; no té probe)
#   mail              — Mailpit (SMTP de desenvolupament; UI al :8025)
#   kafka-topics-init — sidecar `restart: "no"`: exita 0 per disseny (AC-15)
#   actors            — 6t productor (SPEC-016 FR-4b): sense port a l'host
#                       ni healthcheck per disseny
EXEMPT=(phpmyadmin frontend mail kafka-topics-init actors)
EXJQ="$(printf '%s\n' "${EXEMPT[@]}" | jq -R . | jq -s -c .)"

# --- 1. Ports (FR-7.1.2) ----------------------------------------------------
PORTS_V="$(jq -r '
  .services | to_entries[]
  | . as $s
  | ($s.value.ports // [])[]
  | select((.host_ip // "0.0.0.0") != "127.0.0.1")
  | "ports   \($s.key)  port \(.published // "ephemeral")→\(.target // "?")  host_ip=\(.host_ip // "(sense)")  ≠ 127.0.0.1"
' <<<"$JSON")"

# --- 2. Imatges pinades (FR-7.1.3) ------------------------------------------
IMAGES_V="$(jq -r '
  .services | to_entries[]
  | . as $s
  | select($s.value.image != null)
  | ($s.value.image | split("/") | last | split(":")) as $parts
  | (if ($parts | length) >= 2 then ($parts | last) else "" end) as $tag
  | select($tag == "" or $tag == "latest")
  | "image   \($s.key)  \($s.value.image)  tag \(if $tag == "" then "(buit)" else $tag end) — no pinjat"
' <<<"$JSON")"

# --- 3. Healthcheck o excepció (FR-7.1.4/FR-7.2) -----------------------------
HEALTH_V="$(jq -r --argjson exempt "$EXJQ" '
  .services | to_entries[]
  | select(.value.healthcheck == null)
  | . as $s
  | select(($exempt | index($s.key)) == null)
  | "healthcheck   \($s.key)  sense healthcheck i sense excepció FR-7.2"
' <<<"$JSON")"

VIOL=0
count_lines() { [ -n "$1" ] || { printf '0\n'; return 0; }; printf '%s\n' "$1" | wc -l | tr -d ' \n'; }
NP="$(count_lines "$PORTS_V")"
NI="$(count_lines "$IMAGES_V")"
NH="$(count_lines "$HEALTH_V")"
VIOL=$((NP + NI + NH))
report() {
  [ -n "$1" ] || return 0
  printf '%s\n' "$1"
}
report "$PORTS_V"
report "$IMAGES_V"
report "$HEALTH_V"

if [ "$VIOL" -gt 0 ]; then
  echo ""
  UNIT="violacions"; [ "$VIOL" -eq 1 ] && UNIT="violació"
  echo "check-compose: $VIOL $UNIT sobre $FILE (ports $NP, imatges $NI, healthcheck $NH)" >&2
  exit 1
fi

# --- Comptes del encapçalat net (AC-12) --------------------------------------
N_PORTS="$(jq '[.services[]?.ports[]?] | length' <<<"$JSON")"
N_IMAGES="$(jq '[.services | to_entries[] | select(.value.image != null)] | length' <<<"$JSON")"
N_HC="$(jq '[.services | to_entries[] | select(.value.healthcheck != null)] | length' <<<"$JSON")"

echo "check-compose: net — $N_PORTS ports 127.0.0.1, $N_IMAGES imatges pinades, $N_HC healthchecks + ${#EXEMPT[@]} excepcions, 0 violacions"
