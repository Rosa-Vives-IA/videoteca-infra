# Bases de datos — Videoteca

## MariaDB
- Imagen: `mariadb:11.8`, contenedor `videoteca_mariadb`, volumen `mariadb_data`.
- BD: `videoteca`. Host de red interna de Compose: `mariadb` (puerto 3306).
- Acceso desde el host: solo `127.0.0.1:3306`. phpMyAdmin en `127.0.0.1:8080`.

## Credenciales (solo desarrollo local)
- Las contraseñas tienen valor por defecto en `docker-compose.yaml` y en los
  `application.properties` de los servicios, **solo para desarrollo local**.
  En entornos reales se externalizan (`MARIADB_ROOT_PASSWORD`,
  `MARIADB_USER`, `MARIADB_PASSWORD`; ver cabecera de docker-compose.yaml).
- Usuari d'aplicació: `videoteca` (variables `MARIADB_USER`/`MARIADB_PASSWORD`).

## Esquema (BD `videoteca`)
- Esquema maestro: `resources/mariadb/videoteca-simple.sql` (Sakila
  simplificat, 6821 línies). **Init automàtic:** el compose el munta a
  `/docker-entrypoint-initdb.d` i l'entrypoint de MariaDB l'executa només al
  primer init (volum de dades buit). El `videoteca-simple.sql` de l'arrel era
  un duplicat idèntic: esborrat el 2026-12-28 (branch `docs/bloc-a-closure`).
- Tablas: `actor`, `director`, `genero`, `pelicula`, `pelicula_actor`.
- `pelicula`: `id`, `titulo`, `sinopsis`, `anio_estreno` (YEAR),
  `duracion_minutos`, `genero_id` (FK), `director_id` (FK, nullable).
  Lleva 1000 filas de datos de ejemplo.

## Uso desde los microservicios
- **movies-service** es el único consumidor de la BD (solo lectura de
  `pelicula` y de `genero` — el join por `genero_id` resuelve el nombre del
  género en `GET /api/movies`). Conecta a `jdbc:mariadb://mariadb:3306/videoteca`
  (nombre del servicio de Compose, NO `127.0.0.1`).
- `spring.jpa.hibernate.ddl-auto=none`: los servicios **no crean ni modifican**
  tablas; el esquema lo gestiona el SQL maestro de `resources/mariadb/`.
