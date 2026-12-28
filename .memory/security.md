# Seguretat — Videoteca

> Seguretat de l'arnès i del sistema (requisit de cobertura d'A1): credencials,
> dades personals i què no pot fer un agent sense permís humà.

## Credencials

- **Defaults de només desenvolupament** al compose i als `application.*`:
  MariaDB (`videoteca_root_dev` / `videoteca_dev`, usuari `videoteca`),
  phpMyAdmin i datasource dels serveis. Externalitzables per env
  (`MARIADB_*`, `PMA_*`, `DB_*`); en producció s'externalitzen totes.
- **Cap credencial real** a repositori ni a l'historial de Git (condicions
  generals de l'enunciat; NFR-2 de SPEC-014; regla 6 de `AGENTS.md`).
  Verificat 2026-12-28: `.env` mai no ha estat a `videoteca-infra`,
  `videoteca-movies` ni `videoteca-notifications` (`git log --all -- .env`
  buit als tres).
- **`.env` no es versiona**: plantilla `.env.example`; `.gitignore` a infra
  i a cada repo de servei.
- **Mailpit** admet enviament **sense auth** (xarxa interna de compose +
  port 1025 només a 127.0.0.1): és el servidor SMTP de desenvolupament.
- **Tots els ports** del compose tenen bind `127.0.0.1` (no s'exposen a la
  LAN); dins de la xarxa de compose, noms de servei (`mariadb:3306`,
  `eureka:8761`, `kafka:19092`).
- A `.memory` **no hi ha credencials** (regla 6 de `AGENTS.md`); els
  passwords de dev viuen als `:-` del compose, no a la memòria.

## Dades personals

- **Destinatari d'email** (`NOTIFICATIONS_MAIL_RECIPIENT`): valor de
  configuració de dev (`.env.example`), no dades d'usuari del sistema.
- **Mailpit** desa els missatges de dev (adiu del destinatari al contingut);
  UI/API a 127.0.0.1:8025 — local.
- **Funnel (B3, futures):** identificador d'usuari **anònim i aleatori** per
  navegador, tipus/pàgina/data i hora de la interacció, sense dades
  personals i sense analítica de tercers (requisit de B3: codi de la casa i
  dades que es queden en local).

## Què no pot fer un agent sense permís humà

Font: `METODOLOGIA.md` (§1.2 aprovació humana, §3 governança Git, §4 papers).

| Acció | Qui la pot | Evidència |
|---|---|---|
| **Aprovar una especificació** | Stakeholder humà (data + evidència) | §1.2; SPEC-014 (2026-12-28, Juan) |
| **Canviar l'abast d'una spec** | Humà — s'aprova abans d'implementar | §1 SDD |
| **Fusionar a `main`/`master`** | Revisió + merge; agents QA/DA només validen | §3.1, §3.6 |
| **Commit directe a `main`/`master`** | Només l'inicial de cada repositori | §3.1 |
| **Editar les regles de l'arnès** | Humà (l'agent hi té accés de lectura; el permís d'escritura és el punt feble conegut — candidat a B2 #6) | `.opencode/rules/modificar-agents.md` |

- Els agents **executen** (Developer implementa, QA valida, Devil's Advocate
  critica), però les seves approves **no reemplacen** la revisió humana
  (§3.6) ni l'aprovació de l'spec.
- Tot el treball hi passa per **branques + PR** (§3.1): sense branch/PR/merge
  no hi ha camí a la branca principal.