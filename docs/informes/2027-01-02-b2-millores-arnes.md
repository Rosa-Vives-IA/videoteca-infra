# Informe B2 — Millores a les arnes de governance (SPEC-017)

**Data:** 2027-01-02 · **Spec:** `docs/specs/SPEC-017-b2-millores-arnes.md`
(v1.2.0, 723 l., **Approved** Rosa 2027-01-01) · **Pla:** 15 PRs
(0 + sèrie 1–13) · **Resum:** 10 demos (AC-17: 5 falles + 5 passos) +
tancament d'AC.

## Abast

Cinquena norma de governance convertida en arnes de machine-readable:

| Norma | Arne | PR |
|---|---|---|
| #2 — proves sempre executades | `check-no-skiptests.sh` + `skiptests-guard.yml` + `-DskipTests` tret dels 7 Dockerfiles + `ci.yml` ×8 | 1, 2–8, 8b |
| #4 — secrets | `check-secrets-sweep.sh` (9 repos, `git`+`dir`, filtre a report) + `secrets-sweep.yml` + hook `.githooks/pre-commit` ×9 + gitleaks v8.30.1 pinjat als 8 `ci.yml` | 9, 2–8 |
| #6 — agent sense escriptura a `AGENTS.md` | block `permissions` d'`opencode.json` + CODEOWNERS + ruleset «Protect main» (`require_code_owner_review`) + rule `modificar-agents.md` reescrita | 10 (+14–16) |
| #7 — ports/imatges/healthchecks del compose | `check-compose.sh` + `compose-check.yml` | 11 |
| #9 — memòria al dia | block `compose-topology` (15 files) + `check-memory-sync.sh` (NFR-5 anti-circularitat) + `memory-sync.yml` | 12 |

## Enllaços de PR

**infra** (`Rosa-Vives-IA/videoteca-infra`): [#10](https://github.com/Rosa-Vives-IA/videoteca-infra/pull/10) PR 0 spec (merge `e7a3877`) · [#11](https://github.com/Rosa-Vives-IA/videoteca-infra/pull/11) PR 1 guard (merge `9ea363b`) · [#12](https://github.com/Rosa-Vives-IA/videoteca-infra/pull/12) PR 9 secrets (merge `351edd7`) · [#13](https://github.com/Rosa-Vives-IA/videoteca-infra/pull/13) PR 10 agents (merge `96be523`) · [#14](https://github.com/Rosa-Vives-IA/videoteca-infra/pull/14)/[#15](https://github.com/Rosa-Vives-IA/videoteca-infra/pull/15)/[#16](https://github.com/Rosa-Vives-IA/videoteca-infra/pull/16) AC-10b demos · [#17](https://github.com/Rosa-Vives-IA/videoteca-infra/pull/17) PR 11 compose (merge `cf7c677`) · [#18](https://github.com/Rosa-Vives-IA/videoteca-infra/pull/18) PR 12 memory (merge `a7f5921`).

**Sèrie 2–8** (branch `feature/b2-ci`, cadascun amb `ci.yml` + hook + Dockerfile): gateway [#3](https://github.com/Rosa-Vives-IA/videoteca-gateway/pull/3) · kafka [#3](https://github.com/Rosa-Vives-IA/videoteca-kafka/pull/3) · notifications [#3](https://github.com/Rosa-Vives-IA/videoteca-notifications/pull/3) · eureka [#3](https://github.com/Rosa-Vives-IA/videoteca-eureka/pull/3) · movies [#3](https://github.com/Rosa-Vives-IA/videoteca-movies/pull/3) · actors [#5](https://github.com/Rosa-Vives-IA/videoteca-actors/pull/5) · logs [#5](https://github.com/Rosa-Vives-IA/videoteca-logs/pull/5) · frontend [#1](https://github.com/Rosa-Vives-IA/videoteca-frontend/pull/1) (mínim gitleaks, DT-7).

---

## Demos

### D1 (FALLES, #2) — branch que replanta `-DskipTests` → guard falla

AC-3. El runner B2 planta el Dockerfile (`tests/b2/`): el guard cuina
línia a línea i **exit 1**; la variant `maven.test.skip` també.

```
PASS  #2 bad (plantat)         (exit 1)
PASS  #2 bad-maven-skip        (exit 1)
```

Transcript RED complet: PR infra#11 (commit RED del runner, 4/4).

### D2 (FALLES, #4) — clau plantada a branch + fixture `--extra`

AC-7. Clau de demo `AKIA…Q45TEST` (no allowlistada, rule
`aws-access-token`, NFR-3/R5) a una branch: el `secrets-sweep` del CI
**falla** (run 53208199219); head final orfe → 9→0 (run 53208620505).
La fixture cuinada com a repo propi amb `--extra`:

```
PASS  #4 extra (fixture)       (exit 1)
```

Local (PR infra#12): clau a `aws-probe.txt` → `violation
videoteca-infra [git] aws-probe.txt:1 rule=aws-access-token`,
«1 trobada(es)», exit **1**.

### D3 (FALLES, #6a) — `edit` a `AGENTS.md` → **deny** (4/4 variants)

AC-9. Amb el block `permissions` aplicat (`opencode.json`), els 4
intents d'`edit` a `AGENTS.md` — **quatre variants de path** (arrel,
`**`-nested, relative, absolut; DT-4) — es veuen **denegats**; RED
(pre-block): **4/4 edits passen** (spec L441-444: «el RED de #6 no és
una fixture sinó una sessió OpenCode»). Transcripts: `b2-pr10-red-demo.md`
(RED) i `b2-pr10-green-demo.md` (GREEN), PR infra#13.

### D4 (FALLES, #7) — fixture amb 3 tipus de violació

AC-13. `tests/b2/compose-ports-violation.yaml`: `9200:9200` sense
host_ip + imatge `:latest` + healthcheck tret:

```
ports   es-demo  port 9200→9200  host_ip=(sense)  ≠ 127.0.0.1
image   es-demo  docker.elastic.co/elasticsearch/elasticsearch:latest  tag latest — no pinjat
healthcheck   es-demo  sense healthcheck i sense excepció FR-7.2

check-compose: 3 violacions (ports 1, imatges 1, healthcheck 1)
```

```
PASS  #7 bad (3 violacions)    (exit 1)
```

### D5 (FALLES, #9) — drift 3001→3002 sense tocar el block

AC-15. Drift **generat en calent** (mateix sed del runner, mai
fixture 300 l. que caduca): compose amb `3002`, block intacte →
**1 diff legible, exit 1**; NFR-5: hash d'`architecture.md` identic
abans/des (`d5ebe480…`):

```
ports  frontend  compose: «127.0.0.1:3002:3002» · block: «127.0.0.1:3001:3001»
check-memory-sync: 1 diff (serveis 0, font 0, ports 1, estructura 0)
```

```
PASS  #8 bad (drift 3001→3002) (exit 1)
PASS  #8 diff legible          (token "3002")
```

### P1 (PASSOS, #2) — Dockerfiles nets + Surefire corrent al CI

AC-1/AC-2. Els 7 Dockerfiles sense `skipTests`/`maven.test.skip`; els
builds mostren el **Surefire corrent** al log; `mvn verify` **verd al
CI** als 8 PRs de sèrie (merge 2027-01-01, 7/7). Runner:

```
PASS  #2 good (net)            (exit 0)
```

### P2 (PASSOS, #4) — sweep de tancament dels 9 repos → 0 troballes

AC-8. Sweep de tancament sobre **main/master actualitzat** (aquest
PR, 2027-01-02): `git` (historial complet) + `dir` (working tree) amb
filtre de demo (fixture + paths de tokens):

```
$ GITLEAKS=gitleaks scripts/check-secrets-sweep.sh
check-secrets-sweep: 9 fonts → 0 troballes (git+dir, filtre de demo aplicat)
exit: 0
```

Variante `dir` (AC-7/R4): `.env` no trackat amb clau → `gitleaks dir`
exit 1, `gitleaks git` exit 0 (invisible per l'historial) — mesurat.

### P3 (PASSOS, #6b) — push rebutjat, PR blocat, merge amb approval

AC-10/AC-10b. (a) `git push origin main` directe → **GH013**:

```
remote: error: GH013: Repository rule violations found for refs/heads/main.
remote: - Changes must be made through a pull request.
! [remote rejected] main -> main (push declined due to repository rule violations)
```

(b) PR que toca `AGENTS.md` **sense** approval de code owner → merge
blocat per les ruleset `31046366` (`405 Repository rule violations`,
recepta REST i UI, PRs #14–#16). (c) Amb approval de `rvives948` →
**merge** (`e22580b`). Base `allow *` viva: 4/4 controls AC-11
(read no s'averanya, edit de control passa, shell passa).

### P4 (PASSOS, #7) — compose viu → net

AC-12. Compose actual (15 serveis):

```
check-compose: net — 13 ports 127.0.0.1, 7 imatges pinades, 10 healthchecks + 5 excepcions, 0 violacions
```

### P5 (PASSOS, #9) — block sincronitzat → 0 diffs + hash identic

AC-14/AC-15. Block `compose-topology` (15 files) vs compose viu:

```
check-memory-sync: sincronitzat — 15 serveis, 8 build, 7 imatges, 13 ports host, 0 diffs
exit: 0
```

NFR-5: hash `d5ebe480…` **identic** abans/des de cada execució
(l'script només el **llegix**; si el reescrigués, el check no podria
fallar mai). Gate PR#18: QA PASS_WITH_NOTES + DA APPROVED_WITH_NOTES
(**17 mutacions pròpies, 15/17 cuinades**), tractament `6e79c3f`.

---

## Evidència del runner (15/0 al punt de tancament)

```
PASS  #2 bad (plantat)         (exit 1)
PASS  #2 bad-maven-skip        (exit 1)
PASS  #2 good (net)            (exit 0)
PASS  #7 bad (3 violacions)    (exit 1)
PASS  #7 good (compose viu)    (exit 0)
PASS  #7c longport (N1)        (exit 1)
PASS  #7 resume «ports 1»    (token "ports 1")
PASS  #7 resume «imatges 1»  (token "imatges 1")
PASS  #7 resume «healthcheck 1» (token "healthcheck 1")
PASS  #8 bad (drift 3001→3002) (exit 1)
PASS  #8 diff legible          (token "3002")
PASS  #8 good (sync)           (exit 0)
PASS  #8 exit-2 (compose mort) (exit 2)
PASS  #8 NFR-5 (hash)
PASS  #4 extra (fixture)       (exit 1)

Runner B2: 15 pass / 0 fail
```

## Tancament (cross-AC)

- **AC-8**: sweep 0 troballes (P2, 2027-01-02).
- **AC-16**: `skiptests-guard` d'infra required i **verd** des del bump
  de gitlinks d'aquest PR (els Dockerfiles pinjats ja porten la matriu
  B2); `compose-check` verd des del PR 11; `memory-sync` verd des del
  PR 12; `secrets-sweep` corrent.
- **AC-18**: `docs/lliurement.md` — B2 ✅ + checklist «Proves
  passant + B2» completada.
- **AC-19**: memòria synciada — `current-state.md` (Cambio 2027-01-02
  (2)+(3)), `learnings.md` (cua 23 ítems), `00index.md` (≤60 l.), MCP
  `task_state/813a164d…` **v14→v15**.
- **AC-20**: live-build `docker compose up -d --build` post-sèrie →
  15 serveis sans, Eureka 5 clients, pipeline POST→201→email (vegeu
  l'evidència adjunta; build **amb tests** des dels Dockerfiles B2).
- **AC-21**: NFR-4 mesurat — CI de sèrie mesurat amb cache calenta.

## Lot de tractaments ajornats (documental)

Documentat i resolt al PR 13 (cua de gates §3.5 de la sèrie):

| Origem | Trobada | Tractament |
|---|---|---|
| PR 12 · DA N1≡QA N1 | fase REFACTOR intracommit (§2) | admissible: RED→GREEN identificable, 3 fixes intra-commit dins la finestra GREEN, documentats al body; sense commit REFACTOR forjable (precedent PR 11 `5f8857a`) |
| PR 12 · QA F1 | fixture estàtica `compose-memory-drift.yaml` del tree L118/L430 | spec-gap: AC-15 satisfet a la lletra i l'esperit (drift generat en calent + autoguard); documentat al commit RED + body |
| PR 11 · QA F1≡DA N5 | sync `submodules: recursive` + `SUBMODULE_TOKEN` | codificat al commit + body del PR 11 (evidència d'aprovació) |
| PR 11 · QA F3≡DA N2 | hook `jq` guard | avís + exit 0 (el runner d'exits és cec) |
| PR 11 · QA F2 | fixture README 2 findings | documentat |
| PR 11 · DA N4 | README `hooksPath` (FR-4.2) | documentat |
| PR 11 · DA N3 | test dedicat `--extra` | opcional (ja el porta el runner `#4`) |
| PR 11 · DA N6 | allowlist wording | documentat |
| PR 11 · DA N8 | `aws.txt` trailing `\n` | documentat |
| PR 11 · DA N7/N9 | INFO | sobre el fitxer |
| PR 10/11 | traktament complet | `/tmp/opencode/b2-pr10/traktament.md` |

*Informe tancat amb l'AC-20 (live-build) i els guards verds d'AC-16
com a condicions de merge del PR 13.*