# SPEC-017 — B2: Millores de l'arnès amb mecanisme de comprovació

| Camp | Valor |
|---|---|
| ID | SPEC-017 |
| Versió | 1.2.0 |
| Estat | **Approved** |
| Data | 2027-01-01 |
| Autor | — |
| Stakeholders | Rosa (humà) |
| Fonts | `docs/enunciat-ud2.txt` (B2, L181-234; rúbrica L222-234; checklist L334), `docs/lliurement.md` (B2, L137-144), `docs/specs/SPEC-015-b4-repos-independents.md` (nota B2 #2), `docs/specs/SPEC-016-b1-logs-kafka-elasticsearch.md` (format), docs OpenCode V2 `permissions` |

## Context

**B2 (1,50 punts).** Una norma escrita que ningú no comprova s'acaba
incomplint. El bloc B2 afegeix **cinc millores a l'arnès de
governança**, cadascuna amb un **mecanisme automàtic** que falla quan la
norma no es compleix. Les cinc es trien d'una taula de deu normes
(enunciat L186-219); una de les cinc pot ser una proposta pròpia (les
cinc ja venien marcades a `lliurement.md`). Cada millora es puntua:

| Requisit | Punts | Què exigeix |
|---|---|---|
| **Norma** | 0,05 | Concreta, explica el motiu, diu on s'aplica |
| **Mecanisme** | 0,20 | S'executa sol i bloqueja o falla; *demanar a l'agent que se'n recordi no és un mecanisme* |
| **Demostració** | 0,05 | Un cas que falla + un cas que passa, amb enllaç a la PR o sortida de l'ordre |

### Les deu normes de la taula (i per què se'n trien aquestes)

| # | Norma | Mecanisme d'exemple (enunciat) | Tria |
|---|---|---|---|
| 1 | Especificació abans del codi | Check a la PR: falla si canvia `src/` sense spec enlinkada | ✗ (meta-bootstrap: tot PR B2 ja la practica) |
| 2 | Proves sempre executades | GitHub Actions amb `mvn verify` a cada PR + check que rebutja `skipTests` | **✓** |
| 3 | Cap canvi a main sense PR | Protecció de branca, hook pre-push, plantilla de PR | ✗ (vegeu DT-6: el seu mecanisme viatja dins del ruleset de #6) |
| 4 | Cap credencial al codi | Gitleaks al pre-commit i al CI | **✓** |
| 5 | Estructura de packages i noms | Prova ArchUnit a cada servei Java | ✗ (×6 repositoris) |
| 6 | AGENTS.md només l'edita una persona | Permís denegat a la configuració d'OpenCode + CODEOWNERS a GitHub | **✓** |
| 7 | Docker Compose segur | Script sobre `docker compose config`: ports només 127.0.0.1, versions fixades, healthchecks | **✓** |
| 8 | Contracte dels esdeveniments | JSON Schema a infra + proves de contracte | ✗ (toca movies/kafka/notifications) |
| 9 | Memòria al dia | Check que compara els serveis i ports del compose amb els de la memòria | **✓** |
| 10 | El mateix arnès a tots els repositoris | Script de sincronització + check de versió al CI | ✗ (portar l'arnès ×8) |

La decisió ja estava encunyada a `docs/lliurement.md:137-144`
(«candidats ja identificables: #2, #4, #6, #7, #9») i tancada amb la
decisió humana del 2027-01-01 (chat OpenCode): **les cinc candidates,
#3 fora** (matís DT-6).

### El que ja existeix (recon de l'arnès, 2027-01-01)

- **Zero `.github/`** als 9 repositoris (infra + 8 submòduls): cap
  workflow d'Actions. Tot el que B2 construeix és nou.
- **`-DskipTests` viu als 7 Dockerfiles Java**: `actors:24`,
  `eureka:19`, `gateway:19`, `kafka:19`, `logs:24`, `movies:18`,
  `notifications:18` (deute obert de B4: «el `-DskipTests` dels
  Dockerfiles es traurà amb el candidat B2 #2», SPEC-015). El cas dels
  33 tests ocult a notifications ja està documentat (learnings).
- **Arnès OpenCode**: 4 rules (`.opencode/rules/`: estructura-proyecto-java,
  modificar-agents, nombre-microservicios, ubicacion-microservicios) +
  2 agents (`qa.md`, `devils-advocate.md`). La rule
  `modificar-agents.md` és **prosa pura de 2 línies**: «No actualices
  NUNCA el archivo AGENTS.md. Este archivo siempre será modificado por
  un humano.» — res que la comprovi. El typo *AGENST.md* viu al
  `description` del frontmatter (el cos ja ho escriu bé).
- **`opencode.json`**: `instructions` + `mcp`, **sense block
  `permissions`**. `.memory/security.md` ja senyalava el feble: «l'agent
  hi té accés de lectura; el permís d'escritura és el punt feble conegut
  — candidat a B2 #6».
- **Compose** (recon per a #7/#9): 15 serveis; **13 entrades de port
  publicat, totes `127.0.0.1`**; 7 imatges pinades
  (`mariadb:11.8`, `phpmyadmin/phpmyadmin:5.2`, `apache/kafka:4.4.0` ×2,
  `provectuslabs/kafka-ui:v0.7.2`, `axllent/mailpit:v1.35.1`,
  `docker.elastic.co/elasticsearch/elasticsearch:9.4.8`) + 8 `build:`;
  **healthcheck a 10/15** — en porten: mariadb, kafka, kafka-ui, eureka,
  gateway, kafka-service, notifications, movies-service, elasticsearch,
  logs; **en no porten**: phpmyadmin, frontend, mail,
  kafka-topics-init (sidecar, `restart: "no"`, exita 0) i actors
  (FR-4b de SPEC-016: «sense port a l'host i sense healthcheck propi»).
- **GitHub**: 9 repositoris `Rosa-Vives-IA/*`; **infra ja és públic**
  (la resta, privats). Conseqüència: el layer graduat de #6 (CODEOWNERS
  + ruleset) viu a infra i ja funciona nativament al pla gratuit; els
  mecanismes de #2/#4 funcionen en privats (binary de gitleaks, no
  l'action). Pos-los tots públics ja és opcional (governança
  pròpia: rulesets de main als 8, nota enunciat L233) però **B2 no el
  requereix**.
- **OpenCode V2 `permissions` (verificat, docs oficials)**: array
  `{action, resource, effect}`; l'acció `edit` cobreix `edit`, `write` i
  `patch`; les regles es combinen **en ordre i guanya
  la darrera coincidència**; la config de projecte es carrega primer i
  les regles d'agent s'afageen al final (l'agent `build` només afegeix
  «allows questions», no revoca el deny de projecte). Base per
  defecte: `{"action":"*","resource":"*","effect":"allow"}`. Els
  recursos són globs (`*.env`, `secrets/*`); per a `edit` el resource és
  «Target path for edit, write, and patch».
- **Eureka/memòria**: `git log --first-parent --no-merges` ja va
  demonstrar (B1) que **tot ha entrat per PR** als 9 repos — la norma
  ja hi és; el que falta és el **mecanisme**.

### Arbre d'entregables (resum)

```
infra/
├── opencode.json                      # + block permissions (#6)
├── .github/
│   ├── CODEOWNERS                     # (#6)
│   └── workflows/
│       ├── skiptests-guard.yml        # (#2)
│       ├── secrets-sweep.yml          # (#4)
│       ├── compose-check.yml          # (#7)
│       └── memory-sync.yml            # (#9)
├── scripts/
│   ├── check-no-skiptests.sh          # (#2)
│   ├── check-secrets-sweep.sh         # (#4)
│   ├── check-compose.sh               # (#7)
│   └── check-memory-sync.sh           # (#9)
├── tests/b2/                          # fixtures + runner (RED/GREEN)
│   ├── run.sh
│   ├── compose-ports-violation.yaml   # (plantat #7)
│   ├── compose-memory-drift.yaml      # (plantat #9)
│   ├── Dockerfile.skiptests           # (plantat #2)
│   └── secrets/                       # mini-git-repo plantat (#4)
├── .githooks/pre-commit               # (#4, hook d'aquest repo)
├── .opencode/rules/modificar-agents.md  # reescrita (#6)
├── .memory/architecture.md            # + block compose-topology (#9)
└── docs/informes/2027-01-XX-b2-millores-arnes.md  # 10 demos

services/<x>/.github/workflows/ci.yml  # (#2 sèrie; #4 gitleaks piggyback)
services/<x>/Dockerfile                # −skipTests ×7
services/<x>/.githooks/pre-commit      # (#4) ×8
services/frontend/.github/workflows/ci.yml  # (#4, gitleaks only)
```

---

## Requisits

### FR (Functional Requirements)

#### FR-2 — Proves sempre executades

- **FR-2.1 — Dockerfiles sense `skipTests`**: els 7 Dockerfiles Java
  passen de `RUN mvn -B -q -DskipTests package` a
  `RUN mvn -B -q package`. L'etapa de build **executa Surefire**:
  l'evidència és el log de build de `docker compose up -d --build`
  (sortida de `mvn package` amb tests, no amb salt).
- **FR-2.2 — CI per repositori**: `.github/workflows/ci.yml` en els 7
  repositoris Java. S'activa en `pull_request` (qualsevol branch) i
  `push` a la branch per defecta. Ha d'executar la **suite completa**
  (`mvn verify`, la mateixa comanda i imatge de build del Dockerfile;
  DT-2) més el guard de skipTests (FR-2.3): **el CI mateix no pot
  saltar-se les proves de manera silenciosa**.
- **FR-2.3 — Guard `skipTests`**: al mateix workflow (i al script
  d'infra), falla si `skipTests` o `maven.test.skip` apareixen als
  **Dockerfile, POM i configuracions de build** del repositori. El
  missatge porta el fitxer i el nombre de línia. **Limitació
  documentada**: la detecció és per patró de text, no semàntica —
  captura els flags coneguts on els busca, però un bypass deliberat
  (p. ex. una property de salt definida a un POM pare remot) pot caure
  fora de l'abast; el complement real és el `mvn verify` del CI
  (FR-2.2), que sí executa la suite.
- **FR-2.4 — Guard d'infra**: `scripts/check-no-skiptests.sh` escaneja
  `services/*/Dockerfile` i `services/*/pom.xml` (conscient de
  submòduls: lliurement si el submodule no està checkejat) i el workflow
  `skiptests-guard.yml` el roda amb checkout pla + init de submòduls
  explícit amb `SUBMODULE_TOKEN` (el checkout `submodules: recursive`
  mor a 404 al runner; vegeu FR-4.3).
- **FR-2.5 — Excepció frontend**: `services/frontend` queda fora de la
  sèrie (Nuxt, sense suite de tests; l'exemple de mecanisme de l'enunciat
  és `mvn`-based). El frontend entra igual a la norma #4 (hook +
  `ci.yml` de gitleaks sol, DT-7).

#### FR-4 — Cap credencial al codi

- **FR-4.1 — Gitleaks al CI (binary, no l'action)**: cada workflow de CI
  dels 8 repositoris de servei (7 Java + frontend) inclou el pas:
  download del binary gitleaks **pinjat** (DT-1) → `gitleaks git .
  --redact`. `git` recorre **l'historial complet** (no només l'arbre);
  `--redact` és un flag **global** i porta les dades trobades redactades
  (NFR-3). A infra, l'equivalent és el sweep (FR-4.3). El perquè de les
  comandes i el pin de versió viuen a DT-1/R5.
- **FR-4.2 — Hook pre-commit**: `.githooks/pre-commit` als 9
  repositoris: `gitleaks git --pre-commit --staged --redact` (mode
  pre-commit: només els fitxers staged; `protect --staged` també queda
  deprecated des de 8.19.0). Si el binary no hi és al
  PATH: avís d'instal·lació + exit 0 (el hook és un speed-bump local;
  el CI és l'execució — mateixa filosofia del hook+check de la nota
  L233-234 de l'enunciat). Els paths de demo (spec, Informe, memòria)
  s'exclouen igual: el filtre de FR-4.3 evita que un commit que només
  citi el token de demo quedi trenat. Instal·lació per clone:
  `git config core.hooksPath .githooks` (nota al README de cada repo).
- **FR-4.3 — Sweep d'infra**: `scripts/check-secrets-sweep.sh` recorre
  els 9 repositoris (infra root + `services/*`) i hi roda
  `gitleaks git --redact` (des del directori de cada repo); exita 1 a
  la primera trobada amb el repositori, la rule i la descripció. Opció
  **`--extra <path>`** del **script** (no de gitleaks: 8.30.1 no el té,
  verificat) per afegir fonts al scan. **Exclusió documentada**: la
  fixture de demo (`tests/b2/secrets/`) viu a l'historial d'infra amb la
  clau plantada → el **script** n'exclou el path amb un filtre propi
  (mai allowlist de `.gitleaks.toml`: s'aplicaria també al demo i se'n
  menjuria el finding). **Abast del filtre**: el filtre va a **report**
  (no a la font) i l'apliquen els dos passos —`git` i `dir` (FR-4.5)—
  i el hook de FR-4.2; les exclusions són `tests/b2/secrets/` **més els
  paths que portin tokens de demo** (spec, Informe, memòria): els tokens
  que l'spec cita són *findings tolerats documentats* (clau fabricada,
  NFR-3/R5), no una credencial. El demo de AC-7 cuina la fixture com a **repo
  propi** (cwd = `tests/b2/secrets`, rules per defecte, sense config
  d'infra) → salta.
  Workflow `secrets-sweep.yml`: checkout pla + init de submòduls
  explícit amb PAT de secret (`SUBMODULE_TOKEN`, extraheader global);
  el checkout `submodules: recursive` mor a 404 al runner (learnings
  #12).
- **FR-4.4 — Barrat de tancament**: el sweep es roda sobre els 9
  repositoris al final (branch `main`/`master` actualitzada) = **0
  troballes** (checklist enunciat L334: «que cap repositori no conté
  credencials»). Més la passada **pilot** del PR 9 (AC-8).
- **FR-4.5 — Scan de working tree (complementari)**: el sweep afig,
  per repositori, un pas `gitleaks dir` sobre **l'arbre de treball**
  (fitxers trackats **i no trackats**). Origen del buit: `gitleaks git`
  només mira l'historial, per tant un `.env` **no trackat** amb una
  clau cuinada és invisible per a ell — verificat al binary 8.30.1:
  `.env` amb clau fixture → `dir` exit 1, `git` exit 0 (amb i sense
  `.gitignore`). Al CI el tree == checkout (l'`.env` de dev no és
  trackat, per tant no surt al checkout), per tant el valor afegit és
  **local** (sweep de mà) i el **demo**: la clau de demo és sempre una
  clau **fabricada per a la demo** (cap credencial real a les demos).
  Què exigeix el sweep és `git` (historial); `dir` **complementa**, no
  el substitueix (vegeu R4). El filtre a report de FR-4.3 (exclusions:
  fixture + paths amb tokens de demo) s'hi aplica per igual.

#### FR-6 — AGENTS.md només l'edita una persona

- **FR-6.1 — Permís d'OpenCode (deny)**: block `permissions` a
  `opencode.json`:

  ```jsonc
  "permissions": [
    { "action": "edit", "resource": "AGENTS.md", "effect": "deny" },
    { "action": "edit", "resource": "**/AGENTS.md", "effect": "deny" }
  ]
  ```

  L'action `edit` cobreix `edit`, `write` i `patch` (verificat als docs
  V2). Els recursos absolts (`/…/AGENTS.md`) s'afegeixen **només si el
  demo en viu demostra un buit** (DT-4). Comportament esperat: qualsevol
  agent (build, subagents, QA/DA) que intenti escriure AGENTS.md rep
  **deny** (l'intent es denega i queda registre a la sessió). **Frontera
  d'enforçament**: el block nega les **dades d'eina** (`edit`/`write`/
  `patch`); el bypass per shell (`sed -i`, `echo >`) escriuria igualment
  el fitxer al working tree — FR-6.2/6.3 (CODEOWNERS + ruleset) **no
  l'eliminen sinó que el detecten al merge**: tot ha d'arribar a `main`
  per PR, i el diff d'AGENTS.md passa per review del code owner (DT-4).
  **Verificació de paths en viu**: el demo proofa **quatre variantes** —
  arrel, nested (`services/<x>/`), relative i absolut — amb sessions
  OpenCode reals; si una passa, s'afegeix la variant que falti.
- **FR-6.2 — CODEOWNERS**: `.github/CODEOWNERS` a infra amb
  `* @Rosa-Vives-IA` (o l'u compte humà que se confirmi a la
  implementació; el que firma les approvals és el **humà**, mai l'agent).
- **FR-6.3 — Ruleset `main` (infra)**: ruleset de GitHub creat per API
  (`POST /repos/Rosa-Vives-IA/videoteca-infra/rulesets`, verificat via
  GitHub MCP) amb enforcement **active** i les regles: (a) **exigir PR
  abans de mergejar** (cap push directe a `main`); (b) **review de code
  owner** (CODEOWNERS). El JSON exacte es pinja a la implementació
  (l'API dels rulesets varia segons el pla; fallback:
  branch protection clàssica). Aquesta regla porta el mecanisme de #3
  (push directe blocat) com a **subproducte no graduat** (DT-6).
- **FR-6.4 — Rule reescrita**: `.opencode/rules/modificar-agents.md`
  es reescriva: el typo *AGENST.md* viu al `description` del
  **frontmatter** (el cos ja diu AGENTS.md — el fix abasta les dues
  capses més el delimiter d'obertura `----`, quatre traços),
  motiu (l'agent pot menjar-se la norma; security.md el
  senyalava), abast (arrel AGENTS.md + qualsevol `**/AGENTS.md`) i
  punter als dos mecanismes (FR-6.1, FR-6.2/6.3). La rule passa de
  dir «no ho fessiu» a garantir «no els deixo: l'arnès ja nega
  l'`edit`». **Risc residual**: el bypass per shell (DT-4) no els tanca
  ni el permís ni la rule; el ruleset de FR-6.3 el **detecta** al PR
  (el diff d'AGENTS.md requereix approval de code owner), no els
  elimina.

#### FR-7 — Docker Compose segur

- **FR-7.1 — `scripts/check-compose.sh [--file <compose>]`**:
  1. Resol el compose: `docker compose -f <file> config --format json`
     (fallback: `config` YAML → python3/PyYAML; NFR-2).
  2. **Ports**: tota entrada de port publicat ha de tindre
     `host_ip == "127.0.0.1"`. Un port sense `host_ip` (publicat a tots
     les interfícies) o amb `0.0.0.0`/altra IP = violació. Verificat al
     host: compose **v5.8.1** emet `host_ip: "127.0.0.1"` a les 13
     entrades de port del compose viu.
  3. **Imatges pinades**: tot camp `image` porta `:<tag>`; el tag no
     pot ser `latest` ni buit. Els serveis `build:`-only no s'avaluen.
  4. **Healthchecks**: tot servei té `healthcheck` **o** consta a la
     llista d'excepcions (FR-7.2).
  5. Una línia per violació (`servei/port/imatge/motiu`) i exit 1;
     exit 0 si impecable.
- **FR-7.2 — Semàntica de healthcheck, excepcions i pins**: tenir el
  camp `healthcheck` no n'hi ha prou: el script documenta **què
  significa «saú» per a cada classe de servei** (probe real per a
  serveis llargs; sidecar `restart: "no"` = exita 0 per disseny;
  productor sense port = sense probe) i **per què cada excepció és
  acceptable**: `phpmyadmin` (UI administrativa), `frontend` (Nuxt dev
  server), `mail` (Mailpit), `kafka-topics-init` (sidecar, exita 0) i
  `actors` (SPEC-016 FR-4b: sense port a l'host i sense healthcheck
  per disseny). Tota alta a la llista es justifica al script. **Pins**:
  un tag pinjat **no és immutable** (es pot re-taggear); el pin per
  **digest** (`@sha256:…`) seria més fort pero **no és obligatori** —
  tag pinjat al compose + nota a la memòria és el pacte de B2.
- **FR-7.3 — CI**: workflow `compose-check.yml` a infra que roda el
  script sobre el compose real en cada PR.

#### FR-9 — Memòria al dia

- **FR-9.1 — Block `compose-topology`**: a `.memory/architecture.md`,
  block tancat per marcatges
  `<!-- compose-topology:start -->` / `<!-- compose-topology:end -->`
  amb la taula canònica service → imatge/build → ports host. **15 files
  exactes** (un per als 15 serveis del compose; els en llista el recon
  de l'Context). **Format de fila canònic** — el script fa
  `split('|')` + trim, per tant les columnes són exactes:
  `| <servei> | <imatge:tag o build (services/<x>)> | <ports host> |`,
  amb el peu de port = llista separada per `,` de `IP:portHost:portCont`
  (o `(cap)` + nota opcional): p. ex.
  `| mariadb | mariadb:11.8 | 127.0.0.1:3306:3306 |`,
  `| kafka-ui | provectuslabs/kafka-ui:v0.7.2 | 127.0.0.1:8085:8080 |`,
  `| logs | build (services/logs) | (cap) — 8085 intern |`. El block el
  **manté la mà** (agent o humà en canviar el compose); el script
  **no l'escrigui mai** (NFR-5, anti-circularitat). **Abast**: el
  check verifica **topologia de desplegament** (serveis, imatges/
  builds, ports publicats), **no** la consistència arquitectònica
  completa — topics de Kafka, assignments de BD, registres Eureka i
  rutes del gateway **no** els compara, llevat que s'afigi una dimensió
  explícita al block o al script.
- **FR-9.2 — `scripts/check-memory-sync.sh [--compose <f>] [--memory
  <f>]`**: extreu del compose (json) el trio (llistat de serveis,
  imatges/builds, ports host publicats) i el compara amb el block de
  l'`architecture.md`. Diffs per les tres dimensions amb missatges
  legibles («`kafka` porta `127.0.0.1:9093:9092`, el block diu
  `9092:9092`»). Exit 0/1. El runner prova l'anti-circularitat: hash
  d'`architecture.md` assertat abans i després de cada execució (NFR-5).
- **FR-9.3 — CI**: workflow `memory-sync.yml` a infra.

### NFR (Non-Functional Requirements)

- **NFR-1 — Read-only**: els quatre scripts **no muten** el que
  miren. Els demos planten les violacions en **fixtures** (`tests/b2/`,
  argument `--file`/`--extra`) o en **branches de demo** (mai al compose
  viu del stack, o el reverteixen immediatament).
- **NFR-2 — Dependències**: bash + `jq` + `docker compose` v2 + git als
  scripts; `python3` + PyYAML al path de fallback de FR-7.1.1; gitleaks
  es descarrega al CI (binary pinjat, DT-1); cap dependència nova dels
  Dockerfiles.
- **NFR-3 — Privacitat**: gitleaks amb `--redact` a tot pas; els
  secrets de demo són **claus d'exemple d'AWS** (shape `AKIA` + 16
  caràcters `[A-Z2-7]`): la clau canònica dels docs
  (`AKIAIOSFODNN7EXAMPLE`) **l'allowlista la rule emmagatzemada**
  (`.+EXAMPLE$`), per això el demo planta una variant no allowlistada
  i d'entropy ≥ 3 (verificat amb el binary 8.30.1:
  `AKIAIOSFODNN7Q45TEST` salta `aws-access-token`); cap credencial a
  specs/memòria/Informe.
- **NFR-4 — Temps de build**: les imatges amb tests triguen més a
  construir-se (la capa de tests es refà quan canvien els fonts); el CI
  per repositori s'hauria de mantenir per sota de ~10 min.
- **NFR-5 — Anti-circularitat (#9)**: `check-memory-sync.sh` només
  **llegix** el block de memòria; si el reescrigués, el check deixaria
  de poder fallar mai. El runner ho **prova**: hash d'`architecture.md`
  assertat abans i després de cada execució del script.
- **NFR-6 — No regressió**: `docker compose up -d --build` següent als
  Dockerfiles nous deixa el stack **15 serveis sans** (el build amb tests
  no canvia cap runtime).

---

## Criteris d'acceptació

| AC | Criteri | Norma |
|----|---------|-------|
| AC-1 | Els 7 Dockerfiles no contenen `skipTests`/`maven.test.skip`; el build de la imatge d'un servei mostra el Surefire corrent al log | #2 |
| AC-2 | Els 7 tenen `.github/workflows/ci.yml`; un PR real d'aquesta sèrie dispara `mvn verify` verd al CI | #2 |
| AC-3 | **Demo #2**: branch que replanta `-DskipTests` → guard falla (exit 1, missatge amb línia); neta → passa | #2 |
| AC-4 | `scripts/check-no-skiptests.sh` + `skiptests-guard.yml` a infra; el guard d'infra escaneja `services/*` | #2 |
| AC-5 | `.githooks/pre-commit` als 9 repositoris (`gitleaks git --pre-commit --staged`); binary absent → avís + exit 0 | #4 |
| AC-6 | Pas gitleaks `git` (binary pinjat 8.30.1, `--redact`) als 8 `ci.yml` de servei; almenys una PR el mostra corrent | #4 |
| AC-7 | **Demo #4**: clau `AKIA…` no allowlistada (20 caràcters, rule `aws-access-token`) plantada a una branch → gitleaks del CI falla; remeada → passa. Variant `dir`: `.env` **no trackat** amb la clau → `gitleaks dir` exit 1 (verificat: `git` exit 0). Sweep amb `--extra` (flag del script) sobre la fixture cuinada com a repo propi → exit 1 | #4 |
| AC-8 | Sweep **pilot** dels 9 repos al PR 9 + barrat de tancament al PR 13 sobre main/master actualitzat = **0 troballes** (checklist L334; el filtre a report del script exclou la fixture **i els paths amb tokens de demo** — FR-4.3/FR-4.5; els tokens de l'spec són *findings tolerats documentats*) | #4 |
| AC-9 | **Demo #6a**: sessió OpenCode on l'agent edita AGENTS.md → **deny** (transcript a la PR), amb **quatre variants de path** (arrel/nested/relative/absolut, DT-4); abans del block permissions l'edit passa (RED) | #6 |
| AC-10 | **Demo #6b**: `git push origin main` (direct) → rebut pel ruleset; PR que toca AGENTS.md sense approval de code owner → merge blocat; amb approval → mergeja | #6 |
| AC-11 | `modificar-agents.md` reescrita: typo (frontmatter + cos), motiu, abast, mecanismes; `opencode.json` amb el block `permissions` validat JSON; el demo confirma que la base `allow *` segueix viva (la resta d'edits/shells no es degrada, DT-4) | #6 |
| AC-12 | `check-compose.sh` passa sobre el compose actual (13 entrades de port 127.0.0.1, 7 imatges pinades, 10 healthchecks + 5 excepcions) | #7 |
| AC-13 | **Demo #7**: fixture amb `9200:9200` (sense 127.0.0.1) + imatge `:latest` + healthcheck tret → **3 tipus de violació** reportats; compose real → passa | #7 |
| AC-14 | Block `compose-topology` a `architecture.md` amb les 15 files; `check-memory-sync.sh` passa quan sincronitzat | #9 |
| AC-15 | **Demo #9**: fixture de compose amb port modificat (3001→3002) sense tocar el block → falla amb diff; block sincronitzat → passa; hash d'`architecture.md` identical abans/des (NFR-5) | #9 |
| AC-16 | Al PR 13 els 4 workflows de infra (`skiptests-guard`, `secrets-sweep`, `compose-check`, `memory-sync`) corren al CI i van **verds**; `skiptests-guard` d'infra és **allowed-to-fail** (non-required) fins al PR 13 — l'àgregat vermell és **senyal real** (els gitlinks pinjats porten Dockerfiles amb `skipTests`) i el gate exigit de la sèrie és el `ci.yml` de cada servei (AC-2/AC-3); al PR 13 (bump de gitlinks) passa a required i verd. Vegeu Notes de seqüència | totes |
| AC-17 | Informe `docs/informes/2027-01-XX-b2-millores-arnes.md` amb **10 demos** (5 falles + 5 passos), enllaços de PR i sortides | totes |
| AC-18 | `docs/lliurement.md`: B2 ✅ + checklist «Proves passant + B2» completada | totes |
| AC-19 | Memòria synciada: `current-state.md` (Cambio 7+8), `learnings.md`, `00index.md`, MCP `task_state` **v16** (v10 consumida per PR 9; v11→v12 amend D1/D2
  del gate; v13–v15 = tancament B2; v16 = gate §3.5 del PR 13 + tractament) | totes |
| AC-20 | No regressió: `docker compose up -d --build` post-sèrie → 15 serveis sans, Eureka 5 clients, pipeline POST→201→email intacte | totes |
| AC-21 | Frontend (FR-2.5): `ci.yml` de gitleaks + hook; NFR-4: almenys un CI de la sèrie 2-8 es mesura (~10 min; mesurat quan la cache de dependències ja ha calent) | totes |

---

## Matriu de traçabilitat

| Norma | Mecanisme d'enforçament | Workflow CI | Demo negativa (cas que falla) | Demo positiva (cas que passa) | AC |
|---|---|---|---|---|---|
| #2 salt de proves | Guard `skipTests` (Dockerfile/POM/configs de build) + `mvn verify` al CI de cada repo | `skiptests-guard.yml` (infra) + `ci.yml` ×7 | AC-3: branch que replanta `-DskipTests` → guard exit 1 amb fitxer:línia | AC-1/AC-2: Dockerfiles nets + suite verd al CI | AC-1–4, AC-21 |
| #4 credencials | Hook pre-commit + `gitleaks git` al CI + sweep d'infra + `dir` complementari (FR-4.5) | `secrets-sweep.yml` + gitleaks als `ci.yml` ×8 | AC-7: clau a branch (vía `git`) i `.env` no trackat (vía `dir`) → exit 1 | AC-6/AC-8: `ci.yml` corrents + sweep 0 troballes | AC-5–8 |
| #6 AGENTS.md | Deny `permissions` OpenCode + CODEOWNERS + ruleset `main` + rule reescrita | — (runtime OpenCode + GitHub, no workflow) | AC-9 RED: edit passa **sense** block (sessió capturat); AC-10 RED: push directe a `main` acceptat sense ruleset | AC-9/AC-10: edit negat + base policy viva; push/merge sense review blocat | AC-9–11 |
| #7 compose segur | `check-compose.sh` (ports 127.0.0.1, imatges pinades, healthchecks) | `compose-check.yml` | AC-13: fixture amb 3 violacions → 3 reportades | AC-12: compose viu → 0 violacions | AC-12–13 |
| #9 memòria sync | Block `compose-topology` + `check-memory-sync.sh` | `memory-sync.yml` | AC-15: drift 3001→3002 → diff legible | AC-14: block sincronitzat → 0 diffs | AC-14–15 |

Fila transversal: les AC-16–20 (gate de sèrie, Informe, lliurement, memòria, no-regressió) no pertanyen a una sola norma i per això no consten a cap fila.

---

## TDD (Bloc B)

Cada mecanisme té dos cops: el **runner de fixtures**
(`tests/b2/run.sh`) asserta els exit codes dels scripts (fixture
molesta → 1; neta → 0), i els demos en viu capturen la evidència per a
la PR. Els commits per fase seguen METODOLOGIA §2.

### RED — els mocks que fallen

- **#2**: runner + fixture `Dockerfile.skiptests` (amb `skipTests`)
  commitzats; `check-no-skiptests.sh` **ausent** → el runner falla
  ("no such file"). Més (evidència PR de sèrie): branch sense guard on
  el build salta 33 tests de notifications silenciosament.
- **#4**: runner + fixture `secrets/` (mini git-repo amb la clau
  d'AWS) commitzats; sweep **ausent** → runner falla. Més: push a
  `main` d'infra **sense** ruleset acceptat (RED de #6b,
  capturat).
- **#6**: sessió OpenCode on l'agent edita AGENTS.md **sense** block
  `permissions` → **l'edit passa** (la prova que la rule de prosa no
  bastava); transcript capturat.
- **#7**: fixture `compose-ports-violation.yaml` (port sense
  `127.0.0.1`, `:latest`, healthcheck llevat) commitzat; script
  **ausent** → runner falla.
- **#9**: fixture `compose-memory-drift.yaml` (port 3001→3002) + block
  de memòria **desincronitzat** commitzats; script **ausent** → runner
  falla.

### GREEN — implementació mínima

- Un commit per script/workflow que fa passar el runner:
  `check-no-skiptests.sh`, `check-secrets-sweep.sh`, `check-compose.sh`,
  `check-memory-sync.sh` + els 4 workflows + `ci.yml` de la sèrie +
  Dockerfiles −`skipTests` + hook ×9 + `permissions` d'`opencode.json` +
  CODEOWNERS + ruleset + block `compose-topology` + rule reescrita.
- Runner complet: **4/4 fixtures** en verd (exit 1 a les dolentes, exit
  0 a les netes). El RED de #6 no és una fixture sinó una **sessió**
  OpenCode (l'edit passa sense el block `permissions`): es captura al
  transcript, no al runner.

### REFACTOR — sense canviar comportament

- Missatges d'error legibles (fitxer:línia, service/port per nom),
  comments dels scripts, sincronia README/Informe, neteja de fixtures
  transitòries. Runner 4/4 i scripts verificats un cop més.

---

## Decisions tècniques

### DT-1 — Gitleaks: binary, no l'action de GitHub

L'exemple de l'enunciat és «Gitleaks al pre-commit i al CI». Dues
 opcions: `gitleaks/gitleaks-action@v2` o el binary. **Triat: binary**
 (download de la release pinjada **v8.30.1** + comandes modernes `gitleaks git`):
 (a) l'action exigeix `GITLEAKS_LICENSE` per a repositoris **privats** i
 8 de 9 ho són — el binary, no; (b) `git` recorre
 l'historial complet (la superfície real: «una contrasenya o un token
 acaba a l'historial»); `detect --source` i `protect --staged` són
  **deprecated** des de 8.19.0 (PR #1504); (c) `git --pre-commit --staged` és el mode pre-commit
 natiu per al hook. Cost: un pas més de download al workflow.

### DT-2 — Maven al CI: `docker run`, no `setup-java`

`docker run --rm -v "$PWD":/build -w /build
maven:3.9-eclipse-temurin-25 mvn -B verify` — la mateixa comanda que
learnings documenta com a suite command (no hi ha mvn a l'host) i la
mateixa imatge de build dels Dockerfiles. Zero risc de proveir el
JDK 25 al runner (setup-java) i paritat build-CI-build-de-imatge.
Evidència prèvia: `mvn verify` exit 0 a 6/7 repos (B4 AC-2 + gates B1);
`logs` (l'únic sense verify probat) és la nota de risc de **Risc i notes**.

### DT-3 — Àncorer de #9: block tancat, no parsejar el topologia

El topologia ASCII de `architecture.md` porta ports en prosa
(`frontend (Nuxt 3, :3001)`): parsejar-lo és frágil (canvia el
formatejo, no el significat). **Triat: block
`compose-topology`** amb marcatges, mantat a mà i comparat en les tres
dimensions (serveis/imatges/ports). Anti-circularitat: el script **no**
reescrigui el block mai (NFR-5) — si el reescrigués, el check no
podria caure mai.

### DT-4 — Recursos de #6: globs relatius + verificació en viu

`AGENTS.md` + `**/AGENTS.md` cobren l'arrel i qualssevol còpia futura.
Els docs V2 distingeixen path intern vs absolut canònic per a `read`;
per a `edit` el resource és «Target path». **Es verifica en viu**
(demo AC-9) amb **quatre variantes de path** — arrel, nested
(`services/<x>/AGENTS.md`), relative i absolut — amb sessions OpenCode
reals: si una passa, s'afegeix la variant que falti. Last-match-wins +
agent rules al final (build = «allows questions») garanteix que el
deny de projecte prevaleix. La base del block és
`{"action":"*","resource":"*","effect":"allow"}` i el deny guanya: la
demo verifica que la resta d'edits/shells no es degrada (AC-11).
**Residual**: el deny de `edit` no talla el bypass per shell (`sed -i`,
`echo >`); el ruleset de FR-6.3 + la revisió humana (FR-6.4) el
**detecten** al PR (diff d'AGENTS.md = review exigit del code owner),
però no impedeixen que el fitxer s'editi localment.

### DT-5 — Gate de la sèrie #2: una ronda per als 7 PRs idèntics

La sèrie és 7 PRs d'una línia de Dockerfile + un `ci.yml` igualíssim.
**Triat: una sola ronda QA+DA** que cobreix els 7 (precedent: la parella
de docs de B1), i gate complet per als PRs d'infra. Alternativa
(7 gatees) = 7× context per a un canvi d'1 línia.

### DT-6 — #3 fora: el seu mecanisme ja viaja dins del #6

La decisió humana (2027-01-01) deixa #3 fora de les cinc. Conseqüència:
el ruleset de FR-6.3 **ja bloca el push directe a `main`** (regla
«require PR before merge») — el mecanisme de #3 existeix a infra sense
cost addicional, però **no es gradua** (norma #6; la nota de pla de
l'enunciat L233 esdevé moot perquè el layer graduat de #6 viu a infra,
que ja és públic). Estarà a l'Informe com a subproducte.

### DT-7 — Frontend: hook + gitleaks, sense `mvn verify`

`services/frontend` no té suite de tests (Nuxt). La rule #2 diu
«proves **sempre** executades» — el que no hi ha no es pot
executar. **Triat**: el frontend rep el tractament de #4 (hook + `ci.yml`
mínim de gitleaks) pero no entra a la sèrie mvn. Documentat a FR-2.5.

---

## Pla de PRs

| PR | Repo | Branch | Contingut | Gate |
|----|------|--------|-----------|------|
| **0** | infra | `feature/b2-spec` | SPEC-017 + memòria (`task_state` **v12**, current-state Cambio 8) | QA+DA sobre el document (METODOLOGIA §3.5, §4) + aprovació humana documentada (§1.6, §3.6) |
| **1** | infra | `feature/b2-skiptests-guard` | `check-no-skiptests.sh` + `skiptests-guard.yml` + fixtures + RED runner | QA+DA |
| **2-8** | 7 repos Java | `feature/b2-ci` (cadascun) | Dockerfile −`skipTests` + `ci.yml` (verify + guard + **gitleaks piggyback** FR-4.1) + `.githooks/pre-commit` | **Una ronda** per als 7 (DT-5) |
| **8b** | frontend | `feature/b2-ci` | `ci.yml` mínim (gitleaks) + hook | Dins la ronda DT-5 |
| **9** | infra | `feature/b2-secrets` | `check-secrets-sweep.sh` + `secrets-sweep.yml` + hook d'infra + fixtures + demo clau plantada | QA+DA |
| **10** | infra | `feature/b2-agents-md` | `permissions` d'`opencode.json` + CODEOWNERS + ruleset (API) + rule reescrita + demos AC-9/AC-10 | QA+DA |
| **11** | infra | `feature/b2-compose-check` | `check-compose.sh` + `compose-check.yml` + fixtures + demo AC-13 | QA+DA |
| **12** | infra | `feature/b2-memory-sync` | block `compose-topology` + `check-memory-sync.sh` + `memory-sync.yml` + demo AC-15 | QA+DA |
| **13** | infra | `feature/b2-closure` | Informe (10 demos) + lliurement B2 ✅ + README + memòria (Cambio 7, learnings, 00index, task_state) | QA+DA (lleuger) |

Notes de seqüència: els PRs 11/12 (scripts) i 1 (guard) són
independents entre sí i del #6; el **10** porta el demo d'OpenCode (cal
una sessió amb el block ja present) i el de GitHub (ruleset ja creat);
l'**13** tanca amb el sweep de 0 troballes (AC-8) i el live-build
final (AC-20). Els bumps de gitlink de la sèrie 2-8 es fan al PR 13 (com B1
PR 9), un per submodule.

**`skiptests-guard` a la sèrie 2–8: verd per servei, àgregat vermell
fins al PR 13 (D1 repensat)**: el guard d'infra (FR-2.4, PR 1)
escaneja `services/*` a través dels gitlinks **checkejats** — i els
gitlinks de la sèrie 2–8 no pugen fins al PR 13. Per tant l'**àgregat**
d'infra queda **vermell per senyal real**: les referències pinjades
porten realment Dockerfiles amb `-DskipTests`. El que canvia de
l'anterior disseny no és el mecanisme (ja feia el mateix) sinó **quien
és el gate exigit**: el gate de la sèrie és el guard de cada `ci.yml`
de servei (FR-2.2/2.3), que mira el Dockerfile del seu propi repo i va
**verd des del PR 2**; l'`skiptests-guard` d'infra és **allowed-to-fail**
(non-required a la protecció de `main`) fins al PR 13, quan el bump de
gitlinks el fa required i verd (AC-16) — «no bloqueja el merge» segueix
sent un fet de GitHub, no una convenció. METODOLOGIA §3.6.3 exigeix
«tots els tests automatitzats passen», i l'excepció documentada viurà
a l'evidència d'aprovació. La demo RED/GREEN del runner demostra la
mecànica (AC-3).

---

## Risc i notes

- **R1 — JSON del ruleset (PR 10)**: les regles de rulesets depenen de
  la versió de l'API; el disseny (require PR + code-owner review) es
  verifica amb `GET /rulesets` post-creació; fallback: branch protection
  clàssica (pública a infra, pla gratuit ✓).
- **R2 — Compte CODEOWNERS**: `@Rosa-Vives-IA` (org/user) vs compte
  personal del humà. El que ha d'aprovar és **el humà**; si el code owner
  és l'org, la review ha de vindre d'un compte amb permís. **Risc de
  deadlock** (N1): amb org `@Rosa-Vives-IA` i un sol humà, el code
  owner pot ser qui ha d'aprovar (auto-aprovació impossible o trivial);
  es decideix al PR 10 (pregunta al stakeholder) i el fallback és branch
  protection sense code owner.
- **R3 — `logs` sense `mvn verify` probat**: 6/7 tenen verify exit 0
  (B4/B1); `logs` només se li coneix `mvn -B test`. Si el verify de
  `logs` falla al CI (plugin inexistent), el fallback és `mvn -B test`
  amb nota — però s'assaja verify primer.
- **R4 — Gitleaks i `.env`**: `gitleaks git` recorre l'historial;
  l'`.env` d'infra NO és trackat → `git` el passa per alt (els defaults
  de dev viuen al compose). Es complementa amb `gitleaks dir`
  (FR-4.5): al CI hi varia poc (l'`.env` no surt al checkout) però en
  local captura `.env` i fitxers no trackats. Un `.env` de dev local
  pot fer saltar `dir`: **avís desitjable, documentat** — no és una
  violació de CI. Mesurat a infra (2027-01-01): `dir .env` exit 0
  (l'`.env` de dev no té clau format `AKIA`; zero falsos positius amb
  el rule-set per defecte). Demos: `git` = clau a una branch
  (historial); `dir` = clau a un `.env` no trackat (working tree).
- **R5 — Versió i rule de gitleaks**: pinjat **v8.30.1** (URL de
  release + SHA de sortida al workflow; comandes `git`/`--pre-commit`,
  `--redact` global — verificat amb el binary). La rule que salta és
  **`aws-access-token`** (no `aws-access-key-id`) amb allowlist
  **`.+EXAMPLE$`**: la clau canònica `AKIAIOSFODNN7EXAMPLE` **no**
  salta; la fixture demo planta `AKIAIOSFODNN7Q45TEST` (AKIA + 16
  caràcters `[A-Z2-7]`, no EXAMPLE, entropy ≥ 3) — verificat saltant
  amb `--redact` al stdout (2027-01-01).
- **R6 — Compose `--format json`**: cal compose ≥ 2.x recent; si el
  host tinguera una versió antiga, fallback `config` (YAML) →
  python3/PyYAML → JSON. El script ho detecta i tria.
- **R7 — Demos a branches**: les branches de demo
  (`feature/b2-demo/*`) es **conserven al remote** (convenció B1: el
  professor mira els canvis per les branches); els secrets plantats es
  redacten (`--redact`, verificat: el report imprimeix el match
  redactat amb `RuleID: aws-access-token`) i la clau és una variant
  d'exemple no allowlistada d'AWS (R5). L'evidència de PR de les demos
  cuina amb **`-v`** (o `--report-format json`): sense cap dels dos,
  stdout només imprimeix el recompte de fuites, i el block
  `Finding: …REDACTED`/`RuleID` surt amb `-v` o amb el report (N9).
- **Nota — ports 8085**: `kafka-ui` penja `127.0.0.1:8085:8080` i `logs`
  té 8085 **intern** (sense port host). El block de #9 reflecteix
  ambdues veritats (file de `logs` = «(cap) — 8085 intern»); el check
  compara només ports **publicats**, per tant no es confondran.
- **Incerteses que romanen** (es declaren obertes; cada una es tanca
  amb l'evidència del seu PR, no per supòsit): (1) **paths OpenCode** —
  si `AGENTS.md` + `**/AGENTS.md` neguen realment les quatre variantes
  (arrel, nested, relative, absolut) caldrà comprovar-ho amb sessions
  reals (DT-4, demo AC-9); (2) **JSON del ruleset** — l'API varia
  segons el pla (R1); (3) **`logs` verify** — `mvn verify` de `logs`
  no està probat (R3); (4) **compte CODEOWNERS** — org vs humà i el
  possible deadlock (R2, es decideix al PR 10); (5) **`gitleaks dir`
  als altres repos** — a infra l'`.env` de dev dóna exit 0, però una
  altra màquina o repo amb un `.env` diferent pot fer-lo saltar (avís
  desitjable, FR-4.5/R4).

---

## Aprovació

- [x] **2027-01-01** — Aprovació humana: chat OpenCode (**Rosa**,
  stakeholder) sobre la **v1.2.0**, després del re-gate QA+DA
  round-3: *«okay, I approve it, lets start if PR0»* (evidència:
  chat de la session OpenCode). El lot de fixes F14–F18 + D1–D3 i el
  normalizat `mecanisme` van dins de la mateixa rodola (decisió
  round-3: sense re-gate de mecànica). Aquest PR (`feature/b2-spec`)
  la porta a **Approved**.
- v1.0.0 (2027-01-01): draft inicial — 5 normes (#2, #4, #6, #7, #9),
  4 scripts + 4 workflows de infra + sèrie de 8 PRs de CI, 20 AC,
  7 DT, pla de 15 PRs. Decisions de la conversa preparatòria: les cinc
  candidates de lliurement, #3 fora (DT-6), un PR per norma + sèrie
  (DT-5), infra ja resolta per #6.
- v1.1.0 (2027-01-01): revisions del gate QA+DA sobre v1.0.0 —
  comandes gitleaks modernes pinjades **8.30.1** (`git`/`--pre-commit
  --staged`, `--redact` global) i rule **`aws-access-token`** +
  allowlist `.+EXAMPLE$` (demo key `AKIAIOSFODNN7Q45TEST`; D3/F1);
  `skiptests-guard` **expected-red** als PRs 1–12 (D1); residual
  shell-bypass + base policy del `permissions` (D2, F7); format de fila
  canònic del block `compose-topology` (D4); anti-circularitat amb hash
  d'`architecture.md` al runner (D5/NFR-5); sweep **pilot** al PR 9
  (N2/F4); runner 4/4 (F3); AC-16 sense anacronisme (F6); AC-21 (F9/N3);
  deadlock CODEOWNERS a R2 (N1); errates (F8). Rodona 2 del gate (QA
  PASS_WITH_NOTES + DA APPROVED): guard nomenat al PR 1 (N5); `--extra`
  és del script + fixture cuinada com a repo propi (N6); guard
  non-required/allowed-to-fail + excepció §3.6.3 a l'evidència (N7);
  AC-21 matisada (N8); `-v`/json a l'evidència de demo (N9).
- v1.2.0 (2027-01-01): revisions del **feedback humà** sobre v1.1.0
  (els 8 punts verificats contra fets, cadascun aplicat): (1)
  franges d'aplicació de #6 — el deny nega l'eina `edit`; ruleset +
  CODEOWNERS **detecten** (no eliminen) el bypass per shell al merge;
  demo estesa a quatre variants de path (arrel/nested/relative/
  absolut); (2) abast del guard #2 — Dockerfile + POM + configs de
  build, amb limitació de la detecció per text documentada; (3) scan
  de working tree #4 — `gitleaks dir` **complementari** (`.env` no
  trackat; verificat: `dir` exit 1 / `git` exit 0, amb i sense
  `.gitignore`), R4 revisat; (4) D1 repensat — verd per servei /
  àgregat vermell **per senyal real** (ja no «expected-red per
  disseny»); allowed-to-fail es conserva; (5) semàntica de healthcheck
  #7 (què és saú + justesa de cada excepció) + pin tag vs digest; (6)
  abast de #9 — topologia de desplegament, no consistència
  arquitectònica; (7) matriu de traçabilitat (norma → mecanisme →
  workflow → demo −/demo + → AC); (8) FRs al behaviour observable
  (comanda docker, pin de versió i afirmacions «el tanca el ruleset»
  portats a DT/Risc/Pla de PRs). Incerteses romanents llistades a
  «Risc i notes». Tancament del **re-gate round-3** al mateix lot
  (abans de l'aprovació humana, sense re-gate de mecanisme): QA
  PASS_WITH_NOTES (F14 frase partida de FR-7.2; F15 pols ortogràfic;
  F16–F18 notes de matriu/AC-9) + DA APPROVED_WITH_NOTES — **D1**: el
  filtre de les exclusions va a **report** i cobreix els dos passos
  (`git`+`dir`) i el hook; les exclusions són la fixture **més els
  paths amb tokens de demo** (els tokens que l'spec cita són *findings
  tolerats documentats*); **D2**: AC-9 ×4 variants de path; **D3**:
  typos. Mesura: `gitleaks dir .` a infra = exit 1 (3×
  `aws-access-token` al fitxer de l'spec).
  Lot aplicat al mateix document (F14–F18 + D1–D3 + normalitzat
  `mecanisme`) i **aprovat per Rosa** (chat OpenCode, 2027-01-01):
  Estat → **Approved**. Ajust de bookkeeping: AC-19 i el PR 0 apunten
  `task_state` **v12** (v10 consumida per PR 9; v11→v12 amend D1/D2
  del gate PR 0).

---

## Referències

- `docs/enunciat-ud2.txt` — B2 L181-234 (taula de 10 normes L186-219,
  rúbrica L222-234, nota de pla L233-234); checklist L334.
- `docs/lliurement.md` — B2 L137-144 (candidats ja identificats);
  checklist L207.
- `docs/specs/SPEC-015-b4-repos-independents.md` — nota «el
  `-DskipTests` es traurà amb el candidat B2 #2».
- `docs/specs/SPEC-016-b1-logs-kafka-elasticsearch.md` — format;
  FR-4b (actors sense healthcheck).
- `.memory/security.md` — «el permís d'escritura és el punt feble
  conegut — candidat a B2 #6».
- `.memory/learnings.md` — suite command docker/maven; 33 tests
  ocults per `skipTests` (notifications).
- Docs OpenCode V2 — `permissions` (docs/permissions): `{action,
  resource, effect}`, last-match-wins, `edit` = edit/write/patch.
- `METODOLOGIA.md` — §1.6 (spec aprovada per implement), §2 TDD,
  §3.5–3.6 gate QA+DA, §4 workflow (SPEC APPROVAL com a etapa),
  §5.8 human accountability.
- Gitleaks **v8.30.1** (binari verificat 2027-01-01): comandes `git`
  i `dir` (des de 8.19.0, PR #1504: `detect --source`/`protect --staged`
  deprecated), `--redact` global, rule `aws-access-token` amb allowlist
  `.+EXAMPLE$` i `entropy = 3`; `--pre-commit --staged` al hook; `dir`
  verificat contra `.env` no trackat (`dir` exit 1; `git` exit 0),
  amb i sense `.gitignore`.
