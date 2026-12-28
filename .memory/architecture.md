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
   └─ /api/messages/**  → lb://kafka-service   (PUB: publica en `videoteca-events`)
   ▼
movies-service (Spring Boot 4 MVC, :8083, host 127.0.0.1:8083 solo depuración)
   │  POST /api/movies: INSERT + MovieEventPublisher → kafka-service /api/messages
kafka-service  (Spring Boot 4, :8081, host 127.0.0.1:8082)  [PUB de Kafka]
notifications  (Spring Boot 4, :8081, host 127.0.0.1:8084)  [SUB: consume + email]
   ▼
mariadb (127.0.0.1:3306, BD `videoteca`)
kafka  (apache/kafka KRaft, listener INTERNAL :19092 para la red de Compose)
eureka (Spring Cloud Netflix Eureka Server, :8761, host 127.0.0.1:8761)
mail   (Mailpit, SMTP 127.0.0.1:1025, UI/API 127.0.0.1:8025)  SMTP de desarrollo
phpmyadmin (127.0.0.1:8080 → 80)
```

## Servicios y ubicación del código

**Separación de repositorios (B4, SPEC-015):** cada microservicio de Java
vive en **su propio repositorio de GitHub**; `infra` los referencia como
**submódulos** (`.gitmodules`, els 7 a `Rosa-Vives-IA/videoteca-*`) i el
compose compila `./services/*`. Els antics directoris `microservices/*` i el
`notifications/` de l'arrel **ja no existeixen**.

*Decisió de separació (2026-12-28, SPEC-015 FR-3):* **submòduls amb SHA
pin** — clonat reproducible (`git submodule update --init --recursive`),
Els contextes de compose segueixen sent locals, sense registre d'imatges.
Descartades: *carpetes germanes* (clonat sense pin, cerimònia manual) i
*imatges publicades* (infra de registre, feedback més lent). Cada repo té
`README.md` + `.gitignore` + `Dockerfile` (matriu 7/7 × 3, AC-1). Matís:
`eureka`/`gateway`/`kafka` **no tenen wrapper Maven** (`mvn` del sistema o
`docker run maven:3.9-eclipse-temurin-25`); `actors` (fora del compose, 36
proves amb H2) és l'únic servei sense client Eureka; el `-DskipTests` dels
Dockerfiles es traurà amb el candidat B2 #2.

| Servicio        | Código (submódulo)       | Imagen                               |
|-----------------|-----------------------------------------------------------|
| frontend        | `services/frontend`      | Nuxt 3 (node:22-alpine)              |
| gateway         | `services/gateway`       | Spring Boot 4 / Java 25              |
| movies-service  | `services/movies`        | Spring Boot 4 / Java 25              |
| kafka-service   | `services/kafka`         | Spring Boot 4 / Java 25              |
| notifications   | `services/notifications` | Spring Boot 4 / Java 25              |
| eureka          | `services/eureka`        | Spring Boot 4 / Java 25              |
| actors          | `services/actors`        | (código sin desplegar — no al compose, B4) |
| mariadb         | (imagen `mariadb:11.8`)  | `resources/mariadb/` → init automático |
| kafka           | (imagen `apache/kafka:4.4.0`) | broker KRaft, listener INTERNAL :19092 |
| mail            | (imagen `axllent/mailpit:v1.35.1`) | SMTP 127.0.0.1:1025, UI/API 127.0.0.1:8025 |
| phpmyadmin      | (imagen `phpmyadmin/phpmyadmin:5.2`) | —                                |

## Reglas
- El **frontend nunca habla directo** con los microservicios de datos: siempre
  a través del gateway. La URL del gateway es solo de servidor
  (`NUXT_GATEWAY_URL`, por defecto `http://gateway:8080` en Docker).
- Los backends Java son **clientes de Eureka**; el gateway enruta con
  `lb://<nombre-de-aplicación-spring>` (el nombre de Spring debe coincidir
  con el id de ruta).
- Los healthchecks de los contenedores Java usan `bash /dev/tcp` (la imagen
  `eclipse-temurin:25-jre` no trae curl/wget).
- Todos los puertos se exponen **solo a 127.0.0.1** del host.

## Regla de capas Spring Boot

- Los controladores REST llaman a servicios, no directamente a repositorios.
  Evidencia: convención de arquitectura acordada por el equipo.
- Estado (2026-12-15): kafka-service y notifications la cumplen;
  **movies-service también la cumple desde la alta de películas**
  (`MoviesController` → `MoviesService` → `PeliculaRepository`/`GeneroRepository`;
  abans el controller injectava el repositori).
- Fuente: `source_agent=architect` (registrado 2026-12-04).
