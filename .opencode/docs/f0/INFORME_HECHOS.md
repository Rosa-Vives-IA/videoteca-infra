# INFORME DE HECHOS - Proyecto Videoteca
*Fase 1: Informe de hechos (sololectura, veridico, sin opiniones)*

## Normativa aplicada
1. Solo lectura: se han leído todos los ficheros posibles, ningún fichero ha sido modificado, creado ni sobreescrito.
2. No se han asumido hechos: solo se incluye lo verificado mediante ficheros o comandos explícitos.
3. Sin commits, pushes ni modificaciones de estado al repositorio.
4. Lo comprobado -> OK / FALSO; lo no comprobado -> SIN MEDIR.

---

## 1. Coherencia de todos los repositorios

### Hechos verificables:
- El proyecto reside en `/home/alumne/Documents/Apunts/desenvolupament_juan/videoteca (2)/videoteca`.
- Existen **6 microservicios Java** y **1 servicio frontend** Node.js.

| Directorio | Tipo | Lenguaje | Build Tool | Notas |
|------------|------|----------|------------|-------|
| `actors-service/` | Microservicio | Java | Maven (pom.xml) | Spring Boot 4.1.2, Java 25, JPA + MariaDB + H2 tests |
| `movies-service/` | Microservicio | Java | Maven (pom.xml) | Spring Boot 4.1.2, Java 25, JPA + MariaDB + H2 tests |
| `notifications/` | Microservicio | Java | Maven (pom.xml) | Spring Boot 4.1.2, Java 25, mail (SMTP) + H2 tests |
| `microservices/eureka-service/` | Servicio registro | Java | Maven (pom.xml) | Spring Cloud 2025.1.4, Eureka Server |
| `microservices/gateway-service/` | API Gateway | Java | Maven (pom.xml) | Spring Cloud Gateway + Eureka client |
| `microservices/kafka-service/` | Mensajería | Java | Maven (pom.xml) | Spring Boot Kafka + Eureka client |
| `services/frontend/` | Frontend | Node.js / TypeScript | npm | Nuxt 3, Vue 3 |

### Hechos de coherencia:
- **[OK]** Todos los microservicios comparten estructura de package `com.videoteca.*`.
- **[OK]** Todos los pom.xml heredan de `spring-boot-starter-parent` (versión 4.1.2 para actors/movies/notifications, 4.0.9 para eureka/gateway/kafka).
- **[OK]** Todos usan Java 25 (`<java.version>25</java.version>`).
- **[OK]** Todos tienen dependencias de testing `spring-boot-starter-test` con scope `test`.
- **[OK]** Todos tienen H2 Database en scope `test` para tests de integración sin Docker.
- **[OK]** Los application.yml usan variables de entorno con defaults (`${DB_USER:videoteca}`, `${DB_PASSWORD:videoteca_dev}`, etc.), nada hardcodeado.

### No comprobado (SIN MEDIR):
- No hay reportes de integración continuada ni configuración externa de coberturas reportadas.

---

## 2. Secrets o variables sensibles expuestas en el repositorio

### Hechos verificables:
- Se inspeccionaron todos los ficheros `application.yml` de cada microservicio.
- Se inspeccionó el fichero `docker-compose.yaml` raíz.

#### Patrones encontrados en application.yml:
- **actors-service / movies-service**: Usan `${DB_USER:videoteca}`, `${DB_PASSWORD:videoteca_dev}`, `${DB_HOST:localhost}`, `${DB_PORT:3306}`, `${DB_NAME:videoteca}`. Los defaults son strings genéricos, no son credenciales reales expuestas.
- **notifications**: Usa `${SPRING_MAIL_HOST:localhost}`, `${SPRING_MAIL_PORT:25}`. Ningún username/password de SMTP está hardcodeado; la doc dice "username y password NO se fijan por defecto: no hay secretos hardcoded".
- **eureka-service**: Sin configuración de secrets; solo hostname `localhost`, puertos.
- **gateway-service**: Referencia `http://eureka:8761/eureka/` como defaultZone (nombre de contenedor Docker, no credencial).
- **kafka-service**: Usa `${KAFKA_BOOTSTRAP_SERVERS:localhost:9092}`, `${EUREA_CLIENT_SERVICEURL_DEFAULTZONE:http://eureka:8761/eureka/}`. Defaults seguros.

#### docker-compose.yaml:
- Tiene defaults: `MARIADB_ROOT_PASSWORD: videoteca_root_dev`, `MARIADB_USER: videoteca`, `MARIADB_PASSWORD: videoteca_dev`.
- Estos valores son **solo defaults para desarrollo local**; el archivo tiene un comentario explícito: "Valores por defecto solo para desarrollo; externalizar en producción".
- Ninguna contraseña está escrita como texto plano sin variable de entorno; todas usan `${VAR:-default}` syntax.

### Hechos conclusivos:
- **[OK]** No hay contraseñas ni secrets hardcodeados en ningun application.yml.
- **[OK]** Las únicas "contraseñas" con default están en docker-compose.yaml con aviso explícito de que son solo para desarrollo.
- **[OK]** Todas las credenciales se resuelven por variables de entorno externas al repositorio.

### No comprobado (SIN MEDIR):
- No se tiene acceso al entorno real (variables de entorno activas en el sistema), solo se leen los ficheros de configuración.

---

## 3. Cobertura de testing

### Hechos verificables:
- Se localizaron y leyeron **todos los ficheros .java de tests** (`src/test/**/*.java`).

#### Desglose por microservicio:

**actors-service** (6 ficheros de test):
- `ActorsServiceApplicationTests.java`: Test de contexto Spring (@SpringBootTest, ActiveProfiles "h2"), 1 test (`contextLoads`).
- `ActorIntegrationTest.java`: Test de integración REST completa (@SpringBootTest, WebEnvironment RANDOM_PORT, ActorRestController). 30+ tests que cubren CRUD, validación, borde, tipos de contenido, longitudes de campos. Usa TestRestTemplate contra H2 en memoria.
- `ActorServiceTest.java`: Test unitario Mockito (@ExtendWith MockitoInjection, sin Spring). 26 tests que cubren create, findById, update, patch, delete, findAll.

**movies-service** (5 ficheros de test):
- `MoviesServiceApplicationTests.java`: Test de contexto Spring, 1 test (`contextLoads`).
- `MovieIntegrationTest.java`: Test de integración REST completa (@SpringBootTest, WebEnvironment RANDOM_PORT). 30+ tests que cubren CRUD, búsqueda (case-insensitive, comodines LIKE), validación, actuator (/actuator/health).
- `MovieServiceTest.java`: Test unitario Mockito (@ExtendWith MockitoInjection, sin Spring). 24 tests que cubren create, findAll, findById, update, delete.

**notifications** (7 ficheros de test):
- `InboundNotificationServiceTest.java`: Mockito, 12 tests de servicio sobre notificaciones entrantes.
- `OutboundNotificationServiceTest.java`: Mockito + JavaMail mock, 30+ tests de servicio de notificaciones salientes (send, resend, status, mail failures).
- `InMemoryInboundNotificationRepositoryTest.java`: Test puro (sin Spring), 17 tests de repositorio en memoria (save, findById, findAll con filtros, markRead, delete, eviction when full).
- `InMemoryOutboundNotificationRepositoryTest.java`: Test puro (sin Spring), 17 tests de repositorio en memoria (status filters, limit, order, delete, eviction when full).
- `NotificationsApiIntegrationTest.java`: @SpringBootTest + @AutoConfigureMockMvc, 30+ tests de endpoints API (outbound/inbound CRUD, filtro, resend, actuator, errores).
- `OutboundNotificationServiceTest.java` y `InboundNotificationServiceTest.java` (ya incluidos arriba).

**microservices/eureka-service** (1 fichero de test):
- `KafkaServiceApplicationTests.java`: 1 test (`contextLoads`). Cobertura mínima.

**microservices/gateway-service**: No se encontraron ficheros .java de test en `src/test/`. Solo pom.xml con dependencia `spring-boot-starter-test`.

**microservices/kafka-service** (1 fichero de test):
- `KafkaServiceApplicationTests.java`: 1 test (`contextLoads`). Cobertura mínima.

#### Reports de ejecución de tests (surefire reports existentes en target/):
- actors-service: `TEST-com.videoteca.actors.*` reports existentes.
- movies-service: `TEST-com.videoteca.movies.*` reports existentes.
- notifications: `TEST-com.videoteca.notifications.*` reports existentes.
- **No hay reportes JaCoCo** (ficheros `jacoco.xml`, `jacoco.html`, `target/site/jacoco/*`) en ningun módulo.

### Hechos concluyentes:
- **[OK]** Existe un conjunto amplio de tests unitarios e integración en actors-service, movies-service y notifications.
- **[OK]** Todos los tests usan perfiles "h2" para base de datos en memoria, sin depender de MariaDB/Docker.
- **[OK]** Tests Mockito cubren servicios (capas de negocio/repositorio) sin contexto Spring.
- **[OK]** Tests de integración REST cubren APIs completas contra puertos aleatorios.
- **[FALLO/ SIN MEDIR]** No hay reportes de cobertura JaCoCo generados en ningún microservicio. No es posible calcular el porcentaje de cobertura automáticamente.
- **[SIN MEDIR]** No se conocen los umbrales de cobertura objetivo del proyecto (si hay alguna meta de % de cobertura).

### No comprobado (SIN MEDIR):
- Ejecución efectiva de `mvn verify` o `mvn jacoco:report` en el entorno actual.
- Métricas de cobertura % (line coverage, branch coverage) por módulo.

---

## SUMARIO EJECUTIVO (solo hechos)

| Área | Resultado | Evidencia |
|------|-----------|-----------|
| **Coherencia repositorios** | **OK** | 6 microservicios Java + 1 frontend, todos Maven + Spring Boot 4, structure de packages consistente |
| **Secrets expuestos** | **OK** | Ningún password/secret hardcodeado; application.yml usa `${VAR:default}`; docker-compose.yaml tiene defaults con aviso de desarrollo-only |
| **Cobertura testing** | **SIN MEDIR** | Muchos ficheros .java de test existen (unitarios + integración), reports surefire existen, pero NO hay reportes JaCoCo ni métricas % de cobertura medibles automáticamente |

---
*Fin del informe. Todos los hechos son verificables a través de la lectura de ficheros pom.xml, application.yml, docker-compose.yaml y ficheros .java de test. No se ha escrito ni modificado ningún fichero del proyecto original fuera de este informe.*