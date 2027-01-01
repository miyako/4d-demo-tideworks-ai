# TideWorks — Bluehaven Marina & Boatyard Operations

**Native 4D 21.3 LTS Desktop Application · Normalized 15-Table ORDA Domain · Transactional Safety & Statutory Billing**

[![Live Featured Site](https://img.shields.io/badge/Featured_Site-Astro_on_GitHub_Pages-0B1F3A?style=for-the-badge&logo=astro)](https://miyako.github.io/4d-demo-tideworks-ai/)
[![Executive Brochure](https://img.shields.io/badge/Executive_Brochure-3--Page_A4_PDF-D97706?style=for-the-badge)](https://miyako.github.io/4d-demo-tideworks-ai/downloads/tideworks-brochure.pdf)
[![4D Compilation](https://img.shields.io/badge/4D_21.3_LTS_Compile-0_Errors_%7C_0_Warnings-15803D?style=for-the-badge)](docs/evidence/compile.json)
[![Acceptance Gates](https://img.shields.io/badge/Acceptance_%26_Reopen-11%2F11_%2B_4%2F4_Passed-0284C7?style=for-the-badge)](docs/evidence/acceptance-results.json)

![TideWorks Bluehaven Marina Hero](site/public/images/tideworks-hero.png)

TideWorks replaces fragmented marina spreadsheets and paper yard chits with a cohesive, native **4D 21.3 LTS** desktop operations workbench built from [`BRIEF.md`](BRIEF.md) and [`INSTRUCTIONS.md`](INSTRUCTIONS.md). It unifies multihull berth suitability geometry, transactional reservations, append-only vessel movement logs, 35t travel-lift capacity scheduling, contractor work orders, statutory customer invoicing with credit/reissue lineage, and mandatory safety/account departure holds.

- **Live Featured Showcase Site (Astro)**: <https://miyako.github.io/4d-demo-tideworks-ai/>
- **3-Page A4 Executive Brochure (PDF)**: [`site/public/downloads/tideworks-brochure.pdf`](site/public/downloads/tideworks-brochure.pdf) ([Live link](https://miyako.github.io/4d-demo-tideworks-ai/downloads/tideworks-brochure.pdf))
- **Native 4D Printed Vector PDFs** (`OPEN PRINTING JOB` / `Print form` on print-safe white stock):
  - Customer Tax Invoice: [`docs/samples/invoice-INV-2027-0001.pdf`](docs/samples/invoice-INV-2027-0001.pdf)
  - Statutory Credit Note: [`docs/samples/credit-note-CRN-2027-0001.pdf`](docs/samples/credit-note-CRN-2027-0001.pdf)
  - Boatyard Work Order & Estimate: [`docs/samples/work-order-WO-2027-0002.pdf`](docs/samples/work-order-WO-2027-0002.pdf)
  - Harbourmaster Berth & Movement Plan (with embedded SVG schematic): [`docs/samples/harbour-berth-plan.pdf`](docs/samples/harbour-berth-plan.pdf)
  - Safety & Mandatory Document Expiry Report: [`docs/samples/safety-expiry-report.pdf`](docs/samples/safety-expiry-report.pdf)

---

## Genuine 4D 21.3 LTS Runtime Screenshots

Captured directly from macOS `4D.app` (Build 100719) via `./scripts/capture.sh` (`FORM SCREENSHOT`):

| Harbour Overview & Dynamic SVG Basin Plan (Light) | Native Dark Appearance (`@media prefers-color-scheme: dark`) |
|---|---|
| ![Harbour Overview Light](docs/screenshots/01-harbour-overview.png) | ![Harbour Overview Dark](docs/screenshots/08-harbour-overview-dark.png) |
| **Catamaran Suitability & Width Rejections (`A-04`, `B-02` vs `H-02`)** | **Boatyard 35t Travel-Lift Conflict & Work-Order Desk** |
| ![Berth Planner Catamaran](docs/screenshots/02-berth-planner-catamaran.png) | ![Boatyard Lift Conflict](docs/screenshots/04-boatyard-lift-conflict.png) |

Additional captured runtime views in [`docs/screenshots/`](docs/screenshots/):
- [`03-vessel-register-safety.png`](docs/screenshots/03-vessel-register-safety.png) — Vessel Register, *MY Kestrel* LPG Safety Hold + Account Hold & Append-Only Movement Log
- [`05-fuel-accounts-billing.png`](docs/screenshots/05-fuel-accounts-billing.png) — Fuel Dispensations, Multi-Currency FX Preview & `INV-2027-0002 -> CRN-2027-0001 -> INV-2027-0003` Lineage
- [`06-search-analytics.png`](docs/screenshots/06-search-analytics.png) — Multi-Criteria Persisted ORDA Search, Saved Presets, CSV Export & 3-Panel Native SVG Analytics
- [`07-preferences-themes.png`](docs/screenshots/07-preferences-themes.png) — Appearance & Named Themes, Configurable Safety Margins, HTTP 200 API Provenance & Safeguarded Reset

---

## Key Capabilities & End-to-End Brief Walkthrough

1. **15-Table Normalized 3NF Relational Schema (`Project/Sources/catalog.4DCatalog`)**:
   - `Owner`, `Vessel`, `Berth`, `Reservation`, `VesselMovement` (append-only), `YardResource`, `Contractor`, `YardBooking`, `WorkOrder`, `WorkOrderLine`, `ServiceTransaction`, `Invoice` (immutable), `InvoiceLine`, `SafetyDocument`, and `ApiCache`.
   - Zero JSON-flattened relational shortcuts; `documentSnapshotJSON` on `Invoice` is used strictly for statutory reprint fidelity alongside normalized `InvoiceLine` rows.
2. **Catamaran Berth Suitability & Transactional Race Protection (`BerthService`)**:
   - Evaluates LOA, beam, draft, air draft, multihull rating, shore-power amps, and availability windows with user-configurable harbour safety margins.
   - **Brief Demo Part 1**: Visiting cruising catamaran **SV Solent Whisper** (13.8m LOA × **7.2m beam**, 32A) requests May 28–31. Free finger berths **`A-04` (4.4m)** and **`B-02` (4.8m)** are explicitly rejected for insufficient width; multihull hammerhead **`H-02` (8.6m, 32A)** is recommended and booked inside `ds.startTransaction()` with overlap recheck, optimistic `versionStamp` verification, idempotency token guard, and insurance/SSR snapshots.
3. **Arrival, Berth Movement & Departure Hold Gate (`BerthService` + `VesselMovementEntity`)**:
   - `VesselMovement` rejects edits and deletions inside entity events to guarantee a tamper-evident harbour audit trail.
   - Vessel departure is **blocked** while active safety holds, expired mandatory certificates, or owner account holds remain (*MY Kestrel*), unless an authorised Harbourmaster override (`overrideBy` + substantive `overrideReason`) is supplied and atomically logged as `AuthorisedDepartureOverride`.
4. **35t Travel-Lift Capacity & Work-Order Lifecycle (`YardService`)**:
   - **Brief Demo Part 2**: Scheduling a Saturday `2027-05-29 09:00–11:00` lift-out on `LIFT-35T` (capacity 1) is blocked because **SY Astral** holds that slot, automatically suggesting the open `14:00–16:00` window.
   - Enforces `Draft -> Estimated -> Approved -> InProgress -> SignedOff -> Invoiced` work-order transitions and contractor liability insurance validity, generating billable `ServiceTransaction` entries on sign-off.
5. **Fuel, Accounts & Immutable Credit / Reissue (`BillingService` + `InvoiceEntity`)**:
   - Issued `Invoice`s block modification or deletion at the entity layer. Corrections run via `creditAndReissue()` inside a single transaction, issuing negative `CRN-2027-xxxx`, re-staging charges, and issuing replacement `INV-2027-xxxx`.
6. **Live External Public APIs (`ExternalApiService` via `4D.HTTPRequest`)**:
   - **Open-Meteo Weather & Marine APIs** (Falmouth / Bluehaven wind knots, gusts >25 kt travel-lift caution, wave & swell height), **Frankfurter ECB FX API** (`GBP` -> `EUR`, `USD`, `NOK`, `CHF`), and **Nager.Date UK Public Holidays API** (2027 Bank Holiday calendar), cached in `ApiCache` with offline fallback.
7. **Guided 7-Step In-App Tutorial & Personalisation**:
   - Resumable **Guided Tutorial** banner walks evaluators step-by-step through the entire demonstration scenario.
   - Light / Dark / System appearance, 3 maritime themes (*Admiralty Navy*, *Solent Daylight*, *Harbour Brass*), row density, and safety margins persist in `Settings/user-preferences.json` outside business tables without affecting printed PDF styling.

---

## Reproducible Verification & Quality Gates

Run the complete automated verification suite from the repository root on macOS with **4D 21.3 LTS**:

```bash
# Headless catalog DTD validation, form audit, strict compilation, 11 acceptance suites & 4 reopen checks
./scripts/verify.sh

# Live 4D.app desktop launch: 4 HTTP API fetches, 5 vector PDF exports & 8 runtime screenshots
./scripts/capture.sh
```

| Verification Gate | Artifact | Result |
|---|---|---|
| **Catalog XML DTD & UUID Uniqueness** | `Project/Sources/catalog.4DCatalog` | **PASS** (0 DTD errors, 0 duplicate UUIDs) |
| **Form Schema & Rule Audit** | `Shell` + 4 Print `.4DForm` files | **PASS** (5 forms audited, 0 findings) |
| **Headless 4D Compilation (`tool4d`)** | [`docs/evidence/compile.json`](docs/evidence/compile.json) | **PASS** (`success: true`, 0 errors, 0 warnings) |
| **Automated Acceptance Suite (`TEST_Run`)** | [`docs/evidence/acceptance-results.json`](docs/evidence/acceptance-results.json) | **PASS** (**11 / 11** assertions in 52 ms) |
| **Restart Persistence & Seed Guard (`TEST_Reopen`)** | [`docs/evidence/persistence-results.json`](docs/evidence/persistence-results.json) | **PASS** (**4 / 4** reopen checks on same `.4DD`) |
| **Live External HTTP APIs (`DEV_Capture`)** | [`docs/evidence/api-run.json`](docs/evidence/api-run.json) | **PASS** (**4 / 4** HTTP 200 live endpoints) |
| **Native Printed Vector PDFs** | [`docs/evidence/pdf-run.json`](docs/evidence/pdf-run.json) | **PASS** (**5 / 5** crisp white-stock PDFs) |
| **Astro Showcase & Brochure Build** | `cd site && npm run build` | **PASS** (`index.html`, `brochure/index.html`, 3-page A4 PDF) |

---

## Documentation Index

- [`BRIEF.md`](BRIEF.md) & [`INSTRUCTIONS.md`](INSTRUCTIONS.md) — Original challenge brief and technical requirements
- [`docs/DOMAIN.md`](docs/DOMAIN.md) — Domain analysis, actors, entity lifecycles, state machines, and relational constraints
- [`docs/DESIGN.md`](docs/DESIGN.md) — UX rationale comparing two interface concepts and justifying the *Harbour Chartroom Unified Workbench*
- [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) — Layered 4D 21.3 LTS ORDA architecture, transactional services, and Mermaid data-flow diagram
- [`docs/API.md`](docs/API.md) — External HTTP API specifications, validation, caching, and offline resilience
- [`docs/USER_GUIDE.md`](docs/USER_GUIDE.md) — Interactive launch guide, 7-step tutorial walkthrough, and CLI verification commands
- [`docs/LIMITATIONS.md`](docs/LIMITATIONS.md) — Candid scope boundaries, reference date assumptions (`2027-05-28`), and multi-user server notes
- [`docs/ASSETS.md`](docs/ASSETS.md) — Provenance manifest for custom illustrations, dynamic 4D SVGs, screenshots, and PDFs

---

## Candid Limitations

- Operational readiness and Bank Holiday conflict demonstrations default to reference date `2027-05-28` so the seeded *SV Solent Whisper* weekend scenario is deterministic on any evaluation date, while external HTTP API fetches record live wall-clock timestamps.
- In 4D 21.3 LTS, `@media (prefers-color-scheme: light|dark)` stylesheet rules resolve when a form window opens; toggling Light/Dark on Page 7 updates native macOS controls immediately and resolves full dark/light card surfaces when opening a new window (both captured in `01` and `08`).
- Visitor berthage is scheduled on night/date intervals (`[startDate, endDate)`), whereas boatyard hoists and bays schedule at hourly resolution (`startHour..endHour`). See [`docs/LIMITATIONS.md`](docs/LIMITATIONS.md) for full details.

---

## Tokens and Work Time

Measured directly from the Copilot local usage telemetry store (`assistant_usage_events`) from assignment start (`2027-01-01T08:30:32+09:00` JST) through verification, runtime capture, Astro site build, and brochure export (`2027-01-01T10:06:16+09:00` JST):

| Metric | Coordinator & Asset Generation (`0f310ddd…`) | 4D Engineering, Verification & Astro Site (`8ff7ea9d…`) | Combined Total |
|---|---:|---:|---:|
| **Model** | `gemini-4-carbon` | `gemini-4-carbon` | `gemini-4-carbon` |
| **API Turns** | 45 | 141 | **186** |
| **Input Tokens (Total)** | 4,778,312 | 16,890,960 | **21,669,272** |
| **— Cached Read Tokens** | 4,111,377 | 15,707,564 | **19,818,941** (91.5% cache hit) |
| **— Uncached Input Tokens** | 666,935 | 1,183,396 | **1,850,331** |
| **Output Tokens** | 48,081 | 345,345 | **393,426** |
| **Total Tokens Processed** | 4,826,393 | 17,236,305 | **22,062,698** |
| **Custom Illustrations Generated** | 6 maritime PNGs (`tideworks-hero`, `brochure-cover`, 4 isometric features) | — | **6 illustrations** |
| **Wall-Clock Work Time** | `08:30:32` – `10:06:16` JST | ~1h 25m active build & verification | **1h 36m** (96 minutes) |