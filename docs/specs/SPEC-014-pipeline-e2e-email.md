# SPEC-014 — Pipeline E2E: alta de película → email (Kafka + Mailpit)

| Camp | Valor |
|---|---|
| ID | SPEC-014 |
| Versió | 1.0 |
| Estat | **Approved** |
| Data d'aprovació | 2026-12-28 |
| Aprovació humana | Juan (stakeholder) — evidència: evidències d'execució al PR de `videoteca-infra` i registre a `.memory/decisions.md` |
| Stakeholders | Juan |
| Fonts | `docs/enunciat-ud2.txt` (Bloc A/B), `.memory/decisions.md`, `.memory/learnings.md` |

## Context

El pipeline d'alta de pel·lícula de la Videoteca:

```
frontend (/nova-pelicula)
  → gateway  /api/movies            (lb://movies-service via Eureka)
  → movies-service  POST /api/movies
  → MovieEventPublisher  →  kafka-service  POST /api/messages
  → topic Kafka  videoteca-events
  → notifications  KafkaConsumerListener (SUB)
  → OutboundNotificationService → MailgunSender (SMTP)
  → Mailpit (SMTP :1025, UI :8025)
```

Tres bloquejadors van quedar oberts el 2026-12-28:

1. **NPE `Map.copyOf`** al listener de notifications: `MovieEventPublisher`
   inseria al payload `sinopsis`/`anio_estreno`/`duracion_minutos` a `null`
   (camps opcionals buits); els constructors d'`InboundNotification` (líq. 43)
   i `OutboundNotification` (líq. 55) feien `Map.copyOf(payload)` i, al Java 25,
   `Map.copyOf` delega a `Map.ofEntries` → `Objects.requireNonNull` per valor →
   `NullPointerException`. L'error el capturava el listener (log «Error
   procesando mensaje de Kafka: null») i es menjava l'esdevenint: lag 0, zero
   outbound, zero email.
2. **Eureka de notifications**: al `application.yml` del jar, `server:` i
   `eureka:` estaven indentats dins de `spring:` (`spring.server.port`,
   `spring.eureka.client.*` — claus inexistents). El client Eureka feia
   fallback a `http://localhost:8761/eureka/` i NOTIFICATIONS no s'actuflitzava
   al registry.
3. **Neteja**: `MAILGUN_API_KEY`/`MAILGUN_DOMAIN`/`MAILGUN_FROM` al compose
   (secció `movies-service`) no després de la migració Mailgun → Mailpit.

## Requisits

### FR (Functional Requirements)

- **FR-1:** Un `POST /api/movies` amb camps opcionals buits (sinopsis, any,
  duració) ha de produir l'email `MOVIE_ADDED` sense NPE al listener.
- **FR-2:** `InboundNotification` i `OutboundNotification` han d'acceptar un
  payload amb valors `null` i l'emmagatzemar immutable.
- **FR-3:** `notifications` s'ha de registrat a Eureka amb
  `defaultZone=http://eureka:8761/eureka/` (config al `application.yml` del
  jar, no només env vars).
- **FR-4:** L'enviament de l'email és SMTP cap al contenidor `mail` (Mailpit):
  `spring.mail.host=mail`, `spring.mail.port=1025`, sense auth.

### NFR (Non-Functional Requirements)

- **NFR-1:** L'enviament és *best-effort*: un fallo d'email no propaga
  excepció al film d'alta (l'email pot ser `FAILED` amb error sanititzat).
- **NFR-2:** Cap credencial real al repositori (només `.env`, gitignore).
- **NFR-3:** Els microserveis `notifications` i `movies` es rebuild-en amb
  `docker compose up -d --build` (el jar inclogui el `application.yml` nou).

## Criteris d'acceptació

- **AC-1 (regressió unit):** test de domini: `InboundNotification`/
  `OutboundNotification` amb payload `{"sinopsis": null, ...}` es construeixen
  sense NPE i conserven l'entrada (`containsEntry(..., null)`).
  *Verificació:* `mvn test -Dtest=NotificationNullPayloadTest` → 2/2 PASS.
- **AC-2 (Eureka):** `GET http://127.0.0.1:8761/eureka/apps` llista
  GATEWAY, MOVIES, KAFKA i **NOTIFICATIONS**.
- **AC-3 (gateway):** `GET http://127.0.0.1:8090/api/movies` → HTTP 200.
- **AC-4 (E2E):** `POST /api/movies` amb camps buits (gateway `:8090` i proxy
  frontend `:3001`) → inbound persistit + outbound `status=SENT` + missatge a
  `GET http://127.0.0.1:8025/api/v1/messages` (Mailpit).
- **AC-5 (higiene):** `docker compose ps` sense warns de variables `MAILGUN_*`
  no-desades.

## TDD (Bloc B)

- **RED:** `NotificationNullPayloadTest` (notificacions) s'afegeix amb el fix
  d'/tmp (stash del domini) i falla amb `NullPointerException` a
  `Map.copyOf`/`Map.ofEntries`.
- **GREEN:** `Collections.unmodifiableMap(new LinkedHashMap<>(payload))` als
  dos records; el test passa 2/2.
- **REFACTOR:** javadoc del contracte de payload (null-tolerant, immutable) als
  dos records; al `movies`, `putIfNotNull` al publisher (defensa profunditat:
  els camps opcionals ni s'envien).

## Branques i PRs

| Repo | Branch | Contingut |
|---|---|---|
| `videoteca-notifications` | `bugfix/pipeline-e2e-mail` | migració SMTP Mailpit + fix NPE (RED/GREEN/REFACTOR) |
| `videoteca-movies` | `bugfix/pipeline-e2e-mail` | javadoc controller + eureka yml + `putIfNotNull` |
| `videoteca-infra` | `bugfix/pipeline-e2e-mail` | SPEC-014 + compose (Mailpit, sense MAILGUN) + `.memory` + bump submòduls |

## Validació (2026-12-28, pre-PR)

- AC-2: `GET :8761/eureka/apps` → 4 registres (GATEWAY, MOVIES, KAFKA,
  NOTIFICATIONS `603f102e58d2:notifications:8081`).
- AC-3: `GET :8090/api/movies` → 200.
- AC-4: id 1050 (gateway, camps buits) → 201 → event **sense nulls** →
  «Email enviado por SMTP» → outbound `SENT`; id 1051 (proxy `:3001`) → 200 →
  `SENT`; id 1052 (formulari real `/nova-pelicula`) → `SENT`; Mailpit total=3
  a `rosavivesm@gmail.com`.
- AC-5: 11 serveis sans, sense warns.

## Referències

- `.memory/learnings.md` — «Map.copyOf a Java 25 reventava…» (2026-12-28),
  «application.yml de notifications…» (2026-12-28), «Mailpit substitueix
  Mailgun» (2026-12-28).
- `.memory/videoteca/failure/3b6cc121…` (v2) — NPE original 2026-12-15 +
  renaixement 2026-12-28.
- `.memory/videoteca/solution/7c71bd87…` — pipeline E2E tancat.