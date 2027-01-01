# Agent Instructions

Follow `.agents/AGENTS.md` (`miyako/skills` submodule) for all 4D development, validation, schema, ORDA, form, CSS, startup, and CLI rules.

Key project rules for **TideWorks** (`Project/TideWorks.4DProject`, 4D 21.3 LTS):
- `tokenizedText` is `false` — never write `:Cnnn` or `:Knn:nn` token suffixes in `.4dm` source.
- Use modern `var`, `#DECLARE`, `Class extends Entity` / `DataClass`, and `Try` / `Catch`.
- Validate `Project/Sources/catalog.4DCatalog` with `xmllint --noout --nonet --dtdvalid .agents/schemas/4dcatalog/base.dtd` and `.agents/skills/4dcatalog/scripts/check_catalog_uuids.py`.
- Validate all `.4DForm` JSON files against `.agents/schemas/4dform/formsSchema.json`.
- Run `scripts/verify.sh` for headless compilation (`tool4d`), acceptance tests (`TEST_Run`), and close/reopen persistence (`TEST_Reopen`).
