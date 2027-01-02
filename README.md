# Videoteca — infra

Infraestructura local de la **Videoteca**: 15 serveis orquestrats amb Docker
Compose — 7 microserveis Java (6 productors de logs + el consumer `logs`),
frontend Nuxt, MariaDB, Kafka, Elasticsearch, Eureka, Kafka UI, phpMyAdmin i
Mailpit. Els microserveis viuen en **submòduls** (`services/*`); aquest
repositori porta el compose, les dades inicials, l'arnès de governança i la
documentació.

```
navegador :3001 → frontend → gateway :8090 ─┬→ movies :8083 → MariaDB :3306
                                            ├→ kafka-service :8082 → Kafka :19092
│        ▼ topic videoteca-events
│   notifications :8084 → Mailpit (SMTP :1025)
└→ /api/logs/** → logs :8085 → Elasticsearch :9200

(B1: els 6 productors Java — eureka, gateway, kafka-service, notifications,
 movies, actors — publiquen al topic videoteca-logs; el consumer logs els
 desa a Elasticsearch.)
```

| Repositori | Contingut |
|---|---|
| **infra** (aquest) | Docker Compose, dades inicials, arnès, docs |
| `videoteca-{actors,eureka,frontend,gateway,kafka,logs,movies,notifications}` | cada servei (submòduls; `logs` = consumer B1) |

## Requisits previs

- **Git** i **Docker** (amb Docker Compose v2). A més, res.
- **Docker Desktop** (o Engine + Compose) amb ≥ **8 GB de RAM**: hi conviuen 7
  JVM Spring Boot (6 productors + `logs`) + Elasticsearch + Nuxt + MariaDB +
  Kafka.
- **Accés als repositoris**: els 9 repos són a l'organització
  [Rosa-Vives-IA](https://github.com/Rosa-Vives-IA) i són privats: cal disposar
  d'un compte de GitHub amb accés a l'organització.
- **Sense credencials reals**: el compose té un default de dev per a cada
  variable (`.env.example` és la plantilla, només amb noms); l'SMTP és Mailpit,
  sense auth.

## 1 · Clonar i arrencar

```bash
git clone https://github.com/Rosa-Vives-IA/videoteca-infra.git
cd videoteca-infra
git submodule update --init --recursive   # porta els 8 submòduls (serveis)
cp .env.example .env                      # opcional: defaults de dev ja funcionen
docker compose up -d --build
```

> **Hooks de git (FR-4.2):** `git config core.hooksPath .githooks`
> activa el `pre-commit` local — speed-bump de gitleaks sobre el diff
> (l'Stack ja el porta: `.githooks/pre-commit`). Si `gitleaks` o `jq`
> no són al PATH, s'omet amb avís; el CI (`secrets-sweep`) és
> l'execució canònica.

El primer `up` compila les 7 imatges Java + Nuxt, baixa Elasticsearch i
**inicialitza MariaDB des de zero**: `resources/mariadb/videoteca-simple.sql`
es monta a `/docker-entrypoint-initdb.d` i l'entrypoint carrega 5 taules,
**1000 pel·lícules** i 16 gèneres (només al primer init, amb el volum de
dades buit).

> **`actors` al compose (B1, FR-4b):** era l'únic microservei Java fora del
> stack; el pla B1 el incorpora al compose com a **sisé productor de logs** —
> sense port a l'host i sense healthcheck propi (ningú el crida; l'appender
> només escriu al topic). El seu `ddl-auto: update` afegeix 3 taules
> (`actors`, `movies`, `actor_filmography`) al DB, sense col·lisió amb
> l'esquema Sakila.

## 2 · Adreces i ports (tots limitats a 127.0.0.1)

| Servei | Adreça host | Per a què |
|---|---|---|
| frontend (Nuxt) | http://127.0.0.1:3001 | catàleg + formulari `/nova-pelicula` |
| gateway | http://127.0.0.1:8090 | API de dades (`/api/movies/**`) i PUB (`/api/messages/**`) |
| eureka | http://127.0.0.1:8761 | registry (apps: GATEWAY, MOVIES, KAFKA, NOTIFICATIONS) |
| movies-service | http://127.0.0.1:8083 | només depuració (normalment va pel gateway) |
| kafka-service | http://127.0.0.1:8082 | PUB HTTP d'esdeveniments |
| notifications | http://127.0.0.1:8084 | inbound/outbound de notifications |
| mariadb | 127.0.0.1:3306 | BD `videoteca` |
| phpMyAdmin | http://127.0.0.1:8080 | gestió de la BD |
| kafka (host) | 127.0.0.1:9092 | listener EXTERNAL (INTERNAL: 19092) |
| Kafka UI | http://127.0.0.1:8085 | topic `videoteca-events` |
| Mailpit (SMTP) | 127.0.0.1:1025 | SMTP de dev (notifications hi apunta) |
| Mailpit (UI) | http://127.0.0.1:8025 | **el correu de l'alta es veu aquí** |

## 3 · Comprovar que hi ha cos

```bash
docker compose ps          # 11 serveis corrents i sans
```

## 4 · Comprovar l'alta de pel·lícules i el correu

1. **Alta correcte** — forma web: http://127.0.0.1:3001/nova-pelicula → ompliu
   → desa. Alternativa per API:

   ```bash
   curl -s -X POST http://127.0.0.1:8090/api/movies \
     -H "Content-Type: application/json" \
     -d '{"titulo":"Pel·lícula de prova","genero_id":1,"sinopsis":"prova"}' -w "\n%{http_code}\n"
   # → 201 i JSON amb id
   ```

2. **El correu** — a Mailpit: http://127.0.0.1:8025 (o
   `curl http://127.0.0.1:8025/api/v1/messages`). Assumpte/destinació de
   l'alta; el destinatari surt de `NOTIFICATIONS_MAIL_RECIPIENT` (`.env`,
   default `yedan12938@obcma.com`).

3. **Alta rebutjada → cap correu**: `genero_id` inexistint →

   ```bash
   curl -s -X POST http://127.0.0.1:8090/api/movies \
     -H "Content-Type: application/json" \
     -d '{"titulo":"No desa","genero_id":9999}' -w "\n%{http_code}\n"
   # → 400 Bad Request; el total de Mailpit NO puja
   ```

4. **Pipeline complet als logs**: `docker compose logs -f notifications`
   (és l'únic lloc on hi ha logs: **B1, encara pendent**) → «Evento Kafka
   recibido» → «Notificación recibida» → «Email enviado por SMTP».

## 5 · Logs i funnel (Bloc B)

- **Logs (B1 — pendent):** els microserveis escriuen a la seva consola
  (`docker compose logs <svc>`); la centralització per Kafka + Elasticsearch
  arribarà amb la spec B1 (`services/logs` + `GET /api/logs?service=…`).
- **Funnel (B3 — pendent):** la pàgina `/funnel` amb el recorregut i el resum
  per passos és de la spec B3.

## 6 · Aturar-ho i esborrar les dades

```bash
docker compose down          # atura; les dades es conserven al volum mariadb_data
docker compose down -v --rmi all --volumes   # esborra dades i imatges
```

Amb `down -v --rmi all`, el proper `up` torna a inicialitzar MariaDB des de
zero (init automàtic de l'apartat 1). El mateix per a una prova de desplegament
des de zero: `docker compose down -v --rmi all --volumes` + `docker compose up -d --build`.

## Solució de problemes

- **502 al frontend / 503 del gateway**: el servei no ha registrat instància a
  Eureka (o el gateway porta imatge antiga) → `docker compose up -d --build
  <svc>` i, si cal, `docker compose restart gateway` (cache LB).
- **Config d'un servei no hi és**: les imatges(es construeixen amb
  `up -d --build` — un `docker cp` no sobreviu a un rebuild.
- **Dins de compose no val `127.0.0.1`**: els serveis s'assoleixen pel nom de
  servei (`mariadb:3306`, `eureka:8761`, `kafka:19092`, `mail:1025`).

---

*Documentació de lliurament: [`docs/lliurement.md`](docs/lliurement.md) ·
Enunciat: [`docs/enunciat-ud2.txt`](docs/enunciat-ud2.txt) · Metodologia:
[`METODOLOGIA.md`](METODOLOGIA.md) · Memòria: [`.memory/`](.memory/00index.md).*
