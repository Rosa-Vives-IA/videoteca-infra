# 00index — Índice de memoria (Videoteca)

> Índice compacto de `.memory`: léelo al empezar; abre el doc completo
> solo si necesitas detalle. **Última actualización: 2027-01-02** —
> regla 9 de `AGENTS.md`: mantener en sync ante cualquier cambio.

## Documentos
| doc | l. | secciones clave |
|---|---:|---|
| `architecture` | 143 | topología (B1: logs+ES+actors) · 8 submòduls · **block `compose-topology` (FR-9.1: 15 files a mà)** · Reglas (+logs, healthchecks) · capa Spring Boot |
| `current-state` | 800 | **Cambio 2027-01-02 (5) SPEC-018 B3 Draft (PR 0)** · (4) gate §3.5 PR 13 + tractament N1–N6 · (3) B2 tancat · (2) PR 12 · (1) PR 11 · (8)–(1) B1 · 2026-12-29 SPEC-016 · 2026-12-28 B4+Bloc A+E2E |
| `databases` | 32 | MariaDB · credencials dev · esquema (init automàtic) · movies-service |
| `decisions` | 80 | decisions tècniques (bullets) |
| `learnings` | 762 | B1/B0 (appender, D1, ES 9.4.8…) + **B2 SPEC-017: 25 ítems** |
| `security` | 53 | credencials dev · dades personals · límits de l'agent |
| `videoteca/*` | — | recuerdos v1 MCP `shared-memory` (per categoria) |

## Hechos clave (TL;DR)
- **B3 EN CURS (2027-01-02, SPEC-018 v1.0.0 Draft, PR 0)**: funnel
  anònim (5 events, uid, `funnel_interaccio`, 3 endpoints, `/funnel`,
  7è appender, 16è servei, 9è submòdul); 8 PRs; gate §3.5 + aprovació.
- **B2 TANCAT (2027-01-02, SPEC-017 v1.2.0, 15 PRs 0–13):** norms
  #2/#4/#6/#7/#9 → 4 scripts + 4 workflows. #2 guard skipTests +
  `ci.yml` ×8 · #4 sweep 9 repos (`git`+`dir`) + hook ×9 + gitleaks
  8.30.1 · #6 deny `edit AGENTS.md` + CODEOWNERS + ruleset · #7
  `check-compose` · #9 `compose-topology` + `check-memory-sync`
  (NFR-5). Runner **16/0**; informe **10 demos**; sweep **9→0** (AC-8);
  live-build AC-20 (15 serveis, Eureka 5, POST→201→email); AC-16
  guard→required (ruleset `31046366`); gates §3.5 per PR (4× PWN/AWN a
  #12/#13/#17/#18; **#19 QA PASS + DA REJECT → tractament N1–N6**).
  Check «tot ha entrat per PR»: `git log --first-parent --no-merges` → només el root.
- **B1 tancat (2027-01-01, PR #9 `adbc4f9`):** 6 productors → topic
  `videoteca-logs` → `logs` → Elasticsearch **9.4.8** → gateway
  `/api/logs`; broker caient → WARN `addWarn` (D1); logs#4 `c0b7118`
  (19/19); SPEC-016 v1.2.3.
- **B4 + Bloc A (2026-12-28):** matriu 7/7 × 3; **submòduls amb SHA
  pin** (SPEC-015); `security.md`; init MariaDB (5/1000/16); lliurement+README.
- **Pipeline E2E:** `POST /api/movies` (**snake_case**:
  `anio_estreno`/`genero_id`) → PUB → `videoteca-events` → SUB →
  **Mailpit** (1025/8025). Contract `{id, titulo, anio_estreno,
  duracion_minutos, genero_id, genero_nombre}` (join JPQL).
- **Trampas conegudes** (ver `learnings`): 502 = sense instancia
  Eureka; imagen stale → `up -d --build`; `Map.copyOf` nulls;
  `server:`/`eureka:` dins de `spring:`; placeholder `:-`; `../../utils`;
  NBSP/copy-not-retype; jq `index(.key)`/`[x] | length`/`--arg`;
  here-string fantasma; `(cap` prefix; POST snake_case.
- **Credenciales:** només dev local; mai a `.memory` (regla 6).

## Recuerdos v1 (shared-memory, project `videoteca`)
- `task_state/813a164d…` — B3 PR 0: SPEC-018 Draft + gate §3.5 (**v17**).
- `convention/ebe27ad9…` — Stakeholder specs = **Rosa** (humà).
- `convention/f95dc9ab…` — Preservar branch head de cada PR merged.
- `decision/e2018af1…` — B4: submòduls amb SHA pin.
- `failure/3b6cc121…` — NPE `Map.copyOf` (v2).
- `architecture/1e866d1d…` — Capa Spring Boot (v3).

## Mantenimiento
- **Regla 9:** davant canvi a `.memory` (MCP o edició directa),
  refresca línies i fets; objectiu **≤60 línies**.
- MCP `shared-memory` (project `videoteca`): cada `memory_write` crea
  `.memory/videoteca/<categoría>/<uuid>.md`.