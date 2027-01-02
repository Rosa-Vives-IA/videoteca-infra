#!/usr/bin/env bash
# ============================================================================
# scripts/check-secrets-sweep.sh — sweep de credencials (SPEC-017, #4)
#
# FR-4.3: recorre els 9 repositoris (arrel + services/*) i hi roda
#   `gitleaks git` (historial complet). Exita 1 a la primera trobada amb el
#   repositori, la rule i la descripció.
# FR-4.5: afig, per font, `gitleaks dir` (working tree: fitxers trackats i
#   no trackats). Complement de `git` (que només mira l'historial): un
#   `.env` no trackat amb clau és invisible per a `git`.
# FR-4.3 (filtre a report): els finding es filtren per path — mai
#   allowlist de `.gitleaks.toml` (s'aplicaria també al demo i se'n menjaria
#   el finding). Exclou: `tests/b2/secrets/` (la fixture viu a l'historial
#   d'infra amb la clau plantada) i els paths de tokens de demo
#   (docs/specs, docs/informes, .memory). El mateix filtre l'aplica el hook
#   `.githooks/pre-commit` d'infra.
# `--extra <path>`: font afegida al scan (flag del script; gitleaks 8.30.1
#   no el té — verificat). Amb `.git` → scan in situ. Sense `.git` → es cou
#   (còpia a mktemp + git init + commit) i s'escaneja com a repo propi (cwd,
#   rules per defecte, sense config d'infra): els finding surten amb paths
#   relatius a la font, el filtre de demo els deixa passar (AC-7).
#
# Ús:  check-secrets-sweep.sh [--extra <path>]... [arrel]
# Env: GITLEAKS  binary a fer servir (per defecta, `gitleaks` al PATH)
#      jq        per al filtre a report
# ============================================================================
set -u

EXTRA=()
ROOT=""
while [ $# -gt 0 ]; do
  case "$1" in
    --extra)
      [ -n "${2:-}" ] || { echo "check-secrets-sweep: --extra exigeix un path" >&2; exit 2; }
      EXTRA+=("$2"); shift 2 ;;
    -h|--help)
      echo "Ús: $(basename "$0") [--extra <path>]... [arrel]"
      echo "  --extra <path>  font afegida al scan (sense .git → es cou i corre com a repo propi)"
      echo "  [arrel]         arrel del scan (per defecta, l'arrel del repo)"
      exit 0 ;;
    *) ROOT="$1"; shift ;;
  esac
done
[ -n "$ROOT" ] || ROOT="$(cd "$(dirname "$0")/.." && pwd)"

GITLEAKS="${GITLEAKS:-gitleaks}"
if ! command -v "$GITLEAKS" >/dev/null 2>&1; then
  echo "check-secrets-sweep: gitleaks no és al PATH (GITLEAKS=... per a triar-ne un)" >&2
  exit 2
fi
if ! command -v jq >/dev/null 2>&1; then
  echo "check-secrets-sweep: jq no és al PATH (filtre a report del FR-4.3)" >&2
  exit 2
fi

# Filtre a report (FR-4.3): segments de path de demo → finding perdonat.
EXCL='(^|/)(tests/b2/secrets|docs/specs|docs/informes|\.memory)(/|$)'

REPORT_DIR="$(mktemp -d)"
trap 'rm -rf "$REPORT_DIR"' EXIT

violations=0

sweep_pass() {
  local repo="$1" label="$2" pass="$3"
  local out rc=0 kept n
  out="$REPORT_DIR/$(printf '%s' "$label" | tr '/ .' '__-_').$pass.json"
  ( cd "$repo" && "$GITLEAKS" "$pass" . --redact -f json -r - ) >"$out" 2>/dev/null || rc=$?
  if [ ! -s "$out" ] && [ "$rc" -ne 0 ]; then
    printf 'violation  %s  [%s]\n    gitleaks exit %s sense sortida (crash del binari — no PASS buit)\n' \
      "$label" "$pass" "$rc" >&2
    violations=$((violations + 1))
    return 1
  fi
  [ -s "$out" ] || printf '[]' > "$out"
  if ! jq -e 'type == "array"' "$out" >/dev/null 2>&1; then
    printf 'check-secrets-sweep: avís — %s a «%s» no va produir JSON (exit %s)\n' \
      "$pass" "$label" "$rc" >&2
    return 0
  fi
  kept="$(jq -c --arg e "$EXCL" '[.[] | select((.File // "") | test($e) | not)]' "$out")"
  n="$(jq 'length' <<<"$kept")"
  if [ "$n" -gt 0 ]; then
    printf 'violation  %s  [%s]\n' "$label" "$pass" >&2
    jq -r '.[] | "    \(.File):\(.StartLine)  rule=\(.RuleID)\n      \(.Description)"' <<<"$kept" >&2
    violations=$((violations + n))
    return 1
  fi
  return 0
}

# Fonts: arrel + services/* amb .git + --extra (in situ o fornejades).
repos=("$ROOT")
if [ -d "$ROOT/services" ]; then
  for d in "$ROOT"/services/*/; do
    [ -e "${d%/}/.git" ] && repos+=("${d%/}")
  done
fi
for x in ${EXTRA[@]+"${EXTRA[@]}"}; do
  if [ -e "$x/.git" ]; then
    repos+=("$x")
  else
    baked="$REPORT_DIR/extra-$(basename "$x")"
    cp -R "$x" "$baked"
    ( cd "$baked" && git init -q --initial-branch=main \
      && git add -A \
      && git -c user.name="b2-sweep" -c user.email="b2@local" commit -q -m "fixture b2" )
    repos+=("$baked")
  fi
done

label_for() {
  local p="$1"
  case "$p" in
    "$ROOT"/*) printf '%s' "${p#"$ROOT"/}" ;;
    *) printf '%s' "$(basename "$p")" ;;
  esac
}

ok=1
for r in "${repos[@]}"; do
  ok=1
  sweep_pass "$r" "$(label_for "$r")" git || ok=0
  if [ "$ok" -eq 1 ]; then
    sweep_pass "$r" "$(label_for "$r")" dir || ok=0
  fi
  if [ "$ok" -ne 1 ]; then
    echo "" >&2
    echo "check-secrets-sweep: $violations trobada(es) a «$r» (git+dir, filtre de demo aplicat)" >&2
    exit 1
  fi
done

echo "check-secrets-sweep: ${#repos[@]} fonts → 0 troballes (git+dir, filtre de demo aplicat)"