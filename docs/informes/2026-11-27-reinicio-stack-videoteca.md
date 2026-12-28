# Informe — Destrucción y relevo del stack Docker (videoteca)

- **Fecha:** 2026-11-27
- **Skill:** planissi
- **Acción:** `docker compose down` (destrucción de contenedores y red) → `docker compose up -d` (relevo).
  Los volúmenes nombrados (`mariadb_data`, `kafka_data`) se conservaron; **no se perdió ningún dato**.

## Estado final del stack

| Servicio        | Contenedor            | Puerto (host → contenedor) | Estado        |
|-----------------|-----------------------|----------------------------|---------------|
| mariadb         | videoteca_mariadb     | 127.0.0.1:3306 → 3306      | Up (healthy)  |
| phpmyadmin      | videoteca_phpmyadmin  | 127.0.0.1:8080 → 80        | Up            |
| kafka           | videoteca_kafka       | 127.0.0.1:9092 → 9092      | Up (healthy)  |
| eureka          | videoteca_eureka      | 127.0.0.1:8761 → 8761      | Up (healthy)  |
| gateway         | videoteca_gateway     | 127.0.0.1:8090 → 8080      | Up (healthy)  |
| kafka-service   | videoteca_kafka_service | 127.0.0.1:8082 → 8081   | Up (healthy)  |
| frontend        | videoteca_frontend    | 127.0.0.1:3001 → 3001      | Up            |

Todos los healthchecks pasan correctamente tras el reinicio.

## Verificaciones realizadas

1. **Conexiones entre microservicios**
   - `kafka-service` → `kafka:19092` (listener INTERNAL, red interna de Compose): OK.
   - `gateway` → `eureka:8761` (registro de servicios): OK; `GATEWAY-SERVICE` y `KAFKA-SERVICE` quedan registrados en Eureka con estado UP.
   - `frontend` → `gateway:8080` (`NUXT_GATEWAY_URL`): OK; el frontend responde HTTP 200 en `127.0.0.1:3001` y contacta el gateway correctamente (el error que reporta es un 404 de la ruta, ver "Anotaciones").
2. **Referencias entre microservicios**
   - Rutas del gateway: solo existe la ruta activa `/api/messages/**` → `lb://kafka-service`. La ruta de películas está comentada en `application.yml` a la espera del futuro microservicio `videoteca` → comportamiento esperado.
   - Kafka: topic `videoteca-events` recuperado del volumen persistente.
3. **Volúmenes de montaje**
   - `videoteca_mariadb_data` → `/var/lib/mysql` (mariadb): montado correctamente.
   - `videoteca_kafka_data` → `/var/lib/kafka/data` (kafka): montado correctamente; datos persistidos.
   - La BD `videoteca` existe con 0 tablas (aún no se ha cargado ningún esquema/datos; estado anterior al reinicio).
4. **Prueba end-to-end de mensajería**
   - `POST http://127.0.0.1:8090/api/messages` (vía gateway) → respuesta `{"destination":"videoteca-events:0","message":"prueba post-reinicio"}`.
   - Producer: `Enviando mensaje al topic 'videoteca-events': prueba post-reinicio`.
   - Consumer: `Mensaje recibido: prueba post-reinicio`. **Ciclo produce/consume verificado OK.**

## Errores / avisos detectados

| # | Severidad | Detalle | Corrección |
|---|-----------|---------|------------|
| 1 | Aviso (cosmético) | `docker compose up` avisa: volumen `videoteca_mariadb_data` "already exists but was not created by Docker Compose" (creado previamente con otro nombre de proyecto Compose). | Sin acción: el volumen y sus datos se reutilizan correctamente. Opcional: declarar `external: true` en el volumen si se quiere silenciar el aviso. |
| 2 | Preexistente (no provocado por el reinicio) | El consumer de `kafka-service` lanza `MethodArgumentNotValidException: Payload value must not be empty` al leer un registro `KafkaNull` (payload vacío) en el offset 0 del topic `videoteca-events`, dato antiguo del volumen persistente. El consumer no se detiene: procesa el resto de mensajes correctamente (verificado con el mensaje de prueba). | No es un error de Docker ni del arranque. Mejora de aplicación pendiente (a nivel de código): filtrar `KafkaNull` en `MessageConsumerListener`. |
| 3 | Esperado | `GET /api/movies` → 502 en el frontend: el gateway responde 404 porque no tiene definida ninguna ruta para `/api/movies` (la ruta está comentada hasta que exista el microservicio `videoteca`). | Sin acción: comportamiento por diseño del gateway actual. |
| 4 | INFO temporal (arranque) | Rebalances de consumer Kafka ("not the correct coordinator") y aviso de Bean Validation en Eureka durante el inicio. | Sin acción: mensajes transitorios normales del arranque; no persisten. |

**Errores de Docker Compose detectados: 0.** No se ha modificado ningún servicio ni el `docker-compose.yaml`.
