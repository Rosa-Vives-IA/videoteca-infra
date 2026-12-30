# 00index — Índice de memoria (Videoteca)

> Índice compacto de `.memory`: léelo al empezar; abre el doc completo solo
> si necesitas detalle. **Última actualización: 2026-12-30** — regla 9 de
> `AGENTS.md`: mantener en sync ante cualquier cambio en `.memory`.

## Documentos
| doc | líneas | qué contiene | secciones (##) |
|-----|-------:|--------------|----------------|
| `architecture` | 84 | stack, topología, reglas de red/Eureka, capa Spring Boot | Ver visión general · topología · servicios (**B4: submòduls + decisió**) · Reglas · Regla de capas |
| `current-state` | 218 | estado del stack tras cada tarea (con evidencia) | **Cambio 2026-12-30 (1) (SPEC-016 v1.2.2: 4a valoració P1–P5 verificada amb fonts reals)** · Cambio 2026-12-29 (B1/SPEC-016 v1.2.1) · Cambio 2026-12-28 (5) (B4 tancat) · Cambio (4) (tancament documental Bloc A) · Cambio (3) (pipeline E2E) · Cambio (1)/(2) (CORS · Mailgun) · Cambio 2026-12-27 (2) · Cambio 2026-12-18 … · **Governance SPEC-014** |
| `databases` | 32 | decisions de BD, accés, esquema | MariaDB · Credencials (dev) · Esquema (**init automàtic** via compose) · Uso microservicios |
| `decisions` | 80 | decisiones técnica (bullets, sin secciones) | — |
| `learnings` | 215 | errores corregidos, documentados e indexados | + artifacts stale target/ + SIGPIPE `submodule init` + `.env.example` només noms (2026-12-28) · convention branches PR · init mount MariaDB · Map.copyOf · application.yml indentat |
| `security` | 53 | **nou (2026-12-28):** credencials, dades personals, límits de l'agent | Credencials dev-only · Dades personals · Què no pot fer un agent sense permís |
| `videoteca/*` | — | recuerdos v1 del MCP `shared-memory` (1 archivo por `memory_write`) | per categoría |

## Hechos clave (TL;DR)
- **SPEC-016 (B1) v1.2.2 (2026-12-30):** spec de **logs centralitzats**
  — cada microservei Java (6, amb `actors` al Compose) publica al topic
  `videoteca-logs` via `KafkaLogbackAppender` custom; nou servei `logs`
  consumeix i desa a **Elasticsearch 8.17.4**; gateway `/api/logs`.
  16 AC / 7 NFR / 5 DT / **9 PRs** (1=spec, 2=logs, 3–7 productors,
  8=actors, 9=integració amb **bump de gitlinks `logs` i `actors`**).
  4a valoració humana (P1–P5, verificada amb `javap` + font GitHub):
  `MANUAL_IMMEDIATE`, `ExponentialBackOffWithMaxRetries(10)` (finestra
  **181 s**, no 217), `maxFlushTime`, `getThrowableProxy`, clamp +
  DTO `LogPageResponse`. **Pendent: aprovació humana** (PR 1
  `feature/b1-spec`, spec only). Memory `task_state/813a164d…` v2.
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
- `task_state/813a164d…` — «SPEC-016 (B1) v1.2.2: logs centralitzats,
  4 valoracions, pendent d'aprovació» (**v2, 2026-12-30**).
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