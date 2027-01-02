# SPEC-018 — B3: Funnel propi

| Camp | Valor |
|---|---|
| ID | SPEC-018 |
| Versió | 1.0.0 |
| Estat | **Draft** |
| Data | 2027-01-02 |
| Autor | — |
| Stakeholders | Rosa (humà) |
| Fonts | `docs/enunciat-ud2.txt` (B3, L240-273; rúbrica L248-260; exemple L262-272; checklist L333-339), `docs/lliurement.md` (B3, L165-172; TDD B1+B3, L95-96; README, L216-217), `.memory/security.md` (entrada funnel B3, L33-36), `docs/specs/SPEC-016-b1-logs-kafka-elasticsearch.md` (format; contracte de l'appender, L167), `docs/specs/SPEC-017-b2-millores-arnes.md` (arnès de comprovació) |

## Context

**B3 (1,25 punts).** Un funnel (embut) mostra quants usuaris arriben a
cada pas d'un procés i on abandonen. Enunciat (L240-273): un funnel de
senyor per al recorregut que va **del catàleg a l'alta d'una
pel·lícula**, on també es puguin consultar **totes les interaccions
d'un usuari**. Dues restriccions de partida:

- **Cap llibreria ni servei d'anàlisi de tercers** (Google Analytics,
  Matomo, PostHog o similars): «el codi és vostre i les dades es queden
  en local» (L244-245).
- **El navegador no crida mai directament el gateway** (L255): tot el
  que surti del navegador va a rutes **same-origin** de Nuxt; la URL
  del gateway viu, i només, a la configuració de servidor.

| Requisit | Punts | Què exigeix (enunciat L248-260) |
|---|---|---|
| **Captura** | 0,40 | El frontend registra, com a mínim: veure el catàleg, obrir el formulari, enviar-lo, alta correcta i error. Cada interacció porta el tipus, la pàgina, la data i hora i un identificador d'usuari anònim i aleatori, sense dades personals. Si el registre falla, la web continua funcionant |
| **Desament** | 0,35 | Les interaccions passen pel gateway i arriben a un microservei —nou o existent— que les desa en una base de dades. **Justifiqueu les dues eleccions.** El navegador no crida mai directament el gateway |
| **Recorregut** | 0,25 | La pàgina `/funnel` mostra totes les interaccions d'un usuari en ordre cronològic |
| **Resum per passos** | 0,25 | La mateixa pàgina mostra quants usuaris han arribat a cada pas i el percentatge respecte del pas anterior (exemple L262-272: 20 → 10 (50 %) → 8 (80 %) → 6 (75 %)) |

### El que ja existeix (recon de l'arnès, 2027-01-02)

- **Stack**: 15 serveis al compose (14 Up + sidecar `kafka-topics-init`);
  **6 productors** de logs Java (eureka, gateway, kafka-service,
  notifications, movies, actors) amb el `KafkaLogbackAppender` al topic
  `videoteca-logs`; **5 clients Eureka** (GATEWAY, KAFKA, LOGS, MOVIES,
  NOTIFICATIONS); 8 submòduls `services/*`.
- **Gateway** (`services/gateway/src/main/resources/application.yml`):
  tres rutes —`/api/movies/**` → `lb://movies-service`,
  `/api/messages/**` → `lb://kafka`, `/api/logs/**` → `lb://LOGS`— al
  mateix estil `spring.cloud.gateway.server.webflux.routes`.
- **Frontend** (patró same-origin ja provat): `pages/index.vue` (53 l.)
  i `pages/nova-pelicula.vue` (208 l.); `server/api/movies.get.ts` /
  `movies.post.ts` / `server/utils/gateway.ts` amb `getGatewayUrl()`
  (configuració de servidor, mai al client); `onSubmit` de
  `nova-pelicula.vue` fa `POST /api/movies` amb `alert` d'èxit i `catch`
  d'error —els punts on pengen `ALTA_OK`/`ALTA_ERROR` (FR-2.2).
- **Appender**: contracte de sincronia de les 6 còpies
  (SPEC-016, L167) — mateix contingut de fitxer (appender +
  `JsonContractTest`), l'única diferència permesa és el paquet; font
  canònica `8b7a371` (gateway). El 7è productor (funnel) en serà un
  consumidor nou d'aquest contracte (FR-10.3).
- **Arnès B2** (SPEC-017): 4 scripts (`check-no-skiptests.sh`,
  `check-secrets-sweep.sh`, `check-compose.sh`, `check-memory-sync.sh`)
  + 4 workflows; block `compose-topology` d'`architecture.md` amb **15
  files**; runner `tests/b2/run.sh` 16/0; ruleset amb `guard` required.
  El funnel hi afegeix la **16a fila** i el 9è repo amb `ci.yml` +
  hook.
- **MariaDB**: `resources/mariadb/videoteca-simple.sql` muntat a
  `/docker-entrypoint-initdb.d` (init només al primer arran, volum
  buit; `*.sql` s'executa en ordre alfabètic). Únic fitxer de
  `resources/mariadb/` avui.
- **Memòria**: `security.md` L33-36 ja té l'entrada «Funnel (B3,
  futures): identificador d'usuari anònim i aleatori per navegador,
  tipus/pàgina/data i hora…sense analítica de tercers»; `lliurement.md`
  L165-172 el té com a «⏳ pendent» amb el «comprovar (previst)»;
  L95-96 exigeix **TDD de B1 i B3** (0,30).

### Decisions aprovades (stakeholder humà, 2027-01-02, chat OpenCode)

Direcció d'arquitectura **aprovada** en chat —el que avui no és
aprovat és l'especificació com a tal (§1.6), sinó el sentit:

1. **Microservei nou `funnel`** — no s'estén `movies` ni `logs` (DT-1).
2. **MariaDB `videoteca` existenta** — sense BD nova (DT-2).
3. **Port intern** — sense port a l'host (DT-5).
4. **7è appender Logback**, following de l'arquitectura B1 (FR-10.3).
5. **`ALTA_ERROR` germà d'`ALTA_OK`** — no és un pas seqüencial de
   l'embut (DT-4).

Condicions que van al cos de la spec:

- **Identificació anònima**: UUID amb `crypto.randomUUID()` persistit a
  `localStorage`, amb **degradació** si `localStorage` no està
  disponible (FR-1.2, DT-6).
- **Aïllament de fallida**: el tracking que falla **no** pot convertir
  un `ALTA_OK` en error (FR-2.4, NFR-1).
- **Percentatges**: `FORM_OPEN/CATALOG_VIEW`, `FORM_SEND/FORM_OPEN`,
  `ALTA_OK/FORM_SEND`; `ALTA_ERROR` es reporta a part amb el seu
  recompte i el percentatge **de `FORM_SEND`** (FR-7.4, DT-4).
- **Privacitat**: dades recollides, retenció, esborratge i
  consideracions GDPR —l'UUID anònim pot ser dades personals (NFR-2).
- **Arquitectura de comunicació**: navegador → rutes same-origin
  `/api/funnel*` de Nuxt → gateway → microservei `FUNNEL`. El navegador
  **mai** truca el gateway (FR-3).

### Arbre d'entregables (resum)

```
infra/
├── resources/mariadb/
│   └── 02-funnel.sql                         # funnel_interaccio (FR-8)
├── docker-compose.yaml                        # + servei funnel (FR-11)
├── services/gateway/…/application.yml          # + ruta /api/funnel/** (FR-4)
├── services/frontend/
│   ├── composables/useFunnel.ts                # uid + trackFunnel (FR-1/FR-2)
│   ├── pages/index.vue                         # CATALOG_VIEW + enllaç /funnel
│   ├── pages/nova-pelicula.vue                 # FORM_OPEN/SEND/OK/ERROR
│   ├── pages/funnel.vue                        # /funnel (FR-9)
│   ├── server/api/funnel.post.ts               # proxy de captura (FR-3)
│   ├── server/api/funnel/recorregut.get.ts     # proxy del recorregut
│   ├── server/api/funnel/resum.get.ts          # proxy del resum
│   └── server/utils/gateway.ts                 # + helpers POST i query
├── .memory/architecture.md                     # topologia 16 files (FR-11.2)
└── docs/lliurement.md + README.md              # B3 ✅ + comprovacions

videoteca-funnel/                               # repo nou (9è submòdul)
├── Dockerfile · .gitignore · README.md · mvnw · .mvn/
├── .github/workflows/ci.yml
├── .githooks/pre-commit
└── src/main/java/com/videoteca/funnel/
    ├── FunnelApplication.java
    ├── controller/FunnelController.java
    ├── service/FunnelService.java
    ├── repository/FunnelRepository.java
    ├── domain/FunnelInteraccio.java
    ├── KafkaLogbackAppender.java               # 7è (byte-lock, FR-10.3)
    └── resources/application.yml + logback-spring.xml
```

---

## Requisits

### FR (Functional Requirements)

#### FR-1 — Identificador anònim (uid)

- **FR-1.1 — Generació**: `crypto.randomUUID()` (UUID v4, cadena de
  36 caràcters) generat al client; persistit a `localStorage` amb la
  clau `videoteca-funnel-uid`; **reusat** en les visites posteriors
  del navegador (el mateix uid veu el mateix recorregut).
- **FR-1.2 — Degradació**: cadena de tres nivells, sense excepció que
  pugen a la pàgina:
  1. `localStorage` disponible → uid al localStorage;
  2. `localStorage` available però que llança (mode privat, quota,
     SSR) → **UUID en memòria del mòdul**
     (variable de mòdul; mateix uid per a la mateixa sessió de pestanya);
  3. sense `crypto.randomUUID` → **tracking desactivat** (no-op
     silenciós).
- **FR-1.3 — Anònim**: l'uid és un pseudònim aleatori; no es porta nom,
  email, IP, user-agent ni cap altra dada personal; no s'enllaça a
  cap identitat coneguda (vegeu NFR-2).
- **FR-1.4 — Transport**: l'uid viatja al cos del `POST /api/funnel`;
  el servidor el valida no-buit i ≤ 36 caràcters (FR-5.1).

#### FR-2 — Captura al frontend (0,40)

- **FR-2.1 — Tipats**: cinc interaccions, amb aquests noms exactes:
  `CATALOG_VIEW`, `FORM_OPEN`, `FORM_SEND`, `ALTA_OK`, `ALTA_ERROR`.
- **FR-2.2 — Punts de captura**:

  | Interacció | `pas` | Disparador | `pagina` |
  |---|---|---|---|
  | Veure el catàleg | `CATALOG_VIEW` | munt (client) de `pages/index.vue` | `/` |
  | Obrir el formulari | `FORM_OPEN` | munt (client) de `pages/nova-pelicula.vue` | `/nova-pelicula` |
  | Enviar el formulari | `FORM_SEND` | inici de `onSubmit`, **abans** de la validació client | `/nova-pelicula` |
  | Alta correcta | `ALTA_OK` | `POST /api/movies` resolvable | `/nova-pelicula` |
  | Alta amb error | `ALTA_ERROR` | `catch` del `POST /api/movies` | `/nova-pelicula` |

  Cas documentat: **submit invàlid** (validació client → `alert` i
  `return`): `FORM_SEND` queda registrat i no hi ha `ALTA_*`
  (abandonament visible a l'embut; R6).
- **FR-2.3 — Contingut**: cada interacció porta `pas`, `pagina` i
  `uid`; `data_hora` la segella el **servidor** en inserir (FR-5.3,
  DT-3).
- **FR-2.4 — Fire-and-forget**: `trackFunnel(pas)` s'invoca sense
  `await` al lloc de crida i **mai no retorna ni bloqueja** una
  promesa que pugti caure: el `catch` és intern; el `try`/`catch` del
  `onSubmit` de la pel·lícula no el veu (NFR-1).
- **FR-2.5 — Sense tercers**: codi de la casa; cap llibreria d'anàlisi
  (enunciat L244-245). El composable `useFunnel` depèn de `$fetch`
  de Nuxt, que ja hi és.

#### FR-3 — Rutes same-origin del frontend (Nuxt/Nitro)

- **FR-3.1 — Rutes**: tres rutes de servidor:
  - `POST /api/funnel` — proxy del cos `{uid, pas, pagina}` al gateway
    (`server/api/funnel.post.ts`);
  - `GET /api/funnel/recorregut?uid=…` — proxy amb query al gateway
    (`server/api/funnel/recorregut.get.ts`);
  - `GET /api/funnel/resum` — proxy al gateway
    (`server/api/funnel/resum.get.ts`).

  Els fitxers del subdirectori `server/api/funnel/` importen el
  helper amb `../../utils/gateway` (precedent: `movies/generos.get.ts`;
  learnings: el relatiu s'endinsa un nivell més).
- **FR-3.2 — URL del gateway, de servidor**: `getGatewayUrl()` (a
  `server/utils/gateway.ts`) s'acompanya d'un helper d'entrada
  (`postToGateway` i una variant amb query) per al POST i per a les
  consultes; `NUXT_GATEWAY_URL` **segueix sent** `runtimeConfig` privada
  (mai exposada al client).
- **FR-3.3 — Verificació**: el navegador només visita `/api/funnel*`
  (mateix origen); cap ruta de client no invoca el gateway. Evidència:
  cerca de `getGatewayUrl`/`NUXT_GATEWAY_URL` al costat client del
  build + xarxa del navegador (AC-4).
- **FR-3.4 — Fallida de la ruta**: si el gateway o el funnel service
  responen error, la ruta propaga l'estat (502/504); el client ja el
  menja pel `catch` de FR-2.4 (NFR-1).

#### FR-4 — Ruta del gateway

- **FR-4.1 — Ruta**: a
  `services/gateway/src/main/resources/application.yml`:
  `id: funnel`, `uri: lb://FUNNEL`, predicat `Path=/api/funnel/**`
  (mateix pattern de les tres rutes existents).
- **FR-4.2 — Registre**: `spring.application.name: funnel` al servei
  funnel → Eureka l'enregistra com a `FUNNEL` (**6é client Eureka**);
  el gateway resol `lb://FUNNEL`.

#### FR-5 — Captura: `POST /api/funnel`

- **FR-5.1 — Validació**: cos JSON `{ "uid": "…", "pas": "…",
  "pagina": "…" }`:
  - `uid`: no buit, ≤ 36 caràcters;
  - `pas`: pertany a `{CATALOG_VIEW, FORM_OPEN, FORM_SEND, ALTA_OK,
    ALTA_ERROR}` (enum al servei; fora → 400);
  - `pagina`: no buida, ≤ 200 caràcters.

  Qualsevol camp invàlid → **400** amb cos `{"error": "…"}`.
- **FR-5.2 — Resposta**: **201** + `{"id": <generat>}`.
- **FR-5.3 — Segell horari**: `data_hora` = instant d'inserció al
  servidor (`DATETIME(3)`; DT-3); el client no l'envia.
- **FR-5.4 — Sense deduplicació**: ni idempotència ni finestra
  d'idempotència: un clic repetit és una interacció real (l'embut
  compta fets, no intencions).
- **FR-5.5 — Fallida d'inserció**: 500 + log (appender, NFR-5); el
  client l'ignora (NFR-1).

#### FR-6 — Recorregut: `GET /api/funnel/recorregut`

- **FR-6.1 — Paràmetre**: query `uid` **obligatori**; absent o buit →
  400.
- **FR-6.2 — Resposta**: `{"uid": "…", "interaccions": [{"id", "pas",
  "pagina", "data_hora"}]}` ordenades per `data_hora ASC, id ASC`
  (l'`id` desempata si dos registres cauen al mateix mil·lisegon).
- **FR-6.3 — Buit**: uid Desconegut o sense interaccions → **200** +
  `interaccions: []` (no 404).

#### FR-7 — Resum per passos: `GET /api/funnel/resum`

- **FR-7.1 — Resposta**: sense paràmetres; sempre **200**:
  `{"passes": [{"pas", "usuaris", "percentatgeAnterior"}]}`.
- **FR-7.2 — Recompte**: `COUNT(DISTINCT uid)` per `pas` — **usuaris**
  que han arribat al pas, no interaccions (un usuari que ha vist el
  catàleg 3 cops compta 1).
- **FR-7.3 — Ordre**: `passes` en aquest ordre: `CATALOG_VIEW`,
  `FORM_OPEN`, `FORM_SEND`, `ALTA_OK`, `ALTA_ERROR`.
- **FR-7.4 — Percentatges** (`percentatgeAnterior`, numèric 0–100,
  **1 decimal, HALF_UP**):
  - `CATALOG_VIEW` → `null` (no té anterior);
  - `FORM_OPEN` = usuaris(`FORM_OPEN`) / usuaris(`CATALOG_VIEW`);
  - `FORM_SEND` = usuaris(`FORM_SEND`) / usuaris(`FORM_OPEN`);
  - `ALTA_OK` = usuaris(`ALTA_OK`) / usuaris(`FORM_SEND`);
  - `ALTA_ERROR` = usuaris(`ALTA_ERROR`) / usuaris(`FORM_SEND`)
    (**germà**: el denominador d'`ALTA_OK`, DT-4);
  - denominador **0** → `null`.
- **FR-7.5 — Passos buits**: un pas sense usuaris consta igual al
  llistat amb `usuaris: 0` (i `percentatgeAnterior: null` si el
  denominador també ho és).

#### FR-8 — Base de dades

- **FR-8.1 — Esquema** (taula `funnel_interaccio`, BD `videoteca`):

  ```sql
  CREATE TABLE funnel_interaccio (
    id        BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    uid       CHAR(36)        NOT NULL,
    pas       VARCHAR(32)     NOT NULL,
    pagina    VARCHAR(200)    NOT NULL,
    data_hora DATETIME(3)     NOT NULL,
    PRIMARY KEY (id),
    KEY idx_funnel_uid (uid),
    KEY idx_funnel_pas (pas)
  ) ENGINE = InnoDB;
  ```

- **FR-8.2 — BD existent**: mateixa `videoteca` (MariaDB del compose,
  `mariadb:3306`); mateix usuari d'aplicació `videoteca`
  (`MARIADB_USER`/`MARIADB_PASSWORD`); cap credencial nova (NFR-4).
  Justificació de l'esquema: DT-2.
- **FR-8.3 — Inicialització**: `resources/mariadb/02-funnel.sql`,
  mateix muntatge `/docker-entrypoint-initdb.d` que
  `videoteca-simple.sql`. L'entrada de MariaDB executa `*.sql`
  **ordre alfabètic** i només al **primer init** (volum buit):
  `02-funnel.sql` va abans (0 < v); les dues instructions no tenen FKs
  entre sí, per la qual cosa **l'ordre no importa** (R1).
- **FR-8.4 — Volum existent**: el stack ja en marxa no rep la taula
  (l'init només es dispara un cop): aplicació **manual documentada** al
  README —`docker compose exec -T mariadb mariadb videoteca <
  resources/mariadb/02-funnel.sql`—; els serveis porten
  `ddl-auto: none` (cap taula es crea ni es modifica pel JPA).

#### FR-9 — Pàgina `/funnel`

- **FR-9.1 — Seccions**: `pages/funnel.vue` amb dues seccions:
  (a) **Recorregut** — interaccions de l'uid actual (de
  `localStorage`) en taula cronològica: `data_hora`, `pas`, `pagina`;
  (b) **Resum per passos** — taula amb `pas`, `usuaris` i
  `percentatgeAnterior` (el % el forma la pàgina; el valor ja el porta
  el servidor, DT-7).
- **FR-9.2 — Dades**: `useAsyncData` (clau dinàmica, precedent
  `nova-pelicula.vue`) → `/api/funnel/recorregut?uid=…` +
  `/api/funnel/resum` (mateix origen, FR-3).
- **FR-9.3 — Enllaç**: botó «Funnel» a la capçalera de `index.vue`
  (`navigateTo('/funnel')`), al mateix nivell que «Afegir pel·lícula».
- **FR-9.4 — Degradació**: sense uid (FR-1.2, nivell 3) → recorregut buit amb
  nota; el resum (que no depén de l'uid) es veu igualment.

#### FR-10 — Servei `funnel` (infraestructura del repo nou)

- **FR-10.1 — Repo i submodule**: `Rosa-Vives-IA/videoteca-funnel` +
  **9è submodule** `services/funnel`; matriu 7/7×3 (`README.md`,
  `.gitignore`, `Dockerfile`) + `mvnw`/`.mvn` +
  `.github/workflows/ci.yml` + `.githooks/pre-commit` (arnès B2:
  `mvn verify` al CI + gitleaks piggyback + hook).
- **FR-10.2 — Stack**: Spring Boot 4 / Java 25, MVC + Spring Data JPA;
  `SERVER_PORT=8081` **intern** (sense port a l'host, DT-5); client
  Eureka; datasource `jdbc:mariadb://mariadb:3306/videoteca` +
  `MARIADB_USER`/`MARIADB_PASSWORD`; `ddl-auto: none`.
- **FR-10.3 — 7è appender**: `KafkaLogbackAppender` +
  `JsonContractTest` + `logback-spring.xml` **copies de la font
  canònica** (gateway `8b7a371`; contracte de sincronia SPEC-016 L167:
  mateix contingut, la única diferència permesa és el paquet);
  `KAFKA_BOOTSTRAP_SERVERS: kafka:19092`; **14 tests d'appender**
  (patró B1: payload, contracte JSON, `startSenseBroker`,
  `productorFalla`, stub manual) + `LogbackConfigurationTest` (parse
  XML + pins FR-1: 256/0/true/5000, FQCN, topic, `serviceName`).
- **FR-10.4 — Imatge i healthcheck**: Dockerfile multi-stage
  `maven:3.9-eclipse-temurin-25` → `eclipse-temurin:25-jre` (usuari
  `app`), **sense `-DskipTests`** (matriu B2: el build hi executa els
  tests); healthcheck `bash /dev/tcp` (la JRE no porta curl).
- **FR-10.5 — Capes**: controller → service → repository (regla
  d'arquitectura d'`AGENTS.md`); cap repositori al controller.

#### FR-11 — Integració al compose

- **FR-11.1 — Servei**: `funnel` al `docker-compose.yaml`:
  `build: context ./services/funnel`, `container_name:
  videoteca_funnel`, `restart: unless-stopped`, environment
  `MARIADB_USER`/`MARIADB_PASSWORD`,
  `KAFKA_BOOTSTRAP_SERVERS: kafka:19092`,
  `EUREKA_CLIENT_SERVICEURL_DEFAULTZONE:
  http://eureka:8761/eureka/`; `depends_on` mariadb + kafka + eureka
  (`service_healthy`); **sense `ports`** (DT-5).
- **FR-11.2 — Topologia**: block `compose-topology` d'`architecture.md`
  de 15 → **16 files**: `| funnel | build (services/funnel) | (cap) |`;
  `check-memory-sync.sh` exit 0.
- **FR-11.3 — Gitlinks**: `services/funnel` (nou, PR 1) + bumps de
  `services/frontend` i `services/gateway` (PR 5, integració).
- **FR-11.4 — No regressió**: `docker compose up -d --build` post-sèrie
  → 16 serveis (15 Up + sidecar exit 0), Eureka **6 clients**, pipeline
  `POST /api/movies` → 201 → Mailpit intacte, `GET /api/logs` 200.

### NFR (Non-Functional Requirements)

- **NFR-1 — Aïllament de fallida (extrem a extrem)**. Quatre capes,
  cadascuna per si mateixa:
  (a) **client**: `trackFunnel` no trenca mai el lloc de crida (catch
  intern, FR-2.4);
  (b) **ruta Nitro**: la caiguda del gateway/funnel propaga l'estat i
  el client ja el gestiona (FR-3.4);
  (c) **servei**: la caiguda d'una inserció → 500 + log, no una
  excepció sense capturar (FR-5.5);
  (d) **semàntica d'alta**: `ALTA_OK`/`ALTA_ERROR` depenen **només** de
  la resposta de `POST /api/movies` — un tracking que falla no pot
  convertir un alta correcta en un error. Demo (AC-3): `docker compose
  stop funnel` → catàleg, formulari i alta intactes.
- **NFR-2 — Privacitat i GDPR**.
  - **Dades recollides**: `uid` (pseudònim aleatori), `pas`, `pagina`,
    `data_hora` (servidor). **Sense** IP, user-agent, cookies, nom,
    email ni tercers.
  - **Retenció**: la BD de desenvolupament local; les dades no surten
    de la màquina (enunciat L245).
  - **Supressió**: documentada al README i a `security.md` —
    `TRUNCATE`/`DELETE FROM funnel_interaccio` (total) i per uid
    (`DELETE … WHERE uid = '…'`); sense endpoint d'esborratge (no
    justifica una nova superfície).
  - **GDPR**: un UUID v4 per navegador és un **identificador en línia
    → dades personals** (pseudonimitzades; WP29, considerand 26:
    identifiers en línia). Es tracta com a dades personals. Mitigacions:
    sense tercers (cap transferència), allotjament local, tracking
    same-site (navigació normal, no cross-site), cap perfilació més
    enllà de l'agregació de l'embut, esborratge documentat. L'entrada
    «Funnel (B3, futures)» de `security.md` pasa a real.
- **NFR-3 — Rendiment**: consulta de punt per `(uid)` (índex) i
  agregació única `GROUP BY pas` per al resum; objectiu < 200 ms en
  local; sense N+1.
- **NFR-4 — Seguretat**: cap credencial nova (mateix usuari
  `videoteca`); **sense port a l'host** (superfície d'entrada única: el
  gateway, bind 127.0.0.1); cap secret nou; `check-secrets-sweep.sh` → 0 troballes.
- **NFR-5 — Observabilitat**: els logs de `funnel` pugen per
  l'appender al topic `videoteca-logs` → Elasticsearch →
  `GET /api/logs?service=funnel`.
- **NFR-6 — Reproductibilitat**: `down -v` → `up -d --build` →
  esquema creat per l'init, 16 serveis sans, **sense passos
  manual**.

---

## Criteris d'acceptació

| AC | Criteri | B3 |
|----|---------|----|
| AC-1 | Els 5 esdeveniments queden desats: veure el catàleg, obrir el formulari, enviar-lo, alta correcta i alta amb error, a `funnel_interaccio` amb `pas`/`pagina`/`data_hora`/`uid` (comprovat a la BD) | Captura |
| AC-2 | Degradació: sense `localStorage` (mode privat/quota) → uid en memòria (mateixa pestanya) o deshabilitació silenciosa; cap error a la consola; la pàgina funciona | Captura |
| AC-3 | Aïllament: `docker compose stop funnel` → catàleg + formulari + alta intactes; `POST /api/movies` → 201; el `POST /api/funnel` falla sense cap efecte al lloc | Captura+Desament |
| AC-4 | Camí: el navegador només visita `/api/funnel*` (mateix origen); cap URL de gateway al costat client (cerca al build + xarxa) | Desament |
| AC-5 | Desament: fila a `videoteca.funnel_interaccio` amb `data_hora` segellada al servidor; `ddl-auto: none` (reinicar el servei no crea ni porta taules) | Desament |
| AC-6 | Init: volum de part (`down -v` + `up`) → taula creada per l'init; volum existent → aplicació manual documentada (FR-8.4) | Desament |
| AC-7 | Recorregut: `GET /api/funnel/recorregut?uid=…` torna les interaccions d'eixe uid en `data_hora ASC, id ASC`; uid buit → 400; uid desconegut → 200 + `[]` | Recorregut |
| AC-8 | Resum: 5 passos amb `COUNT(DISTINCT uid)`; dades 20/10/8/6 → 50,0/80,0/75,0; `ALTA_ERROR` amb % de `FORM_SEND` | Resum |
| AC-9 | Pàgina: `/funnel` mostra recorregut (uid actual, cronològic) + resum (usuaris + %); enllaç des del catàleg | Recorregut+Resum |
| AC-10 | Percentatges (TDD): 1 decimal HALF_UP; denominador 0 → `null`; denominador d'`ALTA_ERROR` = `FORM_SEND`; pas amb 0 usuaris present | Resum |
| AC-11 | Validació POST: `pas` invàlid → 400; `uid` buit/>36 → 400; `pagina` >200 → 400; vàlid → 201 + `{id}` | Captura |
| AC-12 | Appender 7è: `service=funnel` a `/api/logs`; 14 tests + `LogbackConfigurationTest`; contracte de sincronia (només el paquet és diferent de la font) | Infra |
| AC-13 | Compose/Eureka: 16 serveis; Eureka 6 clients (`FUNNEL` registrat); topologia 16 files; `check-memory-sync.sh` exit 0 | Infra |
| AC-14 | No regressió: `up -d --build` → 16 serveis (15 Up + sidecar exit 0); `POST /api/movies` → 201 → Mailpit; `/api/logs` 200 | Infra |
| AC-15 | CI/sweep: `ci.yml` de `videoteca-funnel` verd; Dockerfile sense `skipTests`; `check-secrets-sweep.sh` → 0 troballes | Infra |
| AC-16 | Privacitat: NFR-2 documentat; `security.md` actualitzat (entrada B3 real); esborratge al README | Privacitat |
| AC-17 | TDD: RED→GREEN→REFACTOR identificable als commits (METODOLOGIA §2) dels PR 2 i 3 | TDD |
| AC-18 | Documentació: `lliurement.md` B3 ✅ + README amb «comprovar el funnel» (creació, email, logs, funnel) | Totes |
| AC-19 | Memòria: `current-state.md` (Cambio 5+), `00index.md`, `decisions.md` (B3), MCP `task_state` **v17** (PR 0) → **v18** (tancament) | Totes |

---

## Matriu de traçabilitat

| Requisit B3 (enunciat) | Punts | FR | NFR/DT | AC |
|---|---|---|---|---|
| **Captura** (L250-252) | 0,40 | FR-1, FR-2, FR-3, FR-5 | NFR-1; DT-3, DT-6 | AC-1, AC-2, AC-3, AC-11 |
| **Desament** (L254-255) | 0,35 | FR-3, FR-4, FR-5, FR-8 | NFR-1, NFR-4; **DT-1, DT-2** (les dues justificacions) | AC-4, AC-5, AC-6 |
| **Recorregut** (L257) | 0,25 | FR-6, FR-9 | — | AC-7, AC-9 |
| **Resum per passos** (L259-260) | 0,25 | FR-7, FR-9 | DT-4, DT-7 | AC-8, AC-9, AC-10 |
| Transversal: sense tercers (L244-245), privacitat, infra, TDD, documentació | — | FR-10, FR-11, NFR-2..6 | — | AC-12–AC-19 |

---

## TDD (Bloc B)

El TDD de B3 (lliurement L95-96: «TDD de **B1 i B3**», 0,30) s'executa
als PR 2 i 3 (repositori del servei) amb commits per fase
(METODOLOGIA §2). La verificació dels PR 4-6 (frontend, integració,
pàgina) és **build + live**: el frontend no té harness de tests
(precedent B2: el `ci.yml` de frontend és només gitleaks; R3).

### RED — els tests que fallen

- **PR 2 (captura + appender)**, al repo del servei:
  - `FunnelControllerTest`: `POST` vàlid → 201 + `{id}`; `pas`
    invàlid → 400; `uid` buit → 400; `uid` > 36 → 400; `pagina` > 200
    → 400. *Falla: el controller no hi és.*
  - `FunnelServiceTest`: la inserció segella `data_hora` al servidor;
    `pas` fora de l'enum → 400 (no 500).
  - `FunnelRepositoryTest` (H2): desa i llig per uid; l'ordre
    `data_hora ASC, id ASC` de la FR-6.
  - Appender (14 tests, patró B1) + `LogbackConfigurationTest` (parse
    DOM + pins 256/0/true/5000, FQCN, topic, `serviceName`).
- **PR 3 (consultes)**:
  - `FunnelQueryServiceTest`/controller: recorregut ordenat + desempat
    d'`id`; uid Desconegut → 200 + `[]`; resum 20/10/8/6 → 50,0/80,0/75,0;
    `ALTA_ERROR` amb denominador `FORM_SEND`; denominador 0 → `null`;
    1 decimal HALF_UP; pas amb 0 usuaris present.

### GREEN — implementació mínima

- **PR 2**: entity `FunnelInteraccio` + `FunnelRepository` +
  `FunnelService` + `FunnelController` (POST) + appender +
  `logback-spring.xml` + `application.yml`. `mvn verify` verd.
- **PR 3**: consultes de recorregut i resum (SQL d'agregació +
  càlcul de percentatges al servei, DT-7). `mvn verify` verd.

### REFACTOR — sense canviar comportament

Noms/DTO/javadoc; README del repo; suite reexecutada (verd).

---

## Decisions tècniques

### DT-1 — Microservei nou `funnel` (justificació 1 de l'enunciat)

**Decisió**: servei nou `Rosa-Vives-IA/videoteca-funnel` (9è
submòdul); no s'estén `movies` ni `logs`.

**Justificació**: els serveis existents ja tenen **domini propi** i cap
no desa interaccions d'usuari: `movies` (catàleg), `kafka` (events
`videoteca-events`), `notifications` (email), `logs` (logs d'**infra**
→ Elasticsearch, consumidor de topic, no dades de domini), `actors`
(consulta), `eureka`/`gateway`/`frontend` (suport). Estendre `movies`
barrejaria el domini del catàleg amb analítica d'interaccions (i
`movies` és l'únic consumer de lectura de `pelicula`/`genero`; afegir-hi
escritures d'analítica trencaria el «movies només lectura» de
`databases.md`); a `logs` el consumer d'ES no és dades de domini. El
servei nou reutilitza el **teixit B4/B1** (repo + submodule + Dockerfile
+ CI + hook): el cost d'afegir-ne un ja és conegut —és la mateixa
recepta de `logs` (B1) i d'`actors` (FR-4b).

**Descartades**: estindre `movies` (domini barrejat); estendre `logs`
(barrejaria infra/ES amb dades de domini); servei nou **amb BD
propia** (vegeu DT-2).

### DT-2 — MariaDB `videoteca` existent (justificació 2 de l'enunciat)

**Decisió**: la taula `funnel_interaccio` viu a la BD `videoteca`
existent, inicialitzada per `resources/mariadb/02-funnel.sql`.

**Justificació**: (a) el resum és un `COUNT(DISTINCT uid) GROUP BY
pas` — SQL trivial, no cal Elasticsearch; (b) reutilitza el
mecanisme d'init del compose (mount + `*.sql` al primer init), el
pool i **l'usuari `videoteca`** (cap credencial nova, NFR-4); (c)
`databases.md` ja documenta **una sola BD** de negoci; (d) `check-
compose`/topologia no canvien d'estructura, sinó a 16 files.

**Descartades**: Elasticsearch a `logs` (és infra d'observabilitat;
l'agregació per pas amb `COUNT DISTINCT` seria un patí a mesura);
BD/instance MariaDB separat (credencial + init + topologia noves per a
una taula); H2 emmarcat al servei (les dades viurien al contentor, no
a la BD del stack, i moriria amb ell).

### DT-3 — `data_hora` segellada al servidor

El registre porta «tipus, pàgina, data i hora» (L251): la **data i
hora** és el segell d'inserció al servidor (`DATETIME(3)`;
`NOW(3)`-style), no una dada que manda el client. Motius: el rellotge
del client no és fiable (descalibrat) i el segell al servidor estalvia
validació/normalització d'ISO-8601; la latència d'arribada (ms, xarxa
local) no distorsiona l'embut. **Descartada**: timestamp ISO al cos
del POST (superfície de validació + rellotge del client).

### DT-4 — `ALTA_ERROR` germà d'`ALTA_OK`

El flou lineal és `CATALOG_VIEW → FORM_OPEN → FORM_SEND → ALTA_OK`;
`ALTA_ERROR` és una **terminació branch** de `FORM_SEND`, no un pas
més de la cadena. Al llistat de `passes` hi consti amb el seu
`usuaris` i el seu `percentatgeAnterior` **amb el denominador
d'`ALTA_OK`** (`FORM_SEND`), a proposta del stakeholder (2027-01-02):
es reporta a part (recompte + % de `FORM_SEND`) sense entrar al
càlcul encadenat. Decisió humana.

### DT-5 — Port intern (sense port a l'host)

Com `logs`: tot el trànsit de dades passa pel gateway
(`/api/funnel/**`), per la qual cosa el servei **no publica port** al
compose (fila de topologia `(cap)`); el debugging directe es fa per
`docker compose exec`/logs. Decisió humana (el patró «port de
debug», tipus `movies` 8083, s'ha valorat i es descarta: la
verificació real és la del gateway). La JRE fa healthcheck `/dev/tcp`
(FR-10.4).

### DT-6 — Cadena de degradació de l'uid

`localStorage` → UUID en **memòria de mòdul** (mateixa pestanya) →
**deshabilitació**. Motius de `localStorage` vs cookie: l'uid només
necessita viatjar client → ruta → gateway (el servidor no necessita
reconèixer l'origen), i `localStorage` porta la persistència **entre
visites** (requisit de «reconstrucció del recorregut per usuari»); la
cookie afegiria una superfície ePrivacy sense benefici. Sense
`crypto.randomUUID` (navegadors antics) → no-op. Decisió: memòria
(degradació) sense storage alternatiu.

### DT-7 — Percentatges al servidor

El `percentatgeAnterior` el calcula el **servei** (1 decimal, HALF_UP,
`null` si el denominador és 0); la pàgina només el representa. Motiu: una
font de veritat (testejable al RED del PR 3) i el mateix nombre per a
qualsevol consumidor futur de l'endpoint. **Descartat**: càlcul al
client (dos llocs de veritat, test unitari perdut).

---

## Pla de PRs

| PR | Repo | Branch | Contingut | Gate |
|----|------|--------|-----------|------|
| **0** | infra | `feature/b3-spec` | SPEC-018 + memòria (`task_state` **v17**, current-state Cambio 5, decisions B3) | QA+DA sobre el document (METODOLOGIA §3.5, §4) + aprovació humana (§1.6, §3.6) |
| **1** | videoteca-funnel (nou) + infra | `feature/b3-repo` | Repo nou: matriu 7/7×3 + `ci.yml` + hook + `mvnw` + esquelet (app + `application.yml` + Dockerfile); **9è submodule** + gitlink d'infra | QA+DA (build + CI verd) |
| **2** | videoteca-funnel | `feature/b3-funnel-core` | `POST /api/funnel` (FR-5) + entity/repo/service + tests H2 + **appender 7è** (FR-10.3) — **TDD RED/GREEN/REFACTOR** | QA+DA |
| **3** | videoteca-funnel | `feature/b3-funnel-queries` | `GET recorregut` (FR-6) + `GET resum` (FR-7) + SQL d'agregació — **TDD** | QA+DA |
| **4** | frontend | `feature/b3-capture` | `useFunnel` (FR-1/FR-2) + 5 punts de captura + 3 rutes de servidor + helpers de `gateway.ts` | QA+DA (build + live POST) |
| **5** | infra + gitlinks | `feature/b3-integration` | `02-funnel.sql` + compose (FR-11) + ruta del gateway (FR-4) + gitlinks (funnel/frontend/gateway) + topologia **16 files** | QA+DA (`check-compose` + `check-memory-sync` + live 16) |
| **6** | frontend | `feature/b3-funnel-page` | `pages/funnel.vue` (FR-9) + enllaç al catàleg + **E2E live** (recorregut + resum amb dades reals) | QA+DA |
| **7** | infra | `feature/b3-closure` | `lliurement` B3 ✅ + README (comprovar el funnel) + informe de demos + memòria (Cambio, learnings, 00index, `task_state` **v18**) | QA+DA (lleuger) |

Notes de seqüència: el **submòdul** s'inscriu al PR 1 (precedent B1:
`videoteca-logs`, PR 2); l'esquema `02-funnel.sql` és d'`infra` i
arriba al **PR 5** (els PR 2-3 es verifiquen amb H2, R2/R3 del TDD);
els **bumps de gitlink** de `frontend`/`gateway` es fan al PR 5 i els
de `funnel` ja van al PR 1; la **pàgina** (PR 6) va després de la
integració per poder fer l'E2E contra l'stack real; gates §3.5 per PR
(QA+DA, verdicts al PR); `task_state`: v17 (PR 0) i v18 (PR 7).

---

## Risc i notes

- **R1 — Ordre dels `*.sql` a l'init**: `initdb.d` executa en ordre
  alfabètic; `02-funnel.sql` (0) va abans de `videoteca-simple.sql`
  (v). Les dues escriptures no tenen FKs entre sí → l'ordre no importa.
  Es verifica al PR 5 (AC-6) amb volum de part.
- **R2 — Volum existent**: el stack ja en marxa no rep la taula (init
  que només es fa un cop): aplicació manual documentada (FR-8.4) i provada
  als dos camins (AC-6).
- **R3 — Frontend sense harness de tests**: verificació de
  captura/pàgina = `npm run build` + live (precedent B2: `ci.yml` de
  frontend = gitleaks). La captura és client-side (`onMounted`/`onSubmit`),
  no hi ha SSR de la captura.
- **R4 — `crypto.randomUUID()`**: disponible en navegadors moderns
  (localhost i compose són contextos nits; navegadors 2022+). La
  cadena de degradació (FR-1.2) el recobreix.
- **R5 — Appender byte-lock**: font canònica gateway `8b7a371`
  (contracte SPEC-016 L167); el drift de **6 llocs de fixture**
  (`gateway` → `funnel` al test de l'appender) és **disseny de
  clàusula**, no sync trencada (learnings: «drift de sync per
  clàusula»).
- **R6 — `FORM_SEND` de submit invàlid**: es registra a l'inici de
  `onSubmit` (abans de la validació client): l'abandonament per
  validació queda visible a l'embut (cas documentat de FR-2.2).
- **Incerteses que romanen** (es tanquen amb el seu PR): (1) la
  reexecució manual de l'init al volum existent (R1/R2, PR 5);
  (2) `COUNT(DISTINCT uid)` a volum gran (eina de dev; índex
  `(pas)`; objectiu NFR-3, no mesurat); (3) el comportament de les
  rutes Nitro del subdirectori `server/api/funnel/` amb query GET
  (precedent `generos.get.ts`; import `../../utils/gateway`).

---

## Aprovació

- [ ] **Pendent** — aprovació humana de l'especificació (METODOLOGIA
  §1.6/§3.6) després del gate QA+DA del document sobre la **v1.0.0**. La
  **direcció d'arquitectura** ja esta aprovada pel stakeholder (chat
  OpenCode, 2027-01-02): DT-1..DT-5 + condicions (FR-1.2 degradació,
  NFR-1 aïllament, FR-7.4 percentatges, NFR-2 privacitat, FR-3 camí
  same-origin). L'aprovació **de l'especificació** és el que falta.
- v1.0.0 (2027-01-02): draft inicial — 11 FR, 6 NFR, 7 DT, 19 AC,
  matriu de traçabilitat B3→FR→AC, pla de 8 PRs (0 + sèrie 1–7).
  Direcció aprovada en chat pel stakeholder **abans** del draft (5
  decisions + 5 condicions, vegeu «Decisions aprovades» del Context).

---

## Referències

- `docs/enunciat-ud2.txt` — B3 L240-273 (sense tercers L244-245;
  rúbrica L248-260; exemple L262-272); repartiment L37; checklist de
  lliurament L333-339 («abans de lliurar: arrenca de zero, proves
  passen, mecanismes de B2, cap credencial»).
- `docs/lliurement.md` — B3 L165-172 («⏳ pendent» + comprovacions
  previstes); TDD de B1 i B3 L95-96; README (comprovacions alta,
  correu, logs, funnel) L216-217.
- `.memory/security.md` — entrada «Funnel (B3, futures)» L33-36.
- `docs/specs/SPEC-016-b1-logs-kafka-elasticsearch.md` — format
  d'especificació; **contracte de sincronia de les 6 còpies de
  l'appender, L167** (font canònica `8b7a371`); FR-4b (actors: sense
  port ni healthcheck).
- `docs/specs/SPEC-017-b2-millores-arnes.md` — arnès: scripts,
  workflows, `compose-topology` (15 files), ruleset `guard`.
- `.memory/architecture.md` — block `compose-topology`, regla de
  capes; `.memory/databases.md` — esquema, init, «movies
  l'únic consumidor» (DT-1); `.memory/decisions.md` — decisions del
  stack.
- `METODOLOGIA.md` — §1.6 (aprovació humana de la spec), §2 (TDD),
  §3.5–3.6 (gate QA+DA), §4 (workflow d'etapes).