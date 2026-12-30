# SPEC-016 — B1: Logs per Kafka i Elasticsearch

| Camp | Valor |
|---|---|
| ID | SPEC-016 |
| Versió | 1.2.3 |
| Estat | **Approved** |
| Data | 2026-12-29 |
| Autor | — |
| Stakeholders | — |
| Fonts | `docs/enunciat-ud2.txt` (B1, 1,5 punts), `.memory/architecture.md`, `.memory/databases.md`, `docs/specs/SPEC-015-b4-repos-independents.md` (format) |

## Context

**B1 (enunciat, 1,50 punts):** centralitzar els logs de tots els
microserveis Java. Avui cada servei escriu a la seva consola (stdout, recollit
per Docker). Cal:

1. **Enviament (0,35):** cada microservei Java publica els seus logs en un
   **topic exclusiu**, diferent del topic d'esdeveniments `videoteca-events`.
   L'única excepció possible és el mateix `logs`.
2. **Format (0,20):** cada log és un JSON amb data i hora, nivell, servei,
   missatge i, si n'hi ha, l'excepció.
3. **Desament (0,55):** un microservei nou, `logs`, té repositori propi, es
   registra a Eureka, consumeix el topic i desa cada log a **Elasticsearch**.
   Elasticsearch és un contenidor del Docker Compose i **conserva les dades**
   quan es reinicia.
4. **Consulta (0,20):** un endpoint accessible pel gateway permet filtrar per
   servei i per nivell. Exemple: `GET /api/logs?service=movies&level=ERROR`.
5. **Robustesa (0,20):** si Kafka o Elasticsearch cauen, la resta de serveis
   continuen responent. `logs` no entra en bucle processant els seus propis
   logs.

### Diagrama del flux

```
cada microservei Java                   logs (SUB)                 Elasticsearch
(gateway, movies, kafka,          Kafka  ──────────────────►  consumer   ──────►  index
 notifications, eureka,          topic  «videoteca-logs»      (logback    (Spring Data   (8.x)
 actors)                        (appender                      appender    ES)
                                  Kafka)
                                     │
                                     │   gateway
                                     │   /api/logs/**  ──►  lb://LOGS
                                     │
    frontend  ◄── gateway  ◄─────────┘
```

### El que ja existeix (stack actual, 11 serveis)

| Servei | Eureka | kafka dep | Kafka appender |
|--------|--------|-----------|----------------|
| `gateway` | SÍ | No | No |
| `movies` | SÍ | No | No |
| `kafka` | SÍ | Sí (`spring-boot-starter-kafka`) | No |
| `notifications` | SÍ | Sí | No |
| `eureka` | No (és el servidor) | No | No |
| `actors` | No (fora del compose; al compose des del PR 9) | No | No |

Els 6 microserveis Java que cal cobrir són `gateway`, `movies`, `kafka`,
`notifications`, `eureka` i `actors` — aquest darrer **s'incorpora al
compose en aquest bloc** (decisió del punt 2.1 de la valoració; vegeu
FR-4b i Risks). El topic d'esdeveniments ja existeix
(`videoteca-events`); el topic de logs és `videoteca-logs`.

---

## Requisits

### FR (Functional Requirements)

#### FR-1 — Enviament de logs per Kafka (0,35)

Cada microservei Java (gateway, movies, kafka, notifications, eureka i
actors) publica els seus logs al **topic `videoteca-logs`** mitjançant un
**Logback appender** personalitzat (`KafkaLogbackAppender`).

**Definició de «topic exclusiu»:** `videoteca-logs` és el topic
d'observabilitat de tots els productors: hi publiquen tots els
microserveis, **no es crea cap topic per a cada servei**, i és
independent del topic d'esdeveniments `videoteca-events`. (La lectura
«exclusiu per a un sol emissor» seria l'inversa: és exclusivament de
logs.)

L'apartat d'enviament:
- Cada servei té un `KafkaProducer` propi (no Spring-managed, creat a
  `start()` de l'appender) que connecta a `kafka:19092` via la variable
  d'entorn `KAFKA_BOOTSTRAP_SERVERS`.
- L'appender és **fail-safe**: si el producer falla (Kafka caiguut, timeout),
  l'excepció s'empasta al `catch` del `append()` i el log va almenys a la
  consola. El servei no s'atura mai. Si el `KafkaProducer` **ni es pot
  crear** (`start()`, v. FR-6), el catch afegeix un **WARN** — mai un
  ERROR, que Boot 4 el promo a fatal durant la init de logging — i
  `append()` esdevé no-op fins al reinici (NFR-6).
- L'appender s'inicialitza **dins d'un `AsyncAppender` de Logback** (definint
  `queueSize=256`, `discardingThreshold=0`, `neverBlock=true`,
  `maxFlushTime=5000` al `logback-spring.xml`): el `send()` de Kafka no
  s'executa al thread que emet el log sinó a un thread worker de
  l'`AsyncAppender`. El paràmetre `neverBlock=true` garanteix que si la cua
  està plena, l'event es descarta sense bloquejar mai el thread del log.
- **Camp `service`:** cada `logback-spring.xml` defineix el nom com a
  paràmetre de configuració de l'appender (propietat `<serviceName>`):

  ```xml
  <!-- logback-spring.xml d'un servei (ex: movies) -->
  <configuration>
    <include resource="org/springframework/boot/logging/logback/defaults.xml"/>
    <include resource="org/springframework/boot/logging/logback/console-appender.xml"/>

    <!-- Appender Kafka: només és present als 6 serveis emissors -->
    <appender name="KAFKA" class="com.videoteca.movies.KafkaLogbackAppender">
      <topic>videoteca-logs</topic>
      <serviceName>movies</serviceName>   <!-- ↔ spring.application.name -->
    </appender>

    <!-- AsyncAppender: no bloquejar el thread del log -->
    <appender name="ASYNC_KAFKA" class="ch.qos.logback.classic.AsyncAppender">
      <queueSize>256</queueSize>
      <discardingThreshold>0</discardingThreshold>
      <neverBlock>true</neverBlock>
      <maxFlushTime>5000</maxFlushTime>
      <appender-ref ref="KAFKA"/>
    </appender>

    <root level="INFO">
      <appender-ref ref="CONSOLE"/>
      <appender-ref ref="ASYNC_KAFKA"/>
    </root>
  </configuration>
  ```

  L'appender `KafkaLogbackAppender` té un setter `setServiceName(String)`
  que Logback invoca des del `<configuration>` (propietat configurable
  estàndard de Logback). Cap variable d'entorn ni dependència de Spring.

**Contracte de la capa assíncrona.** L'`AsyncAppender` no és màgia:

1. El **thread de l'aplicació** (que emet el log) **mai** espera Kafka: només
   deposa l'event a la cua de l'`AsyncAppender`.
2. El **worker de l'`AsyncAppender`** sí pot bloquejar-se temporalment: fins
   a `max.block.ms` (100 ms) per `send()` si el broker no respon.
3. Si la **cua (256 events) s'omple**, els events **es descarten**
   (`neverBlock=true`): mai s'acumulen per sempre.
4. La **pèrdua de logs** durant una indisponibilitat de Kafka és
   **acceptable** (contracte best-effort, vegeu NFR-6).
5. **Tancament:** `maxFlushTime=5000` dóna 5 s al aturar el context per
   buidar la cua; el que quedi al final, es perd (mai un log bloqueja el
   tancament). *Matís:* el worker processa events d'un en un (fins a
   100 ms/event), per tant 5 s cubren ≈50 events; la resta es perd
   (best-effort). *Nota:* `maxFlushTime` és la propietat **real** de
   `AsyncAppenderBase` (el default ja és 5000 ms; s'explicita per
   intenció, no per casualitat) — no és `shutdownTimeout`, que aquesta
   classe no el té.

L'única excepció és el mateix `logs` (vegeu FR-3 i NFR-3).

**Model de distribució de l'appender:** cada servei emissor inclou una
**còpia** de `KafkaLogbackAppender.java` al seu propi arbre de fonts
(per exemple, `com.videoteca.movies.KafkaLogbackAppender` per a `movies`,
`com.videoteca.gateway.KafkaLogbackAppender` per a `gateway`, etc.). Cap
dependència compartida ni JAR comú: l'appender és una classe de 50 línies
sense cap acoblament amb el `logs`. El `logback-spring.xml` de cada
servei referencia el seu prop nom de classe. L'alternativa (un mòdul
compartit `com.videoteca:logs-appender`) afegeiria un acoblament de build
que no justifica 6 còpies d'una classe trivial.

**Contracte de sincronia de les 6 còpies:** totes les implementacions
(`gateway`, `movies`, `kafka`, `notifications`, `eureka`, `actors`) han de
mantenir **el mateix contracte JSON** (FR-2) i **el mateix contingut de
fitxer** (appender + `JsonContractTest`): l'única diferència permesa és el
paquet. Un canvi de format s'aplica **simultàniament** als 6 productors i
al consumidor `logs`, amb el test de contracte `JsonContractTest` (vegeu
TDD). La sync és **per fitxer i des d'una font canònica**, no per canvi
aïllat: el test de cada còpia només valida la **seva** còpia, per tant la
divergència entre còpies s'evita per procediment (i es revisarà a CI
cross-repo, millora B2 #8).

**Dependències a afegir** (als `pom.xml` de cada servei que els manqui):
- `org.springframework.boot:spring-boot-starter-kafka` — ja a `kafka` i
  `notifications`; cal afegir a `gateway`, `movies`, `eureka` i `actors`.

**Configuració del Compose** (`KAFKA_BOOTSTRAP_SERVERS` als serveis que
no el tenen):
- `movies-service`: afegir `KAFKA_BOOTSTRAP_SERVERS: kafka:19092`
- `gateway`: afegir `KAFKA_BOOTSTRAP_SERVERS: kafka:19092`
- `eureka`: afegir `KAFKA_BOOTSTRAP_SERVERS: kafka:19092`
- `actors`: afegir `KAFKA_BOOTSTRAP_SERVERS: kafka:19092` (entrada de
  compose nova, vegeu FR-4b)
- `kafka` i `notifications`: ja el tenen

#### FR-2 — Format JSON del log (0,20)

Cada log publicat al topic `videoteca-logs` és un **objecte JSON** amb els
camps següents:

| Camp | Tipus | Descricció |
|------|-------|------------|
| `timestamp` | `String` (ISO 8601) | Data i hora de l'esdeveniment (`2026-12-29T10:30:00.000Z`) |
| `level` | `String` | Nivell: `TRACE`, `DEBUG`, `INFO`, `WARN`, `ERROR` |
| `service` | `String` | Nom del servei (coincideix amb `spring.application.name`) |
| `message` | `String` | El missatge del log |
| `exception` | `String` (opcional) | Stack trace de l'excepció, present només si `event.getThrowableProxy()` no és `null`. El valor es serialitza amb `ThrowableProxyUtil.asString(event.getThrowableProxy())`: `ILoggingEvent` **no** exposa el `Throwable` viu, sinó el proxy de Logback (`getThrowableProxy()`) |

L'appender serialitza el JSON amb **Jackson** (`ObjectMapper`), que ja
forma part del classpath dels **6 productors**: a `gateway` hi porta
`spring-boot-starter-webflux` (Boot 4 → `spring-boot-starter-jackson`);
a `movies`, `notifications` i `actors`, el `spring-boot-starter-webmvc`
(→ `spring-boot-starter-json`); a `eureka`, el propi `eureka-server`.
En tots els casos → `jackson-databind`: l'appender **no afegeix cap
dependència de Jackson**. El missatge es contrueix amb
`ObjectMapper.writeValueAsString(Map.of(...))` o un record `LogEvent`,
**evitant** errors d'escapament que `String.format` produeiria (cometes,
salt de línia, backslashes al `message` o a l'`exception`). El `logs`
consumer usa el mateix `ObjectMapper` per deserielitzar.

*Matís de tipus:* al **JSON** el `timestamp` viatja com a String ISO 8601;
a l'entitat `LogDocument` es desa com a `Instant` (Jackson el parsea),
amb `@Field(type = FieldType.Date)` (vegeu FR-3).

#### FR-3 — El microservei `logs` (0,55)

Nou microservei Spring Boot **4.1.2** / Java 25 amb:

1. **Repositori propi:** `services/logs/` (submòdul git, mateix patró B4).
2. **Registre Eureka:** `spring.application.name: logs`, es registra com `LOGS`.
3. **Port:** 8085 (intern de contenidor; no exposat a l'host, s'accedeix
   per gateway).
4. **Port a l'host:** no cal exposar-lo (l'única via d'accés és el gateway).
5. **Consumer Kafka:** `@KafkaListener(topics = "videoteca-logs")` amb
   `group-id: videoteca-logs-group` i **ack manual**
   (`spring.kafka.listener.ack-mode: MANUAL_IMMEDIATE`, no `RECORD`):
   deserielitza el JSON amb `ObjectMapper`, desa cada log a Elasticsearch
   i **només confirma l'offset quan el `save()` té èxit** (política
   d'offsets, vegeu més avall).
6. **Elasticsearch:** `spring-boot-starter-data-elasticsearch`.
   La **indexació** s'usa amb `ElasticsearchRepository.save()`. Les
   **consultes** amb `ElasticsearchRestTemplate` (`NativeQuery`): els
   paràmetres `service`/`level` són **opcionals** i el method derivat
   `findByServiceAndLevel` no resol les quatre combinacions (cal una
   `bool query` amb clàusules `must` opcionals). Cap contradicció: tot
   és Spring Data ES.
7. **Query endpoint:** `GET /api/logs?service=X&level=Y&page=&size=` —
   filtre per `service` i `level` (paràmetres opcionals, quatre
   combinacions: cap/un/tots dos, vegeu la taula a FR-3) i
   **paginació obligatòria** `page`/`size` (defecte 0/50, màxim 500).
   Filtres exactes (camps `Keyword`). Sense paràmetre → tots els logs
   paginats.
8. **Dockerfile:** mateix patró multi-etapa de la casa
   (`maven:3.9-eclipse-temurin-25` → `eclipse-temurin:25-jre`, usuari `app`,
   `SERVER_PORT=8085`, `EXPOSE 8085`).
9. **`logback-spring.xml`:** **només console appender** (l'anti-loop, vegeu
   NFR-3). El `logs` no envia els seus propis logs al topic. Configuració
   explícita al § «`logback-spring.xml` del `logs`» (més avall).
10. **Actuator (liveness/readiness):**
    `management.endpoint.health.probes.enabled=true`. Liveness = l'aplicació
    és viva; readiness = pot atendre consultes. El readiness **no** inclou
    porta d'ES: la caiguda d'Elasticsearch **no** ha de fer caure el
    servei `logs` (l'endpoint té resposta controlada, FR-6). Compose:
    healthcheck HTTP al `/actuator/health/readiness` (vegeu FR-4); el
    Dockerfile afegeix `curl` a l'etapa runtime (desviació documentada:
    `eclipse-temurin:25-jre` no el porta).

**`LogDocument` (l'entitat):**

```java
@Document(indexName = "logs")
public class LogDocument {
    @Id
    private String id;            // UUID.randomUUID().toString() al consumer
    @Field(type = FieldType.Date)
    private Instant timestamp;    // ISO 8601 al JSON; Jackson el parsea
    @Field(type = FieldType.Keyword)
    private String level;         // filtre exacte
    @Field(type = FieldType.Keyword)
    private String service;       // filtre exacte
    @Field(type = FieldType.Text)
    private String message;       // anàlisi (full-text)
    @Field(type = FieldType.Text)
    private String exception;     // nullable
}
```

**`KafkaLogConsumer` (amb política d'offsets):**

```java
@Component
public class KafkaLogConsumer {
    @KafkaListener(topics = "videoteca-logs",
                   groupId = "videoteca-logs-group")
    public void consume(String message, Acknowledgment ack) {
        LogDocument doc;
        try {
            doc = objectMapper.readValue(message, LogDocument.class);
        } catch (JsonProcessingException e) {
            // Poison message: JSON invàlid → log + ack (descart). Cap
            // reintent: el mateix byte mai passarà el parse. DLT → B2 #8.
            log.warn("Log malformat al topic videoteca-logs, es descarta", e);
            ack.acknowledge();
            return;
        }
        doc.setId(UUID.randomUUID().toString());   // @Id no s'auto-gen amb Spring Data ES
        logDocumentRepository.save(doc);            // si peta → NO s'executa l'ack
        ack.acknowledge();                          // offset només si el save va bé
    }
}
```

**Política d'offsets i recuperació (robustesa — ES caient):**

- **Ack manual** (`ack-mode: MANUAL_IMMEDIATE`): el listener rep un
  `Acknowledgment` i el commit s'emet **de seguida** en cada
  `ack.acknowledge()`. Per què no `RECORD`: `RECORD` també accepta el
  paràmetre `Acknowledgment`, però el container confirma **sol** quan el
  listener acaba correctament — l'ack no el controla el listener, sinó el
  container. `MANUAL_IMMEDIATE` inverteix el control: l'offset només es
  demana confirmar des que el `save()` té èxit. Si el `save()` falla, el
  listener **no captura res**: l'excepció puja al listener **sense ack** →
  l'offset no es confirma. Tipus reals: Spring Data ES empenxa l'error en
  una `DataAccessResourceFailureException` (que amaga
  `ElasticsearchException` o error de connexió) — el consumer no tria el
  tipus, perquè no captura res.
- **Reintents amb backoff (mecanisme nomenat):** bean `DefaultErrorHandler`
  de spring-kafka amb `ExponentialBackOffWithMaxRetries(10)` — la classe
  de spring-kafka per limitat reintorns (paquet
  `org.springframework.kafka.support`, verificada al jar 4.1.2);
  `maxRetries` compta **reintents** (no entregues) i el propi backoff
  calcula `maxElapsedTime` (posar-lo a mà llança
  `IllegalStateException`). A més: `setInitialInterval(1000)`,
  `setMultiplier(2)`, `setMaxInterval(30000)`. La finestra per missatge
  és la suma dels 10 intervals de retry:
  1+2+4+8+16+30+30+30+30+30 =
  **181 s**, per sota del `max.poll.interval.ms` per defecte (300 s) amb
  ~119 s de marge; si un `save()` afegeix timeout de connexió, cal pujar
  `spring.kafka.consumer.properties.max.poll.interval.ms` per sobre de la
  finestra. Durant la finestra el consumer bloca la partició i **els logs
  s'empilen al topic**: quan l'ES torna, es desen (recuperació).
- **Skip esgotat:** si els 10 intents esgoten, `DefaultErrorHandler` loggea
  i salta el missatge: pèrdua residual en finestres d'ES molt llargues
  (documentada a NFR-6). L'alternativa (reinteu infinit) bloquejava la
  partició indefinidament.
- **Poison message:** `JsonProcessingException` → log + ack immediat (el
  mateix byte mai passa el parse). La **quarantena (DLT)** és millora per
  a B2 #8.
- **`auto.offset.reset=earliest`:** el group `videoteca-logs-group` neix
  de zero i el default és `latest`; amb `earliest` els primers logs
  publicats (arrencada dels productors) es consumeixen igualment si el
  group es registra més tard.

**`LogQueryService`:**

```java
@Service
public class LogQueryService {
    @Autowired
    private ElasticsearchRestTemplate restTemplate;

    public Page<LogDocument> find(String service, String level, Pageable pageable) {
        // NativeQuery + bool query amb clàusules must opcionals:
        //   term(service) si se'n proporciona; term(level) si se'n proporciona;
        //   cap dels dos → match_all. Sortida: timestamp descendent.
    }
}
```

**`LogController`:**

```java
@RestController
@RequestMapping("/api/logs")
public class LogController {
    @GetMapping
    public LogPageResponse find(
            @RequestParam(required = false) String service,
            @RequestParam(required = false) String level,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "50") int size) {
        // Clamp dels dos costats: page ≥ 0 i size ∈ [1, 500].
        // PageRequest.of(-1, …) o size=0 llançarien
        // IllegalArgumentException → 500.
        int safePage = Math.max(page, 0);
        int safeSize = Math.max(1, Math.min(size, 500));
        Page<LogDocument> result = logQueryService.find(service, level,
            PageRequest.of(safePage, safeSize,
                    Sort.by(Sort.Direction.DESC, "timestamp")));
        return new LogPageResponse(result.getContent(), safePage,
                safeSize, result.getTotalElements());
    }
}

/** Resposta de paginació: només contingut + metadà curt. */
public record LogPageResponse(List<LogDocument> content, int page,
        int size, long totalElements) {}
```

**Quatre combinacions de filtre:**

| `service` | `level` | Comportament |
|-----------|---------|--------------|
| No | No | Tots els logs (paginats) |
| Sí | No | Només el servei indicat |
| No | Sí | Només el nivell indicat |
| Sí | Sí | Els dos (AND) |

**Paginació obligatòria:** `page` (defecte 0) i `size` (defecte 50,
**màxim 500**). L'índex creix sense fre: sense paginació, una crida sense
filtres podria tornar milers de documents. Els resultats s'ordenen per
`timestamp` descendent (més recents primer).

**Detalls de la resposta:** (i) el controller retorna el record
`LogPageResponse{content, page, size, totalElements}` — només el
contingut i un metadà curt de paginació, no el `Page` sencer serialitzat
(evita fugues de `pageable`/metadades); (ii) els paràmetres invàlids es
**clampen, no filtren**: `page` ≥ 0 i `size` ∈ [1, 500] (`size` negatiu o
zero → 1; mai `IllegalArgumentException` → 500); (iii) a la implementació
es **verifica** que el grup de readiness d'Actuator no inclogui la
indicadora d'ES (per defecte només hi ha `readinessState`; un ES caigué
no ha de marcar `logs` com a `unhealthy` — FR-3.10).

**Ruta al gateway** (`services/gateway/src/main/resources/application.yml`):

```yaml
- id: logs
  uri: lb://LOGS
  predicates:
    - Path=/api/logs/**
```

**`logback-spring.xml` del `logs`** (anti-loop — només console appender):

```xml
<configuration>
  <include resource="org/springframework/boot/logging/logback/defaults.xml"/>
  <include resource="org/springframework/boot/logging/logback/console-appender.xml"/>
  <root level="INFO">
    <appender-ref ref="CONSOLE"/>
  </root>
</configuration>
```

> **Important:** no hi és cap `KafkaLogbackAppender`. El `logs` no pot ser
> l'única excepció permessa per l'enunciat. Aquest fitxer **s'ha de crear a
> mà**, no copiar-lo d'un altre servei. Si un desenvolupador el copia sense
> esborrar l'appender Kafka, es produeix un **bucle infinit** (el `logs`
> s'envia els seus propis logs al topic, els consumeix, en loggea, els
> re-envia…). L'AC-8 ho verifica manualment; es recomana un test de
> configuració que confirmi que no hi ha cap appender Kafka al `logback-spring.xml`
> del `logs`.

#### FR-4 — Elasticsearch al Compose (0,55)

Contenidor `elasticsearch` al `docker-compose.yaml`:

| Decisió | Valor | Justificació |
|---------|-------|-------------|
| Imatges | `docker.elastic.co/elasticsearch/elasticsearch:9.4.8` | Pin per **matriu de compatibilitat** ajustada a 9.x (el client elasticsearch-java 9.4.8 de Boot 4.1.2 és `compatible-with=9`), no per etiqueta LTS — vegeu DT-3 |
| Mode | `single-node` | Un sol node local, `discovery.type=single-node` |
| Seguretat | `xpack.security.enabled=false` | Sol local, documentat |
| JVM | `-Xms512m -Xmx512m` | Estalvi de memòria en un sol node |
| Persistència | Named volume `elasticsearch_data` | Requisit: conserva les dades en reiniciar |
| Host | `127.0.0.1:9200:9200` | Per debug; la via habitual és el gateway |
| Healthcheck | `curl -f http://localhost:9200/_cluster/health` | L'imatge ES 8.x inclou `curl` (a diferència de `eclipse-temurin:25-jre` que no el té) |
| `vm.max_map_count` | `>= 262144` al host (Linux) | Requisit d'ES 8.x. Verrificar amb `sysctl vm.max_map_count`. Docker Desktop (macOS/Windows) ja ho inclou. En Linux, si el valor és menor, ES no arrenca amb `max virtual memory areas too low`. |

```yaml
  elasticsearch:
    image: docker.elastic.co/elasticsearch/elasticsearch:9.4.8
    container_name: videoteca_elasticsearch
    restart: unless-stopped
    environment:
      - discovery.type=single-node
      - xpack.security.enabled=false
      - ES_JAVA_OPTS=-Xms512m -Xmx512m
    ports:
      - "127.0.0.1:9200:9200"
    volumes:
      - elasticsearch_data:/usr/share/elasticsearch/data
    healthcheck:
      test: ["CMD-SHELL", "curl -f http://localhost:9200/_cluster/health || exit 1"]
      interval: 10s
      timeout: 5s
      retries: 12
      start_period: 60s
```

```yaml
  logs:
    build:
      context: ./services/logs
    container_name: videoteca_logs
    restart: unless-stopped
    environment:
      KAFKA_BOOTSTRAP_SERVERS: kafka:19092
      ELASTICSEARCH_URIS: http://elasticsearch:9200
      EUREKA_CLIENT_SERVICEURL_DEFAULTZONE: http://eureka:8761/eureka/
    depends_on:
      kafka:
        condition: service_healthy
      eureka:
        condition: service_healthy
      elasticsearch:
        condition: service_healthy
    healthcheck:
      test: ["CMD-SHELL", "curl -f http://127.0.0.1:8085/actuator/health/readiness || exit 1"]
      interval: 10s
      timeout: 5s
      retries: 12
      start_period: 60s
```

El volum `elasticsearch_data` es declara a la secció `volumes:` global del
compose.

**Per què healthcheck HTTP i no `bash /dev/tcp`:** el check TCP només demostra
que hi ha un port escoltant; el d'Actuator demostra que l'aplicació està
**a punt d'atendre consultes**, que és el que importa abans de caçar
trànsit per Eureka/gateway. L'`eclipse-temurin:25-jre` no porta `curl`
(per això la casa fa servir `/dev/tcp`): el Dockerfile de `logs` n'afegeix
un al runtime (`apt-get install -y curl`), **desviació documentada** del
patró de la casa.

#### FR-4b — `actors` al Compose i creació del topic

`actors` era l'únic microservei Java fora del stack: no resolia
`kafka:19092`, no tenia client Eureka i no s'executava. Però «tots els
microserveis Java» de l'enunciat s'ha de **demostrar**, i «estar fora del
Compose» no porta a quedar-se fora del requisit. Decisió (vegeu Risks):
**incorporar-lo**.

```yaml
  actors:
    build:
      context: ./services/actors
    container_name: videoteca_actors
    restart: unless-stopped
    environment:
      SPRING_DATASOURCE_URL: jdbc:mariadb://mariadb:3306/videoteca
      SPRING_DATASOURCE_USERNAME: ${MARIADB_USER:-videoteca}
      SPRING_DATASOURCE_PASSWORD: ${MARIADB_PASSWORD:-videoteca_dev}
      KAFKA_BOOTSTRAP_SERVERS: kafka:19092
    depends_on:
      mariadb:
        condition: service_healthy
      kafka:
        condition: service_healthy
    # Sense port a l'host i sense healthcheck propi: ningú el crida,
    # l'appender només escriu al topic.
```

Canvis al repo `actors`: `spring-boot-starter-kafka` al pom, còpia de
l'appender amb `<serviceName>actors</serviceName>` i `logback-spring.xml`.
Sense client Eureka (l'appender no s'inscriu al registry). El gitlink
d'`actors` ja existia a infra (submòdul B4): el bump de SHA el fa el
**PR 9** (integració), quan l'appender ja tingui SHA.

**Efecte al DB (documentat):** `actors` té `ddl-auto: update`; en
arrencar hi afege **3 taules** (`actors`, `movies`, `actor_filmography`)
al DB `videoteca`. Cap col·lisió amb l'esquema Sakila (`actor`,
`pelicula`, `director`, `genero`, `pelicula_actor` — noms diferents,
verificat a `resources/mariadb/videoteca-simple.sql`). Decisió
conscient per a B1; si un futur bloquei les porta a `validate`/`none`,
les tres taules es crearan amb script de migració (millora B2).

**Credencials de DB:** l'`application.yml` d'`actors` les té hardcoded
(`videoteca`/`videoteca_dev`); el compose hi afegeix
`SPRING_DATASOURCE_USERNAME/PASSWORD` (interpolant `MARIADB_USER`/
`MARIADB_PASSWORD` amb els mateixos defaults) per **evitar** que el
stack es trenqui si el `.env` canvia les credencials — mateix patró que
`movies-service`.

**Creació explícita del topic `videoteca-logs`:** el topic es crea de
manera **reproduïble** (no es confia en la creació automàtica per
defecte):

```yaml
  kafka-topics-init:
    image: apache/kafka:4.4.0
    container_name: videoteca_kafka_topics_init
    depends_on:
      kafka:
        condition: service_healthy
    entrypoint: ["/bin/sh", "-c"]
    command:
      - >
        /opt/kafka/bin/kafka-topics.sh --bootstrap-server kafka:19092
        --create --if-not-exists --topic videoteca-logs
        --partitions 1 --replication-factor 1
    restart: "no"
```

- **Particions:** 1; **factor de replicació:** 1 (un sol broker).
- **Retenció:** la per defecte del broker (7 dies), suficient per a
  desenvolupament; si cal, `--topic-config` amb `retention.ms`.
- `--if-not-exists`: idempotent (sobreviu a reinicialitzacions).
- **Comprovació:** `docker compose exec kafka /opt/kafka/bin/kafka-topics.sh
  --bootstrap-server localhost:9092 --list` → `videoteca-logs` (AC-15).

#### FR-5 — Consulta al gateway (0,20)

- **Ruta:** `/api/logs/**` → `lb://LOGS` (vegeu FR-3).
- **Endpoint:** `GET /api/logs` amb paràmetres de query:
  - `service` (String, opcional) — nom del servei (coincideix amb
    `spring.application.name`).
  - `level` (String, opcional) — nivell de log (`INFO`, `ERROR`, etc.).
  - `page` (int, defecte 0) i `size` (int, defecte 50, **màxim 500**) —
    paginació obligatòria.
  - Quatre combinacions de filtre: cap/cap → tots; un sol → filtre
    simple; tots dos → AND (taula a FR-3).
- **Exemple:** `GET /api/logs?service=movies&level=ERROR` retorna només els
  logs d'ERROR del servei `movies`.
- **Accessibilitat:** el gateway exposa al port `127.0.0.1:8090`, per tant:
  `GET http://127.0.0.1:8090/api/logs?service=movies&level=ERROR`.

#### FR-6 — Robustesa (0,20)

**Si Kafka cau:**
- L'`KafkaLogbackAppender` captura les excepcions del `send()` al `catch`
  de `append()` i les de la creació del producer al `catch` de `start()`.
  Els comportaments exacts:
  - **Cold start, broker inaccessible** (l'escenari de l'AC-7): no hi ha
    metadades en caché. `send()` bloqueja fins a `max.block.ms` (100 ms)
    per intents d'obrir metadades del topic i **llança `TimeoutException`**
    (*"Topic videoteca-logs not found in metadata after 100 ms"*).
    `send()` **no retorna un Future** en este cas: l'excepció és
    síncrona.
  - **Cold start, bootstrap unresolvable** (l'escenari de l'AC-12: kafka
    aturat a Compose = NXDOMAIN de l'alias `kafka`): el `KafkaProducer`
    resol el bootstrap al **constructor** (`NetworkUtils`), abans de tot
    `send()`, i **llança `KafkaException` en construir**. El catch de
    `start()` el cuina amb **WARN** — mai ERROR: Boot 4 promo a fatal
    (`IllegalStateException`) els status ERROR afegits durant la init de
    logging (`LogbackLoggingSystem.reportConfigurationErrorsIfNecessary`)
    i un restart amb Kafka aturat acabaria en crash-loop. `append()` és
    no-op (`producer == null`) fins al reinici (trade-off documentat,
    NFR-6).
  - **Metadades en caché, broker caiguut** (el broker es va aixecar i va
    caure, o ja hi ha metadades anteriors a la memòria): `send()` retorna
    un `Future` immediatament. Amb `acks=0`, el Future es resola sense
    esperar confirmació i el registre es pot perdre silenciosament.
  - En tots dos casos de `send()`, el `catch` del `append()` captura
    l'excepció (si n'hi ha) i el log va almenys a la consola.
- El `KafkaProducer` s'inicialitza amb `acks=0` (sense confirmació del
  broker) i `retries=0` (sense reintent).
- Els serveis ja estaven dissenyats per continuar sense Kafka (l'única
  dependència de Kafka és l'appender de logs; ni el PubSub dels events ni
  els consumers es veuen afectats per l'appender).

**Contracte: best-effort (NFR-6).** `acks=0` + `retries=0` +
`max.block.ms=100` no són una garantia de lliurament: el Future resolt
d'un `send()` **no** demostra que el broker hagi desat el registre. Els
logs són **dades observacionals, no transaccionals**: durant una
indisponibilitat de Kafka es permet perdre'ls. La disponibilitat dels
serveis funcionals té prioritat sobre la integritat dels logs.

**Si Elasticsearch cau:**
- Els **productors segueixen publicant** al topic: l'appender no parla amb
  l'ES; Kafka no es nota.
- El `save()` del `KafkaLogConsumer` **falla** i el listener no captura
  res: l'excepció (envoltada per Spring Data:
  `DataAccessResourceFailureException` que amaga `ElasticsearchException`
  o error de connexió) puja al listener **sense ack** → l'offset no es
  confirma. `DefaultErrorHandler` (amb `maxRetries=10`) reintenta amb
  backoff exponencial (1 s → 30 s); els logs **s'empilen al topic** i,
  quan l'ES torna, es desen. Si els intents esgoten,
  `DefaultErrorHandler` loggea `log.error("Error indexing log", ex)` i
  salta el missatge (pèrdua residual, NFR-6).
- `LogQueryService` captura el `DataAccessResourceFailureException` i
  retorna una llista buida o un `503` (resposta controlada).

**Anti-loop (logs no processa els seus propis logs):**
- El `logs` **no té** l'`KafkaLogbackAppender`. El seu `logback-spring.xml`
  només defineix el console appender. Els seus logs van a stdout, mai al
  topic.
- Verificable: `kafka-console-consumer --topic videoteca-logs | grep '"service":"logs"'`
  → cap resultat.

---

### NFR (Non-Functional Requirements)

- **NFR-1 (fail-safe appender + contracte assíncron):** si el
  `KafkaProducer` de l'appender falla (`TimeoutException` per metadades,
  `InterruptedException`, etc.), el servei continua responant: la excepció
  s'empasta al `catch` de `append()` i no es propaga a la crida del log.
  Resum del contracte de la capa assíncrona (FR-1): el **thread de
  l'aplicació** mai espera Kafka; el **worker de l'`AsyncAppender`** pot
  bloquejar-se ≤100 ms per `send()`; si la cua (256) s'omple, els events
  es descarten; el tancament del context dóna 5 s (`maxFlushTime=5000`)
  per buidar la cua.
- **NFR-2 (persistència ES):** les dades d'Elasticsearch sobre viuen d'un
  reinici del contenidor. El volum `elasticsearch_data` és un named volume de
  Docker Compose.
- **NFR-3 (anti-loop):** `logs` no ha d'enviar els seus propis logs al topic.
  Verificable: afegeix un log de `service=logs` i comprova que el topic no el
  conté.
- **NFR-4 (cap credencial):** cap contrasenya al compose, `.env` o repositoris.
  Elasticsearch va sense `xpack.security`. El broker Kafka no té auth.
- **NFR-5 (ports només a 127.0.0.1):** `9200` d'Elasticsearch s'explica
  només al localhost (mateix patrx que `3306`, `8761`, `8090`, etc.).
- **NFR-6 (lliurament best-effort):** els logs són dades observacionals,
  no transaccionals. Es poden **perdre** en dues finestres: (a) el
  producer és fire-and-forget (`acks=0`, `retries=0`) i el broker no el
  confirma; (b) la cua de l'`AsyncAppender` (256) s'omple i els events es
  descarten. Durant una indisponibilitat de Kafka o d'ES es permet perdre
  registres: **la disponibilitat dels serveis funcionals té prioritat
  sobre la integritat dels logs.**
- **NFR-7 (privacitat i redacció dels logs):** els logs viatgen pel topic
  i es desen a Elasticsearch; no han de contenir dades que ja viuen a un
  altre lloc. Normes: (a) cap contrasenya, token, secret ni encapçalada
  d'auth als missatges; (b) cap registre del **contingut complet** de
  peticions/respostes HTTP (només mètode, ruta, status i temps); (c) cap
  dada personal innecessària; (d) el contingut de variables d'entorn no es
  loggea; (e) cap credencial a `message` ni a `exception` (stack traces
  neta de paràmetres). Verificació: l'appender només serialitza els 5
  camps coneguts (AC-16) i revisió de còdi als productors. Els logs **no
  s'han de convertir en un canal alternatiu per emmagatzemar dades
  personals**.

---

## Criteris d'acceptació

- **AC-1 (enviament — matriu de 6 serveis):** `kafka-console-consumer
  --bootstrap-server localhost:9092 --topic videoteca-logs` mostra logs
  dels 6 serveis: `gateway`, `movies`, `kafka`, `notifications`, `eureka`
  i `actors`. *Verificació:* executar el consumer i confirmar que cadascun
  apareix.
- **AC-2 (format JSON):** cada missatge del topic és un JSON vàlid amb camps
  `timestamp`, `level`, `service`, `message` i, si escau, `exception`.
  *Verificació:* `kafka-console-consumer … | jq .` → JSON vàlid; `jq -r .service`
  → nom dels serveis concrets; `jq -r .level` → nivells concrets.
- **AC-3 (Eureka + disponibilitat real):** `GET http://127.0.0.1:8761/eureka/apps`
  llista `GATEWAY`, `MOVIES`, `KAFKA`, `NOTIFICATIONS` i **`LOGS`**. Estar
  registrat no demostra que respon: la disponibilitat real es verifica
  amb el readiness (`/actuator/health/readiness`) i una petició pel
  gateway: `GET :8090/api/logs` → 200.
- **AC-4 (desament a Elasticsearch):** després d'un `POST /api/movies` amb
  èxit, `GET http://127.0.0.1:9200/logs/_search` retorna almenys un document
  amb `service=movies` i `level=INFO`. *Nota:* el consumer de Kafka té un
  retard de poll per defecta (~5 s). Esperar 5-10 segons o fer `curl` amb
  reintent (`--retry --retry-delay 2 --retry-connrefused`).
- **AC-5 (persistència ES):** `docker compose restart elasticsearch` →
  `GET http://127.0.0.1:9200/logs/_search` continua retornant els documents
  (les dades han sobreviscut al reinici).
- **AC-6 (consulta):** `GET http://127.0.0.1:8090/api/logs?service=movies&level=ERROR`
  retorna només logs d'ERROR del servei `movies`. Si no n'hi ha, retorna un
  llistat buit. *Verificació:* generar un log d'ERROR a `movies` (per exemple,
  aturar MariaDB i llavors `POST /api/movies` → `DataAccessResourceFailureException`
  a `MoviesService.crear()` → `log.error` de l'exception handler de Spring
  MVC), o bien confirmar que la cerca amb `level=INFO` mostra documents (vegeu
  AC-4). El metode `genero_id: 9999` pot produir un WARN, no un ERROR
  (depen de l'`ExceptionHandler` de movies); usar `level=INFO` o `level=WARN`
  per verificar la query.
- **AC-7 (robustesa — Kafka caiguut):** `docker compose stop kafka` →
  `GET http://127.0.0.1:8090/api/movies` → 200 (el servei continua
  responant, no 500). Els logs de movies ja no arriben al topic, però el
  servei va.
- **AC-8 (robustesa — anti-loop):** el topic `videoteca-logs` no conté logs
  originats pel `logs`. *Verificació:* `kafka-console-consumer --topic
  videoteca-logs --from-beginning | jq -r .service | grep "^logs$"` → cap
  resultat.
- **AC-9 (build aïllat logs):** `mvn verify` al `services/logs` → exit 0.
  `docker build services/logs` → exit 0, `/app/app.jar` a la imatge.
- **AC-10 (submòdul):** `services/logs/` és un submòdul git a `.gitmodules`
  (mateix patró B4), amb `git submodule status` nomenat (sense `-`).
- **AC-11 (robustesa — Elasticsearch caiguut i recuperació):** `docker
  compose stop elasticsearch` → `GET http://127.0.0.1:8090/api/movies` →
  200 (la resta de serveis continua responant); `GET
  http://127.0.0.1:8090/api/logs` → llistat buit o 503 (no un 500 per
  `DataAccessResourceFailureException` no capturada). Després: `docker
  compose start elasticsearch` → en pocs segons, `GET :8090/api/logs`
  inclou els logs emessos durant la caiguda (**recuperació**: l'offset no
  s'havia confirmat). *Finestra vàlida:* la recuperació és íntegra si la
  caiguda dura **≤ 2 min** (finestra de retry per missatge ≈ 181 s; el
  que s'esotti, salta i es perd — pèrdua documentada, NFR-6). El test
  manual es fa amb caigures curtes o s'accepta pèrdua parcial.
  *Verificació:* `docker compose logs
  videoteca_logs | grep -i "error"` → errors d'ES capturats sense crash.
- **AC-12 (arrencada sense Kafka):** `docker compose stop kafka` →
  `docker compose up -d --force-recreate --no-deps movies` (el `--no-deps`
  impedeix que el compose reixequi el kafka aturat a via del
  `depends_on` de `movies`) → el contenidor
  **arrenca igual** (`Up`, no `Restarting`): l'alias `kafka` queda a
  NXDOMAIN, el `KafkaProducer` llança `KafkaException` **al constructor**
  (resol el bootstrap en construir) i el catch de `start()` el cuina
  amb **WARN** (mai ERROR — Boot 4 els promo a fatal durant la init de
  logging) i `append()` esdevé no-op. *Verificació:* `docker compose ps
  movies` + logs sense error fatal; `GET :8090/api/movies` → 200.
- **AC-13 (JSON malformat):** s'injecta un missatge invàlid al topic
  (`echo 'bad-json' | docker compose exec -T kafka
  /opt/kafka/bin/kafka-console-producer.sh --bootstrap-server
  localhost:9092 --topic videoteca-logs`) → el `logs` **no cau**: el
  contenidor continua `Up`, `GET :8090/api/logs` contesta i al log hi ha
  «malformat». *Verificació:* `docker compose logs videoteca_logs |
  grep -i malformat` + test unitari `KafkaLogConsumerTest#jsonMalformat`.
- **AC-14 (paginació):** `GET :8090/api/logs?size=500` retorna ≤ 500
  documents; `?size=1000` es retalla a 500; `?page=1&size=2` porta a una
  pàgina diferent; `?size=0`, `?size=-5` i `?page=-1` **es clampen**
  (`size` ≥ 1, `page` ≥ 0) i contesten 200 — mai 500 per
  `IllegalArgumentException`. Cap consulta pot tornar un llistat
  il·limitat.
- **AC-15 (topic reproduïble):** `docker compose down -v` →
  `docker compose up -d` (stack de zero) → el topic es recrea sense
  intervenció manual: `docker compose exec kafka
  /opt/kafka/bin/kafka-topics.sh --bootstrap-server localhost:9092
  --list` → `videoteca-logs`. *Matís:* el broker té `auto-create`
  habilitat, per tant `--list` no distingeix la creació explícita de
  l'auto-create; la verificació **exigeix** també
  `docker compose logs kafka-topics-init` → comanda `--create
  --if-not-exists` executada amb exit 0 (`docker compose ps
  kafka-topics-init` → `exited (0)`).
- **AC-16 (seguretat dels logs):** el JSON publicat té **exactament** els
  camps `{timestamp, level, service, message(, exception)}` — cap camp
  addicional, cap env, cap header. *Verificació:*
  `kafka-console-consumer … | jq 'keys'` → només aquests camps; test de
  contracte `JsonContractTest` a tots els productors.

---

## TDD (Bloc B)

L'enunciat exigeix TDD a **B1 i B3** (METODOLOGIA.md §2.6). El cicle
**RED → GREEN → REFACTOR** és obligatori i ha de ser identificable a
l'historial Git amb **commits separats per fase** (almenys 3 commits:
`test: RED …`, `feat: GREEN …`, `refactor: REFACTOR …`).

### RED — Tests que fallen

| Test | On viu | Verifica |
|------|--------|----------|
| `KafkaLogbackAppenderTest` | Cada servei (o un de prova) | L'appender produeix JSON amb `timestamp`, `level`, `service`, `message`, `exception`. Casos: JSON vàlid, `exception` absent, `exception` present, `service` és el valor de `setServiceName(...)` (mai una env var) |
| `KafkaLogConsumerTest` | `services/logs/` | El `@KafkaListener` reps el JSON, el deseriel·litza i desa al repository |
| `LogQueryServiceTest` | `services/logs/` | La query filtra per `service` i `level` correctament |
| `LogControllerTest` | `services/logs/` | `GET /api/logs?service=X&level=Y&page=&size=` retorna els logs filtrats i paginats |
| `JsonContractTest` | Cada productor (la mateixa prova) | El JSON emès té exactament 5 camps; `service` = `setServiceName(...)`; caràcters specials (`"`, salt de línia) surten escapats |

Els tests s'executen amb `mvn test`. El consumer s'avalua amb
`EmbeddedKafka` o mocks. Elasticsearch es mocka amb un `ElasticsearchRepository`
d'in-memory o `ElasticsearchRestTemplate` mockat.

**Objectiu RED:** `mvn test` falla **per motiu funcional, no per
compilació**. Regla: una **fallada de compilació NO compta com a RED** —
s'exigeix que les proves s'executin i caiguin per absència de
comportament:

- `KafkaLogbackAppender`: s'executa un **stub** de l'appender que compila
  però no serialitza (retorna cadena buida o JSON invàlid) → les
  asseveracions de camps i d'escapament fallen en temps d'execució.
- `KafkaLogConsumer` / `LogQueryService` / `LogController`: stubs buits o
  amb retorn buit → les asseveracions de deseriel·lització, desada, filtre
  i paginació fallen.

Evidència RED al PR: `mvn test` amb totes les proves ja escrites i
caient + stack trace dels assertis (és el que s'enllaça a la PR com a
prova de la fase).

**Tests de robustesa (obligatoris, mateixes fases RED/GREEN):**

| Test | On viu | Resultat esperat |
|------|--------|------------------|
| `KafkaLogbackAppenderTest#productorFalla` | Cada productor | `KafkaProducer` que llança `TimeoutException` → `append()` **no propaga** l'excepció |
| `KafkaLogbackAppenderTest#startSenseBroker` | Cada productor | `start()` amb producer no disponible → el context d'arrencada no mor (l'appender loggea i continua) |
| `KafkaLogbackAppenderTest#startSenseBrokerEmitaAvis` | Cada productor | Bootstrap unresolvable → `KafkaException` al ctor → `start()` el cuina: status **WARN** (no ERROR — Boot 4 el promo a fatal) i `append()` no-op |
| `KafkaLogConsumerTest#esFallaAlSave` | `services/logs/` | `save()` llança `DataAccessResourceFailureException` (envoltarina, com emet Spring Data) → el listener **no la captura**: sense ack, `DefaultErrorHandler` la reintenta i el container no mor |
| `KafkaLogConsumerTest#jsonMalformat` | `services/logs/` | JSON invàlid → `log.warn` + ack, sense caure |
| `LogbackConfigurationTest#antiLoop` | `services/logs/` | El `logback-spring.xml` del `logs` no referencia cap appender Kafka |
| `LogQueryServiceTest#esNoDisponible` | `services/logs/` | `DataAccessResourceFailureException` → resposta controlada (llista buida o 503 senyalitzat) |

### GREEN — Implementació mínima

1. `KafkaLogbackAppender.java` — appender amb `KafkaProducer` creat a
   `start()`, `send()` a `append()`, tancament a `stop()`. Excepcions
   capturades al `catch`.
2. `logback-spring.xml` per cada dels 6 serveis, amb console appender +
   `KafkaLogbackAppender` (i `AsyncAppender` al voltant).
3. `LogDocument.java` — entity `@Document(indexName = "logs")`.
4. `LogDocumentRepository.java` — `extends ElasticsearchRepository<LogDocument, String>`.
5. `KafkaLogConsumer.java` — `@KafkaListener` amb **ack manual**:
   deseriel·litza, desa, confirma; `JsonProcessingException` → descarta.
   **Wiring** (`KafkaConsumerConfig`): bean `DefaultErrorHandler` amb
   `ExponentialBackOffWithMaxRetries(10)` + `setInitialInterval(1000)`,
   `setMultiplier(2)`, `setMaxInterval(30000)` (spring-kafka el recull
   del context per al listener).
6. `LogQueryService.java` — consulta amb `ElasticsearchRestTemplate`
   (`NativeQuery` + `bool query` amb clàusules opcionals).
7. `LogController.java` — endpoint `GET /api/logs`.
8. `LogsApplication.java` — `@SpringBootApplication` amb
   `@EnableConfigurationProperties` si cal.
9. `application.yml` — port 8085, Eureka, Kafka, Elasticsearch, logging,
   `ack-mode: MANUAL_IMMEDIATE`, `auto.offset.reset: earliest`, probes
   d'Actuator.
10. `pom.xml` — dependències: `spring-boot-starter-webmvc`,
    `spring-boot-starter-kafka`, `spring-boot-starter-data-elasticsearch`,
    `spring-cloud-starter-netflix-eureka-client`, `spring-boot-starter-actuator`,
    tests.
11. `Dockerfile` — patró de la casa.
12. Compose: afegir `elasticsearch`, `logs` i `actors`; `kafka-topics-init`;
    `KAFKA_BOOTSTRAP_SERVERS` a gateway, movies, eureka, actors.
13. Gateway: afegir ruta `/api/logs/**` → `lb://LOGS`.
14. `.gitmodules` + gitlink per `services/logs`.

**Objectiu GREEN:** tots els tests passen. `mvn test` → 0 fallos.

### REFACTOR — Millora sense canviar comportament

1. Extreure la sèrialització JSON de l'appender a un `LogFormatter` reutilitzable.
2. Extreure la política d'offsets (ack manual, backoff, skip, poison) a un
   component documentat (`LogOffsetPolicy`).
3. Javadoc i comentaris de la doctring de cada clase nova.
4. Estalviar codi duplicat entre els appenders de cada servei.
5. Documentació: `.memory/architecture.md`, `.memory/decisions.md`,
   `docs/lliurement.md`.

**Objectiu REFACTOR:** tots els tests passen igual, el codi és més net.

---

## Decisions tècniques

### DT-1 — Appender de Logback: custom vs. llibreria externa

| Opció | Decisió |
|-------|---------|
| **A. Custom `KafkaLogbackAppender`** | **Triat** |
| B. `logstash-logback-encoder` + Kafka appender | Descartat: afegeix una dependència externa (encoder + appender) quan el que volem és 50 línies de codi |
| C. `logback-kafka-appender` (llibreria de tercers) | Descartat: mateix motiu, menys control sobre el format JSON. *Nota:* proveiria retry, buffering i mètriques que el custom no té; acceptable per al projecte (educatiu/dev). |

**Justificació:** el `KafkaLogbackAppender` és un `Appender<ILoggingEvent>`
amb un `KafkaProducer<String,String>` creat directament (no Spring-managed)
al `start()`. No requereix cap dependència externa més que `kafka-clients`
(ja inclosa a `spring-boot-starter-kafka`). El JSON es serialitza amb
**Jackson** (`ObjectMapper`), que ja forma part del classpath via
`spring-boot-starter-webmvc` → `spring-boot-starter-json` →
`jackson-databind`. Evitar `String.format` és imprescindible: un log amb
cometes dobles, salts de línia o backslashes al `message` o a l'`exception`
generaria JSON inválido i el `logs` consumer el descarta silenciosament.

### DT-2 — Elasticsearch client: Spring Data Elasticsearch vs. client Java oficial

| Opció | Decisió |
|-------|---------|
| **A. Spring Data Elasticsearch** | **Triat** |
| B. `co.elastic.clients:elasticsearch-java` (client Java oficial) | Descartat: més boilerplate (crear client, gestionar `SearchRequest`), menys integració amb Spring Boot |

**Justificació:** `spring-boot-starter-data-elasticsearch` porta
`ElasticsearchRestTemplate`, `@Document`, `@Field` i `ElasticsearchRepository`
amb autoconfiguració Spring Boot. La consulta amb `NativeQuery` o
`ElasticsearchRepository` és directa i no afegeix cap capa extra.

### DT-3 — Versió d'Elasticsearch

| Decisió | Justificació |
|---------|-------------|
| **`9.4.8`** (pin, no `latest`) | Decisió per **matriu de compatibilitat**, no per etiqueta: abans del PR #1 s'ha de verificar que el `spring-boot-starter-data-elasticsearch` de Boot 4.1.2 suporta el client d'ES 8.17 i el servidor 8.17.4 (i quina versió de `co.elastic.clients` tira Spring Data). El pin concreta una sèrie 8.x coneguda al desembre de 2026 i evita la deriva de `latest` entre docker pulls. *Sense sobreentendre «LTS»:* si la matriu porta a un 9.x, s'ajusta el pin i s'anota aquí. |

**Ajust a 9.x (2026-12-30, PR 9 d'integració):** la matriu ha portat a 9.x.
El gate §3.5 retroactiu del `logs` (DA D1, CRITICAL) el va constat:
`spring-boot-starter-data-elasticsearch` 6.1.2 (Boot 4.1.2) arrossega el
client `co.elastic.clients:elasticsearch-java:9.4.8` (`compatible-with=9`)
i el servidor 8.17.4 contesta **400** a la creació d'índex → el context
Spring moria a l'arrencada. El pin passa a **`9.4.8`** (FR-4 + compose
d'infra + README de `services/logs`, el segon pin) tal com preveia
l'última frase d'aquesta fila. Verificat amb runtime real: context
arrenca, mapping `keyword`, `findLogs(movies,INFO)=1`, 10.002 docs.

### DT-4 — L'anti-loop: com impedeix que `logs` es processi els seus propis logs

| Opció | Decisió |
|-------|---------|
| **A. `logs` no té appender Kafka** (només console) | **Triat** |
| B. L'appender filtra pel nom del servei | Descartat: més complexitat, depèn del context d'inicialització de logback |
| C. El `logs` descarta els logs on `service=logs` al consumer | Descartat: el topic seguiria creixent amb bescanteses |

**Justificació:** l'enunciat diu: *"L'única excepció possible és el mateix
`logs`."* La solució més simple: el `logs` només té el console appender de
Logback. Els seus logs van a stdout (Docker los recull), mai al topic. L'AC-8
verifica que el topic no conté `service=logs`.

### DT-5 — `KafkaProducer` no Spring-managed a l'appender

L'appender de Logback es carga durant la inicialització de Logback
(`logback-spring.xml`), **abans** que el context de Spring s' inicialitzia.
Per això el `KafkaProducer` es crea a `start()` de l'appender amb les
propietats llegides de variables d'entorn:

```java
Properties props = new Properties();
props.put("bootstrap.servers", System.getenv("KAFKA_BOOTSTRAP_SERVERS"));
props.put("key.serializer", "org.apache.kafka.common.serialization.StringSerializer");
props.put("value.serializer", "org.apache.kafka.common.serialization.StringSerializer");
props.put("acks", "0");
props.put("retries", "0");
props.put("max.block.ms", "100");  // Evitar bloqueig prolongat
```

**Comportament de `send()` segons `max.block.ms=100`:**

| Escenari | Què passa | Resultat |
|----------|-----------|----------|
| **Broker accessible, metadades en caché** | `send()` assigna un buffer al `RecordAccumulator` i retorna un `Future` immediatament. Amb `acks=0`, el Future es resola sense esperar confirmació. | Log enviat normal. |
| **Broker caiguut, metadades ja en caché** (el broker va funcionat i després va caure) | `send()` troba les metadades a la caché, assigna buffer i retorna un `Future`. Amb `acks=0`, el Future es completa al timeout d'entrega. | Log perdut silenciosament (cap re-enviament). |
| **Broker caiguut, sense metadades** (cold start: l'appender acaba d'arrancar i Kafka ja estava caiguut) | `send()` intenta obtenir metadades del topic. Bloqueja fins a 100 ms i **llança `TimeoutException`** (*"Topic videoteca-logs not found in metadata after 100 ms"*). No retorna un Future. | `TimeoutException` capturada al `catch` de `append()`. Log a la consola. |
| **Cold start, DNS unresolvable** (kafka aturat: l'alias `kafka` passa a NXDOMAIN) | El **constructor** de `KafkaProducer` resol el bootstrap (`NetworkUtils`): llança `KafkaException` **abans** de tot `send()`. | Catch de `start()` → status **WARN** (no ERROR: Boot 4 els promo a fatal); `append()` no-op; el servei arrenca (AC-12). |

El cas 3 és el que verifica l'AC-7; el cas 4 (bootstrap unresolvable al
constructor), l'AC-12. Per això el `catch` de
l'appender és imprescindible: sense ell, la `TimeoutException` es
propagaria al `Logger.log()` i al thread que emet el log. Amb
l'`AsyncAppender` (FR-1), qui paga els 100 ms és el **worker** de
l'appender, no el thread de l'aplicació (contracte assíncron, vegeu
NFR-1).

---

## Pla de PRs

| Ordre | Repo | Branch | Contingut |
|---|---|---|---|
| 1 | `videoteca-infra` | `feature/b1-spec` | **SPEC-016 aprovada** (Draft → Approved, evidència al chat) + contracte JSON documentat. Només spec: A3 exigeix l'especificació **aprovada abans de desenvolupar**. |
| 2 | `videoteca-logs` (nou) | `feature/b1-logs-service` | El servei complet: pom, Dockerfile, README, `.gitignore`, app code i tests amb commits RED/GREEN/REFACTOR. |
| 3 | `videoteca-gateway` | `feature/b1-logback-appender` | Appender + `logback-spring.xml` + `spring-boot-starter-kafka` al pom + **ruta `/api/logs/**`** al `application.yml`. |
| 4 | `videoteca-movies` | `feature/b1-logback-appender` | Appender + `logback-spring.xml` + `spring-boot-starter-kafka` al pom. |
| 5 | `videoteca-kafka` | `feature/b1-logback-appender` | Appender + `logback-spring.xml` (ja té kafka). |
| 6 | `videoteca-notifications` | `feature/b1-logback-appender` | Appender + `logback-spring.xml` (ja té kafka). |
| 7 | `videoteca-eureka` | `feature/b1-logback-appender` | Appender + `logback-spring.xml` + `spring-boot-starter-kafka` al pom. |
| 8 | `videoteca-actors` | `feature/b1-logback-appender` | Appender + `logback-spring.xml` + `spring-boot-starter-kafka` al pom (el gitlink ja existia a infra). |
| 9 | `videoteca-infra` | `feature/b1-compose-integration` | Compose: `elasticsearch` + `logs` + `actors` (amb `SPRING_DATASOURCE_USERNAME/PASSWORD`) + `kafka-topics-init` + `KAFKA_BOOTSTRAP_SERVERS` a gateway/movies/eureka/actors; `.gitmodules` + gitlink de `services/logs` + **bump del gitlink d'`actors`** al SHA de l'appender; `volumes: elasticsearch_data`; memòria. |

Per què aquest ordre: el **PR 1 és la spec aprovada** (A3: es desenvolupa
després d'aprovar, no abans); el **PR 2** és el repositori nou; els
**3–8** són productors, independents entre ells; el **PR 9**
(integració) és **darrer** perquè és qui fa els **dos bumps de
gitlink** — `services/logs` (nou) i `actors` (al SHA de l'appender). Si
la integració anés al 8, el bump d'`actors` quedaria orfà (el PR 8 ja
hauria passat). Les dues PRs d'infra separen **contracte** (1)
d'**integració** (9). La ruta `/api/logs/**` viu al **repositori
`gateway`** (PR 3), no a infra: els submòduls no s'ediquen des d'infra,
només es fa bump del gitlink.

Els PRs 2–9 usen `docker compose up -d --build` per verificar que tot
arrenca. QA + Devil's Advocate a cada PR; merge commit; branches conservades
al GitHub. Totes les PRs enllacen **SPEC-016** i porten evidència de proves
(METODOLOGIA §3).

---

## Risc i notes

- **`actors`: de fora del compose a DINS (decisió 2026-12-29).** Anterior
  era la decisió d'excusar-lo («fora del compose → no pot arribar al
  broker»). Rebutjada per la valoració humana: «tots els microserveis
  Java» de l'enunciat **s'ha de demostrar**, i «estar fora del Compose»
  no porta a quedar-se fora del requisit. **Opció A (triada): incorporar
  `actors` al Compose** — entrada de compose (datasource → `mariadb:3306`,
  `KAFKA_BOOTSTRAP_SERVERS`, `depends_on` mariadb+kafka),
  `spring-boot-starter-kafka` al pom i còpia de l'appender amb
  `<serviceName>actors</serviceName>`. Sense client Eureka (l'appender no
  s'inscriu al registry) i sense port a l'host. Verificat: Boot 4.1.2,
  Dockerfile existent (B4), `ddl-auto: update` ja hi era, gitlink ja
  registrat. **Opció B** (documentar l'excepció) era més feble: un «tots»
  de 5 de 6 amb un forat justificat. Documentat al `README.md` d'infra.
- **Contracte de sincronia de l'appender.** Les 6 còpies (gateway,
  movies, kafka, notifications, eureka, actors) han de romandre
  sincronitzades en el mateix contracte JSON (FR-2): un canvi de format
  exigeix canvi simultani als 6 productors i al consumidor, amb
  `JsonContractTest` a tots (relació amb la millora B2 #8).
- **`eureka` com a microservei de logs.** Eureka és un Eureka Server.
  L'enunciat diu "tots els microserveis Java" i Eureka en Java. El
  `KafkaLogbackAppender` s'hi pot afegir sense problema: Eureka té un
  `spring.application.name: eureka`. Caldrà afegir `KAFKA_BOOTSTRAP_SERVERS`
  al compose i `spring-boot-starter-kafka` al `pom.xml`.
- **`serviceName` per al camp `service` del JSON.** L'appender s'inicialitza
  abans del context de Spring. La propietat es passa com a paràmetre de
  configuració de l'appender al `logback-spring.xml` de cada servei
  (`<serviceName>movies</serviceName>`). L'appender té un `setServiceName()`
  estàndard de Logback. No cal ni variable d'entorn ni property de Spring.
- **Dos `KafkaProducer` al servei `kafka`.** El `kafka-service` ja té un
  producer Spring-managed (`KafkaTemplate`) per als events (`acks=all`,
  `retries=3`, topic `videoteca-events`). L'appender n'afegeix un de seght,
  amb configuració independent (`acks=0`, `retries=0`, `max.block.ms=100`,
  topic `videoteca-logs`). Dos productors al mateix broker no tenen
  conflicte: cadascu és una instància independent amb els seus propis
  productors/brokers.
- **`max.block.ms` a l'appender.** Sense aquest paràmetre, `send()` pot
  bloquejar fins a 60 segons (valor per defecte de `max.block.ms`). Amb
  `100ms`, el `send()` o bé retorna un Future (metadades en caché) o bé
  llança `TimeoutException` després de 100ms. El `catch` de l'appender
  captura l'excepció. L'impacte de 100ms per event és l'única limitació
  quan el broker està caiguut; l'`AsyncAppender` (FR-1) limita l'impacte
  a un sol thread worker, no als threads de les peticions.
- **`ELASTICSEARCH_URIS` al `logs`.** La property Spring Boot és
  `spring.elasticsearch.uris`. El binding relaxat d'env var és
  `SPRING_ELASTICSEARCH_URIS`, no `ELASTICSEARCH_URIS`. Per tant, l'`application.yml`
  del `logs` ha d'usar un placeholder explícit:
  `uris: ${ELASTICSEARCH_URIS:http://elasticsearch:9200}`. Alternativa:
  fer servir `SPRING_ELASTICSEARCH_URIS` al compose i eliminar el placeholder.
- **Elasticsearch `vm.max_map_count`.** ES 8.x usa `mmapfs` per als
  segments de l'índex i requereix `vm.max_map_count >= 262144` al host
  (Linux). Verificar amb `sysctl vm.max_map_count`. Docker Desktop
  (macOS/Windows) ja inclou aquest valor. Si el contenedor ES no arrenca,
  és la causa probable. Documentat al README d'infra.
- **El `logs` no exposa port a l'host.** Solament el gateway (`:8090`) és la
  porta d'entrada. El port `8085` és intern de la xarxa de Compose. Cap
  conflicte de port amb `kafka-ui` (`8085` a l'host, no intern).
- **`-DskipTests` al Dockerfile.** Per convenció de la casa (B4, FR-2 de
  SPEC-015); el B2 #2 el treurà de tots. Els tests s'executen a CI/CD, no al
  build de la imatge.

---

## Aprovació

- [x] Aprovació humana — **2026-12-30**, evidència: chat de la sessió
  OpenCode (Juan): *«okay i approve the specs, you can start»* sobre la
  v1.2.2 (1122 línies), després de QA+DA ×3 i la 4a valoració humana
  (P1–P5). Aquest PR (`feature/b1-spec`) la porta a **Approved**.
- [x] Aprovació humana **D1 (v1.2.3)** — **2026-12-30**, evidència:
  chat OpenCode (Juan) sobre el verdict del DA al PR #3 del gateway:
  *«Approve option 1: change addError to addWarn in start()'s catch and
  revise AC-12 accordingly»*.
- v1.2.3 (2026-12-30): **D1** del gate §3.5 del PR #3 (gateway): AC-12
  tenia una premissa falsa — kafka aturat a Compose = NXDOMAIN, per tant
  la falla neix al **constructor** de `KafkaProducer` (no al `send()`) i
  l'`addError` de `start()` es promo a fatal per Boot 4 → crash-loop.
  Aprovació humana: `addWarn` (falla recuperable; FR-1 «el servei no
  s'atura mai»); FR-6 amb la branca del constructor; AC-12/DT-5
  reescrites; test de robustesa `startSenseBrokerEmitaAvis`. Evidència:
  live-boot B del DA (crash amb bootstrap unresolvable), probe DNS
  (contenedor aturat → NXDOMAIN), `javap` logback 1.5.38
  (`ContextAwareBase.addWarn(String, Throwable)`) i live-run del fix
  (`Started` 4,14 s amb bootstrap unresolvable).
- v1.2.2 (2026-12-30): fixes de precision de la **quarta valoració
  humana**, verificats amb `javap` als jars reals (spring-kafka 4.1.2,
  logback 1.5.38) i font GitHub: (P1) `ack-mode: MANUAL_IMMEDIATE` —
  `RECORD` no és ack manual (el container confirma sol); (P2)
  `ExponentialBackOffWithMaxRetries(10)` — la classe real de spring-kafka
  (`maxRetries` compta reintents; `maxElapsedTime` el calcula la classe)
  i finestra **recalculada a 181 s** (10 intervals; el 217 anterior era
  una transposició de dígits); (P3) `maxFlushTime` al lloc de
  `shutdownTimeout` (propietat real d'`AsyncAppenderBase`); (P4)
  `getThrowableProxy()` + `ThrowableProxyUtil.asString`
  (`ILoggingEvent` no exposa `getThrowable()`); (P5) clamp `page`/`size`
  als dos costats i DTO de resposta
  `LogPageResponse{content,page,size,totalElements}`.
- v1.2.1 (2026-12-29): fixes de precision de la **tercera passada
  QA+DA** (PASS_WITH_NOTES / APPROVED_WITH_NOTES, 0 blocking): paquet de
  l'appender a l'exemple XML; mecanisme dels 10 intents (`maxAttempts`
  explícit + `max.poll.interval.ms` + `auto.offset.reset=earliest`);
  excepció envoltada al consumer; AC-11 acotada (finestra 217 s); AC-12
  amb `--no-deps`; AC-15 verif. de `kafka-topics-init`; credencials DB
  d'actors + nota `ddl-auto`; pla de PRs reordenat (actors=8,
  integració=9 amb els dos bumps de gitlink); detalls del controller;
  sync de còpies per fitxer; Jackson dels 6 productors.
- v1.2.0 (2026-12-29): aplicades les 8 correccions de la valoració
  humana — contracte assíncron, best-effort, recuperació d'offsets (ES),
  `actors` al Compose, TDD (RED funcional + robustesa), paginació i 4
  combinacions de filtre, privacitat dels logs (NFR-7), topic reproduïble
  + matriu de versions + healthcheck HTTP. Noves AC-12..AC-16.

---

## Referències

- `docs/enunciat-ud2.txt` — B1 (1,5 punts), pàg. 3/6.
- `METODOLOGIA.md` — §1 (SDD), §2 (TDD, §2.6 per B1 i B3), §3 (PR), §6 (DoD).
- `docs/specs/SPEC-015-b4-repos-independents.md` — format de spec, patró
  de submòduls.
- `docs/specs/SPEC-014-pipeline-e2e-email.md` — format de spec amb TDD.
- `.memory/architecture.md` — stack de 11 serveis, ports, regles.
- `.memory/databases.md` — MariaDB, esquema.
- `docker-compose.yaml` — 11 serveis actuals, patron atipic de compose.