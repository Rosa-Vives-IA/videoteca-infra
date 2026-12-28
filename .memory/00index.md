# 00index — Índice de memoria (Videoteca)

> Índice compacto de `.memory`: léelo al empezar; abre el doc completo solo
> si necesitas detalle. **Última actualización: 2026-12-27** — regla 9 de
> `AGENTS.md`: mantener en sync ante cualquier cambio en `.memory`.

## Documentos
| doc | líneas | qué contiene | secciones (##) |
|-----|-------:|--------------|----------------|
| `architecture` | 65 | stack, topología, reglas de red/Eureka, capa Spring Boot | Ver visión general · topología · servicios · Reglas · Regla de capas |
| `current-state` | 317+ | estado del stack tras cada tarea (con evidencia) | Cambio 2026-12-26 (stack en marcha tras reconstruir compose) · Cambio 2026-12-18 (3) (repo `infra` reconstruït, 99 fitxers) · Cambio 2026-12-18 (2) (repo `infra`, reconstruït) · Cambio 2026-12-18 (kafka-ui, 11 servidors) · Cambio 2026-12-15 (fix NPE + destinatario + alta película) · Cambio 2026-12-14 (notifications) · Cambio 2026-12-11 (plugin) · Stack completo · Pendientes |
| `databases` | 28 | decisiones de BD, acceso, esquema | MariaDB · Credenciales (dev) · Esquema · Uso microservicios |
| `decisions` | 80 | decisiones técnicas (bullets, sin secciones) | — |
| `learnings` | ~110 | errores corregidos, documentados e indexados | + fix 2 plugins OpenCode (2026-12-27) + MCP movido a .opencode/mpc/ (2026-12-27) |
| `videoteca/*` | — | recuerdos v1 del MCP `shared-memory` (1 archivo por `memory_write`) | por categoría |

## Hechos clave (TL;DR)
- **Alta de película (2026-12-15):** `/nova-pelicula` → `POST /api/movies`
  (frontend → gateway → movies-service) → INSERT + **PUB** kafka-service →
  topic `videoteca-events` → **SUB** notifications → email a
  `rosavivesm@gmail.com` (Mailpit dev). Informe:
  `docs/informes/2026-12-14-alta-pelicula-kafka-email.md`.
- **Contrato** `GET /api/movies`: `{id, titulo, anio_estreno,
  duracion_minutos, genero_id, genero_nombre}`; catálogo 1002 filas.
- **Kafka UI (2026-12-18):** `kafka-ui` al compose (`provectuslabs/kafka-ui:
  v0.7.2`), `127.0.0.1:8085:8080`, clúster `videoteca` via `kafka:19092`;
  healthcheck `wget /actuator/health` (Alpine, **sense bash** → `/dev/tcp`
  feia exit 127). Informe: `docs/informes/2026-12-18-kafka-ui.md`.
- **Repo `infra` (2026-12-18):** `desenvolupament_juan/infra/` →
  `github.com/rvives948/infra` (private, `99ae699`): estat actual del
  projecte menys `services/` (7 repos propis) i generades; **99 fitxers**
  (incloent `METODOLOGIA.md`). El compose referencia `./microservices/*` i
  `./services/frontend` (a restaurar/externalizar). Record:
  `decision/38aacd36…` (**v4**).
- **11 contenedores**, puertos solo 127.0.0.1: 3001 frontend · 8090 gateway ·
  3306 mariadb · 9092 kafka (host) · 8761 eureka · 8080 phpmyadmin · 8083
  movies-service · 8082 kafka-service · 8084 notifications · 1025/8025 mail ·
  8085 kafka-ui.
- **Regla de capas:** REST → servicio → repositorio (los 3 la cumplen;
  `architecture/1e866d1d…` v3); `ddl-auto=none`, movies-service escribe.
- **Reglas de red:** dentro de Compose, nombres de servicio (nunca 127.0.0.1);
  Eureka `defaultZone` camelCase; healthchecks Java con `bash /dev/tcp`.
- **Trampas conocidas** (ver `learnings`): 502 frontend = sin instancia en
  Eureka; imagen stale → `docker compose up -d --build <svc>`; Hibernate
  `YEAR(4)` → `java.time.Year`; placeholder Spring `:-` devora el guionet;
  `server/api/` en subdirectorio → `../../utils`; gateway LB stale tras
  recrear servicio (500/SERVFAIL).
- **Fix NPE nulls (2026-12-15):** payloads amb `null`s reventaven `Map.copyOf` al SUB → email perdut (`learnings`, `failure/3b6cc121…`).
- **Credenciales:** solo dev local; nunca en `.memory` (regla 6).

## Recuerdos v1 (shared-memory, project `videoteca`)
- `architecture/1e866d1d…` — «Regla de capas Spring Boot» (**v3**, 2026-12-15):
  movies-service pasa a cumplirla (controller → service → repository).
- `decision/ab5b9715…` — «Alta de película: … → email» (v2, 2026-12-15):
  PUB vía kafka-service, contracte `InboundCreateRequest`, Mailpit.
- `failure/37c8b6aa…` — «Email a `-habol…`: placeholder `:-`» (v2, 2026-12-15).
- `failure/3b6cc121…` — «Payload amb nulls → NPE `Map.copyOf`» (v1, 2026-12-15).
- `task_state/c55ab7f8…` — «Alta de pel·lícula … TANCADA» (**v4**, 2026-12-15).
- `decision/d67f89e1…` — «Plugin OpenCode V2 de memoria compartida» (v1, 2026-12-14).
- `decision/f00fd800…` — «Contenidor kafka-ui al compose» (v1, 2026-12-18).
- `failure/bf44f188…` — «Kafka UI (Alpine) sense bash: exit 127» (v1, 2026-12-18).
- `decision/38aacd36…` — «Repositori `infra`: …menys `services/`» (**v4**, 2026-12-18).

## Mantenimiento de este índice
- **Regla 9 de `AGENTS.md`:** ante cualquier cambio en `.memory` (MCP
  `shared-memory` o edición directa), refresca las líneas y hechos afectados
  de este índice; tras una lectura, corrígelo si está desactualizado.
- MCP activo: **`shared-memory`** (plugin `opencode-md-memory-v1`, project
  `videoteca`): cada `memory_write` crea `.memory/videoteca/<categoría>/<uuid>.md`;
  no toca los documentos de tema (regla 10). Comptar amb el fet que el
  `MEMORY_ROOT` de l'`opencode.json` apunta a
  `…/videoteca (2)/videoteca/.memory` (arbre espel·lí creat el 2026-12-18):
  **mantenir sincronitzat** l'arbre del workspace i el de `(2)` (records +
  docs de tema) per evitar divergències.
- Formato objetivo: **< 60 líneas** (resume, no copies docs); si un doc canvia, actualitza la taula i la data.