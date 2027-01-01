# Visual Assets, Illustrations & Generated Artifacts — TideWorks

## 1. Custom Editorial & Isometric Maritime Illustrations (`site/public/images/`)

Created specifically for the TideWorks showcase website (`site/src/pages/index.astro`) and 3-page A4 executive brochure (`site/src/pages/brochure.astro` -> `site/public/downloads/tideworks-brochure.pdf`):

| File | Role | Visual Description |
|---|---|---|
| `site/public/images/tideworks-hero.png` | Showcase Hero Banner | Twilight editorial illustration of Bluehaven Marina & Boatyard featuring moored yachts, a wide cruising catamaran on the outer hammerhead, glowing amber shore-power bollards, teal bathymetric contours, and the 35t straddle lift in the background. |
| `site/public/images/brochure-cover.png` | A4 Brochure Cover | Vertical aerial harbour chart poster showing twin stone breakwaters, brass compass rose rings at the harbour entrance, illuminated pontoons, bathymetric contours, and a deep Admiralty Navy title field. |
| `site/public/images/feature-berth-plan.png` | Pillar 1 Illustration | Isometric pontoon diagram on warm chartroom stock contrasting narrow finger berths (`A-04`, `B-02`) with wide multihull Hammerhead `H-02` and amber beam-clearance margins. |
| `site/public/images/feature-boatyard.png` | Pillar 2 Illustration | Isometric boatyard scene showing the 35t straddle travel lift at the slipway, high-pressure wash bay, yacht cradles on hardstanding, and winter storage shed. |
| `site/public/images/feature-billing.png` | Pillar 3 Illustration | Isometric marine diesel dispenser bollard, rigging/mechanical parts work-order clipboard, and immutable VAT invoice / credit-note ledger sealed in amber. |
| `site/public/images/feature-safety.png` | Pillar 4 Illustration | Isometric harbourmaster control tower with wind/weather mast, mandatory vessel safety certificate checklist, and harbour departure clearance boom. |

---

## 2. Dynamic Native 4D SVG Visualisations (`Project/Sources/Classes/ChartService.4dm`)

Generated dynamically at runtime from live ORDA entities (`Berth`, `Reservation`, `YardResource`, `YardBooking`, `SafetyDocument`) and rendered natively via `SVG_New` / `BLOB to picture` (`image/svg+xml`):

1. **Harbour Basin & Pontoon Plan (`renderHarbourBasinPlan`)**: Interactive schematic of Quay Wall, North Breakwater, Pontoons A & B, Hammerheads H, Fuel Dock F-01, and Boatyard slipway color-coded by live `Arrived`, `Reserved`, `Available`, `Catamaran Ready`, and `Hold` states.
2. **14-Day Berth Reservation Timeline (`renderBerthTimeline`)**: Gantt-style harbour schedule across all 18 berths with UK Bank Holiday weekend highlight band and suitability indicator dots.
3. **Boatyard Slot & Equipment Capacity Board (`renderYardCapacityBoard`)**: Peak concurrent slot utilisation bars (`LIFT-35T`, `WASH-BAY`, `HS-NORTH`, `HS-SOUTH`, `WINTER-SHED`, `CRANE-MAST`) with live wind safety status.
4. **3-Panel Harbour Analytics (`renderAnalyticsChart`)**: Pontoon occupancy & revenue, boatyard capacity utilisation, and mandatory safety compliance distribution.
5. **Embedded Print Pontoon Schematic (`renderPrintBasinSummary`)**: Print-safe light vector diagram embedded directly inside `harbour-berth-plan.pdf`.

---

## 3. Genuine 4D 21.3 LTS Runtime Screenshots (`docs/screenshots/`)

Captured automatically via `./scripts/capture.sh` (`FORM SCREENSHOT` inside `4D.app` build 100719 on macOS):

- `01-harbour-overview.png` — Page 1 Harbour Overview & Guided Tutorial Step 1/7 (Light Mode)
- `02-berth-planner-catamaran.png` — Page 2 Berth Suitability Planner showing `H-02 SUITABLE` & `A-04`/`B-02 TOO NARROW`
- `03-vessel-register-safety.png` — Page 3 Vessel Register & *MY Kestrel* Safety/Account Hold inspection
- `04-boatyard-lift-conflict.png` — Page 4 Boatyard 35t Lift Saturday `09:00` conflict & Work Order `WO-2027-0002`
- `05-fuel-accounts-billing.png` — Page 5 Fuel Services, Customer Accounts & `CRN-2027-0001` Credit/Reissue lineage
- `06-search-analytics.png` — Page 6 Multi-Criteria ORDA Search & 3-Panel Native SVG Analytics
- `07-preferences-themes.png` — Page 7 Themes, Safety Margin Tuning, Live HTTP 200 API Cache & Safeguarded Reset
- `08-harbour-overview-dark.png` — Page 1 Harbour Overview in Native Dark Mode (`@media (prefers-color-scheme: dark)`)

---

## 4. Native 4D Printed Vector PDFs & Executive Brochure (`docs/samples/`)

- `invoice-INV-2027-0001.pdf` — Native 4D printed Customer Tax Invoice (`PrintInvoice` form)
- `credit-note-CRN-2027-0001.pdf` — Native 4D printed Statutory Credit Note (`PrintInvoice` form)
- `work-order-WO-2027-0002.pdf` — Native 4D printed Boatyard Work Order & Estimate (`PrintWorkOrder` form)
- `harbour-berth-plan.pdf` — Native 4D printed Harbourmaster Berth & Movement Plan (`PrintBerthPlan` form)
- `safety-expiry-report.pdf` — Native 4D printed Safety & Mandatory Document Expiry Report (`PrintSafetyReport` form)
- `tideworks-brochure.pdf` (also at `site/public/downloads/tideworks-brochure.pdf`) — 3-page A4 executive brochure exported from `site/src/pages/brochure.astro`
