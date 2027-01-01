# User & Evaluation Guide — TideWorks

## 1. Prerequisites & Opening the Application

- **Platform**: **4D 21.3 LTS** on macOS (`/Applications/4D 21.3 LTS (100719)/4D.app` and `tool4d.app`) or Windows.
- **Interactive Launch**:
  Open `Project/TideWorks.4DProject` in **4D 21.3 LTS**.
  - On first launch against an empty datafile, `onStartup.4dm` automatically seeds the deterministic Bluehaven Marina dataset (18 owners, 22 vessels, 18 berths, 6 yard resources, 5 contractors, 24 reservations, 33 movement entries, 14 yard bookings, 10 work orders, 35 service transactions, 10 invoices/credit notes, 34 safety documents, and 4 API caches) and opens the **TideWorks Harbour Chartroom Workbench** (`1280×800`).
  - Subsequent launches preserve all user changes (`SeedService.ensureSeeded()` runs only when `ds.Berth.all().length = 0`).

---

## 2. Guided 7-Step Interactive Tutorial (Recommended First Tour)

Click **Guided Tutorial** in the top-right header bar at any time to open or resume the interactive yellow walkthrough banner across the top of the workspace:

1. **Step 1/7 — Harbour Overview & Live Marine Telemetry**: Inspect the dynamic 18-berth SVG Harbour Basin Plan, Open-Meteo wind/wave telemetry, active holds, and Bank Holiday arrivals; click **Run Demo Step** to refresh telemetry and highlight Hammerhead `H-02`.
2. **Step 2/7 — Catamaran Suitability & Width Rejections (Brief Scenario Part 1)**: Evaluates visiting cruising catamaran **SV Solent Whisper** (13.8m LOA × **7.2m beam**, 32A) for May 28–31. Observe free finger berths **`A-04` (4.4m max beam)** and **`B-02` (4.8m max beam)** explicitly rejected as `TOO NARROW` while multihull hammerhead **`H-02` (8.6m max beam, 32A)** is recommended at Row 1.
3. **Step 3/7 — Atomic Berth Reservation & Check-In**: Reserves `H-02` inside `ds.startTransaction()` (rechecking overlap + optimistic `versionStamp` and recording insurance/SSR status) and logs arrival in `VesselMovement`.
4. **Step 4/7 — 35t Travel-Lift Conflict & Alternative Slot (Brief Scenario Part 2)**: Attempts to book Saturday `2027-05-29 09:00–11:00` on `LIFT-35T` (capacity 1). Observe the booking blocked because **SY Astral** already occupies `09:00–11:00`, with automatic suggestion of `14:00–16:00` (click **Book Yard Slot** after setting hour `14` to schedule it).
5. **Step 5/7 — Work-Order Desk & Billable Sign-Off**: Inspects multi-line rigging Work Order `WO-2027-0002`, adds labour/parts lines, and advances status through `SignedOff` to generate billable `ServiceTransaction` entries.
6. **Step 6/7 — Departure Hold Gate & Authorised Override**: Attempts to depart **MY Kestrel** (`RES-2027-0004`), demonstrating departure block due to an active LPG `HarbourSafetyHold`, expired `GasSafetyBSS`, and owner `accountHold`, followed by audited Harbourmaster override.
7. **Step 7/7 — Immutable Invoices, Credit/Reissue & Native PDFs**: Demonstrates statutory immutability (`INV-2027-0002 -> CRN-2027-0001 -> INV-2027-0003`) and exports native 4D printed vector PDFs.

---

## 3. Operational Pages Reference

- **1. Harbour Overview**: 5 live KPI cards, interactive SVG Harbour Basin Plan, Open-Meteo / Frankfurter / Nager.Date brief, active arrivals table, and escalated safety holds.
- **2. Berth Planner**: 14-day SVG Berth Reservation Timeline (with UK Bank Holiday amber band & suitability status dots), Suitability & Width Recommender, Reservations list, and Arrival / Berth Move / Departure Gate (with Harbourmaster override inputs).
- **3. Vessel Register**: Searchable 22-vessel directory, hull specifications & editable handling notes, Mandatory Safety & Compliance manager (with **Run Escalation** & **Audit PDF**), and append-only Harbour Movement History.
- **4. Boatyard & Works**: SVG Boatyard Slot & Equipment Capacity board, Lift-Out / Wash / Storage scheduler, and Work-Order Desk (line items, progress notes, `Estimate -> Approve -> Start Work -> Sign Off -> Bill`, and Work Order PDF).
- **5. Fuel & Billing**: Fuel/service charge entry, Customer Account & FX preview (`GBP`, `EUR`, `USD`, `NOK`, `CHF`), Unbilled Delivered Services queue, **Issue Invoice** action, **Credit & Reissue (+£45 Adj)** atomic correction, and Invoice/CRN PDF export.
- **6. Search & Analytics**: Multi-criteria ORDA search (keyword, entity type, hull type, status, numeric min/max, sort), saved search presets, CSV export, recent/search history, and 3-panel SVG Analytics with drill-down buttons.
- **7. Preferences**: Light / Dark / System appearance, 3 named maritime themes (*Admiralty Navy*, *Solent Daylight*, *Harbour Brass*), Comfortable / Compact row density, configurable LOA/Beam/Draft safety margins, External API Cache provenance table, and confirmation-gated (`RESET`) **Reset Demonstration Data**.

---

## 4. Reproducible Automated Verification & Evidence Scripts

Run from the repository root on macOS with 4D 21.3 LTS installed:

```bash
# 1. Validate catalog DTD, audit all 5 forms, compile headlessly, run 11 acceptance suites + 4 reopen persistence checks
./scripts/verify.sh

# 2. Launch 4D.app on an isolated scratch datafile to fetch live APIs, print all 5 sample PDFs, and capture 8 runtime PNGs
./scripts/capture.sh
```
