# Informe — Pantalla d'alta de pel·lícules: PUB (Kafka) → SUB (Notifications) → email

- **Data:** 2026-12-14
- **Objectiu:** nova pantalla al frontend de Movies per **afegir una pel·lícula
  nova a la base de dades**; la petició llança un **esdeveniment al PUB
  (kafka-service, publicació al topic Kafka `videoteca-events`)** i el
  **SUB (notifications)** el consumeix i **envia un email** a
  `habol31877@celebgp.com`.

## Flux implementat

```
Frontend  /nova-pelicula  (formulari: títol, gènere, any, duració, sinopsis)
   │  POST /api/movies  (mateix origen; el servidor Nuxt crida al gateway)
   ▼
gateway  /api/movies/**  → lb://movies-service
   ▼
movies-service
   ├─ POST /api/movies → MoviesService.crear(): valida, INSERT a `pelicula`
   │                     (id AUTO_INCREMENT/IDENTITY) i 201 amb la pel·lícula
   ├─ GET  /api/movies/generos → selector de gèneres (taula `genero`)
   └─ MovieEventPublisher → POST http://kafka-service:8081/api/messages  ◀ PUB
              {"payload": "{\"sender\":\"movies-service\",\"type\":\"MOVIE_ADDED\", … }"}
   ▼
kafka-service (PUB)  →  kafkaTemplate.send("videoteca-events", payload)
   ▼
notifications (SUB)  →  KafkaConsumerListener (topic videoteca-events)
   ├─ inboundService.receive(evente)            (com trước, persistència entrant)
   └─ si type == MOVIE_ADDED:
        outboundService.send(to=habol31877@celebgp.com, …)   ◀ email SMTP
   ▼
Mailpit (contenedor `mail`, SMTP 1025)  →  UI 127.0.0.1:8025
```

Decisions clau:

1. **Qui publica (PUB):** `movies-service` **no** s'auto-configura un producer
   Kafka sinó que crida al ja existent endpoint de publicació de
   **kafka-service** (`POST /api/messages`), que és el PUB del stack. URL configurable:
   `kafka.service.url` / `KAFKA_SERVICE_URL` (per defecte `http://kafka-service:8081`,
   nom de servei de la xarxa interna de Compose). La publicació és *best-effort*:
   si kafka-service no respon, la pel·lícula queda desada i el error va al log.
2. **Contrat de l'esdeveniment:** exactament el que el listener de notifications
   espera (`InboundCreateRequest`): `sender`, `type=MOVIE_ADDED`, `subject`,
   `body`, `referenceId` (id de la pel·lícula) i `payload` (objecte JSON amb
   `id`, `titulo`, `anio_estreno`, `duracion_minutos`, `genero_id`,
   `genero_nombre`, `sinopsis`).
3. **Qui envia l'email (SUB):** `KafkaConsumerListener` afegeix, per a
   `MOVIE_ADDED`, una trucada a `OutboundNotificationService.send(...)`
   (JavaMailSender ja existent). Destinatari configurable:
   `notifications.mail.recipient` / `NOTIFICATIONS_MAIL_RECIPIENT`
   (per defecte `habol31877@celebgp.com`).
4. **SMTP de desenvolupament:** el stack no tenia servidor SMTP; s'afegeix el
   contenedor **Mailpit** (`axllent/mailpit:v1.35.1`, port SMTP 1025 i UI/API
   8025) i `notifications` s'apunta-hi amb `SPRING_MAIL_HOST=mail`,
   `SPRING_MAIL_PORT=1025`. En producció se substituiria per un SMTP real.
5. **Regla de capes:** el `MoviesController` passava a injectar el repositòriu
   directament; ara el controller → `MoviesService` (nova capa) →
   `PeliculaRepository` + `GeneroRepository` (compatible amb la regla de
   `architecture.md`).

## Fitxers modificats i afegits

| Fitxer | Què afegeix |
|---|---|
| `services/frontend/pages/nova-pelicula.vue` | **Nova pantalla**: formulari d'alta (títol, gènere, any, duració, sinopsis), estat d'èxit amb id i enllaç al catàleg. |
| `services/frontend/pages/index.vue` | Botó «Afegir pel·lícula» a la capçalera (`NuxtLink /nova-pelicula`). |
| `services/frontend/assets/css/main.css` | Classes `.button` / `.button--ghost` compartides. |
| `services/frontend/server/api/movies.post.ts` | Endpoint PVM del microservi: valida `titulo` i propaga l'estatus/missatge del gateway (400/502). |
| `services/frontend/server/api/movies/generos.get.ts` | Endpoint PVM: llistat de gèneres per al selector. |
| `services/frontend/server/utils/gateway.ts` | `fetchGenerosFromGateway()` i `createMovieFromGateway()`. |
| `services/frontend/types/index.ts` | Tipus `Genero` i `MovieCreateInput`. |
| `microservices/movies-service/.../controller/MoviesController.java` | `GET /api/movies`, `GET /api/movies/generos`, `POST /api/movies` (201); delegate a `MoviesService`. |
| `microservices/movies-service/.../service/MoviesService.java` | **Nova capa de negoci**: llistat, gèneres i `crear()` (validacions 400 + INSERT + evento best-effort). |
| `microservices/movies-service/.../kafka/MovieEventPublisher.java` | **PUB client**: construeix l'evento JSON i el manda a `kafka-service /api/messages` (HttpClient del JDK, timeout 5 s). |
| `microservices/movies-service/.../controller/ApiExceptionHandler.java` | `@RestControllerAdvice`: `ResponseStatusException` → `{"message": "…"}`. |
| `microservices/movies-service/.../entity/Pelicula.java` | `@GeneratedValue(IDENTITY)` + constructor de creació (ja no és «solo lectura»). |
| `microservices/movies-service/.../repository/GeneroRepository.java` | Nou repositori de la taula `genero`. |
| `microservices/movies-service/.../dto/MovieCreateRequest.java`, `dto/GeneroDto.java` | DTOs d'entrada d'alta i de gèneres. |
| `microservices/movies-service/src/main/resources/application.properties` | `kafka.service.url` (`KAFKA_SERVICE_URL`). |
| `notifications/.../kafka/consumer/KafkaConsumerListener.java` | A més de persistir l'entrant, si `MOVIE_ADDED` → email via `OutboundNotificationService`. |
| `notifications/.../config/MailProperties.java` | `notifications.mail.recipient` (per defecte l'email de la comanda). |
| `notifications/src/main/resources/application.yml` | Bloc `notifications.mail.recipient`. |
| `docker-compose.yaml` | Nou servei `mail` (Mailpit); `notifications` amb `SPRING_MAIL_HOST/PORT` + `depends_on mail`; `movies-service` amb `KAFKA_SERVICE_URL` + `depends_on kafka`. |

## Errors trobats i correccions

| # | Error | Arrel | Correcció |
|---|---|---|---|
| 1 | Build Docker de `movies-service`: `MovieEventPublisher.java:130 ';' expected`. | `.append ")."` perdia el literal: li faltaven clau i cometes. | `.append(").")`. |
| 2 | Build Docker de `movies-service`: `Pelicula() has protected access`. | `MoviesService` (altre paquet) feia `new Pelicula()` amb el constructor JPA `protected`. | Constructor de creació públic `Pelicula(titulo, sinopsis, anio, duracion, generoId)`. |
| 3 | Build Docker del `frontend`: nitro `Could not resolve "../utils/gateway" from server/api/movies/generos.get.ts`. | L'arxiu és a un subdirectori: el relatiu correcte és `../../utils/gateway`. | Import corregit. |
| 4 | Email enviat a **`-habol31877@celebgp.com`** (el guionet inicial s'incrustà al valor). | Placeholder d'Spring escrit com a shell: `${NOTIFICATIONS_MAIL_RECIPIENT:-habol31877@celebgp.com}`; en Spring el separador és `:` i el `-` passà a formar part del valor per defecte. | `${NOTIFICATIONS_MAIL_RECIPIENT:habol31877@celebgp.com}` (un sol `:`). |

## Verificacions realitzades (totes OK, 2026-12-14)

1. **Stack:** 10 contenidors `Up`; `mail` (Mailpit) healthy; Eureka amb
   `MOVIES-SERVICE`, `KAFKA-SERVICE`, `GATEWAY-SERVICE` i `NOTIFICATIONS` UP.
2. **Gèneres:** `GET :8090/api/movies/generos` → 200 amb 16 gèneres.
3. **Alta per gateway:** `POST :8090/api/movies` → **201**
   `{"id":1001,"titulo":"La ballena i el far","anio_estreno":2026,"duracion_minutos":118,"genero_id":7,"genero_nombre":"Drama"}`;
   fila confirmada a MariaDB (`SELECT … WHERE id=1001`).
4. **PUB:** log de kafka-service `MessageProducerService: Enviando mensaje al
   topic 'videoteca-events': {"sender":"movies-service","type":"MOVIE_ADDED",…}`
   (i el seu propi consumer el registra: `Mensaje recibido: …`).
5. **SUB:** log de notifications `Evento Kafka recibido` → `Notificación
   entrante persistida: type=MOVIE_ADDED` → `Notificación enviada … to=…@celebgp.com`.
6. **Email (Mailpit):** `GET :8025/api/v1/messages` → 2 missatges; el nítid (post-correcció #4):
   `To: habol31877@celebgp.com`, subject «Nueva película añadida: El viatge de
   Nadejda», text «El catálogo de la Videoteca tiene una película nueva: … (año:
   2025, duración: 142 min, género: Sci-Fi). Sinopsis: …».
   Registre outbound a `:8084/api/v1/notifications/outbound` → `status=SENT`.
7. **E2E des del frontend:** `GET :3001/nova-pelicula` → 200 SSR amb el
   formulari (selector de gèneres + botó «Desar la pel·lícula»);
   `POST :3001/api/movies` → 201/200 `{"id":1002,…,"genero_nombre":"Sci-Fi"}`
   → email n.º 2 a Mailpit; l'índex (`/`) mostra ja les dues pel·lícules
   noves (1002 al catàleg) i el botó «Afegir pel·lícula».
8. **Validacions:** `POST :3001/api/movies` sense títol → **400**
   «El camp «titulo» és obligatori.»; `POST :8090/api/movies` amb gènere 99
   inexistent → **400** `{"message":"El género 99 no existe en la tabla «genero»"}`.

## Ports i punts de comprovació (accés directe)

| Zona | Porta host | Comprovació |
|---|---|---|
| Pantalla d'alta | `127.0.0.1:3001/nova-pelicula` | formulari |
| Catàleg | `127.0.0.1:3001` | 1002 pel·lícules |
| Gateway | `127.0.0.1:8090/api/movies[/generos]` | 200/201 |
| Notifications (SUB) | `127.0.0.1:8084/api/v1/notifications/{inbound,outbound}` | 200 |
| Mailpit (email rebut) | `127.0.0.1:8025` (UI) / `/api/v1/messages` (API) | 2 missatges |
| Mailpit (SMTP) | `127.0.0.1:1025` | listener |
