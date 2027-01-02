#!/usr/bin/env bash
# ============================================================================
# scripts/check-memory-sync.sh — memòria al dia (SPEC-017, norma #9, FR-9)
#
# Compara el block `compose-topology` de `.memory/architecture.md` amb el
# compose un cop normalitzat (`docker compose config`) en les tres dimensions
# de FR-9.2 i emet una línia per diff (exit 1) o exit 0 si sincronitzat:
#
#   1. llistat de serveis   — tot servei del compose ha de constar al block
#                             (i viceversa: cap servei d'més al block)
#   2. imatges / builds     — cada fila del block porta `image:tag` tal com o
#                             `build (services/<x>)` (el context del compose és
#                             absolut; prenem l'últim element del path)
#   3. ports host publicats — peu de fila `IP:portHost:portCont` (llista
#                             separada per `,`) o `(cap)` + nota opcional
#
# Abast (FR-9.1): topologia de desplegament (serveis, imatges/builds, ports
# publicats), NO la consistència arquitectònica completa — topics de Kafka,
# assignments de BD, registres Eureka i rutes del gateway no els compara.
#
# Block (FR-9.1): tancat per marcatges `<!-- compose-topology:start -->` /
# `<!-- compose-topology:end -->`; format de fila canònic
#   `| <servei> | <imatge:tag o build (services/<x>)> | <ports host> |`
# (el script fa split('|') + trim). **15 files exactes** (un per servei).
# Capçalera i separador es salten; duplicats i files amb < 4 camps (menys
# de dos `|`) són diffs d'estructura.
#
# NFR-5 (anti-circularitat): el script només LLEIX el block; **l'escrigui
# mai** — sinó el check deixés de poder fallar. El runner ho prova: hash
# d'architecture.md assertat abans i després de cada execució.
#
# Ús:  scripts/check-memory-sync.sh [--compose <f>] [--memory <f>]
#      (per defecte: docker-compose.yaml i .memory/architecture.md del repo)
# Eix: 0 = sincronitzat · 1 = diffs (una línia per diff) · 2 = entorn
#      (args, paths, compose o marcatges no resolguts)
# ============================================================================
set -u

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
COMPOSE=""
MEMORY=""
while [ $# -gt 0 ]; do
  case "$1" in
    --compose)
      [ -n "${2:-}" ] || { echo "check-memory-sync: --compose exigeix un path" >&2; exit 2; }
      COMPOSE="$2"; shift 2 ;;
    --memory)
      [ -n "${2:-}" ] || { echo "check-memory-sync: --memory exigeix un path" >&2; exit 2; }
      MEMORY="$2"; shift 2 ;;
    -h|--help)
      echo "Ús: $(basename "$0") [--compose <compose>] [--memory <architecture.md>]"
      echo "  --compose  compose a avaluar (per defecte: docker-compose.yaml del repo)"
      echo "  --memory   architecture.md amb el block compose-topology"
      echo "             (per defecte: .memory/architecture.md del repo)"
      exit 0 ;;
    *) COMPOSE="$1"; shift ;;
  esac
done
[ -n "$COMPOSE" ] || COMPOSE="$ROOT_DIR/docker-compose.yaml"
[ -n "$MEMORY" ] || MEMORY="$ROOT_DIR/.memory/architecture.md"

command -v jq >/dev/null 2>&1 || { echo "check-memory-sync: jq no és al PATH" >&2; exit 2; }
command -v docker >/dev/null 2>&1 || { echo "check-memory-sync: docker compose v2 no és al PATH" >&2; exit 2; }
[ -f "$COMPOSE" ] || { echo "check-memory-sync: compose no trobat: $COMPOSE" >&2; exit 2; }
[ -f "$MEMORY" ] || { echo "check-memory-sync: memory no trobat: $MEMORY" >&2; exit 2; }

# --- Resolució del compose (mateix encrat que check-compose.sh) --------------
JSON=""
if JSON="$(docker compose -f "$COMPOSE" config --format json 2>/dev/null)"; then
  :
else
  YAML=""
  if YAML="$(docker compose -f "$COMPOSE" config 2>/dev/null)"; then
    JSON="$(printf '%s\n' "$YAML" | python3 -c 'import sys, yaml, json; json.dump(yaml.safe_load(sys.stdin.read()), sys.stdout)' 2>/dev/null)" || JSON=""
  fi
fi
[ -n "$JSON" ] || { echo "check-memory-sync: compose no resolgut: $COMPOSE (ni --format json ni fallback YAML→python3)" >&2; exit 2; }
jq -e '.services' >/dev/null 2>&1 <<<"$JSON" || { echo "check-memory-sync: JSON del compose sense clau .services" >&2; exit 2; }

# --- Block compose-topology (FR-9.1) ----------------------------------------
BLOCK="$(awk '/<!-- compose-topology:start -->/{f=1;next} /<!-- compose-topology:end -->/{f=0} f' "$MEMORY")"
[ -n "$BLOCK" ] || { echo "check-memory-sync: block compose-topology no trojat (o buit) a $MEMORY" >&2; exit 2; }

# --- Costat compose: una línia per servei, TSV svc <TAB> font <TAB> ports ----
# ports: `IP:portHost:portCont` separats per `,`. L'entrada sense `published`
# s'informa com a `ephemeral` (cap al compose viu; check-compose ja els cuina).
CANON="$(jq -r '
  .services | to_entries[]
  | . as $s
  | ((($s.value.ports // [])
      | map(((.host_ip // "0.0.0.0") + ":" + ((.published // "ephemeral") | tostring) + ":" + ((.target // "?") | tostring)))
      | sort
      | join(","))) as $ports
  | (if $s.value.image != null then $s.value.image
     elif ($s.value.build != null) then "build (services/" + ($s.value.build.context | split("/") | last) + ")"
     else "(sense imatge ni build)" end) as $src
  | "\($s.key)\t\($src)\t\($ports)"
' <<<"$JSON")"

# --- Costat block: TSV svc <TAB> font <TAB> ports (split('|') + trim) -------
# El check de NF<4 va ABANS dels gsub: referenciar $4 quan NF=3 fes NF
# créixer a 4 i la fila malmesa passés sense ser vista.
BLOCK_TSV="$(printf '%s\n' "$BLOCK" | awk -F'|' '
  {
    if ($0 ~ /^[ \t]*$/)  next
    if (NF < 4)           { print "MALFORMED\t" $0; next }
    gsub(/^[ \t]+|[ \t]+$/, "", $2); gsub(/^[ \t]+|[ \t]+$/, "", $3); gsub(/^[ \t]+|[ \t]+$/, "", $4)
    if ($2 == "servei")   next
    if ($2 ~ /^[-: ]+$/)  next
    # fila canònica = 3 cel·les no buides; quedi-hi què hi hagi (2 cel·les +
    # `|` final dóna NF=4 amb $4=""), és malmesa
    if ($2 == "" || $3 == "" || $4 == "") { print "MALFORMED\t" $0; next }
    print $2 "\t" $3 "\t" $4
  }')"

# --- Comparació (tres dimensions + estructura) -------------------------------
DIFFS=()
C_S=0; C_F=0; C_P=0; C_E=0
add_s() { DIFFS+=("$1"); C_S=$((C_S + 1)); }
add_f() { DIFFS+=("$1"); C_F=$((C_F + 1)); }
add_p() { DIFFS+=("$1"); C_P=$((C_P + 1)); }
add_e() { DIFFS+=("$1"); C_E=$((C_E + 1)); }

NAMES="$(printf '%s\n' "$CANON" | cut -f1)"
while IFS=$'\t' read -r svc src ports; do
  [ -n "$svc" ] || continue
  N=$(printf '%s\n' "$BLOCK_TSV" | awk -F'\t' -v s="$svc" '$1 == s' | wc -l | tr -d ' \n')
  if [ "$N" -eq 0 ]; then
    add_s "serveis  $svc  al compose, no al block"
    continue
  fi
  if [ "$N" -gt 1 ]; then
    add_e "estructura  $svc  duplicat al block ($N files)"
    continue
  fi
  B_ROW="$(printf '%s\n' "$BLOCK_TSV" | awk -F'\t' -v s="$svc" '$1 == s {print $2 "\t" $3; exit}')"
  B_SRC="$(cut -f1 <<<"$B_ROW")"
  B_PORTS="$(cut -f2 <<<"$B_ROW")"
  # N2 (gate §3.5): la comparació de ports és per conjunt — el canon de
  # compose ja surt ordenat (jq sort) i el block es normalitza igual, per
  # no perdr per un reordenament de la llista (FR-9.1 no ordena el peu).
  B_PORTS_N="$(printf '%s' "$B_PORTS" | tr ',' '\n' | grep -v '^$' | sort | paste -sd, -)"
  if [ "$src" != "$B_SRC" ]; then
    add_f "font  $svc  compose: «$src» · block: «$B_SRC»"
  fi
  if [ "$ports" != "$B_PORTS_N" ]; then
    if [ -z "$ports" ] && [ "${B_PORTS:0:5}" = "(cap)" ]; then
      : # `(cap)` + nota opcional: compatible amb zero ports (prefix tancat:
         # `(cap)` 5 car. — `(captain)` no en passa, probe e6a del DA)
    else
      add_p "ports  $svc  compose: «$ports» · block: «$B_PORTS»"
    fi
  fi
done <<<"$CANON"

# Files del block que no consten al compose + files malmeses.
# Guera d'here-string buit: `<<<""` dona UNA línea buida (read retorna 0, el
# cos s'executa tot buit) i `grep -Fxq ""` amb -x només casa línea buida →
# fantasma «al block, no al compose» sense nom. La guard per f1 buit el truca.
while IFS=$'\t' read -r f1 f2 _f3; do
  [ -n "$f1" ] || continue
  if [ "$f1" = "MALFORMED" ]; then
    add_e "estructura  fila malmesa: $f2"
    continue
  fi
  if ! printf '%s\n' "$NAMES" | grep -Fxq "$f1"; then
    add_s "serveis  $f1  al block, no al compose"
  fi
done <<<"$BLOCK_TSV"

if [ "${#DIFFS[@]}" -gt 0 ]; then
  printf '%s\n' "${DIFFS[@]}"
  echo ""
  UNIT="diffs"; [ "${#DIFFS[@]}" -eq 1 ] && UNIT="diff"
  echo "check-memory-sync: ${#DIFFS[@]} $UNIT sobre $COMPOSE + $MEMORY (serveis $C_S, font $C_F, ports $C_P, estructura $C_E)" >&2
  exit 1
fi

# --- Comptes del encapçalat net (AC-14) --------------------------------------
N_SERVEIS="$(jq '.services | length' <<<"$JSON")"
N_BUILD="$(jq '[.services | to_entries[] | select(.value.image == null and .value.build != null)] | length' <<<"$JSON")"
N_IMAGE="$(jq '[.services | to_entries[] | select(.value.image != null)] | length' <<<"$JSON")"
N_PORT_ENTRIES="$(jq '[.services[]?.ports[]?] | length' <<<"$JSON")"

echo "check-memory-sync: sincronitzat — $N_SERVEIS serveis, $N_BUILD build, $N_IMAGE imatges, $N_PORT_ENTRIES ports host, 0 diffs"
