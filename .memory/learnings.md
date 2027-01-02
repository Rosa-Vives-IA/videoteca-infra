# Aprendizajes — Videoteca

- **Verify bytes, not the display: NBSP als patterns d'edit (2027-01-01,
  SPEC-017, lot PR 0):** el fix de E1 (FR-4.3 «Abast del filtre»)
  «feia failure» i dos `grep` també perdien el fix — els patrons
  `oldString`/grep **copiats de la sortida renderizada** portaven un
  **no-break space**, mentre `od -c`/`cat -A` mostraven bytes nítids al
  fitxer. El retry per variants de l'edit tool (ignora quotes, dashes i
  espais tipogràfics) **ja aplicava** el fix però reportava l'error
  stale. Mateixa família el mateix dia: l'edició del changelog va
  fer failure perquè l'ancera té **2** espais d'indentació, no 3 — resolt
  per `sed` per nombre de línea. Lliçons: (i) quan una tool demostra
  failure, reverificar al disc (`od -c`, `cat -A`, `git diff`) abans de
  retomar; (ii) l'ancera d'un edit s'agafa de `cat -A`, no de la
  sortida renderizada. Hermana de la del md5 (còpia verbatim a bytes).

- **Query capture sense interns d'API: `ArgumentCaptor` sobre
  `ElasticsearchOperations.search` (2027-01-01, F5a, logs#4 `c0b7118`):**
  per pinjar la forma del query de `LogQueryService.findLogs`
  (trackTotalHits, sort desc, clàusules `term`, pageable) sense llançar
  consultes: Mock del seul `ElasticsearchOperations` (l'stub manual és viable amb un sol constructor: `LogQueryService(ElasticsearchOperations)`),
  `verify` implícit times(1) + `getValue()` per 1-cop i `times(4)` +
  `getAllValues()` per a l'ordre. Fets **javap** (commons 4.1.2 /
  SD-ES 6.1.2 / ES-java 9.4.8): `Pageable.getPageNumber()/getOffset()`
  (**`getPage()` ja no hi és**), `BaseQuery.getTrackTotalHits():
  Boolean`, `NativeQuery.getSortOptions()`, `TermQuery.field()/value()`,
  `SortOrder.Desc`. Verd de bon dia (guard, no RED): la compensació
  legítima és la **taula de mutacions del DA** (4/4 mutacions: treure
  `withTrackTotalHits` → failure net; `Desc→Asc`; swap `addClause` →
  ordre invertit; treure `isBlank` → clàusola buida). Precedents de
  guard verd: `LogDocumentMappingTest`, `LogbackConfigurationTest`.
- **Còpia verbatim verificada a bytes, no a l'ulls (2027-01-01, F5a):**
  `esNoDisponible` (579 B) es copia verbatim del test base i el write
  del fitxer es **truncà** en un moment (el mètode base va estar en
  risc). Verificació final: 579 B + MD5 `26ddf5c7…` + `git diff` 0
  contra la base (DA: «el trap del write truncat no va comptar»).
  Lliçó: quan un write reuse contingut verbatim d'un fitxer existent,
  provar MD5/diff — no només l'exit de `mvn`.
- **commons 4.x: `Pageable.getPage()` ja no existeix (2027-01-01, F5a):**
  Spring Data commons 4.1.2 exposa `getPageNumber()`/`getOffset()`; el
  `getPage()` de generacions anteriors ja no hi és. Regla: `javap` a la
  jar del `~/.m2` **abans** d'escriure el pin (mateix protocol de
  verificació que la matriu kafka-clients).
- **`driver-class-name: org.mariadb.jdbc.ClientDriver` mata el live-boot
  d'actors (2026-12-30, gate actors N2 — fix `ca4d152`):** el
  `application.yml` de actors portava la classe **legacy** del driver de
  MariaDB (`ClientDriver`); a producció només hi exposa
  `org.mariadb.jdbc.Driver` → context mort a l'arrencada del live-boot D1
  (bug preexistent de B4, delatat pel gate). Efecte secundari
  demostratiu: els **11 logs del run mort ja havien arribat al topic** —
  l'appender (independent del datasource) publicava abans que el context
  morís. Lliçó: el live-boot D1 d'un producer nou cuina amb la **config de
  compose** (datasource resolvable `mariadb`), no amb overrides ad-hoc.

- **F5 (StatusManager): l'AsyncAppender apila status ERROR en silenci
  (2026-12-30, DA gateway PR #2; mesurat al PR 9):** amb broker caient,
  cada `send()` que peta afig un `addError` al `StatusManager` de
  l'AsyncAppender — **sense línia al log** (silent). Safe: la promoció a
  fatal de Boot 4 només es dispara **un cop**, durant la init de logging
  (`reportConfigurationErrorsIfNecessary`). Però el creixement **no
  s'està acotat**: taxa medida als live-boots degradats = **351** status
  (kafka, ~50 s) i **361** (notifications, ~50 s). Palanca per acotar-ho:
  **`statusListener` al `logback-spring.xml` de cada servei** (per
  servei), **no** l'appender — l'appender és **byte-lock als 6 repos**
  (L167) i qualsevol canvi es propagaria a 6 cops. Observacional per
  disseny: PR 9 mesura (AC-12) i documenta; cap test nou, cap canvi de
  compose.

- **D1 in-suite: el context test carrega l'XML i demostra la no-promoció
  (2026-12-30, gates kafka+notifications):** kafka
  (`KafkaServiceApplicationTests`) i notifications
  (`NotificationsApiIntegrationTest`) tenen @SpringBootTest → al GREEN
  carreguen `logback-spring.xml` → l'appender s'atura a la init de
  logging → `kafka` (alias de compose) no resol al host de test →
  `KafkaException` al ctor → catch de `start()` → **`addWarn`** (no
  `addError`) → Boot 4 **no** el promou a fatal → context sobre-viu
  (kafka 15/15, notifications 97/97). Evidència temporal (DA): WARN
  422 ms després del bootstrap del context, mateix thread `main`. Tanca
  el gap N4 (gateway) per a aquests dos; **movies i eureka romanen
  sense context test** (D1 només unit + live-boot). I l'appender de
  test no pot ser un mock: és el Spring Boot Test logging system real.

- **Live-boot D1 per espècie: NXDOMAIN vs dead-but-resolvable (2026-12-30,
  DA N4 — gates kafka/notifications/eureka):**
  - **Sense @KafkaListener** (gateway, movies, eureka):
    `KAFKA_BOOTSTRAP_SERVERS=kafka-mut:9092` (NXDOMAIN) → WARN
    `productidor no creat` + `Started …` — la recepta clàssica. Matís
    movies: el datasource `mariadb` hardcoded mata el context en bridge
    aïllat (`UnknownHostException`) → **cuinar el live-boot sobre
    `--network videoteca-infra_default`**.
  - **Amb @KafkaListener** (kafka, notifications): el `ClassicKafkaConsumer`
    de kafka-clients 4.x resol el bootstrap **al constructor**
    (`ClientUtils.parseAndValidateAddresses` → `No resolvable bootstrap
    urls`) → amb NXDOMAIN el consumer de servei mata el context
    (`KafkaListenerEndpointRegistry.start` → `Application run failed`,
    exit 1) **abans** del `Started`. Recepta: **broker
    mort-però-resoluble** `127.0.0.1:1` → producer de l'appender
    construït, `send()` → `TimeoutException` → `addError` post-init
    (safe), listener reintegra metadata en fons, `Started …` + exit 124.
    Demostrat dos cops (kafka + notifications).
  - Efecte secundari dels runs degradats: **creixement d'status ERROR**
    de l'AsyncAppender (351 kafka / 361 notifications en ~50 s) — safe
    (send-time `addError`, la promoció no es re-executa) però cal
    saber-ho per a run llargs.

- **Matriu kafka-clients per productor — TANCADA (2026-12-30, gates
  PR 7+8):** gateway 4.1.2 (parent 4.0.9) · kafka 4.1.2 (parent 4.0.9) ·
  movies 4.2.2 (parent 4.1.2) · notifications 4.2.2 (parent 4.1.2) ·
  eureka 4.1.2 (parent 4.0.9, confirmat al gate) · actors 4.2.2 (parent
  4.1.2, via `spring-boot-starter-kafka`). El TDD de cada productor
  cobreix **la seva** versió (les dues branques de robustesa ja pinjades:
  ctor `KafkaException` + `TimeoutException` síncrona).

- **Drift de sync per clàusula (2026-12-30, DA N2 — gates movies+):**
  el byte-lock de la spec (L167) cobreix **appender +
  `JsonContractTest`** només. `KafkaLogbackAppenderTest` porta 6 llocs
  de fixture renovats (`gateway`→`<servei>`) — **dissene de clàusula**,
  no sync trencada; i el `gateway` residual del JCT és input
  autodefinit pel test (el byte-lock el obliga a romandre). Qui synci
  per fitxer ha de saber que el drift dels 6 llocs és esperat.

- **El 5t camp `exception` té contrapartida de runtime (2026-12-30, DA
  R7 del gate kafka + R7 del de notifications):** el probe
  `POST /api/messages` sense `payload` del gate de kafka va coser
  **els dos consumidors** de `videoteca-events` (6 ms
  d'escarafall): kafka ×1 (20:27:04.159) + notifications ×1
  (20:27:04.165) van publicar el seu `Backoff … exhausted` amb **5
  camps** al `videoteca-logs`. Els recomptes de wire són **mòbils** (el
  topic és compartit i flueix mentre els productors viuen) — tractar-los
  com a magnitud, no com a assert.

- **502 en el frontend = el gateway no tiene instancia upstream.** El
  frontend convierte cualquier fallo al llamar al gateway en un 502
  "Gateway no disponible" (`server/api/movies.get.ts`). El 503 real viene del
  gateway cuando la ruta `lb://` no resuelve ninguna instancia en Eureka.
  Causa típica: el microservicio no está en `docker-compose.yaml` (no arranca
  y no se registra) o su `spring.application.name` no coincide con el id de
  la ruta.
- **La clave de Eureka debe ser camelCase `defaultZone`** en el map
  `service-url`: el cliente la busca literalmente; `default-zone` no encaja y
  el registro cae a `localhost:8761`.
- **Dentro de Docker Compose no se usa `127.0.0.1` para alcanzar otros
  servicios**: se usa el nombre del servicio (p. ej. `mariadb:3306`,
  `eureka:8761`, `kafka:19092`). El binding `127.0.0.1:3306:3306` del host no
  impide la comunicación entre contenedores de la misma red.
- **Hibernate 6 mapea la columna `YEAR(4)` de MariaDB a `java.time.Year`**;
  Jackson serializa `Year` como número JSON (compatible con el tipo
  `anio_estreno: number | null` del frontend).
- **Imagen stale**: el gateway en ejecución llevaba una ruta a
  `movies-service` que ya no estaba en el `application.yml` actual — la
  imagen se había construido con código anterior. Al cambiar configuración de
  un servicio hay que reconstruir su imagen (`docker compose up -d --build <svc>`).
- **`ctx.mcp.transform` en OpenCode V2 ejecuta su callback de forma perezosa
  (2026-12-11, plugin `memoria-compartida`).** El callback no se dispara al
  registrar el transform durante `setup()`: se ejecuta solo cuando el registro
  MCP se consume, ya después de que `setup()` haya resuelto. No sirve, por
  tanto, para obtener la configuración de un servidor MCP en el arranque de un
  plugin. Solución verificada: leer `opencode.json` (o `.jsonc`/`.json5`) de
  disco, buscar `mcp.servers["<nombre>"]` en la ubicación y en los directorios
  padre, y arrancar el servidor con el mismo `command`/`cwd`/`MEMORY_ROOT`.
  Evidencia: en `opencode.log` no aparece `failed to load plugin` para
  `memoria-compartida` tras el cambio, y se arrancó un proceso hijo del
  servidor `shared-memory` con `MEMORY_ROOT=…/videoteca/.memory` correcto.
- **Placeholder de Spring: el separador és `:`, no `:-`** (2026-12-15).
  `${NOTIFICATIONS_MAIL_RECIPIENT:-habol31877@celebgp.com}` (estil shell)
  NO porta default buit sinó que agafa tota la cadena com a valor per
  defecte — inclos el guionet: el recipient resultant fou
  **`-habol31877@celebgp.com`**. Matís: el listener de Kafka
  crida `OutboundNotificationService.send(...)` directament (no passa per
  `@Valid @RequestBody` del controller), per la qual cosa la validació
  `@Email` de `OutboundSendRequest.to` no s'executava i el valor erroni va
  arribar a Mailpit. Correcció: `${VAR:defecte}` (un sol `:`). Verificar
  sempre el recipient al llistat outbound / a Mailpit, no només el `SENT`.
- **Fitxers de `server/api/` en subdirectori: el relatiu s'endinsa un
  nivell més** (2026-12-15). `server/api/movies/generos.get.ts` ha d'importar
  `../../utils/gateway` (no `../utils/gateway`): el build de Nitro va petar a
  `npm run build` amb `RollupError: Could not resolve "../utils/gateway"`.
  Els arxius a l'arrel de `server/api/` (com `movies.post.ts`) usen `../`.
- **Constructor `protected` d'una entity JPA no s'usa d'un altre paquet**
  (2026-12-15). `MoviesService.crear()` feia `new Pelicula()` i el
  constructor sense arguments és `protected` (JPA) → compile error
  `Pelicula() has protected access`. Solució: constructor de creació públic
  `Pelicula(titulo, sinopsis, anioEstreno, duracionMinutos, generoId)` i
  id generat per `@GeneratedValue(IDENTITY)`. Truc per estalviar build:
  compilar localment amb `docker run --rm -v …:/build -v ~/.m2:/root/.m2
  maven:3.10-eclipse-temurin-25 mvn -q -DskipTests compile` abans del
  `docker compose up --build`: si compila en 30 s, l'etapa de Maven del
  Dockerfile també compilarà (les capes de dependències ja van en cache).
- **Payload amb `null` = email mort: `Map.copyOf` reventava el listener**
  (2026-12-15). Un d'alta amb any/duració/sinopsis buits deixa
  `anio_estreno: null`, `duracion_minutos: null`, `sinopsis: null` al
  payload de l'event (`MovieEventPublisher` feia `put` amb nulls). Els records
  de notifications invariant feien `payload = Map.copyOf(payload)` i
  `Map.copyOf` **rebuta tots els valors no-nuls** → `NullPointerException` al
  constructor. A `InboundNotification` (línia 43) el NPE a `receive()` moria
  el listener **abans** de `notifyMovieAdded` (l'email ni s'encarava
  d'arribar al service). A `OutboundNotification` (línia 55) el NPE era a
  `send()` en construir el record `pending`, **fora** del try/catch
  d'`attemptDelivery` → no es persistia ni `SENT` ni `FAILED`. El
  `DefaultErrorHandler` de spring-kafka reintentava el mateix missatge ~10×
  (backoff ~500 ms) i el llançava (`... exhausted for videoteca-events-0`):
  **pèrdua silenciosa** (inbound persistit —el repo és en memòria i el
  `@Transactional` no-op—, zero outbound, zero mail a Mailpit). Correcció
  dual: (a) als dos records
  `Collections.unmodifiableMap(new LinkedHashMap<>(payload))` (admet nulls i
  immutables); (b) `MovieEventPublisher.putIfNotNull` omite els camps
  opcionals absents. Diagnostics: mirar `docker logs` del listener
  («Evento Kafka recibido» repetit + `exhausted`) i `/notifications/outbound`
  buit, no només Mailpit. Trap: hi ha una còpia legacy
  `services/notifications/` (`cat.politecnicllevant.videoteca`) **fora del
  compose**; el viu és `notifications/` (`com.videoteca.notifications`).
- **Gateway stale en recrear un servei: 500 + SERVFAIL** (2026-12-15). En
  recrear `movies-service` (container nou, IP nova), el gateway va seguir
  amb la instància vella a la cache del LoadBalancer → `POST /api/movies`
  500 (`io.netty...DnsErrorCauseException: Query failed with SERVFAIL`)
  durant ~1-2 min. El mateix POST de després tornava 201 sense canviar res.
  Solució: esperar la refresca de la cache o `docker compose restart gateway`.
- **Kafka UI (Alpine) no té `bash`: el `/dev/tcp` no serveix** (2026-12-18).
  El healthcheck `bash -c 'exec 3<>/dev/tcp/…'` és el dissenyat per a les
  imatges `eclipse-temurin:25-jre` (Ubuntu, bash sí). `provectuslabs/kafka-ui`
  és **Alpine** (`/bin/sh: bash: not found`, exit 127) → el contenidor
  s'estancava en `health: starting` (failingStreak creixent) si bé la UI ja
  funcionava (hi ha `wget` i `nc`, no `curl`). Solució: healthcheck HTTP
  `wget -qO- http://127.0.0.1:8080/actuator/health`. Truc: el nom de la
  imatge ja **no** és `provectus/kafka-ui` sinó **`provectuslabs/kafka-ui`**
  (l'API de Docker Hub de `provectus/…` dóna 404 "object not found"); i per
  triar tag: `hub.docker.com/v2/repositories/provectuslabs/kafka-ui/tags`
  (l'últim etiquetat és v0.7.2; el paràmetre `ordering=` de l'API també
  dóna 404). Informe: `docs/informes/2026-12-18-kafka-ui.md`.
- **Compose build context inexistent (2026-12-26):** tras reconstruir el repo
  `infra` sin `microservices/` ni `services/`, el `docker-compose.yaml`
  refería contextos que no existían y faltaban Dockerfiles de `movies` y
  `notifications`. Comprobación previa obligatoria: `docker compose config`
  y `ls services/*/Dockerfile` antes de levantar. Corregido apuntando a
  `services/eureka|gateway|kafka|movies|notifications|frontend` y creando
  los dos Dockerfiles faltantes (patrón multi-etapa Maven idéntico al resto).
- **Java `public record Xxx` en fichero `XxxDto.java` falla la compilación**
  (2026-12-26): Java exige que el nombre del tipo público coincida con el
  del fichero. Se renombraron los ficheros eliminando el sufijo `Dto`.
- **`GatewayApplication`/`EurekaApplication` referenciando clases
  inexistentes** (2026-12-26): `SpringApplication.run(XxxServiceApplication.class)`
  cuando la clase se llama `XxxApplication` → corregido a la clase propia.
- **Gateway 503 "No servers available for service: movies"** (2026-12-26):
  `movies-service` no estaba registrado en Eureka porque carecía de
  `spring-cloud-starter-netflix-eureka-client` en el `pom.xml` y de la URL
  `EUREKA_CLIENT_SERVICEURL_DEFAULTZONE`. Sin el cliente Eureka no se registra,
  el gateway no resuelve `lb://movies` y devuelve 503 (el frontend lo ve como
  502 "Gateway no disponible"). Corregido añadiendo el cliente Eureka y
  reiniciando el gateway para refrescar la caché del LoadBalancer.
- **movies-service conectaba a `localhost:3306` en vez de `mariadb`** (2026-12-26):
  `application.yml` usaba `${DB_HOST:localhost}` sin que `compose` inyectara
  `DB_HOST`. Dentro de Compose se debe usar el nombre del servicio
  (`mariadb`), nunca `127.0.0.1`. Corregido añadiendo `DB_HOST: mariadb` al
  compose y `server.port: 8083` para que coincida con el puerto mapeado.
- **movies-service mapeaba a tabla `movies` inexistente** (2026-12-26): el
  esquema BD usa `pelicula`/`genero` (Sakila simplificado). Se reescribió
  `movies-service` al esquema correcto: entidad `Movie` → `pelicula`, nueva
  entidad `Genero` → `genero`, `MovieResponse` con `genero_nombre` resuelto
  por join JPQL, y `MovieController` con `GET /api/movies/generos`.
- **Dos plugins OpenCode fallaban al cargar** (2026-12-27): `opencode.log`
  mostraba `WARN "failed to load plugin"` para ambos.
  1. `opencode-md-memory-v1`: `Cannot find module './core.mjs'` — el archivo
     `core.mjs` faltaba en el directorio del plugin (index.ts importa 17
     símbolos desde él). Se creó
     `.opencode/plugins/opencode-md-memory-v1/core.mjs` con
     MemoryMcpClient, extractKeywords, sanitizeProjectId, buildRecallBlock,
     buildTranscript, analysisPrompt, parseAnalysisJson, appendUpdate,
     titleSimilar, lastUserMessage, turnStats, withTimeout, clip,
     CATEGORIES_ES, CATEGORY_TO_MCP, MCP_TO_ES.
  2. `movies.ts`: `Cannot find package 'mariadb'` — la dependencia npm no
     estaba instalada. Se creó `.opencode/package.json` con `mariadb` y se
     ejecutó `npm install` en `.opencode/`.
   Evidencia: `node --check core.mjs` → OK; `require('mariadb')` → OK.
- **MCP servidor movido a `.opencode/mpc/`** (2026-12-27): el servidor MCP
  `shared-memory` (`server.mjs` + `store.mjs`) se trasladó de
  `.opencode/plugins/opencode-md-memory-v1/memory/` a
  `.opencode/mpc/`. Se actualizó `opencode.json` (command →
  `.opencode/mpc/server.mjs`) y el script `mcp` de `package.json`.
  Evidencia: `tools/list` desde `.opencode/mpc/server.mjs` devuelve las 5
  herramientas (memory_search, memory_list, memory_read, memory_write,
  memory_update).

- **Transición Mailpit → Mailgun (2026-12-27)**: Reemplazado el servicio `mail` (Mailpit `axllent/mailpit:v1.35.1`, SMTP puerto 1025) por Mailgun HTTP API. Todas las credenciales y el destinatario ahora vienen desde variables de entorno `.env`: `MAILGUN_API_KEY`, `MAILGUN_DOMAIN`, `MAILGUN_FROM`, `NOTIFICATIONS_MAIL_RECIPIENT` (valor por defecto: `yedan12938@obcma.com`). El servicio `OutboundNotificationService` ahora usa `MailgunSender` (llamada HTTP `POST https://api.mailgun.net/v3/{domain}/messages`) en lugar de `JavaMailSender`/`SimpleMailMessage`. Fallos de envío son best-effort: nunca lanzan excepción, el registro persiste con `status=FAILED` y mensaje sanitizado.

- **Alta de película + email (2026-12-27)**: La causa raíz del error al crear película era que `movies-service` carecía de endpoint `POST /api/movies`, repositorios, servicios y `MovieEventPublisher`. Se implementó la capa completa: `MovieController` (POST + 201) → `MoviesService.crear()` (valida género, persiste `Movie`, llama a `MovieEventPublisher`) → evento `MOVIE_ADDED` publicado a `kafka-service:8081/api/messages` → consumido por `KafkaConsumerListener` en `notifications` → `OutboundNotificationService.send()` mediante Mailgun API → email a `NOTIFICATIONS_MAIL_RECIPIENT`. Key fix: `MovieEventPublisher` usa `HttpClient JDK` con timeout 5 s, best-effort (si falla, la película ya quedó guardada; solo se registra warning en log).

- **Constructor `protected` entity JPA en movies-service (2026-12-27)**: `Movie` entity tiene constructor protegido por defecto de JPA; `MoviesService.crear()` usaba `new Pelicula()` → compile error `Pelicula() has protected access`. Solución: constructor público `Pelicula(titulo, sinopsis, anioEstreno, duracionMinutos, generoId)` con `@GeneratedValue(IDENTITY)` para el id.

- **JPQL join con constructor en PeliculaRepository (2026-12-27)**: Se añadió `listarConGenero()` usando `new cat.politecnicllevant.videoteca.dto.MovieResponse(...)` en la query JPQL para resolver `genero_nombre` via join `Pelicula × Genero`, en lugar de solo `genero_id`. Esto coincide con la convención de arquitectura y el tipo esperado por el frontend.

- **Eureka client es obligatorio para lb:// routes (2026-12-27)**: Agregado `spring-cloud-starter-netflix-eureka-client` a `movies-service pom.xml` y `gateway pom.xml`. Sin el cliente Eureka, `movies-service` no se registra, el gateway no resuelve `lb://movies` y devuelve 503 (frontend lo ve como 502 "Gateway no disponible"). La BOM `spring-cloud-dependencies 2025.1.4` gestiona versiones compatibles.

- **Gèners no s'arriben a carregar a `/nova-pelicula` sense refrescar + error CORS (2026-12-28)**: `nova-pelicula.vue` crida al gateway directament des del navegador amb `$fetch(getGatewayUrl() + '/api/movies/generos')`. `gatewayUrl` és una configuració de servidor (`runtimeConfig` privada), no exposada al client, així que el navegador fa una petició cross-origin a `:8090` i el gateway no retorna `Access-Control-Allow-Origin` → error CORS "missing allow origin" i els gèneres no s'arriben a carregar (només apareixen tras refresh, que ho res via SSR). Fix: crear l'endpoint de servidor `server/api/movies/generos.get.ts` que crida al gateway per dalt del servidor (muntant el patró de `movies.get.ts`, import `../../utils/gateway` per estar en subdirectori) i afegir `fetchGenresFromGateway()` a `server/utils/gateway.ts`. `nova-pelicula.vue` ara fa `$fetch('/api/movies/generos')` (misma origen, sense CORS) mantenint la key dinàmica `useAsyncData` + `watch(route.path)` per recarregar en navegació client. Build de Nuxt OK (`routes/api/movies/generos.get.mjs` generat).

- **Notifications no enviava emails: codi SMTP antic + fallos de compilació Maven (2026-12-28)**: El contenidor `notifications` portava una imatge del 7 de nov amb JavaMail SMTP (faltava servidor SMTP tras Mailpit). El codi font ja tenia `MailgunSender` (HTTP API) però no es desplegava. Fix de compilació (3 errors): (1) `GlobalExceptionHandler` usava DTOs del paquet `dto` sense importar-los — afegits 5 imports. (2) `KafkaConsumerListener.parse()` llança `JsonProcessingException` no declarat — afegit `throws JsonProcessingException`. (3) `@ConfigurationProperties` de `MailgunProperties`/`KafkaProperties` no es registrava com a bean — afegit `@EnableConfigurationProperties(...)` a `NotificationsApplication.java` i el bloc `mailgun` es va moure a `notifications:` en `application.yml` (el prefix era `notifications.mailgun`, no `spring.mailgun`). `mvn package` OK i `docker compose up -d --build notifications` desplegat. Result: emails retornen `FAILED` amb "Fallo de envío de email" (Mailgun 401 per credencials `.env` invàlides). El codi funciona; cal credencials Mailgun vàlides.

- **`Map.copyOf` a Java 25 reventava amb payloads buits — i l'esdeveniment es menjava sol (2026-12-28)**: Reaparició del NPE del 2026-12-15 (`failure/3b6cc121…`) ara amb stack trace complet: `Map.copyOf` → `Map.ofEntries` → `ImmutableCollections$MapN.<init>` → `Objects.requireNonNull` → **NPE** (`InboundNotification.java:43`). `MovieEventPublisher` feia `put("sinopsis", null)` per als camps opcionals buits; el listener capturava l'error, feia `log.error(…: null)` i **continuava** (l'offset s'blocava igual) — per això Kafka mostrava lag 0 però zero outbound i zero email. Fix: `Collections.unmodifiableMap(new LinkedHashMap<>(payload))` als dos records + `putIfNotNull` al publisher. **Trampa:** al començament semblava que el consumer no funcionava (lag 0, cap email) però en realitat ja rebia l'event i tomes l'error; el que portava a confusió era que el log de l'error deia «null» sense context.
- **`application.yml` de notifications: `server:`/`eureka:` indentats dins de `spring:` (2026-12-28)**: El YAML seguit `eureka.client.service-url.defaultZone` per terra: `server:` i `eureka:` estaven a l'atzar sota `spring:`, per tant eren `spring.server.port` i `spring.eureka.client.*` — claus que no existeixen. El client Eureka feia fallback a `http://localhost:8761/eureka/` i NOTIFICATIONS **desaparella del registry**. L'env var `EUREKA_CLIENT_SERVICEURL_DEFAULTZONE` estava posada pero **no n'era prou** (el binding d'aquesta forma no re-tenia l'ona de default). Fix: treure `server:`/`eureka:` a columna 0 + **rebuild de la imatge** (`docker compose up -d --build notifications`) perquè el jar inclogui el `src/main/resources/application.yml` nou. Ensafat: `docker cp` d'un `application.yml` extern NO era suficient sense restart/posterior, i el que resol finalment és que el jar portés la config bona. Verificació: `GET :8761/eureka/apps` → GATEWAY, MOVIES, KAFKA, NOTIFICATIONS.
- **Mailpit substitueix Mailgun al stack (2026-12-28)**: Decisió: SMTP local (contenedor `mail` = `axllent/mailpit:v1.35.1`, 1025/8025) en lloc de l'API HTTP de Mailgun. `MailgunSender` reescrit amb `JavaMailSender`/`SimpleMailMessage` (nom mantat: és només de la classe); `spring-boot-starter-mail` al pom; config `spring.mail.*` (host `mail`, port 1025, auth/STARTTLS off); del compose i `.env` es van esborrar `MAILGUN_API_KEY/DOMAIN/FROM`. Evidència: `curl :8025/api/v1/messages` → 2 × `SENT` a `rosavivesm@gmail.com` desant de POST `/api/movies` (directe i via proxy del frontend).

- **MariaDB no tenia init mount: BD buida en una màquina neta (2026-12-28)**:
  El compose muntava `mariadb_data:/var/lib/mysql` però **mai** s'hi muntava
  `resources/mariadb/` — és a dir, `videoteca-simple.sql` existia al repo però
  **res el carregava** (l'enunciat: «un fitxer que no s'executa no
  acredita el requisit»). En una màquina neta (l'ordinador del professor) el
  volum neix buit, l'entrypoint no troba `*.sql` i la BD queda **buida**. El
  `videoteca-simple.sql` de l'arrel era un duplicat byte a byte (6821 línies)
  que no referenciava res. Fix: mount `./resources/mariadb:/docker-entrypoint-initdb.d:ro`
  (l'entrypoint de MariaDB només executa els `*.sql` al primer init, amb el
  volum de dades buit). Verificat amb volum de part (`docker run` + volum
  nou): 5 taules, 1000 pel·lícules, 16 gèneres. Duplicat de l'arrel esborrat;
  `docker compose config` valida el bind.
- **No esborrar la branch head de la PR un cop merged — el professor
  mira els canvis per les branches (2026-12-28):** des del merge del PR #2
  es van esborrar del remote `origin/docs/bloc-a-closure` i
  `origin/bugfix/pipeline-e2e-mail` (infra) com a «neteja opcional». Però el
  lliurament s'avalua mirant **les branches al GitHub**: una branch esborrada
  = l'historial de canvis de la PR es torna opac. **Regla:** des del merge
  s'esborra només la branch **local**; la head del remote **es conserva**.
  Si un agent l'esborra: el tip es recupera del merge commit
  (`git rev-parse <merge>^2`) i es torna a pushar
  (`git push origin <sha>:refs/heads/<branch>`). Restauració feta 2026-12-28:
  infra `docs/bloc-a-closure` @ `ecb33e5`, `bugfix/pipeline-e2e-mail` @
  `e58bb3c`; notifications (`b9490ac`) i movies (`a37bc3e`) mai les van perdre.
- **Build artifacts stale DINS dels repos (2026-12-28, SPEC-015 B4) — tres
  espècies:** (a) kafka tenia `target/` **trackat** (19 fitxers, paquet legacy
  `com/videoteca/kafka`) i tres `.DS_Store` trackats (eureka/gateway/kafka):
  un `.gitignore` NO actua mentre els fitxers siguin trackats → cal
  `git rm -r --cached target` + `git rm .DS_Store`. (b) El `target/test-classes`
  d'actors tenia classes **pre-migració** `com.videoteca.actors`: el `mvn
  verify` aïllat va córrer 7 classes/61 tests (25 fantàsmes) — **esborrar
  `target/` abans del build aïllat** (mateix wipe per a kafka/movies/
  notifications). (c) `git submodule init | head -2` **mata l'init amb
  SIGPIPE** després de 2 registres (gateway/kafka/movies/notifications
  es quedaven a `-`): correr-lo sencer. Evidència: matriu 7/7 × 3, actors
  36/36 post-wipe, 7/7 registrats.
- **`.env.example` a només noms (2026-12-28):** el compose **no** fa
  `env_file:`; només interpola 5 variables (`${VAR:-default}`):
  `MARIADB_ROOT_PASSWORD/USER/PASSWORD`, `NOTIFICATIONS_MAIL_RECIPIENT`,
  `NUXT_GATEWAY_URL`. La plantilla anterior llistava 17 variables (12 mai
  llegides pel compose: `DB_*`, `SPRING_MAIL_*`, `EUREKA_*`, `KAFKA_*`,
  `PMA_*` estan fixades al bloc `environment:`) amb valors placeholder i un
  bloc `SPRING_MAIL` duplicat. Reescrita a 5 noms buits (els defaults viuen
  al compose) + README d'infra alineat.

- **§3.5 gate per PR — el PR logs #1 es va mergejar sense QA/DA
  (2026-12-30):** el pla B1 exigeix dos agents independents (QA +
  Devil's Advocate) amb verdicts al PR **abans del merge**
  (METODOLOGIA §3.5/§3.6); el PR #1 de `videoteca-logs` (merge
  `513ff05`) es va mergejar primer i el gate se li va haver de fer
  **retroactiu** — i els dos agents van trobar: QA
  PASS_WITH_NOTES (F1 Major: `level`/`service` sense
  `@Field(Keyword)` → `term("level","INFO")` mai matcha) + DA
  REJECTED (D1 CRITICAL: SD-ES 6.1.2 arrossega
  `elasticsearch-java 9.4.8` (`compatible-with=9`) → l'ES 8.17.4 pin
  al compose contesta 400 → el context mor a l'arrencada; D2 camps
  `text` sense anotar; D3 trackTotalHits; D5 tombstone →
  `IllegalArgumentException` → 181 s de bloqueig; …). Fix PR #2 amb
  gate pre-merge. **Check ràpid de «commits directes a main» per
  repo:** `git log --first-parent --no-merges origin/main` → només el
  commit inicial (root) = tot ha entrat per PR (net als 8 repos;
  productors `master`, infra/logs `main`; els fills dels merges
  viuen al segundo pare).

- **DT-3 s'havia d'executar, no pressuposar: client ES 9.4.8 vs
  servidor 8.17.4 (2026-12-30):** Boot 4.1.2 / Spring Data ES 6.1.2
  arrossega `co.elastic.clients:elasticsearch-java:9.4.8`
  (`compatible-with=9`, imprès per
  `ElasticsearchTransportBase.JSON_CONTENT_TYPE`); el compose pinava
  `elasticsearch:8.17.4` → client 9.4.8 i servidor 8.x es contesten
  400 al `HEAD /logs` de creació d'índex → **el context Spring mor a
  l'arrencada**. Fix (PR 9): imatge
  `docker.elastic.co/elasticsearch/elasticsearch:9.4.8` + nota DT-3 +
  **`services/logs/README.md:15`** (N1: l'altre pin 8.17.4). Validat
  amb runtime real (DA): context arrenca, mapping `keyword`, 10.002
  docs exactes. Lliçó: tota matriu de compatibilitat d'una spec
  s'executa abans del pin, i els pins viuen a **dos** llocs (compose
  + README).

- **Test de mapping d'Elasticsearch sense ES (2026-12-30):**
  `SimpleElasticsearchMappingContext` + `MappingElasticsearchConverter`
  + `core.index.MappingBuilder.buildPropertyMapping(Class)` — el
  mateix builder que SD-ES usa en crear l'índex. Sense cluster: el
  RED prova camps **absents** del mapping (`expected: <keyword> but
  was: <>`) i el GREEN prova `keyword`. Va pinjar D2 sense haver
  d'encprendre Elasticsearch.

- **Logback appender: tres trampes del PR 3 gateway (2026-12-30):**
  (a) `AppenderBase.doAppend` té **catch propi d'`Exception`**
  (bytecode 1.5.38: `guard` + `exceptionCount` + `addError`) — un
  test que invqui `doAppend()` contra un producer que llança
  **passa igual**; cal invocar `append()` directe (mateix paquet).
  (b) `Level` és **classe, no enum**, en logback 1.5.x: `toString()`,
  no `name()` (compile error). (c) Dos brocles de broker mort
  distints: bootstrap **invàlid** (`127.0.0.1:portam`) →
  `KafkaException: Failed to construct kafka producer` al **ctor**
  (`start()` cuina → `producer==null` → `append()` no-op — pin de
  `startSenseBroker`); bootstrap **valid-but-dead** (`127.0.0.1:1`) →
  el ctor crema i `send()` llança `TimeoutException` **síncrona**
  («Topic … not found in metadata after 100 ms») — pin de
  `productorFalla`. Més: `ThrowableProxyUtil` viu a
  `ch.qos.logback.classic.spi` (no `pattern`) en 1.5.x.

- **XML: `--` dins d'un comment mata el parse (G1, gate gateway
  PR #2, 2026-12-30):** l'header de `logback-spring.xml` tenia un
  abastinaire de 76 `-` com a separador de títol. XML **no admet `--`
  enlloc d'un comment** → `SAXParseException` → `JoranException` →
  `IllegalStateException: Could not initialize Logback logging` →
  **l'app ni arrenca** (verificat amb el jar empaquetat, no amb
  l'entorn). Els `====` d'altra banda són lícits; només el de
  `-` el mata. Fix: separadors `====` + `LogbackConfigurationTest`
  (parse DOM + pins de valor 256/0/true/5000, FQCN, topic,
  serviceName, root). Lliçons: (i) tot XML de config mereix un test
  de well-formedness (el `logs` ja en tenia un; el gateway se n'heretarà
  als PR 4–8: **revisar els XML que en copiïn l'header**);
  (ii) Boot 4 promou a fatal l'ERROR-status de log afegit **durant
  la init de logging** (`LogbackLoggingSystem.reportConfiguration
  ErrorsIfNecessary`): host-dev sense DNS `kafka` + bootstrap
  unresolvable → `ConfigException` al ctor → `addError` → crash; a
  compose `kafka` sempre resol. Documentar: dev fora de compose →
  `KAFKA_BOOTSTRAP_SERVERS=127.0.0.1:9092` (listener EXTERNAL).

- **Boot 4 promo a fatal els ERROR de logback afegits durant la init de
  logging — D1 (2026-12-30, gate gateway PR #3):** kafka aturat a
  Compose = **NXDOMAIN** de l'alias `kafka` → el `KafkaProducer` resol
  el bootstrap al **constructor** (`NetworkUtils`) → `KafkaException`
  → catch de `start()`. Amb `addError`,
  `LogbackLoggingSystem.reportConfigurationErrorsIfNecessary` (s'executa
  **un sol cop**, dins `loadConfiguration`) el promo a
  `IllegalStateException` → crash-loop en cada restart. Fix (aprovació
  humana, option 1): `addWarn` — el WARN no es promou; `append()` és
  no-op (`producer == null`) fins al reinici (trade-off NFR-6
  documentat). L'`addError` del catch de `append()` (send-time) segueix
  sendo safe post-init: la promoció no es re-executa (live-boot A:
  broker mort, readiness 200). **Abast PR 4–8:** copiar l'appender i
  el test de **`6186ff0`/`8b7a371`**, no de `2d8357f`. Trampa
  col·lateral: el RED pinjava el substring «producteur no creat» quan
  el missatge de l'appender diu «productidor no creat» — un test que
  pot fallar per dues coses no demostra res; ajustar el pin i
  re-verificar el RED **abans** del push (amend al commit no publicat).

## B2 — millores de l'arnès (SPEC-017, 2027-01-01/02)

1. **`set -e` + subshell amb exit 1 esperat** (bateria movies): el guard
   replantat retorna exit 1 *per disseny*; dins d'un script `set -e`, el
   subshell que retorna 1 mata l'script sencer (la bateria va morir al
   segon pas). Lliçó: bateries amb exits mixtos esperats → sense `set -e`,
   o capturar l'exit dins el subshell amb `echo "exit: $?"` (patró kafka
   en onward).
2. **sed multilinea amb `s|A\nB||`** (Dockerfile de notifications): el
   pattern space de sed és per línia; el `\n` del pattern mai no fa
   match. Dos `s` ambidextriants van deixar el bloc NOU i l'ANTIC
   (COPY/RUN duplicats). Lliçó: edits multilínia → edit tool (anchor
   exact); sed és per a una línia.
3. **Typo `cii.yml` ×2** (bodies de PR de notifications i de frontend):
   mateixa taula, dues vegades. Lliçó: des d'haver escrit un body,
   re-LLEIXIP (fetch-replace) i grep dels noms de fitxer propis —
   mateixa disciplina que l'auditoria ~BT~ de PR 11.
4. **Resposta de `create_pull_request`: només `{id, html_url}`** — ni
   `number` ni `body`. Lliçó: el number es fa `html_url.match(/\/pull\/(\d+)$/)`;
   body/head/base es verifiquen amb `pull_request_read({method:"get"})`.
5. **Assignees**: ni `create_pull_request` ni `update_pull_request`
   exposem `assignees`; `issue_write({method:"update", issue_number,
   assignees:[…]})` sí (un PR és una issue). `get_me` → **rvives948**
   (compte personal del humà — el «compte personal del humà» de R2).
   **Convenció (humà, sess 2027-01-01): tot PR es assigna a rvives948.**
6. **Default branch de logs obsolet**: `feature/b1-logs-service` @
   `7ffac5a` (ancestre de B1) vs tronc real `main` @ `c0b7118` (gitlink
   d'infra + tots els merges). El PR base = `main`; el trigger `push`
   del ci.yml = `[main]`. Neteja: switch del default branch → PR 13.
7. **PyYAML 1.1**: `on:` d'un workflow es carrega com a boolean `True`
   (`safe_load`). Innocui a GitHub (parser propi), però tota validació
   python l'a nota — no és workflow trencat.
8. **Idioma dels READMEs**: 7 repos Java = castell; `logs` + `frontend`
   = català. La secció «CI i hooks» segueix l'idioma del README de cada
   repo (no de la sèrie).
9. **R3 tancat (logs)**: `mvn -B verify` = 19/19 tests, exit 0
   (rehearsal local + CI del PR). Cap fallback a `mvn -B test` fet servir.
10. **Truc ~BT~** (`String.fromCharCode(96)` + split/join): zero escapes
    dins template literals de `execute`; estès a tots els bodies de la
    sèrie (0 strays verifiés per read-back).
11. **CI de sèrie**: 8/8 check-runs `ci` verds a l'obertura (AC-2);
    logs 19:52:20→19:53:01. El gatega de la sèrie = aquest ci.yml per
    repo; l'àgregat d'infra (AC-16) seguC vermell fins als bumps de
    gitlink del PR 13 (disseny, no defecte).
12. **404/401 dels submòduls al runner — tres rondes i un secret
    (2027-01-01, PR 9 infra #12):** els dos workflows d'infra havien
    de clonar 8 submòduls **germans** al runner (datacenter). Tres
    firmes, tres diagnòstics:
    (a) checkout@v4 `submodules: recursive` → `Repository not found`
    (run 53192355626): el checkout mateix ja feia servir
    `AUTHORIZATION: basic` + github.token;
    (b) clone anònim (checkout pla + pas explícit) → 401 «could not
    read Username» (llindar de clons anònims de GitHub, changelog
    2026-10-19; actions/checkout#230/#2351);
    (c) extraheader «Basic» + github.token (push #1, run 53206392375)
    → `remote: Repository not found` 8/8: **el token de workflow és
    d'abast de repo** — els 8 submòduls són altres repos i el fan
    contestar 404 (anti-enumeració); l'anònim pur és 401.
    Fix: **PAT al secret `SUBMODULE_TOKEN`** (SealedBox/PyNaCl,
    recepta dels docs; PUT 201) + `AUTHORIZATION: Basic <b64>` al
    config GLOBAL (el `submodule--helper clone` el llegeix).
    Mesurat: anònic→401, base64-sense-esquema→401, «Basic…»→200;
    HTTP/1.1 i protocol.version=0 anònims **no** salten el repte
    (mesurat a les dues xarxes); 8/8 clons al PASS local (helper
    off, HOME sandbox). Final (head 918cd8c): sweep **9→0 verd**
    (run 53208620505); AC-7 negatiu al runner amb el plant (push #2,
    run 53208199219: `aws-probe.txt:1 [git]` exit 1); guard vermell
    per senyal real fins als bumps (AC-16, PR 13). Col·laterals:
    (i) `-e` mata la captura `out=\"$(cmd)\"; rc=$?` (cal
    `|| rc=$?`); (ii) el workflow contenia
    `\"AUTHORIZATION=***\"` literal (artefacte de redaction al
    write, hex-provat: 86 B amb `=***` mentre les lectures mostraven
    `$tok`) — anchors de `cat -A`/hex, mai de la sortida
    renderitzada; fix amb pattern chr-built; (iii) el «Persist
    credentials» de checkout@v4 és dins
    `if (settings.submodules)`: checkout pla no persistre res.

13. **Gate §3.5 del PR #12 (PR 9/15, secrets sweep)**: QA **PASS_WITH_NOTES**
    (comment `8292844740`) + DA **APPROVED_WITH_NOTES** (comment `8292909924`;
    reptes (a)–(g) ✅; R1–R3 reproduccions pròpies: exit 3 sense sortida →
    9→0 exit 0; `.env` no trackat git 0/dir 1; `-r -` sense `-f json` → FTL).
    Solapaments: QA F1 ≡ DA N5 (spec L205 `submodules: recursive` vs checkout
    pla + `SUBMODULE_TOKEN`) i QA F3 ≡ DA N2 (hook sense guard de jq).
    **0 blocking** → lot de fixes al **PR 13** (tal com ja els encaminaven
    els dos agents): N1 `sweep_pass` silencios si `rc≠0` i `$out` buit (1
    línia); F1/N5 sync L205 amb evidència d'aprovació (3 rondes + keep
    HTTPS+PAT); F3/N2 guard jq al hook; F2 README fixture (2 findings, no 1);
    N4 nota hooksPath al README; N3 test dedicat `--extra`; N6 allowlist;
    N8 `\n` final. N7–N9 INFO (consta). Tractament: comment `8292979573`.
    Decisió: **cap amend post-gate** (els verdicts pinjen `918cd8c`; el PR 13
    ja porta spec-sync + memòria + informe + gitlink bumps ×8). Merge amb
    `expectedHeadSha 918cd8c1e7dbb0ce…` + head remot preservat (f95dc9ab).

14. **L'artefacte del newline d'EOF en restaurar amb `sed`** (2027-01-02,
    demo RED PR 10 / AC-9): els marcadors de la demo es treien amb
    `sed -i '/^B2-PR10-RED-[123]$/d' AGENTS.md`, però `sed` reescriveix
    el fitxer **amb newline final** i l'`AGENTS.md` d'infra no el té —
    post-`sed` l'md5 `0b0c297c…` diferia de la referència `4276dcc9…`
    per 1 byte. La demo GREEN (4/4 denied, zero escritures) ni l'hit:
    l'md5 va romandre intacte. Lliçons: (i) la restauració neta d'un
    fitxer de git és `git checkout -- <fitxer>`, mai `sed`/`echo` per
    cuinar restauracions; (ii) després d'un `sed`, l'md5 no substitueix
    el `git diff` (poden divergir per 1 byte d'un artefacte que no és
    canvi de contingut).
15. **DT-4 resolt: `**/AGENTS.md` ja cobreix el path absolut** (2027-01-02,
    demo GREEN PR 10 / AC-9): el glob `**/AGENTS.md` del block
    `permissions` va denegar les **4 variants** (arrel, nested, `./`,
    absolut) amb el mateix `Permission denied: edit` (`permission.rejected`)
    — el match s'aplica al path resós, no a la forma literal. La clàusula
    DT-4 («si una variant passa, s'afegeix la que falti») **no salta**:
    cap tercera entrada deny. I el deny és quirúrgic (controls AC-11):
    `read` d'arrel i nested vius, `edit` d'un fitxer de control fora del
    patró viu, shell viva — la base `allow *` no s'averanya.
16. **Recuperació d'un fitxer de `/tmp` esborrat des de `opencode.db`**
    (2027-01-02, recover del queue de learnings): la neteja de `/tmp`
    va esborrar `b2-learnings-queue.md` (95 llinies, 13 items — el font
    de la sync de memòria del PR 13). Els continguts dels tool-calls
    originals (write/append/edit) sobreviuen a
    `~/.local/share/opencode/opencode.db`, taula `session_part`, columna
    `data` (JSON serialitzat amb `state.input.content` per a `write` i
    els scripts de shell per als appendings). Recepta: query
    `LIKE '%<nom-del-fitxer>%'` sobre `session_part`, ordenar per
    `time_created`, i **re-executar els scripts originals** contra el
    snapshot (`read` anterior, amb prefix de línia `N: ` a dedissorar).
    Comptàvem: 3 tool-parts (write + 2 heredocs) > 95 llinies exactes
    re-construdes + verificació de fidelitat (bytes 1-47 vs snapshot,
    comptes d'items). Lliçó: els arxius de treball que visquin més
    d'una sessió han de viure a `/tmp/opencode` (que hi són — el que
    s'esborra va ser una neteja d'altres framents antics) o millor a
    `.memory`/working dir; i si mai se'n va el fitxer, el DB el torna.

17. **El symlink buida el deny de nom** (2027-01-02, DA gate PR 10 T5,
    d-any a infra#13): `edit` a `AGENTS-link.md` (symlink → `AGENTS.md`)
    = **Edited**; el marcador va al **línia 99 de l'objectiu** i l'md5
    passà `4276dcc9…`→`ff7892cf…` (restaurat amb `git checkout` → md5 de
    referència). El glob `**/AGENTS.md` matcha el **nom resós** del path
    d'entrada, no resol l'enllaç: mateixa classe de residual que el shell
    (DT-4). Mitja al lloc: CODEOWNERS `*` + `require_code_owner_review`
    cuen qualsevol via al PR (el diff d'`AGENTS.md` és visible igualment).
    Lliçó: un deny de nom necessita o deny per target-resolution o
    cobertura per PR; el glob no n'és ni encara.

18. **AC-10b al viu: waiver d'autor vs bloqueig real del code owner**
    (2027-01-02, demo PRs #14–#16 d'infra, gate §3.5 PR 13): ruleset
    `require_code_owner_review: true` + CODEOWNERS `* @rvives948` (compte
    humà, R2) a `main`. Tres fets medibles:
    (a) **Waiver d'autor**: PR que toca `AGENTS.md` amb autor `rvives948`
    (l'únic code owner) i zero reviews mergega igual — #14 `c9bdb6c`
    (13 s after CODEOWNERS a `main`) i #15 `cc7a366` (6 s after; l'hipòtesi
    d'«avaluació stale» mor aqui). El requisit s'absorbeix quan l'autor ja
    és code owner (patró Decepticon ADR-0012: 150 PRs, 0 blocats).
    (b) **Bloqueig real**: #16 amb autor `RosaVivesM` (tercera identitat
    de l'org, admin, per ser author sense ser code owner) →
    `PUT /pulls/16/merge` → **405** «Repository rule violations found —
    Waiting on code owner review from rvives948»; `mergeable_state:
    blocked`; el botó «Merge pull request» desapareix del merge box (la
    cara visual del mateix 405). Quirk: raw REST PUT → 404 (familia
    `PUT /pulls/{n}`); el 405 canònic només via MCP `merge_pull_request`.
    (c) **Approval → merge**: `pull_request_review_write` (method=create,
    event=APPROVE, token = rvives948) → APPROVED 17:24:44Z →
    `blocked → unstable` (unstable = guard CI no-requerit, AC-16) → click
    UI de rvives948 → merge `e22580b` (`cc7a366`+`e26364c`), merged_by
    rvives948 17:26:29Z; remote head preservat (`f95dc9ab`). Trampa UI
    durant l'approval: «Start review» → Files changed amb sol «Viewed»
    (sense toolbar de review) — es resolia amb l'API o canviant de
    sessió. Verdict: AC-10b dues meitats; R2 «impossible o trivial» —
    trivial when autor = code owner; impossible no es dona. Residu a
    `main`: marcadors `B2-AC10B-DEMO{,2,3}` a `AGENTS.md` (neteja = PR
    futur o es deixen com a marca). Antecedents: AC-10a GH013 re-test
    post-merge (`ac10a-postmerge.txt`), AC-9 RED/GREEN transcripts.
19. **Dues trampes del GREEN #7: jq `index(.key)` rebla el context i el
    runner asserta exit, no sortida** (2027-01-02, check-compose.sh,
    PR 11):
    (a) **jq — context reblat per un pipe**: `select(($exempt | index(.key))
    == null)` — dins `index(…)`, `.key` s'avalua sobre l'entrada del pipe
    (l'array `$exempt`), no sobre l'entrada del select → `Cannot index
    array with string "key"`; jq mor a stderr i, **sense `set -e`**,
    `HEALTH_V` queda buit i el script continua com si mirés: la fixture
    reportava 2 de 3 tipus (healthcheck mort en silenci) i el compose viu
    l'error era harmless (tots tenen hc o excepció). El runner **no el
    cujava**: asserta exit codes i tots dos tenien el correct (bad:
    ports+images ja donen exit 1; good: 0 errors reals) — el va lliurar
    la demo manual AC-13 (3 línies, no 2). Fix: `. as $s` +
    `index($s.key)`. Lliçons: (i) tot jq dins `$(…)` sense `set -e` pot
    matar-se en silenci — mirar la sortida, no només l'exit; (ii) un
    runner d'exit-codes és **cega a un check mort** si el cas equivocat
    no muda l'exit.
    (b) **Apostrof dins d'un programa jq citat amb bash**: `s'espera`
    dins `jq -r '…'` exiga `s'\''espera`; el write va produir `s'\'"'"'…`
    i el programa resultante duia `s'''""espera` → la cadena jq es partia
    a la meitat (`bash -n` **no** ho veu: sintaxi bash vàlida, jq mor
    runtime). Fix: apostrof evitada (`host_ip=… ≠ 127.0.0.1`). Lliçon:
    `bash -n` no valida jq; tot apostrof a un programa bash-single-quoted
    és una trapa — o el `'\''`, o el treus.
    (c) **Fets empírics de v5.8.1**: `9200:9200` sol normalitza **sense**
    clau `host_ip` (el case «port sense host_ip» de FR-7.1.2, reportat
    com a `(sense)`), no com a `0.0.0.0`; `0.0.0.0:80:80` explícit →
    `host_ip: "0.0.0.0"` (també flag). Els 8 serveis build-only **no**
    reuen `image` sintetitzada (el check d'imatges els salta sol).
    Fallback NFR-2 verificat: `config` YAML → python3/PyYAML → jq →
    15 serveis. **Lacuna de spec** (QA gate #17, F1 LOW): FR-7.1.1 deia
    «fallback: `config` YAML → jq» — jq no parsea YAML de nativa — i
    NFR-2 no llista python3/PyYAML (bash+jq+compose v2+git). La
    implementació (YAML → python3/PyYAML → jq) és la correcta; la lacuna
    és de la spec: fix al tancament (PR 13).
20. **Gate §3.5 del #17: bypass long-syntax (DA N1 MEDIUM) i runner cec a
    check mort (N2)** (2027-01-02, check-compose.sh):
    (a) **N1**: una port amb `target` però **sense `published`** (long
    syntax, o short `"80"`) normalitza a `{mode, target, protocol}` —
    **sense ni `published` ni `host_ip`** — i el gate
    `select(.published != null)` el deixava passar («nét — 0 ports»).
    Però el runtime el **publica a port efímera** (`0.0.0.0:32768->80/tcp`,
    probe DA). Desempató el differential: l'**expose-only no consta a
    `ports`** (v5.8.1: `ports: null`) → tota entrada de `ports` és un
    mapping real → la regla bona és «tota entrada ha de tindre host_ip
    127.0.0.1», **sense filtre de published**. Probes: longport 0→1,
    short-80 0→1, expose 0→0, viu 13/13. Fixture #7c al runner. Lliçó:
    el gate d'un check el posa la **forma normalitzada** (provar abamb
    probes), no el camp que et conveu filtrar.
    (b) **N2**: M1/M2/M3 (mutar un check) **sobreviuen** al runner
    d'exit-codes (la fixture té 3 violacions; l'exit 1 els demana'n 1).
    Fix: 3 verificacions de resume per tipus al runner (5/0 → 9/0).
    (c) Verdicts: QA **PASS_WITH_NOTES** (`8312677150`) + DA
    **APPROVED_WITH_NOTES** (`8312743491`); F1≡N5 (PyYAML fora de NFR-2,
    «YAML → jq» impossible literalment) = lacuna de **spec** → fix PR 13;
    N3 (jq mort parcial = fals net) residu documentat al body; N4 `LATEST`
    case-sensitive (tag distint, literal FR-7.1.3); N6–N8 INFO (exemples
    stale, TDD dins §2, higiene). Check-run `compose: success` al propiu
    PR (AC-16 cuina).
    (d) **Tercera trampas del cicle (post-verdict, harness):**
    `jq -Rs --arg e body '{body: $e}'` no llegeix l'stream — passa la
    **cadena literal** `"body"` com a valor de `$e` i el payload surt
    `{"body":"body"}` (el comment de tractament del #17 es va publicar
    amb 4 caracters). `--arg` dóna valors **literalment**, no des
    d'un fitxer. Fix: `jq -Rs '{body: .}' < fitxer.md` (stdin cru).
    Read-back obligatori des del primer POST.
21. **Tres trampes awk/here-string/jq del check-memory-sync** (2027-01-02,
    GREEN PR 12):
    (a) `awk -F'|'` amb `| c | c |` (2 cel·les + `|` final) dóna **NF=4**
    amb `$4=""` — el check `NF < 4` (abans dels gsub) no le veia; i
    referenciar `$4` quan NF=3 **feia créixer NF a 4** (la fila malmesa
    passava sense ser vista) → check de cel·la buida (`$2||$3||$4 == ""`
    → MALFORMED) **després** de la skip d'header/separador.
    (b) Here-string **buit** `<<<""`: `read` retorna 0 i el cos s'executa
    una iteració amb tot buit + `grep -Fxq ""` casa la línia buida →
    fantasma «al block, no al compose» **sense nom**. Guard per `f1` buit.
    (c) `jq '[.services] | length'` compta **elements de l'array d'un
    sol objecte** → 1; el compte de serveis és `.services | length`
    (corbata = objecte, no array).
22. **El sed de la demo s'hava de COPIAR, no re-teclear** (2027-01-02,
    demo AC-15): al bloc d'evidència vaig re-teclear el pattern amb
    escaping d'herència de doble capa — `\"127\\.0\\.0\\.1:3001:3001\"`
    dins de senzilles → sed veu `\\.` (backslash literal + sinistre) →
    **no-op** → el «drift» sortia sincronitzat (exit 0, demo mentida).
    El sed del runner (`"127\.0\.0\.1:3001:3001"`) és el ver. Cosina amb
    la trampa `jq --arg` del #20: tot pattern que ja viu a un fitxer
    s'**agafa d'aquell fitxer** (`sed -n 's/…/'` extret o execució tal
    qual), mai es re-tecla de memòria.
23. **Cicle PR 12 — memory sync (FR-9)** (2027-01-02, infra #18):
    RED `0ccda3a` (10/3, exit 127) → GREEN `d7c9d02` (13/0) → carry
    `b598074` (sync PR 11 a bord, Rosa convention). Cas #8 amb drift
    **generat en calent** (sed del compose viu, mai fixture 300 l. que
    caduca en blanc; autoguard: sed no-op → #8 falla esbroncant) —
    desviació del tree L118/L430 ja codificada al RED + body; el lot
    del PR 13 el recull (família F1≡N5). NFR-5 amb **hash 3-punts** al
    runner (H_BEFORE/H_BAD/H_GOOD) + demo 15b (`d5ebe480…` abans/des).
    CI: `memory` verd des del PR 12 (fitxers d'infra, no gitlinks);
    `guard` vermell = AC-16. **Gate**: QA **PASS_WITH_NOTES**
    (`8313085586`, 10.926 B, 13 seccions; RED' reproduït a worktree
    `0ccda3a` 10/3 verbatim; cross-check 3 files del block = verbatim
    exemples spec; NFR-5 «sense cap escriptora» per grep; F1 LOW
    fixture + N1–N6 cosmètiques). Sèrie B2 infra: gates a #12/#13/#17/
    #18, quatre PASS_WITH_NOTES, zero blocking.
    (e) **DA** **APPROVED_WITH_NOTES** (`8313161545`, 10.334 B): bateria
    pròpia de **17 mutacions** — 15/17 cuinades (afegir/treure servei,
    imatge, port, **ordre** mail, `(cap)`↔ports, cel·la buida→MALFORMED,
    **NBSP que sobreviu al trim** `[ \t]`, duplicat, malmesa NF=2/NF=4,
    ghost, ephemeral, header sol, marcatges buits/sense → exit 2).
    2 escapats: `(captain)` (prefix) i header repetit (salt global).
    N1 **MEDIUM** (REFACTOR intracommit) + N2/N3/N4 LOW + N5/N6 INFO.
    (f) **Tractament** `6e79c3f`: N2 ports per conjunt (jq `sort` al
    canon + `tr|sort|paste` al block — la normalització no cega: port
    real 1026 → diff), N4 `(cap` → prefix tancat `(cap)` (`(captain)` →
    diff; `(cap)` legítim → compatible), N3 assert exit-2 al runner
    (13/0 → **14/0**); QA N2 (SHA carry `7d6380c`→`b598074`) → PATCH
    de body pre-merge. 6 probes + AC-14/15 re-check. Comment de
    tractament `8313203431` (3.056 B, read-back byte-identical).
    **Lot PR 13** (documental): DA N1≡QA N1 (REFACTOR), QA F1 (fixture
    estàtica tree L118/L430, spec-gap F1≡N5), + lot ajornat PR 10/11.
24. **`sweep_pass` false-clean: un scan cremat amb stdout buit passa
    com a «0 troballes» (2027-01-02, DA gate PR 13 / infra#19, N1):**
    `sweep_pass` feia `[]` davant del guard jq quan gitleaks sortia
    amb rc≠0 i stdout buit (crash del binari) → «0 troballes, exit
    0». El cosí: el lot ja l'havia assignat infra#12 (`8292979573`)
    al PR 13 i l'informe el donava «resolt» sense diff. Fix: branch
    de crash (violation «gitleaks exit 3 sense sortida») + cas
    **#4b** al runner (stub `exit 3` autònom; ROOT = scratch dir
    buit per cuinar-lo sol). Reproduït abans/des: script de HEAD +
    stub → «2 fonts → 0 troballes» exit 0; post-fix → violation,
    exit 1. Runner 15/0 → **16/0**; live sweep 9→0 intact. Lliçons:
    (i) el mode de fall més greu d'un sweep de secrets és la
    **falsa netesa** — cal distingir «0 troballes» de «l'anàlisi va
    morir»; (ii) un runner d'exits és cec a un check mort (germà
    del jq `index(.key)`, #19): el cas de mutació és l'únic que el
    cuina; (iii) `git show HEAD:script` + stub = reproducció
    abans/des en 30 s.
25. **L'informe donava el lot per «resolt» sense diff — i la taula
    de procedència mentia (2027-01-02, DA gate PR 13, N4 + REJECTED):**
    la taula de «lot de tractaments ajornats» de l'informe de tancament
    deia «documentat i resolt al PR 13» amb 8 files etiquetades «PR
    11·» que eren el lot del **sweep** (gate infra#12, comment
    `8292979573`, learnings #13); hi faltaven les files N1-sweep i
    PyYAML (infra#17, `8312810809`) i el fitxer per trobada. El DA el
    va caçar: REJECTED fonat en el lot, no en els tests. Fix: taula
    amb **procedència** (gate d'origen + comment de tractament +
    columna `Fitxer(s)`), files N1-sweep i PyYAML, i el lot **cuinat**
    al branch (N1+N2+N3+N5+N6 + memòria). Lliçons: (i) un assert de
    resolució necessita el **diff**, no la frase; (ii) la procedència
    d'un lot de gate s'anota en néixer, no en resumir-la; (iii) el
    «lleuger» del gate §3.5 de tancament no buida el deure: el PR
    nomenat el lliura.
