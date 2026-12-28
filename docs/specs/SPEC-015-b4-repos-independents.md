# SPEC-015 — B4: repositoris independents (tancament dels fitxers per repo)

| Camp | Valor |
|---|---|
| ID | SPEC-015 |
| Versió | 1.0 |
| Estat | **Approved** |
| Data d'aprovació | 2026-12-28 |
| Aprovació humana | Stakeholder (evidència: chat, 2026-12-28, abans de començar els commits del restant) |
| Stakeholders | — |
| Fonts | `docs/enunciat-ud2.txt` (B4), matriu d'arxius de `services/*`, `.gitmodules`, `docs/lliurement.md`, PR #2 (`README.md` d'infra) |

## Context

**B4 (enunciat, 0,75 punts):** separar el repositori d'infra dels serveis.
L'organització vol `infra` (Compose, dades inicials, arnès, documentació,
scripts) + un repositori per servei. Tres requisits:

1. **Compose adaptat (0,40):** el compose d'infra troba cada servei al seu
   repositori i tot funciona junt; *decidiu com ho fa i **documenteu-ho***.
2. **Infra sense codi de serveis (0,15):** tot el comú, res del propi d'un
   servei.
3. **Serveis independents (0,20):** cada repositori té `README.md`,
   `.gitignore` i `Dockerfile`, i **es construeix i passa les proves sense
   fitxers d'un altre repositori**. Més: *actors* no és al compose — si es
   decideix no afegir-lo, **cal dir-ho al `README.md` d'infra**.

### Què ja està fet (abans d'aquesta spec)

El nucli de B4 es va implementar durant la separació de repositoris:

- **7 submòduls** (`actors`, `eureka`, `frontend`, `gateway`, `kafka`,
  `movies`, `notifications`) a `services/*`, amb `.gitmodules` (verificat:
  gitlink == HEAD local == `origin/master` als 7, i el SHA existeix al remote
  de cadascun — 2026-12-28).
- Compose amb `context: ./services/<x>` per als 6 serveis que es despleguen;
  `docker compose up -d --build` ja verificat recentment (11 serveis sans, E2E A4).
- Infra **sense codi de serveis**: `services/*` són tots gitlinks.
- **Nota `actors`-fora-del-compose** al `README.md` d'infra (PR #2) + nota
  B4 a `.memory/architecture.md` + `docs/lliurement.md`.

### La resta (el que governa aquesta spec)

La clàusula 3 de l'enunciat, verificada amb una matriu d'arxius
(2026-12-28):

| Repo | README.md | .gitignore | Dockerfile | Proves | Estat |
|---|:-:|:-:|:-:|:-:|---|
| `actors` | ✓ | ✓ | **✗** | ✓ (4, H2) | **falta Dockerfile** |
| `eureka` | **✗** | **✗** | ✓ | – | **falten README + .gitignore** |
| `gateway` | **✗** | **✗** | ✓ | – | **falten README + .gitignore** |
| `kafka` | ✓ | **✗** | ✓ | ✓ | **falta .gitignore** |
| `frontend` | ✓ | ✓ | ✓ | – | complet |
| `movies` | ✓ | ✓ | ✓ | ✓ | complet |
| `notifications` | ✓ | ✓ | ✓ | ✓ | complet |

**Nota d'aprovació retroactiva:** els punts 1 i 2 (i el nucli del 3) es van
executar *abans* d'aquesta spec. La spec **s'aprova** el 2026-12-28 (evidència:
chat/PR) **abans de començar els commits del restant** (fitxers per repo +
decisió formalitzada), i en registra la decisió ja presa (submòduls) com a
part de l'abast.

## Requisits

### FR (Functional Requirements)

- **FR-1 — fitxers per repositori:** afegir, agafant com a model l'estil de la casa
  (README = estructura de `movies/README.md`/`kafka/README.md`; `.gitignore`
  = patró de casa: `target/`, `.env*`, IDE, OS, logs):
  - `services/eureka/README.md` + `services/eureka/.gitignore`
  - `services/gateway/README.md` + `services/gateway/.gitignore`
  - `services/kafka/.gitignore`
- **FR-2 — `actors/Dockerfile`:** mateix patró multi-etapa de la casa
  (`maven:3.9-eclipse-temurin-25` → `eclipse-temurin:25-jre`, usuari
  `app`, `SERVER_PORT=8081`, `EXPOSE 8081`). El `-DskipTests` del build s'hi
  **conserva per convenció** (els 6 Dockerfiles de la casa el porten; el
  B2 #2 el treurà de tots — vegeu *Risks*).
- **FR-3 — decisió de separació documentada:** formalitzar **submòduls** com
  a mecanisme (vs *carpetes germanes* vs *imatges publicades*) amb les
  alternatives descartades i el motiu: a `docs/lliurement.md` (secció B4),
  `.memory/architecture.md` (nota ja existent → enriquir) i un memory
  `decision` al MCP.
- **FR-4 — actors fora del compose:** ja al `README.md` d'infra (PR #2);
  validar-hi la coherència amb FR-3 (no re-escriure'l).

### NFR (Non-Functional Requirements)

- **NFR-1:** cap credencial real als fitxers nous (només README/.gitignore/
  Dockerfile; `.env` a `.gitignore`).
- **NFR-2:** **cap canvi de codi de servei** — només fitxers de repo.
  (El `ddl-auto: update` i el datasource `127.0.0.1` de `actors` són
  històrics: es documenten al README, no es modifiquen.)
- **NFR-3:** mateixa branch `feature/b4-repo-files` als 5 repositoris; cada
  PR enllaça SPEC-015; merge commit; **la branch head es conserva al GitHub**
  (convenció `convention/f95dc9ab`).
- **NFR-4:** README en l'idioma de la casa i amb: què és el servei, stack,
  estructura, com compilar/iniciar/provar, ports.

## Criteris d'acceptació

- **AC-1 (matriu completada):** els 7 repos tenen `README.md` +
  `.gitignore` + `Dockerfile`. *Verificació:* script de matriu → 7/7 × 3.
- **AC-2 (builds aïllats):** cada repo Java compila **amb sol els seus
  fitxers** muntats: `docker run --rm -v <repo>:/src -w /src -v ~/.m2:/root/.m2
  maven:3.9-eclipse-temurin-25 mvn -q verify` → exit 0 (els 6 Java).
  `frontend`: `docker build` de `services/frontend` → exit 0.
- **AC-3 (actors — imatge):** `docker build services/actors` → exit 0; el jar
  `actors-*.jar` existeix a la imatge.
- **AC-4 (proves):** `mvn verify` PASS on hi ha proves: `actors` (4 classes,
  H2 mode MariaDB), `kafka`, `movies`, `notifications`. `eureka`/`gateway`/
  `frontend` no tenen proves (és vacat, documentat).
- **AC-5 (gitlinks):** els 7 gitlinks == HEAD local == `origin/master` i el
  SHA existe al remote (script, 2026-12-28: 7/7 ✓). Un cop les 4 PRs de
  servei, **infra puja els gitlinks** dels 4 repos canviats al nou `master`.
- **AC-6 (submòduls registrats):** `git submodule init` + `git submodule
  status` → prefix net (cap `-`); `git submodule update --init --recursive`
  funciona en clonat net (el README d'infra ja el documenta).
- **AC-7 (smoke):** un cop el bump d'infra: `docker compose up -d --build` +
  un E2E d'alta (201 → el correu a Mailpit) amb l'stack actual.
- **AC-8 (lliurament):** `docs/lliurement.md` — la secció B4 passa de
  *pendent* a **tancat**, amb la matriu com a evidència.

## Pla TDD / verificació

L'enunciat exigeix TDD només a **B1 i B3**; B4 és **evidence-based**
(spec + AC amb comandes de verificació). Les dades d'evidència (sortides de
AC-1…AC-7) s'exposaran al PR d'infra i als PRs de servei.

## Pla de PRs

| Ordre | Repo | Branch | Contingut |
|---|---|---|---|
| 1 | `videoteca-eureka` | `feature/b4-repo-files` | README + .gitignore |
| 2 | `videoteca-gateway` | `feature/b4-repo-files` | README + .gitignore |
| 3 | `videoteca-kafka` | `feature/b4-repo-files` | .gitignore |
| 4 | `videoteca-actors` | `feature/b4-repo-files` | Dockerfile (+ verificació de les proves correntes) |
| 5 | `videoteca-infra` | `feature/b4-repo-files` | SPEC-015 + bump gitlinks (4) + memòria + lliurement |

Els 1–4 són independents entre ells; el 5 depèn dels 4 (els gitlinks
pugen als respectius `master` nous). QA + Devil's Advocate a cadascuna;
merge commit; branches conservades.

## Risks i notes

- **`actors` n'és fora del compose** per decisió (l'alta i el pipeline no el
  fan servir); el Dockerfile permet construir-lo igualment, però **no hi ha
  healthcheck de compose** — documentat al README.
- **`actors` connecta a `127.0.0.1:3306`** (default de dev, no de compose):
  si el corressim com a imatge a dins de la xarxa de compose caldria `mariadb:3306`;
  fora d'abast (NFR-2) però al README.
- **`-DskipTests` al Dockerfile d'actors**: per convenció de casa; el B2
  candidat #2 (proves sempre executades) el treurà dels 6 al mateix temps.
- **`eureka`/`gateway` sense proves**: AC-4 ho documenta (build PASS =
  «passa les proves» és vacat, documentat).
- **Registre de submòduls** (`-` a `git submodule status`): residu de la
  separació (gitlinks existien abans de `.gitmodules`); AC-6 el neteja.

## Aprovació

- [x] Aprovació humana — 2026-12-28, evidència: chat (aprovació de SPEC-015
  abans de començar els commits del restant); taula de la capçalera omplida.
