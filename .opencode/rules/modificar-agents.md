---
description: No deja actualizar el archivo AGENTS.md por parte del LLM.
---

No actualices NUNCA el archivo AGENTS.md: ni el de la raíz (`AGENTS.md`)
ni cualquier copia en cualquier nivel (`**/AGENTS.md`). Siempre lo
modifica un humano.

## Motivo

La regla de prosa no bastaba: el propio LLM puede devorarse la norma
(AGENTS.md da instrucciones a los agentes) y `.memory/security.md` ya
señalaba el punto flaco de los permisos de configuración de OpenCode.
La regla deja de decir «no lo hagáis» para garantizar «no podréis: el
arnés ya niega el `edit`».

## Mecanismos (SPEC-017, FR-6)

1. **Deny de OpenCode (FR-6.1)**: el block `permissions` de
   `opencode.json` denega la acción `edit` (cubre `edit`, `write` y
   `patch`) sobre `AGENTS.md` y `**/AGENTS.md`. La base `allow *`
   sigue viva: el resto de edits y shells no se degrada (DT-4).
2. **Detección en GitHub (FR-6.2/6.3)**: `.github/CODEOWNERS`
   (`* @rvives948`) + ruleset `Protect main` con
   `require_code_owner_review`: todo llega a `main` por PR y un diff
   de AGENTS.md exige la approval del code owner.

## Residual (DT-4)

El bypass por shell (`sed -i`, `echo >`) no lo tapan ni el permiso
(niega datos de herramienta) ni esta regla: el ruleset lo **detecta**
en el PR (review del code owner), no lo impide.
