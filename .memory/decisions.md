# Decisiones técnicas — Videoteca

- **B3 — Funnel propi (2027-01-02, SPEC-018, aprovació humana chat)**:
  (1) **microservei nou `funnel`** (9è submòdul `services/funnel`,
  repo `videoteca-funnel`) — no s'estén `movies` (domini catàleg) ni
  `logs` (infra → ES); (2) **MariaDB `videoteca` existent** — taula
  `funnel_interaccio` (init `resources/mariadb/02-funnel.sql`,
  `ddl-auto: none`), sense BD nova; (3) **port intern** (8081, sense
  port a l'host); (4) **7è appender Logback** (còpia del byte-lock de
  gateway `8b7a371`); (5) **`ALTA_ERROR` germà d'`ALTA_OK`** (no és
  un pas seqüencial; % de `FORM_SEND`, DT-4). Condicions: uid
  `crypto.randomUUID()` a `localStorage` amb degradació (FR-1.2);
  aïllament de fallida —el tracking mai trenca un alta reeixida
  (NFR-1); percentatges al servidor (1 decimal HALF_UP, `null` si
  denominador 0, DT-7); privacitat/GDPR (UUID = identificador en
  línia = dades personals, NFR-2); navegador → same-origin
  `/api/funnel*` → gateway → `FUNNEL`, mai directe (FR-3). El
  navegador no crida mai el gateway. Verificació: DT-1..DT-7 de
  SPEC-018; aprovació de l'especificació: `## Aprovació` (pendent).

- **Alta de película: pantalla → movies-service → PUB (kafka-service) →
  SUB (notifications) → email** (2026-12-15). movies-service **no** s'auto-configura
  un producer Kafka sinó que crida al ja existent endpoint de publicació de
  **kafka-service** (`POST /api/messages`, el PUB del stack), que publica al
  topic `videoteca-events` l'event `MOVIE_ADDED`. URL del PUB:
  `kafka.service.url` / `KAFKA_SERVICE_URL` (per defecte
  `http://kafka-service:8081`, nom de servei de Compose). Contracte de
  l'event = exactament `InboundCreateRequest` de notifications
  (`sender`, `type`, `subject`, `body`, `referenceId`, `payload`-objecte)
  perquè el listener el parse amb `ObjectMapper` sense camp desconegut.
  La publicació és *best-effort* (la pel·lícula ja queda desada; si el PUB
  caés, log). Al SUB, `KafkaConsumerListener` afegeix — per `MOVIE_ADDED` —
  un email vía `OutboundNotificationService` al destinatari
  `notifications.mail.recipient` / `NOTIFICATIONS_MAIL_RECIPIENT`
  (per defecte `rosavivesm@gmail.com` — canvi del 2026-12-15; l'original
  era `habol31877@celebgp.com`). Informe:
  `docs/informes/2026-12-14-alta-pelicula-kafka-email.md`.
- **SMTP de desenvolupament = Mailpit** (2026-12-15): el stack n'estava
  sense servidor SMTP (motiu pel qual `management.health.mail.enabled=false`);
  es afegeix el contenedor `mail` (`axllent/mailpit:v1.35.1`; SMTP
  `127.0.0.1:1025`, UI/API `127.0.0.1:8025`) i notifications s'hi apunta amb
  `SPRING_MAIL_HOST=mail` + `SPRING_MAIL_PORT=1025`. Verificació de l'email:
  `GET :8025/api/v1/messages`. En producció se substitueix per un SMTP real.
- **El frontend (Nuxt 3) solo conoce la URL relativa `/api/movies`.** El
  endpoint de servidor del frontend (`server/api/movies.get.ts`) es el único
  que conoce la URL del gateway (`NUXT_GATEWAY_URL`). La URL real nunca se
  expone al navegador.
- **Gateway como único punto de entrada a datos:** rutas
  `/api/movies/**` → `lb://movies-service` y `/api/messages/**` →
  `lb://kafka-service` (Spring Cloud Gateway 5.x: propiedades bajo
  `spring.cloud.gateway.server.webflux.routes`).
- **`movies-service` está en `docker-compose.yaml`** (añadido el 2026-12-01):
  sin él el gateway no encuentra instancia en Eureka y el frontend devuelve
  502 (ver informe `docs/informes/2026-12-01-fix-502-frontend.md`).
  Depende de `mariadb` y `eureka` (ambos con `service_healthy`).
- **Contrato JSON de películas** (lo que devuelve el gateway en
  `GET /api/movies`, lo que espera `services/frontend/types/index.ts`):
  `{ id, titulo, anio_estreno, duracion_minutos, genero_id, genero_nombre }`.
  Implementado con el record `MovieDto` en movies-service (los nombres de los
  componentes del record coinciden con las columnas para que Jackson
  serialice igual). `genero_nombre` (añadido el 2026-12-04) se resuelve en el
  repositorio con un join JPQL `Pelicula × Genero` (`listarConGenero()`,
  expresión de constructor sobre el record): el frontend muestra el nombre,
  no el índice del género.
- **Credenciales**: defaults de desarrollo en compose/properties,
  sobrescritibles con variables de entorno (p. ej.
  `SPRING_DATASOURCE_USERNAME` hereda `MARIADB_USER` vía compose).
  **No guardar credenciales en .memory.**
- **Healthchecks Java** con `bash -c 'exec 3<>/dev/tcp/127.0.0.1/<puerto>'`
  (la imagen `eclipse-temurin:25-jre` no incluye curl/wget).
- **Kafka**: el broker expone listener `INTERNAL` (puerto 19092) para la red
  de Compose y `EXTERNAL` (9092, solo 127.0.0.1) para el host; `kafka-service`
  usa `kafka:19092`.
- Los Dockerfiles de los servicios Java siguen el patrón multi-etapa
  `maven:3.9-eclipse-temurin-25` (build) → `eclipse-temurin:25-jre` (runtime,
  usuario `app` sin privilegios), igual en todos los microservicios.
- **Plugin `memoria-compartida` (2026-12-11): API V2 para recuperación y
  aprendizaje de memoria.** Recuperación con el hook
  `ctx.session.hook("context")` (corre antes de cada llamada de modelo;
  re-inyecta el bloque en cada llamada de la misma tarea porque el hook no
  persiste en el historial). Aprendizaje con el **evento durable**
  `session.execution.succeeded` vía `ctx.event.subscribe` — V2 no tiene un
  hook `execution.succeeded`; el análisis usa
  `ctx.experimental.generate.text` con el modelo por defecto
  (`ctx.model.default()`).
- **Config del MCP en un plugin: leer `opencode.json` de disco, no
  `ctx.mcp.transform` (2026-12-11).** Verificado contra el binario en curso:
  el callback del `transform` se ejecuta de forma perezosa, cuando el
  registro MCP se consume, **después** de que `setup()` haya resuelto — no
  sirve para obtener la configuración en el arranque. El plugin busca
  `opencode.json` (o `.jsonc`/`.json5`) en la ubicación y en los
  directores padre, extrae `mcp.servers["shared-memory"]` y arranca el
  mismo servidor (mismo `command`/`cwd`/`MEMORY_ROOT`).
- **Categorías del plugin `memoria-compartida`:** `arquitectura→architecture`,
  `decisiones→decision`, `errores→failure`, `convenciones→convention`,
  `estado_tareas→task_state` (MCP `shared-memory`). Cada recuerdo incluye una
  sección `## Validación` con la evidencia (fecha/hora, id y version los da
  el propio MCP en sus metadatos).
