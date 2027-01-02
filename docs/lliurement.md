# Lliurament — Videoteca (UD2)

> Mapa de lliurament exigit per l'enunciat (`docs/enunciat-ud2.txt`, secció
> *Lliurament*): **per a cada part, d'A1 a B4, on es troba, com es comprova i
> què ha quedat pendent.**
>
> Data: 2026-12-28 · Organització: [Rosa-Vives-IA](https://github.com/Rosa-Vives-IA)
> (el professor hi té accés a tots els repositoris).

## Repositoris

| Repositori | Contingut |
|---|---|
| [`videoteca-infra`](https://github.com/Rosa-Vives-IA/videoteca-infra) | Docker Compose, dades inicials, arnès (`AGENTS.md`, `.opencode/`), memòria (`.memory/`), documentació, `.env.example` |
| `videoteca-actors` | servei actors (codi; al compose des de B1 — 6º productor de logs, FR-4b) |
| `videoteca-eureka` | Eureka Server |
| `videoteca-frontend` | Nuxt 3 |
| `videoteca-gateway` | Spring Cloud Gateway |
| `videoteca-kafka` | kafka-service (PUB HTTP → Kafka) |
| `videoteca-logs` | logs (SUB Kafka `videoteca-logs` → Elasticsearch; B1/SPEC-016) |
| `videoteca-movies` | movies-service (alta + PUB d'esdeveniments) |
| `videoteca-notifications` | notifications (SUB Kafka + email) |

Els 8 serveis són **submòduls** d'`infra` (`.gitmodules`); el compose compila
`./services/*` (`docker compose up -d --build` porta els Dockerfiles de cada
submòdul).

---

## Bloc A — treballat a classe

### A1. Arnès de governança coherent (2,50)

**On es troba**
- `AGENTS.md` — 10 regles compartides (memòria, metodologia, deures dels agents).
- `METODOLOGIA.md` — SDD, TDD, governança Git, papers Developer/QA/Devil's Advocate.
- `.opencode/rules/` — 4 regles d'estructura (paquetat Java, noms, ubicació, modifier d'agents).
- `.opencode/skills/` — `db`, `planissi` (Docker).
- `.opencode/commands/` — `conexion-entre-microservicios.md`.
- `.opencode/plugins/` + `.opencode/mpc/` — plugin `opencode-md-memory-v1` i
  servidor MCP `shared-memory` (l'estat dels records viu a `.memory/videoteca/`).
- `.memory/` — memòria compartida: `00index.md` (índex viu), `architecture.md`,
  `databases.md`, `decisions.md`, `learnings.md`, `current-state.md`,
  `security.md` (credencials, dades personals, límits de l'agent).

**Com es comprova**
- Càrrega real: `opencode.log` sense `failed to load plugin`; `node --check`
  i `require('mariadb')` als plugins (learnings 2026-12-27); evidència viu:
  `.memory` s'injectea al context de cada sessió de l'agent.
- Sense contradiccions (post-separació): `architecture.md` documenta
  `services/*` + submòduls (taula reescrita el 2026-12-28) i coincideix amb
  `.gitmodules` i el compose; `CURRENT_STATE.md` duplicat de l'arrel absorwit
  a `.memory/current-state.md` i esborrat.
- Normes concretes: cada regla diu *què* i *quan* (`AGENTS.md` 1–10,
  `METODOLOGIA.md` §1–§4).

**Pendent**
- Cobertura de seguretat reforta amb els punts B1 (Elasticsearch) i B3 (funnel)
  quan existeixin (la secció *dades personals* de `security.md` ja els
  anticipa).

### A2. Decisions d'arquitectura i de base de dades (0,75)

**On es troba**
- `​.memory/architecture.md` — diagrama navegador→frontend→gateway→movies→
  kafka→notifications, ports, sync (HTTP/gateway/Eureka) vs asíncron (topic
  `videoteca-events`).
- `​.memory/decisions.md` — decisions amb motiu (gateway com a únic punt d'entrada
  a dades, Eureka + `lb://`, kafka-service com a PUB, Mailpit, contracte JSON…).
- `​.memory/databases.md` — motor, esquema (`pelicula`, `genero`, 1000 files),
  init automàtic, `ddl-auto=none`.

**Com es comprova** diagrama vs `docker-compose.yaml` (ports i xarxa), i
decisions vs codi (rutes del gateway, `application.yml` de cada servei).

**Pendent**
- El "per què" formal amb alternatives descartades queda repartit a
  `decisions.md` (no agrupat com a secció A2).
- Elasticsearch i BD del funnel (A2, 0,35) — depenen de B1/B3.

### A3. Metodologia: especificació, TDD i PRs (1,00)

**On es troba**
- `METODOLOGIA.md` — SDD, TDD RED→GREEN→REFACTOR, branques, PRs.
- `docs/specs/SPEC-014-pipeline-e2e-email.md` — v1.0, **Approved 2026-12-28 (Juan)**.
- TDD al `master` de `videoteca-notifications`: RED (fix stashed → 3 NPE
  `Map.copyOf`), GREEN (3/3), REFACTOR (javadoc) — merge `ddc7ece`.

**Com es comprova**
- `git log master` de notifications (fases TDD identificables, merge commit no squash).
- PRs: `Rosa-Vives-IA/videoteca-{notifications,movies,infra}#1`, cadascuna
  enllaça SPEC-014; QA + Devil's Advocate a cada PR. L'únic commit directe a
  `main`/`master` és l'inicial de cada repo.

**Pendent**
- Especificacions de **B1–B4** (0,40) i TDD de **B1 i B3** (0,30) — el cicle
  queda provat al llarg de SPEC-014; s'executarà a B.

### A4. Alta de pel·lícula amb avís per correu (0,75)

**On es troba**
- Formulari: `services/frontend/pages/nova-pelicula.vue` → `POST /api/movies`
  (proxy de servidor `server/api/movies.post.ts`, sense CORS).
- Alta: `services/movies` — `MovieController` (POST, 201) → `MoviesService.crear()`
  (valida gènere, 400 si no existeix) → INSERT `pelicula` → `MovieEventPublisher`.
- PUB: `services/kafka` — `POST /api/messages` → topic `videoteca-events`.
- SUB + email: `services/notifications` — `KafkaConsumerListener` →
  `OutboundNotificationService` → SMTP **Mailpit** (127.0.0.1:1025).

**Com es comprova** (verificat 2026-12-28, ids 1050–1055)
- `POST http://127.0.0.1:8090/api/movies` (JSON amb `genero_id` valid) → 201;
  `GET :8025/api/v1/messages` → el correu hi és (UI a `:8025`), sense
  credencials reals.
- **Alta rebutjada:** `genero_id: 9999` → **HTTP 400** i els comptadors de
  Mailpit/outbound **no puven** (5→5); l'únic +1 virge fou el POST vàlid
  posterior (5→6).
- Eureka (`:8761`) amb 4 registres; gateway `:8090/api/movies` → 200.

**Pendent**
- Res. (Matís: l'única validació és el gènere; `titulo` buit passa — l'enunciat
  no exigeix mes.)

---

## Bloc B — parts noves

### B1. Logs per Kafka i Elasticsearch (1,50) — ✅ tancat

- **Tornada:** `docs/specs/SPEC-016-b1-logs-kafka-elasticsearch.md`
  (v1.2.3, aprovació humana Juan 2026-12-30) + service `logs` nou
  (`services/logs`, repo `videoteca-logs`, vuitè submòdul) + topic
  `videoteca-logs` separat de `videoteca-events` + Elasticsearch
  **9.4.8** al compose (volum persistent) + `GET /api/logs?service=…&level=…`
  pel gateway. Els **6 productors** Java publiquen els seus logs amb el
  `KafkaLogbackAppender` custom (contracte JSON de 5 camps;
  AsyncAppender 256/neverBlock/5 s, best-effort `acks=0`).
- **Comprovat:** 622 missatges = 622 docs ES (6/6 serveis); filtre
  service/level (`@Field(Keyword)`); `logs` no processa els seus propis
  logs (sense appender, anti-loop DT-4/AC-8); broker caient → WARN
  «productidor no creat» sense crash (D1, `addWarn`); topic creat per
  `kafka-topics-init` (`--if-not-exists`, sidecar exit 0); paginació
  0/50-500 + clamp (mai 500). Evidència: B1 tancat amb PR #9
  (`adbc4f9`, deute 0) i logs#4 merge `c0b7118` (19/19, `ArgumentCaptor`).

### B2. Millores de l'arnès amb mecanisme de comprovació (1,50) — ✅ tancat

- **Tornada:** 5 normes triades de la taula (1–10) + mecanisme
  automàtic que falla + demo fallida/passant. **SPEC-017 v1.2.0**
  (723 l., aprovada Rosa 2027-01-01), 15 PRs (0 + sèrie 1–13):
  **#2** `check-no-skiptests.sh` + `-DskipTests` tret dels 7
  Dockerfiles + `ci.yml` ×8 (`mvn verify` + guard + gitleaks);
  **#4** `check-secrets-sweep.sh` (9 repos, `git`+`dir`) + hook
  `.githooks/pre-commit` ×9 + gitleaks v8.30.1 pinjat;
  **#6** block `permissions` d'`opencode.json` (deny `edit` a
  `AGENTS.md`) + CODEOWNERS + ruleset `require_code_owner_review`;
  **#7** `check-compose.sh` (13 ports 127.0.0.1, 7 imatges pinades,
  10 healthchecks + 5 excepcions); **#9** block `compose-topology`
  (15 files) + `check-memory-sync.sh` (NFR-5 anti-circularitat).
- **Comprovat (AC-17, informe de 10 demos — 5 falles + 5 passos):**
  `docs/informes/2027-01-02-b2-millores-arnes.md`. Runner B2
  **15/0** al tancament; gates §3.5 (QA+DA) a cada PR de la sèrie;
  sweep de tancament **9 fonts → 0 troballes** (AC-8); live-build
  post-sèrie amb tests (AC-20).

### B3. Funnel propi (1,25) — ⏳ pendent

- **Tornada:** captura al frontend (catàleg, obrir formulari, enviar, alta
  OK/error; id anònim, sense tercers) → gateway → microservei (nou o
  `movies`/`actors`) → BD; pàgina `/funnel` amb recorregut cronològic i resum
  per passos amb percentatges.
- **Comprovar (previst):** `GET /api/funnel/...` i `/funnel` al navegador; si
  el registre falla la web segueix.

### B4. Repositori infra separat dels serveis (0,75) — ✅ tancat

**On es troba**
- Compose adaptat: `.gitmodules` (8 submòduls; eren 7 en B4, `logs` va
  entrar a B1) + `context: ./services/<x>` a
  `docker-compose.yaml`; sistemàticament `docker compose up -d --build`.
- Infra sense codi de serveis: `services/*` són tots submòduls; a `infra` només
  hi ha compose, `resources/`, arnès, memòria i docs.
- **Fitxers per repositori (SPEC-015):** matriu **7/7 × 3** (`README.md` +
  `.gitignore` + `Dockerfile`). Els 4 deutors afegits als PRs de
  `videoteca-eureka` (#1), `videoteca-gateway` (#1), `videoteca-kafka` (#1) i
  `videoteca-actors` (#2), branch `feature/b4-repo-files` (conservada al
  GitHub). Neteja a bord: `target/` de kafka destrackat (19 fitxers de build
  legacy `com/videoteca/kafka`) + 3 `.DS_Store` (eureka/gateway/kafka).
- **Decisió de separació (FR-3):** **submòduls amb SHA pin** — clonat
  reproducible (`submodule update --init --recursive`), contextos de compose
  que segueixen sendo locals, sense registre d'imatges. Descartades:
  *carpetes germanes* (sense pin, cerimònia de clonat manual) i *imatges
  publicades* (infra de registre, feedback més lent). Font:
  `.memory/architecture.md` + memory `decision` + SPEC-015.

**Com es comprova**
- Matriu: `[ -f services/<x>/README.md ] && [ -f services/<x>/.gitignore ] &&
  [ -f services/<x>/Dockerfile ]` × 7 → 7/7.
- **Builds aïllats (AC-2):** cada repo muntat **sol** a
  `maven:3.9-eclipse-temurin-25` → `mvn -q verify` exit 0. `actors`: **36/36
  proves** (4 classes `cat.politecnicllevant`, H2; `target/` esborrat abans —
  hi havia classes legacy `com.videoteca.actors` que inflaven el recompte).
  `kafka` **1 test**, `notifications` **83/83** (6 classes). `movies`:
  esquelet `src/test` buit (zero fitxers) → vacat, com `eureka`/`gateway`
  (documentat; el `git submodule status` no distingeix directors buits).
- `docker build services/actors` → exit 0 (AC-3); actors **fora del compose**
  per decisió — ja al `README.md` d'infra, com exigeix l'enunciat.
- `git submodule status`: 7/7 registrats, prefix net (AC-6) + gitlinks ==
  `origin/master` (AC-5; bump al commit d'infra `6118df7`).
- Evidència de darrers test: `.env.example` reescrit a **només noms** (5
  variables que el compose interpola; 12 de les 17 mai se les llegia).

---

## Desplegament (ordinador del professor)

`README.md` d'`infra`: requisits, clonatge amb submòduls, `.env.example`,
ports, comprovacions (alta, correu, logs, funnel) i esborratges. **Init de
MariaDB verificat des de zero** (volum de part: 5 taules / 1000 pel·lícules /
16 gèneres) gràcies al muntatge `resources/mariadb` →
`/docker-entrypoint-initdb.d` al compose.

## Abans de lliurar (checklist de l'enunciat)

- [x] Sistema arrencable des de zero (init DB verificat; `down -v --rmi all` documentat).
- [x] El sistema arrenca i l'E2E passa (evidències A4, 2026-12-28).
- [x] Cap repositori conté credencials (`.env` mai a `git log --all`; NFR-2; regla 6).
- [x] Proves passant + B2: runner B2 **15/0** al tancament; `mvn verify`
  verd al CI dels 8 repos de sèrie (AC-2); B2 tancat (SPEC-017,
  informe de 10 demos, sweep 0 troballes, AC-20 live-build).
