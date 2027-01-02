# Arquitectura — Videoteca

## Visión general
Stack de microservicios local gestionado con `docker-compose.yaml` (raíz del proyecto).
Todo el tráfico HTTP entra por el **frontend** y las llamadas a datos se hacen
**siempre a través del API gateway** (nunca directo al backend).

```
Navegador
   │  http://127.0.0.1:3001  (catálogo + pantalla /nova-pelicula)
   ▼
frontend (Nuxt 3, :3001)
   │  /api/movies y /api/movies/generos → $fetch {NUXT_GATEWAY_URL}/…
   ▼
gateway (Spring Cloud Gateway / WebFlux, contenedor :8080, host 127.0.0.1:8090)
   │  rutas lb://<servicio> (resolución vía Eureka)
   ├─ /api/movies/**    → lb://movies-service  (lectura + INSERT `pelicula`, `genero`)
   ├─ /api/messages/**  → lb://kafka-service   (PUB: publica en `videoteca-events`)
   └─ /api/logs/**      → lb://LOGS            (consulta logs: service/level → ES)
   ▼
movies-service (Spring Boot 4 MVC, :8083, host 127.0.0.1:8083 solo depuración)
   │  POST /api/movies: INSERT + MovieEventPublisher → kafka-service /api/messages
kafka-service  (Spring Boot 4, :8081, host 127.0.0.1:8082)  [PUB de Kafka]
notifications  (Spring Boot 4, :8081, host 127.0.0.1:8084)  [SUB: consume + email]
logs           (Spring Boot 4, :8085 INTERNO, sin puerto al host)  [SUB `videoteca-logs` → ES]
   ▼
mariadb (127.0.0.1:3306, BD `videoteca`)
kafka  (apache/kafka KRaft, listener INTERNAL :19092 para la red de Compose)
eureka (Spring Cloud Netflix Eureka Server, :8761, host 127.0.0.1:8761)
elasticsearch (docker.elastic.co/elasticsearch/elasticsearch:9.4.8, host 127.0.0.1:9200)
mail   (Mailpit, SMTP 127.0.0.1:1025, UI/API 127.0.0.1:8025)  SMTP de desarrollo
phpmyadmin (127.0.0.1:8080 → 80)
kafka-ui (provectuslabs/kafka-ui, host 127.0.0.1:8085 → 8080)
```

**B1 — logs centralitzats (SPEC-016):** els 6 microserveis Java (`eureka`,
`gateway`, `kafka-service`, `notifications`, `movies`, `actors`) publiquen els
seus logs al topic `videoteca-logs` via el `KafkaLogbackAppender` custom
(AsyncAppender 256/neverBlock/5 s; best-effort `acks=0`/`retries=0`/
`max.block.ms=100`); el consumer `logs` (grup `videoteca-logs-group`,
`MANUAL_IMMEDIATE`, `earliest`) els desa a Elasticsearch (índex `logs`) i el
gateway exposa `/api/logs/**`. El topic el crea el sidecar `kafka-topics-init`
(`--if-not-exists`, AC-15). Anti-loop: `logs` **no** té appender (DT-4/AC-8).

## Servicios y ubicación del código

**Separación de repositorios (B4, SPEC-015):** cada microservicio de Java
vive en **su propio repositorio de GitHub**; `infra` los referencia como
**submódulos** (`.gitmodules`, els 8 a `Rosa-Vives-IA/videoteca-*`) i el
compose compila `./services/*`. Els antics directoris `microservices/*` i el
`notifications/` de l'arrel **ja no existeixen**.

*Decisió de separació (2026-12-28, SPEC-015 FR-3):* **submòduls amb SHA
pin** — clonat reproducible (`git submodule update --init --recursive`),
Els contextes de compose segueixen sent locals, sense registre d'imatges.
Descartades: *carpetes germanes* (clonat sense pin, cerimònia manual) i
*imatges publicades* (infra de registre, feedback més lent). Cada repo té
`README.md` + `.gitignore` + `Dockerfile` (matriu 7/7 × 3, AC-1). Matís:
`eureka`/`gateway`/`kafka` **no tenen wrapper Maven** (`mvn` del sistema o
`docker run maven:3.9-eclipse-temurin-25`); `actors` (36 proves amb H2) és
l'únic servei sense client Eureka; el `-DskipTests` dels Dockerfiles es
traurà amb el candidat B2 #2. **Des de B1 (SPEC-016)**: `actors` forma part
del compose (FR-4b, Opció A: sisé productor de logs, sense port a l'host ni
healthcheck propi) i el repositori `videoteca-logs` s'afegeix com a vuitè
submòdul.

| Servicio        | Código (submódulo)       | Imagen                               |
|-----------------|-----------------------------------------------------------|
| frontend        | `services/frontend`      | Nuxt 3 (node:22-alpine)              |
| gateway         | `services/gateway`       | Spring Boot 4 / Java 25              |
| movies-service  | `services/movies`        | Spring Boot 4 / Java 25              |
| kafka-service   | `services/kafka`         | Spring Boot 4 / Java 25              |
| notifications   | `services/notifications` | Spring Boot 4 / Java 25              |
| eureka          | `services/eureka`        | Spring Boot 4 / Java 25              |
| actors          | `services/actors`        | Spring Boot 4 / Java 25 (6º productor B1; FR-4b, sin port ni healthcheck) |
| logs            | `services/logs`          | Spring Boot 4 / Java 25 (SUB `videoteca-logs` → Elasticsearch; :8085 interno) |
| mariadb         | (imagen `mariadb:11.8`)  | `resources/mariadb/` → init automático |
| kafka           | (imagen `apache/kafka:4.4.0`) | broker KRaft, listener INTERNAL :19092 |
| kafka-topics-init | (imagen `apache/kafka:4.4.0`) | sidecar: crea `videoteca-logs` (`--if-not-exists`, AC-15); exita 0 |
| elasticsearch   | (imagen `docker.elastic.co/elasticsearch/elasticsearch:9.4.8`) | datos de logs; pin DT-3 9.x (client elasticsearch-java 9.4.8) |
| kafka-ui        | (imagen `provectuslabs/kafka-ui`) | host 127.0.0.1:8085 → 8080 |
| mail            | (imagen `axllent/mailpit:v1.35.1`) | SMTP 127.0.0.1:1025, UI/API 127.0.0.1:8025 |
| phpmyadmin      | (imagen `phpmyadmin/phpmyadmin:5.2`) | —                                |

### Topologia de desplegament (block `compose-topology`)

Dades de desplegament **machine-readable** que `scripts/check-memory-sync.sh`
compara amb el compose (FR-9.1/9.2): **15 files** (un per servei), fila
canònica `| servei | imatge:tag o build (services/<x>) | ports host |`, peu
de port `IP:portHost:portCont` (llista per `,` o `(cap)` + nota). Block
**mantingut a mà** — l'script el **llegix**, mai l'escrivia (NFR-5,
anti-circularitat; el runner prova el hash abans/des). Abast: topologia de
desplegament (serveis, imatges/builds, ports), **no** la consistència
arquitectònica completa (topics Kafka, BD, Eureka, rutes del gateway).

<!-- compose-topology:start -->
| servei | imatge/build | ports host |
|---|---|---|
| actors | build (services/actors) | (cap) |
| elasticsearch | docker.elastic.co/elasticsearch/elasticsearch:9.4.8 | 127.0.0.1:9200:9200 |
| eureka | build (services/eureka) | 127.0.0.1:8761:8761 |
| frontend | build (services/frontend) | 127.0.0.1:3001:3001 |
| gateway | build (services/gateway) | 127.0.0.1:8090:8080 |
| kafka | apache/kafka:4.4.0 | 127.0.0.1:9092:9092 |
| kafka-service | build (services/kafka) | 127.0.0.1:8082:8081 |
| kafka-topics-init | apache/kafka:4.4.0 | (cap) |
| kafka-ui | provectuslabs/kafka-ui:v0.7.2 | 127.0.0.1:8085:8080 |
| logs | build (services/logs) | (cap) — 8085 intern |
| mail | axllent/mailpit:v1.35.1 | 127.0.0.1:1025:1025,127.0.0.1:8025:8025 |
| mariadb | mariadb:11.8 | 127.0.0.1:3306:3306 |
| movies-service | build (services/movies) | 127.0.0.1:8083:8083 |
| notifications | build (services/notifications) | 127.0.0.1:8084:8081 |
| phpmyadmin | phpmyadmin/phpmyadmin:5.2 | 127.0.0.1:8080:80 |
<!-- compose-topology:end -->

## Reglas
- El **frontend nunca habla directo** con los microservicios de datos: siempre
  a través del gateway. La URL del gateway es solo de servidor
  (`NUXT_GATEWAY_URL`, por defecto `http://gateway:8080` en Docker).
- Los backends Java son **clientes de Eureka**; el gateway enruta con
  `lb://<nombre-de-aplicación-spring>` (el nombre de Spring debe coincidir
  con el id de ruta).
- Los healthchecks de los contenedores Java usan `bash /dev/tcp` (la imagen
  `eclipse-temurin:25-jre` no trae curl/wget). Excepciones B1: `logs` (el
  Dockerfile afege curl → `curl -f …/actuator/health/readiness`) i
  `elasticsearch` (la imatge ES ja el porta).
- Todos los puertos se exponen **solo a 127.0.0.1** del host.
- **Logs centralitzats (B1, SPEC-016):** els 6 productors Java publiquen al
  topic `videoteca-logs` (contracte JSON de 5 camps: `service`, `level`,
  `logger`, `message`, `exception`); `logs` consumeix i desa a Elasticsearch;
  el gateway exposa `GET /api/logs?service=X&level=Y` (`lb://LOGS`). El
  productor que no troba el broker al `start()` cuina WARN (no ERROR: Boot 4
  el promo a fatal) i `append()` esdevé no-op fins al reinici (NFR-6).

## Regla de capas Spring Boot

- Los controladores REST llaman a servicios, no directamente a repositorios.
  Evidencia: convención de arquitectura acordada por el equipo.
- Estado (2026-12-15): kafka-service y notifications la cumplen;
  **movies-service también la cumple desde la alta de películas**
  (`MoviesController` → `MoviesService` → `PeliculaRepository`/`GeneroRepository`;
  abans el controller injectava el repositori).
- Fuente: `source_agent=architect` (registrado 2026-12-04).
