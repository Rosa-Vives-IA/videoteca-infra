# AI-Driven Development Methodology
## Spec-Driven · Test-Driven · Git Governance

**Versió:** 1.0  
**Estat:** Proposta metodològica  
**Àmbit:** Desenvolupament de programari mitjançant models i agents d'intel·ligència artificial.

---

# 1. Spec-Driven Development (SDD)

## 1.1. Principi

Tot desenvolupament ha d'estar guiat per especificacions documentades abans d'iniciar la implementació.

La documentació representa l'estat del coneixement i dels requisits del projecte en un moment determinat. Per tant, cada especificació ha de ser traçable, versionada i atribuïble.

Cap agent d'IA pot assumir requisits, modificar comportaments o prendre decisions arquitectòniques que no estiguin justificades per les especificacions o aprovades pels stakeholders.

## 1.2. Metadades obligatòries

Cada especificació ha de contenir:

| Camp | Descripció |
|---|---|
| ID | Identificador únic de l'especificació. |
| Data | Data de creació o última modificació. |
| Autor | Persona o agent responsable. |
| Versió | Versió de l'especificació. |
| Estat | Draft, Review, Approved o Deprecated. |
| Stakeholders | Persones implicades en el projecte. |

### Versionat

S'utilitzarà el format:

`MAJOR.MINOR.PATCH`

- **MAJOR (X):** Canvis incompatibles o modificacions importants dels requisits.
- **MINOR (Y):** Incorporació de funcionalitats o requisits compatibles.
- **PATCH (Z):** Correccions, aclariments i modificacions menors que no alteren el comportament esperat.

Exemple: `1.2.3`.

## 1.3. Stakeholders

Els stakeholders representen totes les persones implicades directament o indirectament en el projecte.

Cada stakeholder ha de tenir documentada la seva participació mitjançant una estructura concreta:

**Stakeholder + verb en present + complement.**

Exemples:

- Product Owner: Defineix els requisits funcionals del producte.
- Desenvolupador: Implementa les funcionalitats especificades.
- QA Engineer: Valida el compliment dels criteris d'acceptació.
- Arquitecte: Defineix l'arquitectura tècnica del sistema.
- Agent Developer: Desenvolupa les solucions proposades.
- Agent QA: Verifica la qualitat i el compliment dels requisits.

Els rols han de tenir responsabilitats explícites i delimitades.

## 1.4. Requisits

Cada requisit ha de ser:

- Clar i inequívoc.
- Específic i verificable.
- Traçable.
- Independent sempre que sigui possible.
- Associat a un stakeholder responsable.

Els requisits es poden classificar en:

- **FR (Functional Requirements):** Què ha de fer el sistema.
- **NFR (Non-Functional Requirements):** Com s'ha de comportar el sistema (rendiment, seguretat, escalabilitat, etc.).
- **TR (Technical Requirements):** Restriccions i decisions tècniques.

## 1.5. Criteris d'acceptació

Els criteris d'acceptació defineixen les condicions objectives que ha de complir un requisit per considerar-se vàlid.

Han de ser mesurables, verificables i, sempre que sigui possible, automatitzables.

Exemple:

**Requisit:** El sistema ha de permetre crear contrasenyes segures.

Criteris d'acceptació:

- La contrasenya té un mínim de 8 caràcters.
- Conté almenys una lletra majúscula.
- Conté almenys una lletra minúscula.
- Conté almenys un número.
- El sistema rebutja les contrasenyes que no compleixen les condicions.

Es recomana utilitzar el format Gherkin:

```gherkin
Feature: Password validation

Scenario: Valid password
  Given the user is creating an account
  When the user enters a valid password
  Then the system accepts the password

Scenario: Invalid password
  Given the user is creating an account
  When the user enters a password shorter than 8 characters
  Then the system rejects the password
```

## 1.6. Regla fonamental

**No s'implementa cap funcionalitat que no tingui una especificació aprovada.**

Si durant el desenvolupament apareix una necessitat no documentada, s'ha de modificar l'especificació abans d'implementar-la.

---

# 2. Test-Driven Development (TDD)

## 2.1. Principi

Tot desenvolupament ha de seguir la metodologia TDD:

**RED → GREEN → REFACTOR**

Els tests defineixen el comportament esperat del sistema abans que s'implementi la funcionalitat.

L'objectiu és garantir que el codi compleix les especificacions i evitar regressions.

## 2.2. RED — Definir el comportament esperat

Primer s'escriuen els tests que representen els criteris d'acceptació.

En aquesta fase:

- Es creen els tests abans de desenvolupar la funcionalitat.
- Els tests han de fallar perquè la funcionalitat encara no existeix.
- Cada test ha d'estar relacionat amb un requisit documentat.
- Els tests han de cobrir casos vàlids, invàlids i límits.

**Objectiu:** demostrar que el comportament esperat encara no està implementat.

## 2.3. GREEN — Implementar la solució

Es desenvolupa el mínim codi necessari per superar els tests.

En aquesta fase:

- No s'implementen funcionalitats fora de l'especificació.
- No s'afegeixen complexitats innecessàries.
- Tots els tests han de passar.
- No es poden eliminar o modificar tests simplement per fer-los passar.

**Objectiu:** aconseguir que tots els tests siguin satisfactoris.

## 2.4. REFACTOR — Optimitzar i millorar

Una vegada tots els tests passen, es millora la implementació sense alterar-ne el comportament.

Es poden fer:

- Eliminació de codi duplicat.
- Millores de llegibilitat.
- Simplificació de funcions.
- Millores d'arquitectura.
- Optimització del rendiment.
- Millores de mantenibilitat.

Després de cada refactorització, s'han de tornar a executar tots els tests.

**Objectiu:** mantenir el comportament correcte millorant la qualitat interna del codi.

## 2.5. Regles TDD

1. No implementar funcionalitats sense tests previs.
2. No modificar els criteris d'acceptació per adaptar-los a una implementació incorrecta.
3. No eliminar tests que detectin errors reals.
4. Cada bug corregit ha de generar un test de regressió.
5. Cap implementació es considera finalitzada si els tests no passen.

## 2.6. TDD requirements for Bloc B

For Bloc B, the RED → GREEN → REFACTOR cycle
is mandatory for B1 and B3.

Each phase must be identifiable in the Git history
through separate commits.

The commit history must demonstrate:

1. RED: Tests are created and fail for the expected reason.
2. GREEN: Minimum implementation makes the tests pass.
3. REFACTOR: Code quality is improved while all tests
   continue passing.

B2 follows the testing requirements defined in its
approved specification.

---

# 3. Git / GitHub Governance

## 3.1. Principi

Tot desenvolupament s'ha de fer mitjançant branques independents.

La branca principal (`main` o `master`) ha d'estar protegida i no ha de permetre modificacions directes.

Tots els canvis han d'entrar a la branca principal mitjançant Pull Requests (PR).

## 3.2. Estratègia de branques

Cada tasca ha de disposar d'una branca pròpia.

Convenció de noms:

```text
feature/<description>
bugfix/<description>
hotfix/<description>
refactor/<description>
test/<description>
docs/<description>
```

Exemples:

```text
feature/user-authentication
bugfix/password-validation
refactor/user-service
test/payment-module
```

## 3.3. Protecció de la branca principal

La branca `main` / `master` ha de tenir les proteccions següents:

- Prohibició de commits directes.
- Pull Request obligatòria.
- Tots els tests automatitzats han de passar.
- Validació dels agents d'IA.
- Revisió i aprovació obligatòries.
- Absència de conflictes.
- Historial de canvis traçable.

## 3.4. Pull Request obligatòria

Cada desenvolupament ha de generar una Pull Request.

La PR ha d'incloure:

1. Identificació de la tasca.
2. Referència a l'especificació.
3. Descripció dels canvis.
4. Tests incorporats.
5. Resultats dels tests.
6. Possibles riscos.
7. Evidències de compliment dels criteris d'acceptació.

## 3.5. Revisió mitjançant dos agents d'IA

Cada PR ha de passar per dos agents independents amb responsabilitats diferents.

### Agent 1: QA Agent

Responsable de verificar la qualitat tècnica i funcional del desenvolupament.

Responsabilitats:

- Comprovar que la implementació compleix les especificacions.
- Executar i validar els tests.
- Detectar bugs.
- Identificar casos límit no coberts.
- Comprovar la cobertura de tests.
- Detectar problemes de seguretat.
- Revisar la qualitat i mantenibilitat del codi.
- Verificar que no s'han introduït funcionalitats no especificades.

Resultat:

- PASS: La implementació compleix els requisits.
- FAIL: Existeixen errors o requisits no satisfets.

### Agent 2: Devil's Advocate

Responsable d'actuar com a revisor crític independent i jutge del procés de QA.

La seva funció no és confirmar que el desenvolupament funciona, sinó intentar demostrar que la validació del QA és insuficient.

Responsabilitats:

- Revisar críticament les conclusions del QA.
- Buscar errors que el QA no hagi detectat.
- Detectar tests insuficients o mal plantejats.
- Identificar supòsits no documentats.
- Comprovar que els criteris d'acceptació s'han interpretat correctament.
- Detectar contradiccions entre especificacions i implementació.
- Revisar possibles vulnerabilitats.
- Qüestionar les decisions tècniques quan no estiguin justificades.

El Devil's Advocate ha de treballar amb independència del QA i no ha de donar per bones les seves conclusions sense verificar-les.

Resultat:

- APPROVED: La revisió del QA és correcta i suficient.
- REJECTED: S'han identificat mancances en la implementació o en la validació del QA.

### 3.6. Regla d'aprovació

Una PR només es pot integrar quan:

1. El QA Agent ha aprovat la implementació.
2. El Devil's Advocate ha validat la revisió del QA.
3. Tots els tests automatitzats passen.
4. No hi ha requisits pendents.
5. S'han resolt tots els comentaris bloquejants.

L'aprovació dels agents d'IA no substitueix les polítiques de revisió humana que estableixi el projecte.

---

# 4. Workflow general

El procés complet de desenvolupament ha de seguir aquest ordre:

```text
       REQUIREMENT
            |
            v
    SPECIFICATION (SDD)
            |
            v
    SPEC APPROVAL
            |
            v
      CREATE BRANCH
            |
            v
      WRITE TESTS
          (RED)
            |
            v
     IMPLEMENT CODE
         (GREEN)
            |
            v
       REFACTOR
            |
            v
      RUN ALL TESTS
            |
            v
      CREATE PULL REQUEST
            |
            v
      +-------------+
      |             |
      v             v
   QA AGENT    DEVIL'S ADVOCATE
      |             |
      v             v
   QA RESULT   QA VALIDATION
      |             |
      +------+------+
             |
             v
      APPROVAL CHECK
             |
       +-----+-----+
       |           |
       v           v
     FAIL        PASS
       |           |
       v           v
    REWORK       MERGE
       |           |
       +-----------+
                   |
                   v
             MAIN / MASTER
```

---

# 5. Principis generals de desenvolupament amb IA

Tots els agents d'IA que participin en el projecte han de complir aquests principis:

### 5.1. Specification First
Les especificacions són la font de veritat del projecte.

### 5.2. No Assumptions
Cap agent pot inventar requisits, funcionalitats o comportaments no documentats.

### 5.3. Traceability
Cada canvi de codi ha d'estar relacionat amb un requisit i uns tests.

### 5.4. Testability
Tot comportament implementat ha de poder ser verificat mitjançant tests.

### 5.5. Separation of Concerns
Els agents han de tenir responsabilitats diferenciades per evitar conflictes d'interessos.

### 5.6. Independent Validation
El procés de validació ha de ser independent del procés d'implementació.

### 5.7. Reproducibility
Les decisions, els canvis i les validacions han de quedar documentats i ser reproduïbles.

### 5.8. Human Accountability
Les decisions crítiques i les aprovacions de producció han de tenir un responsable humà identificable.

---

# 6. Definition of Done (DoD)

Una tasca només es considera completada quan compleix totes les condicions següents:

- [ ] Existeix una especificació documentada.
- [ ] L'especificació està aprovada.
- [ ] Els stakeholders estan identificats.
- [ ] Els criteris d'acceptació són verificables.
- [ ] Existeixen tests previs a la implementació.
- [ ] S'ha completat el cicle RED → GREEN → REFACTOR.
- [ ] Tots els tests passen.
- [ ] El codi està en una branca independent.
- [ ] Existeix una Pull Request.
- [ ] El QA Agent ha aprovat la implementació.
- [ ] El Devil's Advocate ha aprovat la validació del QA.
- [ ] No queden incidències bloquejants.
- [ ] La documentació està actualitzada.
- [ ] La PR està aprovada i integrada.

---

# 7. Filosofia de la metodologia

La metodologia es fonamenta en una idea central:

**La IA no ha de desenvolupar segons el que creu que s'ha de fer, sinó segons el que s'ha especificat, provat i validat.**

El desenvolupament deixa de ser un procés basat en instruccions informals i passa a ser un procés governat per especificacions versionades, tests automatitzats i validació independent.

Els tres pilars són:

| Pilar | Pregunta que resol | Garantia |
|---|---|---|
| Spec-Driven Development | Què hem de construir? | Correcció respecte als requisits. |
| Test-Driven Development | Com sabem que funciona? | Validació del comportament. |
| Git/GitHub Governance | Com controlem els canvis? | Traçabilitat i qualitat. |

**Resultat esperat:** un sistema de desenvolupament assistit per IA reproduïble, auditable, verificable i controlat.