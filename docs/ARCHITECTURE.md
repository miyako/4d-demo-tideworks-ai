# Architecture — TideWorks (4D 21.3 LTS)

## 1. Architectural Principles

TideWorks is engineered as a pure, native **4D 21.3 LTS** desktop application (`Project/TideWorks.4DProject`, `"compatibilityVersion": 2100`, `"tokenizedText": false`) following strict layered separation between data storage, domain rules, external integrations, document rendering, and desktop presentation:

- **Zero Web/Server/Plugin Dependencies**: Does not rely on 4D Web Server, REST Server, SQL Server, Qodly Pro, 4D Write Pro, 4D View Pro, or third-party plugins.
- **Modern Untokenized 4D Language**: Every `.4dm` class and method uses `#DECLARE`, typed `var` declarations, ORDA entity selections, `Class extends Entity` / `DataClass`, and `Try` / `Catch` error handling with zero legacy `:Cnnn` or `:Knn:nn` token suffixes.
- **Strict Separation of Concerns**: `ShellController` never mutates business tables directly; all state-changing operations flow through transactional domain service classes (`BerthService`, `YardService`, `BillingService`, `SafetyService`, `SeedService`).

```mermaid
flowchart TB
    subgraph UI["Presentation Layer (Native 4D Desktop)"]
      Shell["Forms/Shell/form.4DForm (1280x800, 7 Pages)"]
      PrintForms["4 Dedicated Print Forms (PrintInvoice, PrintWorkOrder, PrintBerthPlan, PrintSafetyReport)"]
      Charts["ChartService.4dm (Dynamic SVG -> Picture)"]
      Ctrl["ShellController.4dm + TutorialService.4dm"]
    end

    subgraph Services["Transactional Domain Services"]
      BerthSvc["BerthService.4dm (Suitability, Reservations, Movements, Holds)"]
      YardSvc["YardService.4dm (Equipment Capacity, Lift Slots, Work Orders)"]
      BillSvc["BillingService.4dm (Charges, Immutable Invoices, Credit/Reissue)"]
      SafeSvc["SafetyService.4dm (Mandatory Certificates & Escalation)"]
      ApiSvc["ExternalApiService.4dm (4D.HTTPRequest + ApiCache)"]
      PrefSvc["PreferencesService.4dm (User JSON outside .4DD)"]
    end

    subgraph Data["ORDA & Relational Engine (catalog.4DCatalog)"]
      Entities["Entity Subclasses (VesselEntity, BerthEntity, ReservationEntity, VesselMovementEntity, InvoiceEntity...)"]
      DB[("15 Normalized 3NF Tables + Journaled .4DD")]
    end

    Shell --> Ctrl
    Ctrl --> Charts
    Ctrl --> BerthSvc & YardSvc & BillSvc & SafeSvc & ApiSvc & PrefSvc
    Ctrl --> DocumentSvc["DocumentService.4dm"] --> PrintForms
    BerthSvc & YardSvc & BillSvc & SafeSvc & ApiSvc --> Entities --> DB
```

---

## 2. Relational Schema & ORDA Layer

`Project/Sources/catalog.4DCatalog` defines **15 normalized 3NF tables** validated offline against `.agents/schemas/4dcatalog/base.dtd` with strict element ordering (`<schema>` -> `<table>` -> `<relation>` -> `<index>` -> `<base_extra>`), single-field autosequence primary keys (`ID`), and unique 32-hex UUIDs:

1. `Owner` (`OwnerEntity`) — Customer accounts, preferred currency, account holds, computed `unbilledTotalGBP` and `outstandingBalanceGBP`.
2. `Vessel` (`VesselEntity`) — Hull geometry (`lengthM`, `beamM`, `draftM`, `airDraftM`, `displacementTonnes`), `hullType`, shore power amps, insurance/registration dates, `departureHoldCheck()`.
3. `Berth` (`BerthEntity`) — 18 physical berths across Pontoons A & B, multihull Hammerheads H, and Fuel Dock F with geometry limits, shore power, rates, and SVG coordinates.
4. `Reservation` (`ReservationEntity`) — Visitor & annual bookings with optimistic `versionStamp`, idempotency `requestToken`, and compliance snapshots (`insuranceStatusAtBooking`, `registrationStatusAtBooking`).
5. `VesselMovement` (`VesselMovementEntity`) — **Append-only** movement and override log; `event touched` / `saving` / `dropping` guards block silent history mutation or deletion.
6. `YardResource` — Boatyard hoists, wash bay, hardstanding aprons, winter shed, and mast crane with `maxTonnes` and concurrent `slotCapacity`.
7. `Contractor` — Approved marine trades with public liability insurance expiry and hot-work certification.
8. `YardBooking` — Scheduled haul-outs, washes, and storage blocks (`bookingDate`, `startHour`, `endHour`, `vesselTonnesSnapshot`).
9. `WorkOrder` (`WorkOrderEntity`) — Lifecycle state machine (`Draft -> Estimated -> Approved -> InProgress -> SignedOff -> Invoiced`).
10. `WorkOrderLine` — Normalized labour and parts items (`lineKind`, `itemCode`, `qty`, `unitCostGBP`, `lineTotalGBP`).
11. `ServiceTransaction` — Delivered billable charges (`Berthage`, `FuelDiesel`, `FuelPetrol`, `ShorePower`, `YardService`, `WorkOrder`, `WinterStorage`) linked to `Invoice` once billed.
12. `Invoice` (`InvoiceEntity`) — Statutory `Invoice` and `CreditNote` documents locked against post-issue mutation or deletion, storing bidirectional credit/replacement links and `documentSnapshotJSON` for faithful historical reprinting.
13. `InvoiceLine` (`InvoiceLineEntity`) — Normalized VAT-rated invoice lines.
14. `SafetyDocument` — Mandatory vessel certificates and active harbour holds (`blocksDeparture`).
15. `ApiCache` — Persisted HTTP status codes, retrieval timestamps, raw payloads, and parsed summaries for external API calls.

---

## 3. Transactional Integrity & Concurrency Guards

All multi-record mutations execute inside `ds.startTransaction()` with explicit `ds.validateTransaction()` or `ds.cancelTransaction()` rollback:

| Workflow | Service Method | Transactional Guarantees |
|---|---|---|
| **Berth Reservation** | `BerthService.reserveBerth()` | Deduplicates `requestToken`; re-evaluates suitability with safety margins; re-queries active overlapping `Reservation`s inside the transaction; checks optimistic `expectedVersionStamp`; increments `versionStamp`; snapshots insurance & registration status; appends `BerthAssignment` to `VesselMovement`. |
| **Arrival / Berth Move / Departure** | `BerthService.recordArrival()`, `moveBerth()`, `recordDeparture()` | Validates state transition; re-checks target berth width & overlap on move; blocks departure if `VesselEntity.departureHoldCheck()` finds any safety or account hold unless `overrideBy` + `overrideReason` (>=8 chars) are supplied, in which case an `AuthorisedDepartureOverride` movement is atomically logged. |
| **Yard Slot Scheduling** | `YardService.scheduleYardBooking()` | Verifies tonnage (`displacementTonnes <= maxTonnes`), beam/LOA, contractor liability insurance validity, and concurrent active bookings `< slotCapacity` inside `ds.startTransaction()`; suggests next free slot when full. |
| **Work Order Sign-Off** | `YardService.transitionWorkOrder()` | Enforces strict forward state progression, recomputes totals from `WorkOrderLine`s, and atomically creates an unbilled `ServiceTransaction` upon `SignedOff`. |
| **Credit Note & Reissue** | `BillingService.creditAndReissue()` | Marks original `Invoice` `Credited`, creates immutable negative `CRN-2027-xxxx`, applies line adjustments, creates replacement `INV-2027-xxxx`, links `originalInvoiceID` / `replacementInvoiceID`, and re-points `ServiceTransaction` records in one atomic transaction. |

---

## 4. Startup, Worker Model, Personalisation & Verification

- **Startup (`onStartup.4dm` -> `Start.4dm`)**: `onStartup` invokes `SeedService.new().ensureSeeded()` (which checks `ds.Berth.all().length = 0` so existing datafiles are never overwritten) and dispatches `CALL WORKER(1; "Start"; {})` to open the centered `Shell` window on Main UI Worker 1 with menu bar 1.
- **Externalised User Preferences (`PreferencesService.4dm`)**: Appearance (`light` / `dark` / `inherited`), named theme (`Admiralty Navy`, `Solent Daylight`, `Harbour Brass`), row density, safety margins, default landing page, tutorial progress, search history, saved presets, and recent items persist in `user-preferences.json` outside the relational business tables.
- **Headless & Runtime Verification**:
  - `./scripts/verify.sh` validates `catalog.4DCatalog` (`xmllint --dtdvalid`), audits all 5 `.4DForm` JSON definitions (`0` findings), compiles via `tool4d` (`0` errors, `0` warnings), executes `TEST_Run` (`11/11` suites), and reopens the scratch `.4DD` via `TEST_Reopen` (`4/4` persistence checks).
  - `./scripts/capture.sh` runs `4D.app` against a clean scratch `.4DD` via `DEV_Capture`, executing live HTTP fetches, printing all 5 sample PDFs, and capturing 8 runtime screenshots across Light and Dark modes.
