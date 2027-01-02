# Estado actual — Videoteca (última actualización: 2027-01-02)

## Cambio 2027-01-02 (5): B3 — PR 0 `feature/b3-spec`: SPEC-018 Draft (678 l.)

### SPEC-018 — B3 Funnel propi (1,25 pts) — v1.0.0 Draft (gate §3.5)

- **Abast**: funnel anònim catàleg→alta. 5 esdeveniments
  (`CATALOG_VIEW`, `FORM_OPEN`, `FORM_SEND`, `ALTA_OK`, `ALTA_ERROR`);
  uid UUID v4 a `localStorage` (degradació: memòria de mòdul → no-op);
  taula `funnel_interaccio` a MariaDB `videoteca` (init
  `resources/mariadb/02-funnel.sql`, `ddl-auto: none`); `POST
  /api/funnel` (201+`{id}`; 400 validació) + `GET
  /api/funnel/recorregut?uid=…` (cronològic `data_hora ASC, id ASC`;
  200+`[]` si desconegut) + `GET /api/funnel/resum` (`COUNT(DISTINCT
  uid)`/pas; % 1 decimal HALF_UP, `null` si denominador 0; `ALTA_ERROR`
  amb % de `FORM_SEND`); pàgina `/funnel` (recorregut + resum); 3
  rutes Nitro same-origin; gateway `funnel` → `lb://FUNNEL`; 16è
  servei del compose (port intern); **7è appender** (byte-lock
  gateway `8b7a371`); 9è submòdul `services/funnel`.
- **Estructura de la spec**: 11 FR + 6 NFR + 7 DT + 19 AC + matriu de
  traçabilitat B3→FR→AC + TDD (RED/GREEN/REFACTOR als PR 2-3) + pla
  de 8 PRs (0 spec + sèrie 1–7) + R1–R6.
- **Decisions aprovades (stakeholder, chat 2027-01-02)**: microservei
  nou (DT-1) + MariaDB existent (DT-2) + port intern (DT-5) + 7è
  appender + `ALTA_ERROR` germà d'`ALTA_OK` (DT-4); condicions:
  degradació uid (FR-1.2), aïllament de fallida (NFR-1), percentatges
  al servidor (FR-7.4/DT-7), privacitat GDPR (NFR-2: UUID =
  identificador en línia = dades personals), camí same-origin (FR-3).
- **Doc-checks (fets al disc, 2027-01-02)**: enunciat B3 L240-273 +
  repartiment L37 + checklist L333-339; lliurement L95-96 (TDD B1+B3)
  /L165-172 (⏳ pendent)/L216-217 (README); `security.md` L33-36;
  SPEC-016 L167 (contracte 6 còpies); frontend 53/208 l. + `onSubmit`
  L85; gateway 3 rutes; runner `tests/b2/run.sh` 16/0. Comptes: 6
  productors→**7è**, 5 clients Eureka→**6è**, 15 compose→**16è**,
  topologia 15→**16** files, 8 submòduls→**9è**.
- **PR 0**: spec (v1.0.0 **Draft**, català, `## Aprovació` pendent) +
  memòria (Cambio (5), 00index, decisions B3, `task_state` v16→v17).
  Gate §3.5 = QA+DA sobre el document; després aprovació humana
  (chat) → `## Aprovació` (data+evidència) + Estat **Approved**
  (pot amendre el branch abans del merge, precedent PR 0 de B1/B2).

## Cambio 2027-01-02 (4): B2 — gate §3.5 del PR 13: QA PASS + DA REJECTED → tractament (N1–N6)

### Gate §3.5 (lleuger, infra#19, head `e8c8af8`)

- **QA PASS** (comment `8313593812`): 8/8 punts verms; F1/F2 INFO
  (3× `aws-access-token` al cos de la SPEC-017 = tokens de demo, el
  filtre els cobreix; stack 12 min, probe POST→201 id 1006 el tancà).
- **DA REJECTED** (comment `8313688992`, 11.468 B): confirmacions
  pròpies (runner 15/0 + no-gitleaks 14/0+SKIP; sweep 9→0 + mutació
  1 trobada/exit 1 + `--extra` 2 troballes; gitlinks 8/8; AC-16 4/4 +
  ruleset; AC-20 id 1007, Mailpit 2→3; check-compose 13/7/10+5;
  check-memory-sync 15/0) + **N1–N6**. El REJECTED es fonamenta en el
  lot ajornat: l'informe el donava «resolt» i el diff no el lliurava.
- Decisió de tractament: commit **dalt** de `e8c8af8` (precedent PR 12
  `6e79c3f`), merge amb `expectedHeadSha` del head post-tractament.

### Tractament aplicat (5° commit del branch)

- **N1 (MEDIUM)** — `sweep_pass` false-clean: rc≠0 + stdout buit →
  `[]` davant del guard jq → «0 troballes, exit 0» (reproduït:
  script de HEAD + stub `exit 3` → «2 fonts → 0 troballes»). Fix:
  branch de crash (violation visible) + cas **#4b** al runner (stub
  autònom). Runner **16/0**; live sweep 9→0 intact.
- **N2 (MEDIUM)** — spec: FR-2.4 + FR-4.3 (`submodules: recursive` →
  checkout pla + `SUBMODULE_TOKEN`), NFR-2 (+`python3`/PyYAML),
  FR-7.1.1 + R6 (fallback YAML → python3/PyYAML).
- **N3 (LOW)** — hook `jq` guard; nota fixture README (**2 findings**:
  `README.md:9` + `aws.txt:8`, verificat); nota hooksPath al README
  d'infra; `aws.txt` trailing `\n`.
- **N4 (LOW)** — taula de tractaments de l'informe: procedència
  recol·locada (sweep = PR 9/infra#12 `8292979573`; PyYAML = PR 11/
  infra#17 `8312810809`; memòria = PR 12/infra#18 `8313203431`) +
  files N1-sweep i PyYAML + columna Fitxer(s).
- **N5 (LOW)** — AC-21/NFR-4 persistit: frontend **6 s**; Java
  **40–50 s** (check-runs dels gitlinks pinjats, 2027-01-01).
- **N6 (LOW)** — AC-19 spec: v12→**v16**.
- **Opcional** — lliurement: 7→8 submòduls (B4→B1, `logs`).
- **Memòria** — current-state (4), learnings **#24–25**, 00index,
  task_state v15→**v16**. Merge pendent d'aprovació humana.

## Cambio 2027-01-02 (3): B2 — PR 13 tancat (`feature/b2-closure`): millores de l'arnès (SPEC-017)

### PR 13 (cross-AC) — `feature/b2-closure` → merge (PR #19)

- **Gitlink ×8** (`cf9c5f8`): actors `8e7798a`, eureka `0315834`,
  frontend `dd5798a`, gateway `2df36db`, kafka `dfb01c7`, logs
  `2ecf07b`, movies `5f8539e`, notifications `aff6e7d` — local==origin
  després de fetch (AC-5); amb el bump, **`skiptests-guard` passa a
  required i verd** (AC-16; els Dockerfiles pinjats ja porten la
  matriu B2). Mecanisme: regla `required_status_checks` al ruleset
  `31046366` (context `guard`, `strict=false`,
  `do_not_enforce_on_create=true`); `compose`/`memory`/`sweep`
  segueixen non-required (només el guard transiciona, L560-562);
  PR #19 `unstable`→`clean` en aplicar-ho. 4/4 check-runs verds.
- **AC-17 — informe** `docs/informes/2027-01-02-b2-millores-arnes.md`:
  **10 demos (5 falles + 5 passos)** amb enllaços de PR i sortides;
  runner B2 **15/0** (el cas `#4` amb gitleaks 8.30.1 descarregat al
  PATH); taula d'enllaços infra (#10–#18) + sèrie 2–8 (gateways/kafka/
  notifications/eureka/movies #3, actors/logs #5, frontend #1).
- **AC-8 — sweep de tancament**: `check-secrets-sweep.sh` → **9 fonts
  → 0 troballes** (git+dir, filtre de demo) sobre main/master
  actualitzat (2027-01-02).
- **AC-20 — live-build** `up -d --build` amb tests: **15 serveis**
  (14 Up + `kafka-topics-init` Exited (0)), **Eureka 5 clients**
  (GATEWAY/KAFKA/LOGS/MOVIES/NOTIFICATIONS), pipeline
  `POST /api/movies` → **201** (id 1005) → Mailpit **0→1**. Trampa:
  el POST va en **snake_case** (`anio_estreno`/`genero_id`); camelCase
  → 400.
- **AC-18 — lliurement**: B1 ✅ (escriptura de tancament: SPEC-016
  v1.2.3, 6 productors, ES 9.4.8, D1 addWarn, logs#4 19/19) + B2 ✅
  (5 normes, 15 PRs, informe 10 demos) + checklist «Proves passant +
  B2» completada.
- **AC-19 — memòria**: `learnings.md` **730 l.** (+23 ítems B2, cua
  buïdada), `00index.md` **≤60 l.** (reescrit), `current-state`
  (2)+(3), MCP `task_state/813a164d…` **v14→v15** (v15 = post-merge,
  precedent B1 Cambio (8)).
- **Lot de tractaments** (documental, resolt a l'informe): DA N1≡QA N1
  PR 12 (REFACTOR intracommit) + QA F1 PR 12 (fixture `compose-memory-
  drift.yaml`, spec-gap) + lot ajornat PR 10/11 (`traktament.md` +
  traktaments PR 11: F1≡N5, F3≡N2, F2, N3, N4, N6, N8, N7/N9 INFO).
- **B2 TANCAT**: PRs 0–13, gates §3.5 a la sèrie, deute 0.

## Cambio 2027-01-02 (2): B2 — PR 12 tancat (memòria al dia, FR-9): infra #18 merge `a7f5921`

### PR 12 (rule #9) — `feature/b2-memory-sync` → merge `a7f5921`

- 4 commits: RED `0ccda3a` (runner 10/3, exit 127) → GREEN `d7c9d02`
  (13/0) → carry `b598074` (sync PR 11 a bord, Rosa convention) →
  **tractament `6e79c3f`** (DA N2+N3+N4). Merge `merge` +
  `expectedHeadSha 6e79c3f` (API==local); parents `cf7c677`+`6e79c3f`;
  diff d'arbre buit; head remota preservada; branch local esborrada;
  runner **14/0** al punt de merge; check-run `memory: success` al
  propi merge.
- **FR-9.1**: block `compose-topology` a `architecture.md` (marcatges
  start/end, **15 files** canòniques `| servei | imatge/build | ports |`,
  generat del compose viu, mantingut **a mà**). **FR-9.2**:
  `check-memory-sync.sh [--compose] [--memory]` — trio
  serveis/font/ports + estructura (duplicats, malmeses, ghosts), exit
  0/1/2; **NFR-5**: només el llegix (hash runner 3 punts + demo 15b
  `d5ebe480…` identic). **FR-9.3**: `memory-sync.yml` (verd des del
  PR 12; required-vs-non-required al PR 13, AC-16).
- **Demo #9**: AC-14 (15/8/7/13, exit 0) · AC-15 drift **generat en
  calent** (sed 3001→3002 del compose viu, mai fixture 300 l. que
  caduca; autoguard: sed no-op → #8 falla) → 1 diff legible · NFR-5
  hash identic.
- **Gate §3.5**: QA **PASS_WITH_NOTES** (`8313085586`; RED' a worktree
  10/3 verbatim; F1 LOW = fixture estàtica del tree L118/L430,
  spec-gap mateixa família F1≡N5 del #17; N1–N6 cosmètiques) + DA
  **APPROVED_WITH_NOTES** (`8313161545`; **17 mutacions pròpies,
  15/17 cuinades**; N1 MEDIUM REFACTOR intracommit; N2 ports
  ordre-sensible; N3 runner sense exit-2; N4 `(cap` prefix; N5/N6
  INFO). Tractament: comment `8313203431` (3.056 B, read-back identic).
- **Tractament `6e79c3f`**: N2 ports per conjunt (`jq sort` al canó +
  `tr|sort|paste` al block; probes: ordre invers → 0, port real 1026 →
  diff) · N4 `(cap)` prefix tancat 5 car. (`(captain)` → diff;
  `(cap)` → compatible) · N3 assert exit-2 al runner (13/0→**14/0**);
  QA N2 (SHA carry `7d6380c`→`b598074` al body) → PATCH pre-merge
  (read-back identic). 6 probes a `tractament-probes.txt`.
- **Trampes** (cua #21–22, sync PR 13): (a) `awk -F'|'` — check `NF<4`
  abans dels gsub + cel·la buida (`| c | c |` dóna NF=4 amb `$4=""`);
  (b) here-string buit → **fantasma** «al block, no al compose» sense
  nom (guard `f1` buit); (c) `jq '[.services] | length'` → 1 (corbata =
  objecte); (d) **sed de la demo re-teclat** amb escaping rovellat →
  no-op → demo mentida (exit 0): **copiar el pattern, no re-teclar**.
- **Lot PR 13** (documental): DA N1≡QA N1 (REFACTOR, MEDIUM) + QA F1
  (fixture estàtica) + lot ajornat PR 10/11 (`traktament.md`).
- **Pendent**: **PR 13** `feature/b2-closure` — gitlink ×8 + informe
  (10 demos) + lliurement B2 ✅ + memory sync (cua **23 ítems** →
  learnings.md, 00index ≤60 l.) + AC-8 sweep + AC-20 live-build +
  guards required/verds.

## Cambio 2027-01-02 (1): B2 — PR 11 tancat (compose segur, FR-7): infra #17 merge `cf7c677`

### PR 11 (rule #7) — `feature/b2-compose-check` → merge `cf7c677`

- 4 commits: RED `28baf44` (fixture + cas #7; runner → exit 127) →
  GREEN `bfe452d` (`scripts/check-compose.sh` + `compose-check.yml`) →
  REFACTOR `5f8857a` (resume per tipus + comptes al camí net) →
  **tractament §3.5 `de7e240`** (DA N1 + N2 + higiene). 5 fitxers,
  5/0 → **9/0** al runner. Merge `merge` + `expectedHeadSha de7e240`
  (API==local); parents `e22580b`+`de7e240`; diff d'arbre buit; head
  remota preservada; runner 9/0 al punt de merge.
- **Gate §3.5**: QA **PASS_WITH_NOTES** (`8312677150`; RED' a worktree
  `28baf44`, F1≡N5 spec-gap PyYAML) + DA **APPROVED_WITH_NOTES**
  (`8312743491`; 10/10, N1 MEDIUM). Tractament: comment `8312810809`
  (read-back 3.175 B — el primer POST va sortir amb el cos «body»:
  `jq --arg e body '{body: $e}'` dóna **literal**, no stream; fix
  `jq -Rs '{body: .}'`).
- **AC-12**: compose viu nèt — **13 ports 127.0.0.1 / 7 imatges pinades /
  10 healthchecks + 5 excepcions** (v5.8.1: build-only **sense** `image`
  sintetitzada; `9200:9200` sol normalitza **sense** clau `host_ip`).
  **AC-13**: fixture → 3 tipus (ports/imatges/healthcheck), exit 1.
- **DA N1 (MEDIUM) — bypass longport**: port amb `target` **sense
  `published`** normalitza `{mode,target,protocol}` (sense `host_ip`)
  però el runtime el publica a port efímera (`0.0.0.0:32768->80/tcp`).
  Desempat: **expose-only no consta a `ports`** (`ports: null`) → sense
  filtre de `published`; report `port ephemeral→target`. Fixture `#7c`
  + probes (longport 0→1, short `"80"` 0→1, expose 0→0, viu 13/13).
- **Trampes del cicle** (cua learnings #19–20, sync PR 13): (a) jq
  `($exempt | index(.key))` — el pipe rebla context, `.key` s'avalua
  sobre l'array → check **mort en silenci** (el runner d'exits és cec;
  el va lliurar la demo AC-13) → 3 assertos de resume al cas #7; (b)
  apostrof `s'espera` dins `jq -r '…'` (runtime, no `bash -n`); (c)
  `jq --arg` literal (comment «body»).
- **AC-16**: `compose-check` **verd des del PR 11** (check-run a
  `cf7c677`: success); required-vs-non-required i `skiptests-guard`
  es decideixen al PR 13.
- **Pendent**: **PR 12** `feature/b2-memory-sync` (FR-9: block
  `compose-topology` a `architecture.md` + `check-memory-sync.sh` +
  fixture drift 3001→3002 + AC-14/15 anti-circularitat) i **PR 13**
  `feature/b2-closure` (gitlink ×8, informe 10 demos, memory sync —
  cua 20 ítems, 00index ≤60 l. —, tractaments ajornats, guards
  required/verds). 8 gitlinks `services/*` dirty fins al PR 13.

## Cambio 2027-01-01 (8): B1 tancat — PR #9 merge `adbc4f9` + SPEC-017 v1.2.0 **aprovada** (Rosa)

### Gate §3.5 del PR #9 i merge

- QA **PASS** (comment `8288509657`) + DA **APPROVED_WITH_NOTES**
  (`8288508106`): diff de 6 fitxers reproduït, gitlink triple-identitat
  (`c0b7118`), 3 béns del merge, memòria sense secrets; **5 notes LOW,
  zero blocking**.
- Amend de memòria `544aaa5` → **`8b19920`** (mateix abast de diff):
  **D1** frase partida de learnings cosida («l'stub manual és viable
  amb un sol constructor»); **D2** «no va comptar» + «4/4 mutacions»
  (learnings + current-state); **D4** «14 Up (11 amb health status)»;
  **D5** convention `ebe27ad9` → **v2** («(v1.2.0)», «el font CI» net,
  00index sync). **D3** (00index 143 l. vs <60): preexistent, anotat.
- Verdicts + tractament D1–D5 + transparència d'amend al PR:
  comment `8288718467`.
- Merge `merge` + `expectedHeadSha 8b19920` → merge commit **`adbc4f9`**
  (parents `0b1d885` + `8b19920`); remote head `feature/b1-f5a-closure`
  **preservat** (convention `f95dc9ab`), branch local esborrada;
  `services/logs` @ `c0b7118` (heads/main). **B1 tancat, deute 0.**

### SPEC-017 v1.2.0 — aprovació humana → PR 0

- **Rosa** (stakeholder, chat OpenCode, 2027-01-01): *«okay, I approve
  it, lets start if PR0»* sobre la **v1.2.0**. `## Aprovació` omplit
  amb data + evidència; **Estat → Approved**. El lot de fixes
  (F14–F18 + D1–D3) i el normalizat `mecanisme` (15+3+2, zero h-formes)
  van dins de la mateixa rodola d'aprovació — sense re-gate de mecànica
  (decisió round-3).
- Bookkeeping: AC-19 i PR-plan #0 apunten `task_state` **v12** (v10
  consumida per PR 9; v11→v12 per l'amend D1/D2 del gate PR 0).
- **PR 0** `feature/b2-spec`: spec (**723 l.**, Approved) + memòria
  (Cambio 8, learnings NBSP, `task_state` v12, 00index sync). Gate:
  QA+DA sobre el document (METODOLOGIA §3.5/§4); aprovació ja
  documentada.

## Cambio 2027-01-01 (7): B1 tancat amb deute 0 — F5a (logs#4) + SPEC-017 v1.2.0

### F5a — query capture (logs#4 merge `c0b7118`)

- **logs#4** `feature/b1-f5a-query-capture` head `f725e12` → merge commit
  **`c0b7118`** (merge commit, `expectedHeadSha` = f725e12, head
  preservada al remote): `LogQueryServiceTest` **19/19** (14 base + 5
  pin F5a), `ArgumentCaptor` sobre `ElasticsearchOperations.search`.
  QA **PASS** (F1 low: newline final cosit per amend) + DA
  **APPROVED_WITH_NOTES** (**4/4 mutacions**: M1 treure
  `withTrackTotalHits`, M2 `Desc→Asc`, M3 swap `addClause`, M4 treure
  `isBlank`; `esNoDisponible` verbatim 579 B MD5 `26ddf5c7…`; N3 taula
  de mutacions al merge; N4 ançorra del pin = DA D3 del gate logs#1).
- **Test del merge (3 be)**: diff d'arbre `f725e12..c0b7118` **buit**
  (merge trivial), suite **19/19 al punt de merge** (`mvn -B verify`,
  BUILD SUCCESS), smoke compose `up -d --build` (rebuild amb el gitlink
  `c0b7118`) → 14 Up (11 amb health status) + sidecar exit 0 (15 serveis) i
  `GET /api/logs` **200 en 25 s** (1210 docs a ES).
- **Deutes B1: 0** (N1 matriu, N2 driver `ca4d152`, N4 context, F5
  mesurat, AC-15 caveat documentat, F5a tancat).
- **infra PR #9** `feature/b1-f5a-closure`: gitlink `e369fae`→`c0b7118`
  + memòria (Cambio 7, learnings ×3, 00index, task_state) + a bord la
  sync Rosa (convention `ebe27ad9` + 00index del working tree).

### SPEC-017 v1.2.0 (B2) — re-gate round-3 tancat

- Feedback humà (8 punts) aplicat → **v1.2.0** (694 línies, 21 AC +
  matriu de traçabilitat). QA round 3 **PASS_WITH_NOTES** (8/8 aterrats,
  0 pèrdues round-2; F14 frase partida, F15 pols, F16–F18 notes de
  traça). DA round 3 **APPROVED_WITH_NOTES**: 8/8 aterrats, tancaments
  round-2 tots presents, fets de binary re-firmats (FR-4.5/R4/R5: 4/4
  experiments sostrets); **D1 (MEDIUM)** — les exclusions del sweep
  només cobreixen la fixture, no el token de demo de la pròsia de
  l'spec (mesurat: `gitleaks dir .` a infra = exit 1, 3×
  `aws-access-token` al fitxer de l'spec) i el pas `dir` no n'hereda
  el filtre → FR-4.4/AC-8 «0 troballes» insatisfiables com a text;
  **D2 (LOW)** — AC-9 no porta «×4 variants de path»; **D3 (LOW)** —
  typos L235/L282/L316/L381/L620/L650.
- La v1.2.0 **no perdia** validesa d'aprovació humana: D1 era
  l'únic compromís de dissenn i el fix va dins del lot (spec untracked,
  PR 0 el porta, sense re-gate de mechanism).
- Pendre: **lot de fixes F14–F18 + D1–D3** → **aprovació Rosa** → PR 0
  `feature/b2-spec` → sèrie 1–13.

## Cambio 2026-12-30 (6): B1 PR 9 — integració compose + docs — **B1 TANCAT**

### Fiancament docs (gate §3.5, mergejats abans del PR 9)

- **logs #3** (head `97197ff`, merge `e369fae`): pin Elasticsearch 9.4.8 al
  README (DT-3: «s'ajusta el pin i s'anota aquí»). QA **PASS** + DA
  **APPROVED** (diff 1/1; rastre de pins; clàusula d'auto-aprovació
  legítima; 9.4.8 = client exacta provat amb runtime).
- **actors #4** (head `5c40b18`, merge `cc0a9dc`): Dockerfile «ja no
  menteix» — actors al compose (FR-4b). QA **PASS** (build exit 0) + DA
  **APPROVED** (`EXPOSE` = metadada, no publicació). Ordre: docs abans
  del PR 9 (F2-B) per tal que la frase sigui vera en fer merge.

### Compose (PR 9)

- **`elasticsearch`**: `docker.elastic.co/elasticsearch/elasticsearch:9.4.8`
  (DT-3 pivot 9.x: el client elasticsearch-java 9.4.8 de SD-ES 6.1.2 és
  `compatible-with=9`; el 8.17.4 contestava 400), single-node, security
  off, 512m, `127.0.0.1:9200`, volum `elasticsearch_data`, healthcheck curl.
- **`kafka-topics-init`**: sidecar `apache/kafka:4.4.0`, `--create
  --if-not-exists --topic videoteca-logs --partitions 1 --replication-factor 1`,
  `restart: "no"`; **exited (0)** (AC-15).
- **`logs`**: build `./services/logs`, :8085 **intern** (kafka-ui ja penja
  el 8085 de l'host → 8080), `KAFKA_BOOTSTRAP_SERVERS` + `ELASTICSEARCH_URIS`
  + Eureka `LOGS`, depends_on kafka+eureka+ES healthy, healthcheck curl
  readiness (el Dockerfile afege curl).
- **`actors`** (FR-4b, Opció A): datasource `jdbc:mariadb://mariadb:3306`
  + `MARIADB_USER/PASSWORD`, `KAFKA_BOOTSTRAP_SERVERS`, depends_on
  mariadb+kafka healthy; **cap port ni healthcheck** (sisé productor).
- `KAFKA_BOOTSTRAP_SERVERS: kafka:19092` a gateway/movies/eureka/actors
  (kafka-service i notifications ja el tenien).
- **Submòduls**: vuitè (`videoteca-logs` @ `e369fae`) + gitlink bumps ×6
  (actors `cc0a9dc`, eureka `caed736`, kafka `64265bb`, movies `559b5e4`,
  notifications `20ae297`, logs `e369fae`; gateway ja era `8b7a371`).
- Spec: FR-4 L455 + DT-3 pivotats a 9.4.8 (+ paràgraf «Ajust a 9.x»),
  taula L58 «al compose des del PR 9». README/lliurement: 15 serveis,
  topologia amb logs, actors al compose.

### Bateria d'evidència (`up -d --build`, AC-12..AC-16)

- **Eureka**: 5 clients (GATEWAY, MOVIES, KAFKA, NOTIFICATIONS, **LOGS**).
- **D1 re-check (DNS de compose)**: 0 «productidor no creat» als 7
  contenidors amb stack saú. Trampa: el grep és «producti**dor**» (el
  subtring en francès ja comesa un cop — segon cop).
- **Wire/ES**: 622 missatges = 622 docs ES, 6/6 serveis (eureka 163,
  movies 151, kafka 101, notifications 90, actors 68, gateway 49);
  final (post `down -v`): 362 = 362, 6/6.
- **AC-12**: stop kafka → recreate movies `--no-deps` → **Up healthy**,
  WARN «productidor no creat» ×1, append no-op; `GET /api/movies` 500
  breu (cache LB stale del gateway: `NoRouteToHost /172.18.0.10`) → 200.
  **Bou D1 al viu compose**: restart del gateway amb kafka aturat → WARN
  + `Started in 4.28 s` (cap promoció). Recovery: POST 201 (id 1059),
  Mailpit 2→3.
- **AC-13**: `bad-json` al topic → WARN «Log malformat al topic
  videoteca-logs (poison), descartat: bad-json», consumer healthy,
  `/api/logs` 200.
- **AC-14**: size=500→500, size=1000→500, page=0/1 ids diferents,
  size=0/-5 e page=-1 → 200, size=abc → **400** (mai 500).
- **AC-15**: `down -v` → `up -d` → topic recreat de zero, sidecar
  **exited (0)** ×2; caveat: l'auto-create del broker a vegades guanya la
  carrera (topic creat 3 s abans del sidecar → sortida buida) — l'AC ja
  ho veia.
- **AC-16**: cens wire = 596×4 camps + 26×5 (`exception` opcional), cap
  camp extra.
- **F5 (StatusManager)**: mesurat — superviventia + recuperació +
  no-promoció; el recompte exacte d'status és silent per disseny (taxa
  dels gates: 351/361 per ~50 s); palanca = `statusListener` per servei
  (l'appender és byte-lock ×6). A learnings.
- **Pipeline**: POST /api/movies → 201 → MOVIE_ADDED → notifications →
  Mailpit (1→2→3) → logs al topic → ES.

### Deus tancades

- **F5 (StatusManager)**: mesurat + documentat (learnings).
- **N4 (@SpringBootTest movies/eureka)**: tancat per live-boots + D1
  in-suite (kafka/notifications); movies/eureka romanen l'únic pair
  sense context test — documentat.
- **F5a (captura del `Query`)**: low, obert (anotat al PR 9).
- **N2 driver** (`ClientDriver`): lliçó a learnings. **N1 matriu
  kafka-clients**: tancada.
- `architecture.md` repintat (B1); 00index en sync; task_state **v8**.

## Cambio 2026-12-30 (5): B1 PRs 4–7 — quatre productors amb gate (movies/kafka/notifications merged; eureka al gate)

### PR 4/9 (movies) merged `559b5e4`

- RED `1881fd9` (14/14 falles: 6F+8E — stub payload buit + XML absent) →
  GREEN `63b52ac` (14/14) → REFACTOR `07f1c83` (14/14); **6 fitxers amb
  pom** (starter-kafka + comment F4 verbatim de gateway).
- Compose: healthy, MOVIES a Eureka, `/api/movies` 200, wire JSON
  `service=movies` (4 camps; el primer log era el `Cluster ID` del
  mateix producer — recursió acotada). D1 live-boot `kafka-mut:9092` →
  WARN + `Started in 5.067 s`.
- Gate (mateix head `07f1c83`): QA PASS + DA PASS. DA: la **fixture-rename
  del test d'appender és dins la clàusula L167** (byte-lock només
  appender+JCT; el `gateway` residual del JCT és input autodefinit).
- QA N2: el live-boot D1 de movies **necessita la xarxa de compose**
  (datasource `mariadb` hardcoded → `UnknownHostException` mata el context
  abans de l'observació D1 en bridge aïllat).

### PR 5/9 (kafka) merged `64265bb`

- **Sense canvi de pom** (starter ja present; kafka ja és producer de
  `videoteca-events`): l'appender és el **segon productor** (KafkaTemplate
  acks=all/retries=3 intacte; tots dos comparteixen
  `KAFKA_BOOTSTRAP_SERVERS`; ids per comptador: appender `producer-1`,
  template `producer-2` lazy). **15 tests** (1 context test + 14):
  RED `29d77c7` (6F+8E; context test passa) → GREEN `67a2e65` →
  REFACTOR `8657c63`.
- **D1 in-suite** (nova espècie): el context test carrega l'XML → WARN
  `productidor no creat (bootstrap=kafka:19092)` 422 ms després del
  bootstrap del context, mateix thread → **cap promoció** → 15/15. Tanca
  el gap N4 per a kafka.
- Wire: 48–49 `service=kafka` (inclosos els logs del client Kafka propi —
  assignació de particions). Compose: healthy, `Started in 3.482 s`.
- **Dos live-boots (particularitat @KafkaListener):** `127.0.0.1:1`
  (dead-but-resolvable) → `Started in 3.436 s`, exit 124, producer de
  l'appender construït + `addError` post-init (351 status en ~50 s).
  `kafka-mut:9092` (NXDOMAIN) → WARN D1 al viu **però** el
  `ClassicKafkaConsumer` resol el bootstrap **al constructor**
  (`No resolvable bootstrap urls`) → context mort **abans** del `Started`
  (exit 1). Recepta pels consumers àgils: **mort-però-resoluble**.
- Gate: QA PASS (7/7) + DA PASS (10/10). DA va fer round-trip
  `POST /api/messages` (200) i el consumer le va rebre; el probe va
  deixar 2× camp `exception` al wire (veu PR 6).

### PR 6/9 (notifications) merged `20ae297`

- **97 tests** (83 preexistents + 14): RED `c5abad1` → GREEN `ed96866` →
  REFACTOR `df69b8d`. **5 paths, sense pom** (starter ja present).
- **Procedència:** els missatges cuinats amb «el sisè… no, el cinquè
  productor» (errat: quart) corregits via `rebase -i` + amend **abans del
  push** (97/97 re-executat; DA va verificar el conte a bocates:
  stub == `b6b4ba9`, tests == `8b7a371`; només el missatge canvià).
- D1 in-suite (1 WARN exact, línia 176, context de 31 tests); compose:
  healthy, `Started in 3.82 s`, wire 48–50 `service=notifications`;
  **pipeline complet al viu**: `POST /api/movies` → events → email SMTP →
  Mailpit 0→1 (amb l'appender al costat).
- Live-boots: (a) `127.0.0.1:1` → `Started in 3.631 s`, exit 124 (la
  recepta del N4, obeïda); (b) NXDOMAIN → WARN + consumer mata el
  context — **la portència del finding de kafka, confirmada**.
- Gate (mateix head `df69b8d`): QA PASS + DA PASS. DA: notifications
  **no té cap producer bean propi** — l'appender és l'únic productor del
  JVM (cas més nítit); 2× `exception` al wire (kafka ×1 + notifications
  ×1, 6 ms d'escarafall — els dos consumidors van coser el probe del
  DA); matriu tancada: gateway 4.1.2 · kafka 4.1.2 · movies 4.2.2 ·
  notifications 4.2.2.

### PR 7/9 (eureka) — al gate §3.5

- **6 fitxers amb pom** (starter + F4 verbatim; Jackson ja venia d'`eureka-server`,
  spec L204-209). Zero tests preexistents → 14/14. RED `81d3215` →
  GREEN `c32bea2` → REFACTOR `ee930c8` (els missatges RED/GREEN
  corregits «quart»→«cinquè» via rebase **abans del gate** + force-push;
  head anterior `a78c3e2`).
- Compose: healthy, `Started in 4.364 s`, **4 clients re-registrats**
  des del restart del registre; wire 47 `service=eureka` (inclosos
  `Registered instance …` — la vida de registry d'Eureka puja pel
  topic).
- D1 live-boot **recepta neta** (sense consumer ni datasource):
  `kafka-mut:9092` → WARN + `Started in 4.27 s`, exit 124.
- Gate en curs (QA + DA, head `ee930c8`).

### Deures per a PR 8–9

- **PR 8 (actors):** mateixa recepta; Opció A del compose; verificar
  kafka-clients (l'únic de la matriu que queda).
- **PR 9 (integració):** `KAFKA_BOOTSTRAP_SERVERS` al compose per
  gateway/movies/eureka/actors; ES 9.4.8 + `kafka-topics-init` (topic
  **abans** del primer send, QA N1 del PR 4); F5 (StatusManager) +
  N4 (gap @SpringBootTest movies/eureka) + re-check D1 amb DNS de
  compose; bumps de gitlink (movies/kafka/notifications/eureka +
  actors); submodule logs.
- **Memory:** task_state v6 + 00index + learnings (aquest canvi).

## Cambio 2026-12-30 (4): B1 — gateway PR 3 merged (gate §3.5 completat), spec v1.2.3 al PR infra

### PR 3/9 (gateway) mergejat `8b7a371` — fold-in D1/F3/F4 + re-gate addendum

- **Fold-in al mateix branch** (`feature/b1-logback-appender`, des de
  `2d8357f`): **D1** (aprovació humana Juan, option 1): `addError` →
  `addWarn` al catch de `start()` — kafka aturat a Compose = NXDOMAIN
  de l'alias `kafka` → `KafkaException` al **constructor** del
  `KafkaProducer` (`NetworkUtils` resol el bootstrap); amb ERROR, Boot
  4 el promo a fatal
  (`LogbackLoggingSystem.reportConfigurationErrorsIfNecessary`) →
  crash-loop. Amb WARN: `append()` no-op (`producer == null`) fins al
  reinici (trade-off NFR-6). **F3**: asseorcions reals
  (`productorFalla`: `verify(producer).send(...)`; `startSenseBroker`:
  `isStarted()` + `assertDoesNotThrow(append)`). **F4**: starter
  `spring-boot-starter-kafka` mantingut (consistencia dels 6
  productors; beans inofensius) + comment de pom corregit.
- **TDD**: RED `0950b2e` (14 tests, 1 failure: `startSenseBrokerEmitaAvis`
  → `WARN de start() cuinat ==> expected: <true> but was: <false>`;
  bug de pin «producteur»→«productidor» emmendat **abans** del push) →
  GREEN `817ffe9` (14/14) → REFACTOR `6186ff0` (14/14).
- **Live-boot D1** (stakeholder + QA + DA): jar amb
  `KAFKA_BOOTSTRAP_SERVERS=kafka-mut:9092` → `WARN … productidor no
  creat` + `Started GatewayServiceApplication` (4,1/6,2/4,2 s);
  l'escenari amb ERROR crash-loopeava.
- **Re-gate §3.5 addendum** (verdictes al PR #2): QA **PASS** (5/5:
  heads, suite 14/14, RED reproduït, live-boot, regressió) + DA
  **PASS** (7 reptes refultats; D1 tancat: finestra d'init tancada,
  send-time `addError` safe post-init, pin bidireccional). Body del
  PR actualitzada (addendum + taula de cicle complet). Merge
  `8b7a371` amb `expectedHeadSha 6186ff0…`; head remota preservada.
- **Spec v1.2.3** (PR infra `docs/spec-016-v123-d1`): FR-1 (clàusula
  WARN), FR-6 (branche ctor), AC-12 (mecànica ctor), DT-5 (fila 4),
  taula de robustesa (+`startSenseBrokerEmitaAvis`), Aprovació (D1
  amb evidència) — +45/−11. El PR també porta: gitlink gateway
  `8b7a371`, `.opencode/agents/` (definicions QA + DA del gate §3.5)
  i la memòria.
- **Per a PR 4–8**: copiar appender+test de **`8b7a371`** (no de
  `2d8357f`): `addWarn` + `startSenseBrokerEmitaAvis` des del dia
  zero. Pendents per al PR 9: F5 (StatusManager), N4 (gap
  `@SpringBootTest` del pin unit), re-check D1 amb DNS de compose.

## Cambio 2026-12-30 (3): B1 en curs — PR 1+2+fix merged (gate §3.5), gateway PR 3 al gate

### PR 1 (infra) i PR 2 (logs) merged; gate §3.5 retroactiu al PR #1 de logs

- **Aprovació humana** (v1.2.2) → **PR 1** (`feature/b1-spec` →
  infra): spec merged `102b010` (PR infra #6), head preservada.
- **PR 2** (`videoteca-logs`, repo nou `Rosa-Vives-IA/videoteca-logs`,
  submodule `services/logs`): RED `95936ff` (8/8) → GREEN `1d7664c`
  → REFACTOR `7ffac5a`; PR logs #1 merged `513ff05` — **sense gate
  §3.5** (mergejat abans de QA/DA). Remedi: gate **retroactiu** al
  PR #1 + gate pre-merge des del fix PR en davant.
- **Gate retroactiu**: QA **PASS_WITH_NOTES** (F1 Major: `level`/
  `service` sense `@Field(Keyword)` → `term("level","INFO")` mai
  matcha; F2 setId; F3 probes; F4 deps fatals; F5 tests; F6 docs) +
  DA **REJECTED** (D1 CRITICAL: SD-ES 6.1.2 arrossega
  `elasticsearch-java 9.4.8` `compatible-with=9` → ES 8.17.4 pin al
  compose contesta 400 → context mor; D2 CRITICAL text; D3
  trackTotalHits; D4 id; D5 tombstone IAE 181 s; D6 `{}`; D7 docs;
  D8 probes; D9 tests; D10 `page=abc`→500). Verds al PR #1.
- Verificació de branques (el stakeholder ho va dubtar):
  `git log --first-parent --no-merges` → només el **root commit** als
  8 repos = tot ha entrat per PR (productors `master`, infra/logs
  `main`).

### Fix PR (logs #2) — gate §3.5 superat i merged

- **Scope** (de la spec ja aprovada, zero spec nou): `@Field(Keyword)`
  ×2 + `LogDocumentMappingTest`; guard tombstone; `setId(UUID…)`;
  `withTrackTotalHits(true)`; probes; README/javadoc; guard tests.
- **TDD**: RED `f946d45` (14 tests; 3 funcions: keyword absent,
  tombstone `IllegalArgumentException`, id null; 3 guardes verds
  des del dia 1) → GREEN `0ae49ca` (14/14) → REFACTOR `2e9bb03`.
- **Tècnica mapping-test sense ES**: `SimpleElasticsearchMappingContext`
  + `MappingElasticsearchConverter` + `core.index.MappingBuilder`
  (mateix builder de creació d'índex SD-ES).
- **Gate pre-merge**: QA **PASS** (F1–F6 tancats/documentats; R1
  clàusures, R2/R3/R4 notes) + DA **APPROVED_WITH_NOTES** (probe
  runtime ES 9.4.8: mapping keyword, `findLogs(movies,INFO)=1`/`info=0`,
  10.002 → `totalElements=10002`; javap `RequestConverter`; N1
  `README.md:15` → abast PR 9; N2 comentari setId; N3 D6/D10; N4
  runtime a PR 9; N5 trivial). Verdicts al PR; **merge `1b017aa`**;
  heads `feature/b1-logs-service` i `feature/b1-logs-fix` preservades.

### PR 3/9 gateway — appender (en curs)

- `feature/b1-logback-appender`: RED `b6b4ba9` (9/9) → GREEN
  `6772ea8` (9/9) → REFACTOR `a2eb60d` (9/9; `logback-spring.xml`
  FR-1 256/0/true/5000 + ruta `/api/logs` → `lb://LOGS` + typos).
- **PR** videoteca-gateway#2; **gate §3.5**: QA **FAIL G1** (fix
  ja a la branch) + reverificació; DA corrent.
- Fets verificats: `doAppend` menja `Exception` (bytecode 1.5.38) →
  tests amb `append()` directe; `Level` classe no enum; bootstrap
  invàlid → `KafkaException` al ctor; valid-but-dead → `TimeoutException`
  síncrona; `createProducer` protected = costura.
- **QA (gate):** **FAIL — G1 blocking**: `logback-spring.xml:5` era
  un separador de 76 `-` dins d'un comment → XML no admet `--` →
  `SAXParseException` → `JoranException` → **l'app ni arrenca**
  (jar empaquetat, live-run; amb XML reparat + bootstrap mort:
  `Started` 4,7 s, health 200, `/api/logs` 503 → FR-5+NFR-1 al viu).
  Notes G2 (Boot 4 fa fatal l'ERROR de `start()` si el bootstrap
  unresolvable — dev fora de compose →
  `KAFKA_BOOTSTRAP_SERVERS=127.0.0.1:9092`), G3 (wiring XML/ruta al
  REFACTOR sense test de parse), G4–G6 low.
- **Fix G1 (TDD, mateixa branch):** RED `c068957`
  (`LogbackConfigurationTest`: parse DOM + pins FR-1 — FQCN, topic,
  serviceName, 256/0/true/5000, root; 4/13 amb `SAXParseException
  :5:5`, mateixa signatura del live-run) → GREEN `2d8357f`
  (separador `----`→`====`; **13/13**). Pushat; **reverificació QA
  corrent** (mvn + parse + live-boot); **DA corrent** sobre `a2eb60d`.

## Cambio 2026-12-30 (2): SPEC-016 aprovada — PR 1 `feature/b1-spec`

- **Aprovació humana** (Juan, chat OpenCode, 2026-12-30): *«okay i approve
  the specs, you can start»* sobre la **v1.2.2**. A la spec: `Estat`
  Draft → **Approved** + checklist `## Aprovació` amb data i evidència.
- **PR 1** (`feature/b1-spec` → main, infra): spec + memòria (current-state,
  00index, `task_state/813a164d…` v2). Només spec: A3 exigeix
  especificació **aprovada abans de desenvolupar**.
- **Segment** (9 PRs): 1=spec ✓ · 2=`videoteca-logs` (nou repo, TDD) ·
  3–7 productors · 8=`actors` · 9=integració compose + bumps de gitlink.

## Cambio 2026-12-30 (1): SPEC-016 v1.2.2 — 4a valoració humana (P1–P5) verificada amb fonts reals

### Correccions tècniques del stakeholder (les 5 aplicades)

- **P1 (blocker) — `ack-mode` `RECORD` → `MANUAL_IMMEDIATE`:** `RECORD`
  també accepta el paràmetre `Acknowledgment`, però el container confirma
  **sol** en acabar el listener correctament; `MANUAL_IMMEDIATE` emet el
  commit de seguida al `ack.acknowledge()` → encaixa amb el contracte
  «ack només després del `save()` amb èxit». Font: enum
  `ContainerProperties$AckMode` (jar 4.1.2). Llocs: FR-3.5, política
  d'offsets, GREEN-9.
- **P2 (blocker) — `ExponentialBackOffWithMaxRetries(10)`:** el
  constructor `ExponentialBackOff(1000, ×2, 30000, maxAttempts=10)` de
  la spec era **inexistent** (`listener/ExponentialBackOff` no hi és al
  jar 4.1.2; el DA#3 el va verificar malament). Classe real al
  `org.springframework.kafka.support` (`@since 2.7.3`); `maxRetries`
  compta **reintents** i `maxElapsedTime el calcula la classe` (a mà →
  `IllegalStateException`). Finestra **recalculada: 181 s** (1+2+4+8+16+30×5;
  el 217 anterior era transposició de dígits 217↔181), < `max.poll.interval.ms`
  (300 s) amb 119 s de marge. Llocs: política d'offsets, FR-6, AC-11, GREEN-5.
- **P3 — `maxFlushTime` en lloc de `shutdownTimeout`:** propietat **real**
  d'`AsyncAppenderBase` (default 5000 ms; s'explicita per intenció). 4
  llocs: text FR-1, XML, punt 5 del contracte de tancament, NFR-1.
- **P4 — `getThrowableProxy()`:** `ILoggingEvent` no exposa el `Throwable`
  viu; el camp `exception` del JSON s'extreu amb
  `ThrowableProxyUtil.asString(event.getThrowableProxy())`.
- **P5 — paginació:** `safePage = Math.max(page, 0)` i
  `safeSize = Math.max(1, Math.min(size, 500))`; DTO de resposta
  **`LogPageResponse{content, page, size, totalElements}`** (no es
  serialitza el `Page`); AC-14 ampliada amb casos clamp (`size=0/-5`,
  `page=-1` → 200, mai 500).
- **Evidència:** `javap` a la imatge `maven:3.9-eclipse-temurin-25`
  sobre `~/.m2` (spring-kafka 4.1.2, logback 1.5.38) + font de
  `ExponentialBackOffWithMaxRetries` al GitHub de spring-kafka (javadoc
  del ctor: «max retries; 0 or less for no retries»).
- **Estat:** spec **1122 línies, v1.2.2, Draft**. Pendent: aprovació
  humana → PR 1. Memory `task_state/813a164d…` a la v2.

## Cambio 2026-12-29 (1): SPEC-016 (B1) — spec de logs centralitzada v1.2.1, repassada QA+DA ×3

### B1 (1,5 pts): logs de tots els microserveis → topic `videoteca-logs` → Elasticsearch
- **SPEC-016 v1.2.1** (`docs/specs/SPEC-016-b1-logs-kafka-elasticsearch.md`,
  1080 línies, **Draft**, sense commit): cada microservei Java publica
  logs al topic `videoteca-logs` via un `KafkaLogbackAppender` custom
  (còpia per repo, mateix contracte JSON de 5 camps); nou servei `logs`
  (Elasticsearch 8.17.4, port 8085 intern, Eureka `LOGS`) consumeix i
  desa; gateway `GET /api/logs?service=X&level=Y`.
- **Recorregut**: v1.0.0 → QA#1+DA#1 (13+22) → 1.1.0 → QA#2+DA#2
  (PASS+APPROVED) → 1.1.1 → **valoració humana** (8,5/10; 8 correccions)
  → 1.2.0 (~35 edits) → **QA#3 PASS_WITH_NOTES** (0 blocking, 3M+7L) +
  **DA#3 APPROVED_WITH_NOTES** (9 reptes, 8 trucs superats) → **1.2.1**
  (totes les fixes aplicades: paquet de l'appender, `maxAttempts=10`
  explícit + finestra 217 s vs `max.poll.interval.ms`,
  `auto.offset.reset=earliest`, excepció envoltada al consumer, AC-11
  acotada ≤ 2 min, AC-12 amb `--no-deps`, AC-15 verifica
  `kafka-topics-init`, credencials DB d'actors, nota `ddl-auto` (+3
  taules), pla de PRs reordenat — actors=8, integració=9 amb els **dos**
  bumps de gitlink —, detalls del controller, sync de còpies per fitxer,
  Jackson 6/6).
- **16 AC / 7 NFR / 5 DT / 9 PRs**: contracte assíncron (AsyncAppender
  256/neverBlock/5 s), best-effort (`acks=0`/`retries=0`/`max.block.ms=
  100`), ack manual + `DefaultErrorHandler(maxAttempts=10)`, **`actors` al
  Compose (Opció A — 6 productors)**, TDD RED funcional + 6 tests de
  robustesa, paginació 0/50-500 + 4 combinacions, NFR-7 privacitat,
  `kafka-topics-init` (`--if-not-exists`), DT-3 matriu de compatibilitat,
  healthcheck HTTP readiness (curl al Dockerfile), AC-12..AC-16.
- **Pendent**: aprovació humana (chat/PR) → PR 1 (`feature/b1-spec`,
  spec only). Memory: `task_state/813a164d…`.

## Cambio 2026-12-28 (5): B4 cerrado — fitxers per repo + decisió de separació (SPEC-015)

### SPEC-015 (aprovada abans dels commits de la resta) + 4 PRs de servei
- **Matriu 7/7 × 3** (`README.md` + `.gitignore` + `Dockerfile`): afegits
  `eureka`/`gateway` (README+.gitignore), `kafka` (.gitignore) i `actors`
  (Dockerfile house multi-etapa, `SERVER_PORT=8081`). Neteja a bord: `target/`
  de kafka destrackat (19 fitxers legacy `com/videoteca/kafka`) + 3
  `.DS_Store` (eureka/gateway/kafka).
- **Aïllament (AC-2):** `actors` `mvn verify` **exit 0 — 36/36** (4 classes
  `cat.politecnicllevant`, H2). Al primer cop: 7 classes/61 tests —
  `target/test-classes` tenia classes **pre-migració** `com.videoteca.actors`;
  resolt esborrant `target/` abans del build.
- **4 PRs de servei** (branch `feature/b4-repo-files`, **conservada al
  GitHub** per `convention/f95dc9ab`): eureka #1 `fde7a72`, gateway #1
  `9384e08`, kafka #1 `cde02ef`, actors #2 `b9a23ec` — QA+DA PASS ×4, merge
  commits. Catch de repàs: el README d'eureka deia «tots els microserveis Java
  es registren» però `actors` no té client Eureka — matizat abans del merge.
- **Infra:** SPEC-015 (Proposed→**Approved**, evidència chat) + bump gitlinks
  (`6118df7`) + 7/7 submòduls registrats (AC-6; `git submodule init | head -2`
  mata l'init amb **SIGPIPE** després de 2 registres — corre-lo sencer).
- **`.env.example` reescrit a només noms**: 5 variables que el compose
  interpola realment (`MARIADB_*` ×3, `NOTIFICATIONS_MAIL_RECIPIENT`,
  `NUXT_GATEWAY_URL`); 12 de les 17 anteriors mai se les llegia el compose.
  README d'infra alineat.
- **Decisió (FR-3):** submòduls amb SHA pin; descartades carpetes germanes i
  imatges publicades (memory `decision` + `architecture.md` + lliurement).
- **Infra PR #4** (`feature/b4-repo-files` → merge `ea61368`): SPEC-015 +
  bump gitlinks + memòria + lliurement; QA+DA PASS. **Bateria AC-2/3/4:**
  5× `mvn -q verify` aïllat exit 0 (eureka/gateway/kafka/movies/notifications;
  `target/` esborrat primer — notifications tenia `.class` root: `rm` va
  fallar pero surefire mostra 6/6 classes actuals, 83/83); `docker build`
  actors (exit 0, `/app/app.jar`) + frontend (exit 0). **AC-7 smoke:**
  compose 11 Up, `POST /api/movies` → 201 (id 1056), Mailpit 6→7, outbound
  SENT. **AC-5:** gitlinks == origin/master ×4. B4 **Tancat** (0,75).

## Cambio 2026-12-28 (3): pipeline E2E cerrado — NPE `Map.copyOf` + Eureka de notifications + SMTP Mailpit

### Fix 1: NPE `Map.copyOf` en notifications (payload con nulls)
- **Problem:** `MovieEventPublisher` feia `put("sinopsis", null)` etc. quan els camps opcionals eren buits. Al SUB, els constructors d'`InboundNotification`/`OutboundNotification` feien `payload = Map.copyOf(payload)`; a Java 25 `Map.copyOf` delega a `Map.ofEntries` → `Objects.requireNonNull` per valor → **NPE** (`InboundNotification.java:43`, via `InboundNotificationService.receive:40`). L'esdeveniment es consumeia però no es creava ni inbound ni outbound (error capturat al listener).
- **Fix:** (a) als dos records `payload = Collections.unmodifiableMap(new LinkedHashMap<>(payload))` (admet nulls, immutable); (b) `MovieEventPublisher` amb `putIfNotNull` — els camps opcionals null s'omplen del payload.
- **Fitxers:** `services/notifications/.../domain/InboundNotification.java`, `OutboundNotification.java`, `services/movies/.../service/MovieEventPublisher.java`.

### Fix 2: Eureka de notifications — `application.yml` indentat dins de `spring:`
- **Problem:** `server:` i `eureka:` estaven indentats dins de `spring:`, per tant eren `spring.server.port` i `spring.eureka.client.*` (inexemples) → el client Eureka caia al default `http://localhost:8761/eureka/` i notifications **no s'registrava** (NOTIFICATIONS absent de l'onada Eureka). L'env var `EUREKA_CLIENT_SERVICEURL_DEFAULTZONE` no n'era prou per treure el default.
- **Fix:** treure `server:` i `eureka:` a nivell 0 (columna) al `application.yml` de notifications i **rebuild de la imatge** (`docker compose up -d --build notifications`) per tal que el jar inclogui la config nova (ja no cal `docker cp`).
- **Fix secundari:** esborrats `MAILGUN_API_KEY/DOMAIN/FROM` de la secció `movies-service` del compose (warns de variable no-desada; movies no envia email).

### Verificació (evidence)
- `GET :8761/eureka/apps` → **4 registres**: GATEWAY, MOVIES, KAFKA, **NOTIFICATIONS** (`603f102e58d2:notifications:8081`).
- `GET :8090/api/movies` → **200**.
- `POST :8090/api/movies` (id 1050, camps buits) → 201; `POST :3001/api/movies` via proxy frontend (id 1051) → 200.
- Logs notifications: «Evento Kafka recibido» (payload **sense nulls**) → «Notificación recibida» → «Email enviado por SMTP: to=r***@gmail.com».
- `GET :8084/api/v1/notifications/outbound` → 2 × `status=SENT`; inbound → 2 × MOVIE_ADDED.
- `GET :8025/api/v1/messages` (Mailpit) → **2 missatges** a `rosavivesm@gmail.com`.
- `docker compose ps` → 11 serveis sans, **sense warns MAILGUN**.

## Cambio 2026-12-28 (1): fix CORS gèneres a /nova-pelicula

### Fix: Gèneres no carreguen al `/nova-pelicula` sense refresh + CORS en crear pel·lícula
- **Problem:** `nova-pelicula.vue` cridava al gateway directament des del navegador amb `$fetch(getGatewayUrl() + ...)` tant per GET gèneres com per POST crear pel·lícula. `gatewayUrl` és `runtimeConfig` privada (no exposada al client), així que el navegador feu peticions cross-origin a `:8090` i el gateway no retorna `Access-Control-Allow-Origin` → error CORS "missing allow origin".
- **Fix:** 1) Creat endpoint de servidor `server/api/movies/generos.get.ts` que crida al gateway per dalt del servidor (patró de `movies.get.ts`, import `../../utils/gateway` per estar en subdirectori). 2) Afegit `fetchGenresFromGateway()` a `server/utils/gateway.ts`. 3) `nova-pelicula.vue` GET gèneres ara fa `$fetch('/api/movies/generos')` (misma origen, sense CORS). 4) `nova-pelicula.vue` POST crear pel·lícula ara fa `$fetch('/api/movies')` (endpoint de servidor `movies.post.ts` que proxya al gateway), sense `getGatewayUrl()`. Mantenint key dinàmica `useAsyncData` + `watch(route.path)` per recarregar en navegació client.
- **Result:** Els gèneres carreguen al navegar clientïeu al `/nova-pelicula` sense refrescar i sense error CORS; la creació de pel·lícula tampoc té CORS.
- **Fitxers modificats:** `services/frontend/server/utils/gateway.ts`, `services/frontend/server/api/movies/generos.get.ts` (nou), `services/frontend/pages/nova-pelicula.vue`
- **Verificació:** `npm run build` completat sense errors; ruta `routes/api/movies/generos.get.mjs` generada.

## Cambio 2026-12-28 (2): fix envío email via Mailgun (notifications)

### Fix: Notifications usava codi SMTP antic (jar de Nov 7) i no arrancava amb Mailgun
- **Problem:** El contenidor `notifications` portava una imatge construite el 7 de nov que usava JavaMail SMTP (`SMTPTransport.openServer`). Tot i que el codi font ja tenia `MailgunSender` (HTTP API), la imatge desplegada era l'antic. Al intentar enviar email: `ConnectException: Connection refused` (no hi havia SMTP) i error `"Fallo de envío SMTP"`.
- **Causes de fall de compilació Maven (3 errors corregits):**
  1. `GlobalExceptionHandler.java` usava DTOs (`ApiErrorDetailDto`, `ApiErrorResponseDto`, `ConflictErrorResponseDto`, `InternalErrorResponseDto`, `NotFoundErrorResponseDto`) sense importar-los (paquet diferent: `controller` vs `dto`). Afegits els 5 imports.
  2. `KafkaConsumerListener.parse()` crida `objectMapper.readValue()` que llança `JsonProcessingException` ja controlat però no declarat. Afegit `throws JsonProcessingException` i import.
  3. `MailgunProperties` (`@ConfigurationProperties`) i `KafkaProperties` (record amb `@ConfigurationProperties`) no es registravan com a beans Spring. Afegit `@EnableConfigurationProperties({MailgunProperties.class, KafkaProperties.class})` a `NotificationsApplication.java` i eliminat `@Component` de `MailgunProperties` (duplicat).
  4. `application.yml` posava Mailgun sota `spring.mailgun.*` però `@ConfigurationProperties(prefix = "notifications.mailgun")` busca a `notifications.mailgun.*`. Moust el bloc `mailgun` sota `notifications:` en `application.yml`.
- **Result:** Notifications arranca correctament, `MailgunSender` fa crida HTTP a `api.mailgun.net/v3/{domain}/messages`, fallos es manejen best-effort (status FAILED, missatge sanititzat, sense excepcions).
- **Fitxers modificats:** `services/notifications/src/main/java/.../controller/GlobalExceptionHandler.java`, `services/notifications/src/main/java/.../kafka/KafkaConsumerListener.java`, `services/notifications/src/main/java/.../kafka/KafkaProperties.java`, `services/notifications/src/main/java/.../NotificationsApplication.java`, `services/notifications/src/main/java/.../config/MailgunProperties.java`, `services/notifications/src/main/resources/application.yml`, `services/notifications/src/test/java/.../service/OutboundNotificationServiceTest.java`, `services/notifications/src/test/java/.../NotificationsApiIntegrationTest.java`
- **Verificació:** `mvn package` OK. `POST /api/v1/notifications/outbound/send` retorna `{"status":"FAILED","errorMessage":"Fallo de envío de email"}` — Mailgun torna 401 (credencials invàlides en `.env`: `MAILGUN_API_KEY`/`MAILGUN_DOMAIN`). El codi funciona; cal credencials Mailgun vàlides per que els emails arribin.
- **IMPORTANT:** reiniciar contenidor (`docker compose up -d --build notifications`) per desplegar el codi nou.

## Cambio 2026-12-27 (2): fixes frontend — estilado de botons i genres (previ)

### Fix 1: Estilado de botons no apareixia a index.vue
- **Problem:** Els styles `button`, `button--primary`, `button--ghost` estaven definits al `nova-pelicula.vue` amb l'atribut `scoped`, per això només s'aplicava a ese component i no al botó del `index.vue`.
- **Fix:** Moure les regles CSS al fitxer global `services/frontend/assets/css/main.css` i eliminar les styles duplicades del component.
- **Fitxers modificats:** `services/frontend/assets/css/main.css`, `services/frontend/pages/nova-pelicula.vue`

### Fix 2: Genres no mostren al `/nova-pelicula` sense refrescar (clau dinàmica)
- **Problem:** `useFetch<Genero[]>('/api/movies/generos')` utilitzava una key estàtica (la URL `/api/movies/generos`), per què en navegar clientïeu al `/nova-pelicula` no es refetgeu les dades (usava cache del primer carregament). només es carregaven amb el refresh de página (SSR). També el movies-service no estaba funcionant correctament.
- **Fix:** 1) Canviar a `useAsyncData` amb una key dinàmica basada en la ruta actual: `genres-${router.currentRoute.value.path || '/'}}. 2) Assegurar que tots els serveis estiguin en marxa (docker compose up). 3) Afegir un `watch` per triggerar el refetch quan canqui la ruta després de la SSR.
- **Result:** Ja apareixen les 16 genres al SSR de `/nova-pelicula`, sense necessitat de refrescar la pàgina.
- **Fitxer modificat:** `services/frontend/pages/nova-pelicula.vue`

### Stack actual (11 serveis saludables)
- Eureka: GATEWAY, MOVIES, KAFKA registrats
- Kafka UI: http://127.0.0.1:8085
- MariaDB: 127.0.0.1:3306
- Frontend: http://127.0.0.1:3001
- Genres en /nova-pelicula: 16 gèneres carreguen sense refresh (endpoint `/api/movies/generos` via servidor, sense CORS)
- Notifications: Mailgun HTTP API desplegat; emails FAILED amb 401 (credencials .env invàlides)
- Botons: estil global funciona correctament tanto a index com a nova-pelicula

## Governance SPEC-014 (2026-12-28): PRs, revisions i merge

- **Branqa** `bugfix/pipeline-e2e-mail` als 3 repos amb **PR #1** a cada un:
  notifications (6 commits), movies (2) i infra (spec + compose + memòria + bump).
- **Especificació:** `docs/specs/SPEC-014-pipeline-e2e-email.md` v1.0,
  **Approved** 2026-12-28 (Juan); tots els PRs la linken.
- **Revisions (§3.5–3.6):** QA Agent **PASS** ×3 i Devil's Advocate **PASS** ×3
  (comentaris als PRs). DA: `withRead`/`withSentAt`/`withFailure` safe en
  re-entrada, alineació de tests a producció (no l'inrevés) i `.gitmodules`
  absent (7 gitlinks) → afegit al commit de bump.
- **Merge:** notifications → movies → infra amb **merge commit** (mai squash:
  §2 exigeix RED→GREEN→REFACTOR identificable a l'historial). Gitlinks del
  bump: notifications `ddc7ece`, movies `84baea6`.
- **TDD:** RED (fix stashed → 3 NPE `Map.copyOf`) → GREEN (3/3) → REFACTOR
  (javadoc) + alineació de la suite pre-existente (83/83; el `-DskipTests`
  del Dockerfile n'ocultava 33).

## Absorció de l'`CURRENT_STATE.md` de l'arrel (2026-12-28, `docs/bloc-a-closure`)

El `CURRENT_STATE.md` de l'arrel del repo (datat 2026-12-27: ruta
`/api/movies/**` al gateway, fix dels dos plugins OpenCode, stack de 10
contenidors) duplicava la memòria amb un estat ja superat. Els fets ja
consten a `learnings.md` (502/503 del gateway; plugins 2026-12-27) i a
`decisions.md` (rutes del gateway), i el llistat de 10 contenidors avui és
11. Esborrat — font única de l'estat: `.memory/current-state.md`.

## Cambio 2026-12-28 (4): tancament documental del Bloc A (`docs/bloc-a-closure`)

- **A1 fix 1 — `architecture.md`:** taula de serveis reescrita a la realitat
  post-separació (submòduls `services/*`, actors fora del compose, init
  automàtic de MariaDB) + nota de la separació B4.
- **A1 fix 2 — `CURRENT_STATE.md` de l'arrel:** absorwit (fets ja a
  learnings/decisions) i esborrat; font única `.memory/current-state.md`.
- **A1 cobertura — `.memory/security.md` (nou):** credencials (dev-only,
  `.env` no versionat, mai a l'historial), dades personals (destinats,
  Mailpit, funnel anònim de B3) i què no pot fer un agent sense permís humà.
- **Desplegament:** fix real al compose — `resources/mariadb` muntat a
  `/docker-entrypoint-initdb.d` (fins aleshores el `videoteca-simple.sql` mai
  s'executava en una màquina neta); duplicat SQL de l'arrel esborrat;
  `enunciat-ud2.pdf` → `docs/`.
- **Lliurament:** `docs/lliurement.md` (A1–B4: on es troba, com es comprova,
  què queda pendent) i `README.md` d'infra (desplegament del professor:
  requisits, clonatge amb submòduls, ports, comprovacions alta/correcte/rebutjada,
  logs, funnel, esborratge; nota de `actors` fora del compose).
- **Verificacions d'evidència:** init DB des de volum de part (5 taules /
  1000 / 16); rebutjada `genero_id: 9999` → 400 i Mailpit 5→5; vàlid → 201 i
  5→6 (id 1055); `docker compose config` vàlid; `.gitignore` amb `.env`.