# 00index — Índice de memoria (Videoteca)

> Índice compacto de `.memory`: léelo al empezar; abre el doc completo solo
> si necesitas detalle. **Última actualización: 2027-01-02** — regla 9 de
> `AGENTS.md`: mantener en sync ante cualquier cambio en `.memory`.

## Documentos
| doc | líneas | qué contiene | secciones (##) |
|-----|-------:|--------------|----------------|
| `architecture` | 143 | stack, topología, reglas de red/Eureka, capa Spring Boot | Ver visión general · topología (**B1: logs + ES + actors al diagrama**) · servicios (8 submòduls; taula amb logs/kafka-topics-init/ES/kafka-ui) · **block `compose-topology` (FR-9.1: 15 files, a mà, l'script mai l'escrivia)** · Reglas (+B1 logs centralitzats, healthchecks curl) · Regla de capas |
| `current-state` | 688 | estado del stack tras cada tarea (con evidencia) | **Cambio 2027-01-02 (2) B2 PR 12 tancat (infra #18 merge `a7f5921`: memory-sync FR-9, gate QA PWN + DA AWN, tractament `6e79c3f`)** · (1) PR 11 tancat (`cf7c677`) · (2027-01-01 (8)) B1 tancat + SPEC-017 aprovada Rosa · (7)–(1) B1/F5a · 2026-12-29 SPEC-016 · 2026-12-28 B4 + Bloc A + E2E |
| `databases` | 32 | decisions de BD, accés, esquema | MariaDB · Credencials (dev) · Esquema (**init automàtic** via compose) · Uso microservicios |
| `decisions` | 80 | decisiones técnica (bullets, sin secciones) | — |
| `learnings` | 440 | errores corregidos, documentados e indexados | **NBSP als patterns d'edit (verify bytes, not display)** (2027-01-01, PR 0) · query-capture `ArgumentCaptor` (javap) · write-truncation trap (verbatim a bytes, MD5/diff) · commons 4.x `getPage()` removal (2027-01-01, F5a) · F5 StatusManager · driver ClientDriver actors (N2) · matriu kafka-clients TANCADA · D1 in-suite · live-boot D1 per espècie · drift sync (L167) · 5t camp `exception` (2026-12-30) · §3.5 gate per PR (logs#1) · DT-3 ES 9.4.8 vs 8.17.4 · mapping-test sense ES · trampes appender · XML `--` al comment (G1) · D1 Boot 4 ERROR→fatal/addWarn · artifacts stale target/ + SIGPIPE + `.env.example` (2026-12-28) · convention branches PR · init mount MariaDB · Map.copyOf · application.yml indentat |
| `security` | 53 | **nou (2026-12-28):** credencials, dades personals, límits de l'agent | Credencials dev-only · Dades personals · Què no pot fer un agent sense permís |
| `videoteca/*` | — | recuerdos v1 del MCP `shared-memory` (1 archivo por `memory_write`) | per categoría |

## Hechos clave (TL;DR)
- **B2 en curs — PR 12 tancat (2027-01-02):** infra #18 merge `a7f5921`
  (RED `0ccda3a` → GREEN `d7c9d02` → carry `b598074` → tractament
  `6e79c3f`). `check-memory-sync.sh`: block `compose-topology` 15 files
  a mà (NFR-5: hash identic abans/des) · AC-14/15 (drift sed generat en
  calent, mai fixture 300 l.) · runner **14/0** · gate: QA PWN (F1
  spec-gap fixture) + DA AWN (**17 mutacions, 15/17**; N1 MEDIUM
  REFACTOR intracommit) · tractament: ports per conjunt + `(cap)`
  tancat + assert exit-2. `memory-sync` verd des del PR 12. Pendents
  només **PR 13** closure: gitlink ×8, informe 10 demos, memory sync
  (cua 23 ítems), guards required/verds, lot de tractaments PR 10–12.
- **B1 tancat + SPEC-017 v1.2.0 aprovada (2027-01-01):** F5a =
  `LogQueryServiceTest` 19/19 (`ArgumentCaptor` sobre
  `ElasticsearchOperations.search`; pins javap: commons 4.1.2 sense
  `getPage()`, `getTrackTotalHits(): Boolean`); logs#4 merge `c0b7118`
  (merge trivial: diff d'arbre buit + suite al punt de merge + smoke
  compose). **infra PR #9 merge `adbc4f9`** (gate §3.5: QA PASS + DA
  APPROVED_WITH_NOTES, 5 notes LOW; amend de memòria `544aaa5`→`8b19920`
  per D1–D5; remote head preservat) — **B1 deute 0**. **SPEC-017
  v1.2.0** (B2: 5 norms #2/#4/#6/#7/#9 + 4 scripts + 4 workflows, 723
  l., matriu de traçabilitat) amb re-gate round-3 **tancat** (F14–F18 +
  D1–D3 aplicats) i **aprovada per Rosa** (chat OpenCode,
  2027-01-01) → **PR 0** `feature/b2-spec` → sèrie 1–13.
- **SPEC-016 (B1) v1.2.2 aprovada i en implementació (2026-12-30):**
  logs centralitzats — 6 productors → topic `videoteca-logs`
  (`KafkaLogbackAppender` custom) → servei `logs` (consumeix →
  Elasticsearch **9.4.8** al PR 9; el pin 8.17.4 de la spec mata el
  context amb el client 9.4.8) → gateway `/api/logs`. Pla de 9 PRs:
  **1=spec** merged `102b010` (infra#6) · **2=logs** merged `513ff05`
  (sense gate → **gate retroactiu** QA PASS_WITH_NOTES + DA REJECTED
  D1–D10) · **fix** logs#2 merged `1b017aa` (QA PASS + DA
  APPROVED_WITH_NOTES: D2 keyword, D5 tombstone, D4 id, D3
  trackTotalHits) · **3=gateway** PR #2 **merge `8b7a371`** (gate:
  QA FAIL G1→PASS + DA PASS_WITH_NOTES; fold-in **D1/F3/F4**
  `0950b2e`→`817ffe9`→`6186ff0`, 14/14; re-gate addendum QA PASS +
  DA PASS; live-boot D1) · **spec v1.2.3** al PR infra (+gitlink+
  `.opencode/agents`) · **4=movies** merged `559b5e4` · **5=kafka**
  merged `64265bb` (D1 in-suite) · **6=notifications** merged
  `20ae297` (rebase de procedència, portència del N4) · **7=eureka**
  PR #2 **al gate** (`ee930c8`, recepta neta) · 8 actors · 9
  integració (ES 9.4.8 + DT-3 + README:15 + runtime + R1 + F5/N4).
  Memory `task_state/813a164d…` **v6**.
- **Gate §3.5 per PR (2026-12-30):** QA + DA amb verdicts al PR
  **abans del merge** (METODOLOGIA §3.5/§3.6); el logs#1 es va
  mergejar sense → gate retroactiu + fix PR. Check:
  `git log --first-parent --no-merges` → només el root per repo.
  **G1:** XML no admet `--` dins d'un comment → `SAXParseException`
  → l'app ni arrenca; tot XML de config mereix test de parse
  (gateway: `LogbackConfigurationTest`, pins FR-1).
- **B4 tancat (2026-12-28, SPEC-015):** matriu 7/7 × 3 d'arxius per repo;
  4 PRs de servei (`feature/b4-repo-files`, branches conservades) + bump
  gitlinks `6118df7`; **infra#4 merge `ea61368`**; decisió: **submòduls amb
  SHA pin** (descartades carpetes germanes / imatges publicades); actors
  36/36, notifications 83/83, kafka 1; `eureka`/`gateway`/`movies` sense
  proves (vacat, documentat); `.env.example` = només 5 noms (les que el
  compose interpola); bateria AC-2..AC-7 verificada (5× verify exit 0,
  smoke 201 + Mailpit 6→7).
- **Branches de PR (2026-12-28):** des del merge només s'esborra la branch
  **local**; la head del **remote es conserva** (el professor mira els canvis
  per les branches). Si s'esborra: `<merge>^2` → push del SHA literal.
- **Bloc A tancat (2026-12-28, `docs/bloc-a-closure`):** taula
  `architecture.md` post-separació, `security.md` (creencials/dades
  personals/límits de l'agent), `CURRENT_STATE.md` de l'arrel absorwit i
  esborrat, **init mount MariaDB al compose** (verificat amb volum de part:
  5/1000/16), `docs/lliurement.md` (A1–B4) i `README.md` de desplegament
  (ports, E2E, esborratge, `actors` fora del compose).
- **SPEC-014 governance (2026-12-28):** branqa `bugfix/pipeline-e2e-mail`
  als 3 repos, PR #1 cadascu; QA+DA PASS ×3; merge order notifications →
  movies → infra (merge commit, TDD a l'historial); `.gitmodules` afegit
  (7 repos verificados) + bump de gitlinks (`ddc7ece`, `84baea6`).
- **Pipeline E2E TANCAT (2026-12-28):** `POST /api/movies` → PUB kafka-service
  → topic `videoteca-events` → SUB notifications → SMTP Mailpit → email a
  `rosavivesm@gmail.com`. Eureka amb 4 registres (GATEWAY, MOVIES, KAFKA,
  NOTIFICATIONS); gateway 200; ids 1050/1051 → 2×SENT, Mailpit total=2.
- **Alta de película (2026-12-15):** `/nova-pelicula` → `POST /api/movies`
  (frontend → gateway → movies-service) → INSERT + **PUB** kafka-service →
  topic `videoteca-events` → **SUB** notifications → email (Mailpit dev).
  Informe: `docs/informes/2026-12-14-alta-pelicula-kafka-email.md`.
- **SMTP = Mailpit (2026-12-28):** contenedor `mail`
  (`axllent/mailpit:v1.35.1`, 1025 SMTP / 8025 UI). `MailgunSender` usa
  `JavaMailSender`; `MAILGUN_*` esborrats del compose.
- **Contrato** `GET /api/movies`: `{id, titulo, anio_estreno,
  duracion_minutos, genero_id, genero_nombre}`; catálogo 1000+ filas.
- **Kafka UI (2026-12-18):** `127.0.0.1:8085:8080`, clúster `videoteca` via
  `kafka:19092`; healthcheck `wget /actuator/health` (Alpine, **sense bash**).
- **11 contenedores**, puertos solo 127.0.0.1: 3001 frontend · 8090 gateway ·
  3306 mariadb · 9092 kafka (host) · 8761 eureka · 8080 phpmyadmin · 8083
  movies-service · 8082 kafka-service · 8084 notifications · 1025/8025 mail ·
  8085 kafka-ui.
- **Regla de capas:** REST → servicio → repositorio; `ddl-auto=none`,
  movies-service escribe.
- **Reglas de red:** dentro de Compose, nombres de servicio (nunca 127.0.0.1);
  Eureka `defaultZone` camelCase; healthchecks Java amb `bash /dev/tcp`.
- **Trampas conocidas** (ver `learnings`): 502 frontend = sin instancia en
  Eureka; imagen stale → `docker compose up -d --build <svc>`; `Map.copyOf`
  revent amb nulls; `application.yml` amb claus `server:`/`eureka:`
  **indentades dins de `spring:`** → Eureka cau a localhost; placeholder
  Spring `:-` devora el guionet; `server/api/` en subdirectori → `../../utils`;
  gateway LB stale (500/SERVFAIL).
- **Credenciales:** solo dev local; mai a `.memory` (regla 6).

## Recuerdos v1 (shared-memory, project `videoteca`)
- `convention/ebe27ad9…` — «Stakeholder de les specs = **Rosa** (humà),
  no Juan» (**v2, 2027-01-01**).
- `task_state/813a164d…` — «B2 — PRs 0–12 merged (memory-sync tancat
   `a7f5921`) — pendents PR 13» (**v14, 2027-01-02**).
- `decision/e2018af1…` — «Estrategia de separació B4: submòduls amb SHA pin»
  (**v2, 2026-12-28**).
- `task_state/651969dd…` — «B4 tancat: matriu 7/7, 4 PRs de servei» (**v2,
  2026-12-28**).
- `convention/f95dc9ab…` — «Preservar la branch head de cada PR merged»
  (**v2, 2026-12-28**).
- `failure/0bb425ae…` — «MariaDB sense init mount: BD buida en una màquina
  neta» (**v2, 2026-12-28**).
- `task_state/23b5ab04…` — «Bloc A tancat: docs/bloc-a-closure» (**v1,
  2026-12-28**).
- `solution/7c71bd87…` — «Pipeline E2E tancat: NPE Map.copyOf + Eureka +
  SMTP Mailpit» (**v1, 2026-12-28**).
- `task_state/e0aaf3f0…` — «Pipeline E2E … TANCADA» (**v1, 2026-12-28**).
- `failure/3b6cc121…` — «Payload amb nulls → NPE `Map.copyOf`» (**v2**,
  2026-12-15 + renaixement 2026-12-28).
- `architecture/1e866d1d…` — «Regla de capas Spring Boot» (v3, 2026-12-15).
- `decision/ab5b9715…` — «Alta de película: … → email» (v2, 2026-12-15).
- `failure/37c8b6aa…` — «Email a `-habol…`: placeholder `:-`» (v2, 2026-12-15).
- `task_state/c55ab7f8…` — «Alta de pel·lícula … TANCADA» (v4, 2026-12-15).
- `decision/d67f89e1…` — «Plugin OpenCode V2 de memoria compartida» (v1).
- `decision/f00fd800…` — «Contenidor kafka-ui al compose» (v1, 2026-12-18).
- `failure/bf44f188…` — «Kafka UI (Alpine) sense bash: exit 127» (v1).
- `decision/38aacd36…` — «Repositori `infra`: …menys `services/`» (v4).

## Mantenimiento de este índice
- **Regla 9 de `AGENTS.md`:** ante qualsevol canvi a `.memory` (MCP
  `shared-memory` o edició directa), refresca les línies i fets afectats;
  format objectiu **< 60 línies**.
- MCP actiu: **`shared-memory`** (project `videoteca`): cada `memory_write`
  crea `.memory/videoteca/<categoría>/<uuid>.md`; no toca els docs de tema.