# Estado actual — Videoteca (últimos cambios: 2026-12-27)

## Cambio 2026-12-27 (1): Ruta de películas añadida al gateway

Se añadió la ruta `/api/movies/** → lb://movies` al `application.yml` del gateway
(`services/gateway/src/main/resources/application.yml`). Anteriormente el gateway
solo tenía la ruta de `/api/messages/**` para kafka-service, pero le faltaba la
ruta para movies-service. Sin esta ruta, el gateway no podía descubrir
movies-service vía Eureka y devolvía 503 "Service Unavailable".

**Archivo modificado:**
- `services/gateway/src/main/resources/application.yml` — añadido bloque de
  ruta `movies` antes del bloque `kafka`.

## Cambio 2026-12-27 (2): OpenCode plugins fix (dos plugins)

### opencode.json — rutas relativas para MCP shared-memory

El MCP shared-memory fallaba porque `opencode.json` contenía rutas absolutas
que apuntaban al directorio incorrecto (`Videoteca/` en vez de
`Videoteca (Copy 1)/`).

**Fix:** Todas las rutas en `opencode.json` ahora son relativas:
- `command`: `.opencode/plugins/opencode-md-memory-v1/memory/server.mjs`
- `cwd`: `.` (raíz del proyecto donde está opencode.json)
- `environment.MEMORY_ROOT`: `.memory`

Verificado: el servidor MCP responde correctamente a initialize, tools/list,
memory_write y memory_search con rutas relativas desde la raíz del proyecto.

### movies.ts — conexión a MariaDB rota

El plugin no podía conectar a MariaDB porque:
1. Host hardcodeado a `localhost` en lugar del nombre del servicio Docker `mariadb`
2. Credenciales hardcodeadas en lugar de usar variables de entorno

**Fix:** Host cambiado a `mariadb`; credenciales usan `process.env.MARIADB_USER`/
`MARIADB_PASSWORD`/`MARIADB_DATABASE` con fallbacks.

### patito.ts — operación matemática incorrecta

El plugin usaba `a + b * a - b` que producía resultados no intuitivos
(ej. patito(5,3) = 17 en lugar de 8).

**Fix:** Operación cambiada a `a + b` (adición simple de dos números).

Verificado: patito(5,3) retorna 8 correctamente. Ambos archivos pasan
`node --check`.

## Verificación (2026-12-27)

- `GET http://127.0.0.1:8090/api/movies` → 200, 1000 películas con `genero_nombre`
- `GET http://127.0.0.1:8090/api/movies/generos` → 200, 16 géneros
- `GET http://127.0.0.1:3001/` → frontend SSR funciona correctamente
- `GET http://127.0.0.1:8085/api/clusters` → clúster Kafka videoteca online
- `GET http://127.0.0.1:8025/api/v1/messages` → Mailpit listo (SMTP desarrollado)
- 10 contenedores `Up`/healthy (`docker compose ps`)
- MCP shared-memory: initialize, tools/list, memory_write, memory_search OK
- movies.ts y patito.ts: sintaxis válida

## Stack completo (10 contenedores saludables)

1. eureka — registro de servicios Spring Cloud Netflix
2. gateway — API Gateway con rutas lb://movies y lb://kafka
3. movies-service — CRUD películas, publisher Kafka, GeneroRepository
4. kafka — broker KRaft con listener INTERNAL:19092
5. kafka-ui — UI web de gestión en :8085
6. mariadb — BD videoteca con esquema Sakila (1000 pelis, 16 géneros)
7. notifications — consumer Kafka + email SMTP
8. mail — Mailpit SMTP dev en :1025, UI en :8025
9. phpmyadmin — gestor BD en :8080
10. frontend — Nuxt 3 en :3001, consume por gateway

**End-to-end flow verificado:**
frontend (`/nova-pelicula`) → POST `/api/movies` → gateway → movies-service
→ INSERT a MariaDB + PUB a kafka-service → SUB notifications → email via Mailpit.