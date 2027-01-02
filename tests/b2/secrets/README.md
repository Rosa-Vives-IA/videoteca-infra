# Fixture B2 #4 — `tests/b2/secrets/`

Mini git-repo de demo (el directori viu a infra **sense `.git`**; el runner
i el sweep el couen en una còpia `mktemp`) amb una clau AWS de demo
plantada a `aws.txt`.

## La clau

`AKIAIOSFODNN7Q45TEST` — clau de **demo**, no credencial real (NFR-3/R5):
AKIA + 16 caràcters `[A-Z2-7]`, **no allowlistada** (l'allowlist de la
rule `aws-access-token` és `.+EXAMPLE$`; la canònica
`AKIAIOSFODNN7EXAMPLE` **no** salta) i entropy ≥ 3. Verificada saltant
amb `--redact` al stdout (R5, 2027-01-01).

## Com el cou el runner / el sweep

1. **Runner** (`tests/b2/run.sh`, cas `#4 extra`): passa `--extra <path>`;
   el script, si la font **no té `.git`**, en fa una còpia a `mktemp`, hi
   fa `git init` + commit i l'escusca com a **repo propi** (cwd, rules per
   defecte, sense config d'infra). Els finding surten amb paths relatius a
   la font → el filtre de demo **no** els menja (AC-7).
2. **Demo AC-7 (branch)**: la mateixa clau plantada a un fitxer trackat
   d'una branch de demo → el sweep del CI d'infra falla; remeada → passa.

## Per què el filtre la deixa passar

El filtre a report (FR-4.3) exclou paths `tests/b2/secrets/…` **quan
s'escusca infra des de l'arrel** (la fixture viu a l'historial d'infra
amb la clau plantada). Couida com a repo propi, els paths del report són
relatius a la font (`aws.txt`), no `tests/b2/secrets/aws.txt` → el filtre
casa i el finding es reporta (exit 1).

## Dos findings, no un

Un cop fornejat com a repo propi, el sweep reporta **2** findings:
`README.md:9` (la secció «La clau» cita la clau literalment) i
`aws.txt:8` (la clau plantada). Els dos surten amb paths relatius a
la font → el filtre de demo els deixa passar → exit 1 (cas `#4` del
runner). QA F2 del gate infra#12 («2 findings, no 1»).