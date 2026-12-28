<!-- shared-memory-v1
{"id":"e0aaf3f0-f1d7-4c1b-a7c9-e1c1f5fa125c","project":"videoteca","category":"task_state","title":"Tasca: pipeline E2E alta película → email Mailpit TANCADA (2026-12-28)","source_agent":"opencode","version":1,"created_at":"2026-12-28T17:28:58.248Z","updated_at":"2026-12-28T17:28:58.248Z"}
-->

# Tasca: pipeline E2E alta película → email Mailpit TANCADA (2026-12-28)

# Estat de la tasca: pipeline E2E alt→email TANCAT (2026-12-28)

## Resultat: ACABAT ✅

`POST /api/movies` (gateway i proxy frontend) → INSERT + PUB kafka-service →
topic `videoteca-events` → SUB notifications (Eureka: 4 registres) → SMTP
Mailpit → email `SENT` visible a `http://127.0.0.1:8025`.

## Fixos aplicats

1. `InboundNotification`/`OutboundNotification`: `Map.copyOf` →
   `Collections.unmodifiableMap(new LinkedHashMap<>(payload))` (NPE amb nulls).
2. `application.yml` notifications: `server:`/`eureka:` a columna 0 + rebuild
   de la imatge (Eureka ja no cau a `localhost:8761`).
3. `MovieEventPublisher`: `putIfNotNull` per camps opcionals.
4. Compose: `MAILGUN_*` esborrats de `movies-service`.

## Validació

- Eureka: GATEWAY, MOVIES, KAFKA, NOTIFICATIONS (`603f102e58d2`).
- Gateway `/api/movies` → 200; POST ids 1050 (directe, 201) i 1051 (frontend,
  200).
- Outbound 2×SENT, inbound 2×MOVIE_ADDED, Mailpit total=2
  (`rosavivesm@gmail.com`).
- `docker compose ps` → 11 sans, sense warns.

## Estat del git

Canvis **uncommitted** a la branca del workspace (session checkpoint 2026-12-28):
`docker-compose.yaml`, `services/notifications/**` (domain, application.yml,
MailgunSender, pom, Tests), `services/movies/**` (MovieEventPublisher),
frontend (CORS/Nuxt). El deploy real es va fer amb
`docker compose up -d --build notifications movies-service` (build local, no
cal commit per al stack).

## Pendents coneguts (no bloquejants)

- `movies-service` només desa `titulo`+`genero_id` del POST (sinopsis/año/
  durada del body s'ignoren): el formulari `/nova-pelicula` només els envia,
  però si un dia el form els afegeix, cal repassar `MoviesService.crear()`.
- Decisió pendent de commit/PR segons METODOLOGIA.md (branca + PR amb
  especificació enllaçada).
