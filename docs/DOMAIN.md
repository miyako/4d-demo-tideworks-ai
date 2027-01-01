# TideWorks Domain Model — Bluehaven Marina & Boatyard

## 1. Business Context & Actors

**Bluehaven Marina & Boatyard** operates a tidal-protected coastal harbour in Cornwall (50.15°N, 5.06°W) comprising visitor finger berths, annual moorings, wide multihull hammerheads, a fuel dock, a 35-tonne straddle travel lift, pressure-wash bay, north/south hardstanding yards, winter storage shed, and approved marine contractors. Replacing disconnected spreadsheets and paper dockets requires one relational source of truth governed by strict dimensional, safety, capacity, and statutory billing invariants.

| Actor | Core Responsibilities | Primary TideWorks Surfaces |
|---|---|---|
| **Harbourmaster** | Basin safety, berth allocation, movement control, weather/swell watch, mandatory compliance holds, authorised departure overrides | Harbour Overview, Berth Planner & Movements, Vessel Register & Safety |
| **Marina Office** | Visitor enquiries, reservations, check-in arrivals, insurance/SSR verification at booking and arrival, customer dossier updates | Harbour Overview, Berth Planner & Movements, Vessel Register |
| **Yard Manager** | Travel-lift slotting (`LIFT-35T`), wash-bay turns, hardstanding & winter shed capacity, tonnage & high-wind lift safety | Boatyard & Work Orders |
| **Maintenance Coordinator** | Contractor assignment, hot-work & liability checks, work-order estimates, owner approvals, labour/parts sign-off | Boatyard & Work Orders, Vessel Register & Safety |
| **Accounts Clerk** | Fuel/shore-power/berthage charge capture, multi-currency FX quotes, immutable invoicing, statutory credit-note & reissue workflow, account holds | Fuel, Accounts & Billing, Search & Analytics |

---

## 2. Relational Entity Model (Normalized 3NF, 15 Tables)

```mermaid
erDiagram
    Owner ||--o{ Vessel : owns
    Owner ||--o{ ServiceTransaction : incurs
    Owner ||--o{ Invoice : billed_to
    Vessel ||--o{ Reservation : books
    Berth ||--o{ Reservation : hosts
    Vessel ||--o{ VesselMovement : logs
    Reservation ||--o{ VesselMovement : tracks
    Vessel ||--o{ YardBooking : schedules
    YardResource ||--o{ YardBooking : allocates
    Contractor ||--o{ YardBooking : attends
    Vessel ||--o{ WorkOrder : commissions
    Contractor ||--o{ WorkOrder : executes
    WorkOrder ||--o{ WorkOrderLine : itemises
    WorkOrder ||--o{ ServiceTransaction : bills
    Invoice ||--o{ InvoiceLine : freezes
    Vessel ||--o{ SafetyDocument : certifies
```

### Principal Entities & Cardinalities

1. **`Owner`** (`1 -> N Vessel`, `1 -> N ServiceTransaction`, `1 -> N Invoice`)
   - Unique `accountCode` (`OWN-xxxx`), contact details, `preferredCurrency` (`GBP`, `EUR`, `USD`, `NOK`, `CHF`), `accountHold` flag and `accountHoldReason`.
   - Account balance is **computed dynamically** via ORDA from unbilled `ServiceTransaction`s and unpaid issued `Invoice`s (avoiding mutable redundant balance drift).
2. **`Vessel`** (`N -> 1 Owner`, `1 -> N Reservation`, `1 -> N VesselMovement`, `1 -> N YardBooking`, `1 -> N WorkOrder`, `1 -> N SafetyDocument`)
   - Unique `registrationNo`, `name`, `flagState`, `hullType` (`Monohull`, `Catamaran`, `Trimaran`, `Motor`), physical dimensions (`lengthM`, `beamM`, `draftM`, `airDraftM`, `displacementTonnes`), `shorePowerReqAmps`, primary `insuranceProvider` / `insurancePolicyNo` / `insuranceExpiry`, `registrationExpiry`, `handlingNotes`.
3. **`Berth`** (`1 -> N Reservation`, `1 -> N VesselMovement` as `fromBerth` / `toBerth`)
   - Unique `code` (`A-01`..`A-08`, `B-01`..`B-06`, `H-01`..`H-03`, `F-01`), `pontoon`, `berthCategory` (`Visitor`, `Annual`, `Service`), `maxLengthM`, `maxBeamM`, `minDepthM`, `maxAirDraftM` (`0` = unrestricted), `allowMultihull`, `shorePowerAmps`, `hasFreshWater`, `accessRestriction`, `availableFrom` / `availableTo`, `dailyRateGBP`, `annualRateGBP`, and SVG basin coordinates (`mapX`, `mapY`, `mapW`, `mapH`).
4. **`Reservation`** (`N -> 1 Vessel`, `N -> 1 Berth`, `1 -> N VesselMovement`, `1 -> N ServiceTransaction`)
   - Unique `resRef` (`RES-2027-xxxx`), `requestToken` (idempotency guard), `resKind` (`Visitor`, `Annual`), `resStatus` (`Enquiry`, `Reserved`, `Arrived`, `Departed`, `Cancelled`), `startDate`, `endDate`, `actualArrivalDate`, `actualArrivalTime`, `actualDepartureDate`, `actualDepartureTime`, applied safety margins (`marginLengthM`, `marginBeamM`, `marginDraftM`), `quotedDailyGBP`, `displayCurrency`, `fxRateSnapshot`, `insuranceStatusAtBooking`, `registrationStatusAtBooking`, `departureOverrideBy`, `departureOverrideReason`.
5. **`VesselMovement`** (Append-only audit log: `N -> 1 Vessel`, `N -> 1 Reservation`, `N -> 1 Berth` via `fromBerthID` and `toBerthID`)
   - `movementKind` (`Arrival`, `BerthAssignment`, `BerthMove`, `YardHaulOut`, `YardLaunch`, `Departure`, `AuthorisedDepartureOverride`), `occurredDate`, `occurredTime`, `recordedBy`, `notes`. Protected against deletion or silent overwrite by ORDA entity validation.
6. **`YardResource`** (`1 -> N YardBooking`)
   - Unique `code` (`LIFT-35T`, `WASH-BAY`, `HS-NORTH`, `HS-SOUTH`, `WINTER-SHED`, `CRANE-MAST`), `resourceKind` (`TravelLift`, `WashBay`, `Hardstanding`, `WinterStorage`, `MastCrane`), `maxTonnes`, `maxLengthM`, `maxBeamM`, `slotCapacity`, `unitPriceGBP`, `billingUnit`.
7. **`Contractor`** (`1 -> N YardBooking`, `1 -> N WorkOrder`)
   - Unique `contractorCode`, `name`, `specialty`, `contactEmail`, `phone`, `liabilityInsuranceExpiry`, `hotWorkCertified`, `active`.
8. **`YardBooking`** (`N -> 1 Vessel`, `N -> 1 YardResource`, `N -> 1 Contractor`)
   - Unique `bookingRef` (`YRD-2027-xxxx`), `serviceKind` (`LiftOut`, `PressureWash`, `Hardstanding`, `WinterStorage`, `Relaunch`), `yardStatus` (`Scheduled`, `InProgress`, `Completed`, `Cancelled`), `bookingDate`, `startHour`, `endHour`, `endDate`, `vesselTonnesSnapshot`, `notes`.
9. **`WorkOrder`** (`N -> 1 Vessel`, `N -> 1 Contractor`, `N -> 1 YardBooking`, `1 -> N WorkOrderLine`)
   - Unique `woRef` (`WO-2027-xxxx`), `title`, `tradeCategory`, `woStatus` (`Draft`, `Estimated`, `Approved`, `InProgress`, `SignedOff`, `Invoiced`, `Cancelled`), `estimateGBP`, `approvedBy`, `approvedDate`, `progressNotes`, `signedOffBy`, `signedOffDate`, `openedDate`.
10. **`WorkOrderLine`** (`N -> 1 WorkOrder`)
    - `lineKind` (`Labour`, `Part`), `itemCode`, `description`, `qty`, `unitCostGBP`, `lineTotalGBP`.
11. **`ServiceTransaction`** (`N -> 1 Vessel`, `N -> 1 Owner`, optional `N -> 1 Reservation`, `WorkOrder`, `YardBooking`, `Invoice`)
    - Unique `txRef` (`CHG-2027-xxxx`), `chargeKind` (`Berthage`, `FuelDiesel`, `FuelPetrol`, `ShorePower`, `YardService`, `WorkOrder`, `WinterStorage`), `description`, `serviceDate`, `qty`, `unitLabel`, `unitPriceGBP`, `vatRatePct`, `netAmountGBP`.
12. **`Invoice`** (`N -> 1 Owner`, optional `N -> 1 Vessel`, self-relations `originalInvoiceID` / `replacementInvoiceID`, `1 -> N InvoiceLine`)
    - Unique `invoiceNo` (`INV-2027-xxxx` or `CRN-2027-xxxx`), `docType` (`Invoice`, `CreditNote`), `invStatus` (`Issued`, `Paid`, `Credited`), `issueDate`, `dueDate`, `currencyCode`, `fxRateToGBP`, `netTotalGBP`, `vatTotalGBP`, `grossTotalGBP`, `creditReason`, `documentSnapshotJSON`.
13. **`InvoiceLine`** (`N -> 1 Invoice`)
    - Immutable line items frozen at issue time (`chargeKind`, `description`, `qty`, `unitPriceGBP`, `vatRatePct`, `netGBP`, `vatGBP`, `grossGBP`).
14. **`SafetyDocument`** (`N -> 1 Vessel`)
    - `docType` (`HullInsurance`, `SSRRegistration`, `GasSafetyBSS`, `ShorePowerTest`, `HotWorkPermit`, `HarbourSafetyHold`), `referenceNo`, `issuedOn`, `expiresOn`, `docStatus` (`Valid`, `ExpiringSoon`, `Expired`, `Missing`, `ActiveHold`), `blocksDeparture`, `escalatedOn`, `notes`.
15. **`ApiCache`** (External API provenance & offline cache)
    - Unique `cacheKey`, `provider`, `requestURL`, `fetchedDate`, `fetchedTime`, `statusCode`, `payloadText`, `summaryText`.

---

## 3. Lifecycles, Events & Mandatory Constraints

### 3.1 Reservation & Vessel Movement Lifecycle
`Enquiry -> Reserved -> Arrived -> Departed` (or `Enquiry/Reserved -> Cancelled`)
- **Berth Suitability Invariant**: For configurable safety margins `(mLen, mBeam, mDraft)`:
  - `(vessel.lengthM + mLen) <= berth.maxLengthM`
  - `(vessel.beamM + mBeam) <= berth.maxBeamM`
  - `(vessel.draftM + mDraft) <= berth.minDepthM`
  - `(berth.maxAirDraftM = 0) || (vessel.airDraftM <= berth.maxAirDraftM)`
  - `berth.allowMultihull` must be `True` when `vessel.hullType` is `Catamaran` or `Trimaran`
  - `berth.shorePowerAmps >= vessel.shorePowerReqAmps`
  - Requested `[startDate, endDate)` must lie within `[berth.availableFrom, berth.availableTo]` and `berth.active = True`
- **No Double-Booking & Stale-Data Race Guard**: Inside `ds.startTransaction()`, active reservations on the candidate berth (`resStatus IN ["Reserved", "Arrived"]` with `startDate < endDateReq` and `endDate > startDateReq`) are re-queried immediately before `save()`, alongside an optimistic `versionStamp` check on any existing `Enquiry` entity being promoted and an idempotency `requestToken` check.
- **Compliance Visibility**: Both `insuranceStatusAtBooking` and `registrationStatusAtBooking` are computed from `Vessel` + `SafetyDocument` dates on the reference date and stamped onto the reservation and arrival summary.
- **Departure Hold Gate**: Transitioning `Arrived -> Departed` fails if:
  1. Any `SafetyDocument` for the vessel has `blocksDeparture = True` or mandatory `HullInsurance` / `SSRRegistration` is `Expired` or `Missing`; OR
  2. `vessel.owner.accountHold = True` or the owner has overdue unpaid `Issued` invoices past `dueDate`;
  **UNLESS** `overrideBy` and a non-empty `overrideReason` (minimum 8 chars) are provided, in which case the transaction atomically records an `AuthorisedDepartureOverride` entry in `VesselMovement` alongside the `Departure` entry and generates berthage `ServiceTransaction` settlement if not yet billed.

### 3.2 Yard Scheduling & Work-Order Lifecycle
- **Yard Capacity Invariant**: Inside `ds.startTransaction()`, `YardBooking` checks `vessel.displacementTonnes <= resource.maxTonnes`, `vessel.lengthM <= resource.maxLengthM`, `vessel.beamM <= resource.maxBeamM`, contractor active/insurance validity (if assigned), and verifies concurrent active bookings (`yardStatus IN ["Scheduled", "InProgress"]`) overlapping `[bookingDate + startHour, endDate + endHour)` strictly `< resource.slotCapacity`. For `LIFT-35T` (`slotCapacity = 1`), any overlapping lift-out is rejected with next-available slot suggestions.
- **Work Order State Machine**: `Draft -> Estimated -> Approved -> InProgress -> SignedOff -> Invoiced` (or `Cancelled` prior to `SignedOff`).
  - `estimateGBP` equals the sum of `WorkOrderLine.lineTotalGBP`.
  - `Approved` requires `approvedBy` and non-zero lines.
  - `SignedOff` atomically creates a billable `ServiceTransaction` (`chargeKind = "WorkOrder"`) inside `ds.startTransaction()`.

### 3.3 Statutory Financial Immutability & Credit/Reissue
- Once an `Invoice` or `CreditNote` is saved, `InvoiceEntity.validateSave` and `validateDrop` block deletion or modification of `netTotalGBP`, `vatTotalGBP`, `grossTotalGBP`, `issueDate`, `ownerID`, or `InvoiceLine` rows. Only controlled status transitions (`Issued -> Paid` or `Issued -> Credited` via `BillingService`) are permitted.
- **Snapshot Justification**: `Invoice.documentSnapshotJSON` freezes the exact legal billing address, vessel name/registration, FX rate, VAT breakdown, and itemised lines at the moment of issue so reprinting years later reproduces the identical statutory PDF even if an owner later changes address or vessel ownership transfers.
- **Credit & Reissue (`creditAndReissue`)**: Executed in a single `ds.startTransaction()`:
  1. Marks original `INV-2027-xxxx` as `Credited`.
  2. Issues immutable `CRN-2027-xxxx` (`docType = "CreditNote"`, negative totals mirroring the original lines, `originalInvoiceID` linked).
  3. Applies adjusted charge quantities/prices to unbilled/restaged `ServiceTransaction` rows and issues replacement `INV-2027-yyyy` (`originalInvoiceID` linked, and stamped back onto the original invoice's `replacementInvoiceID`).

---

## 4. Operational Questions Answered by TideWorks

1. *Which berths safely fit a 7.2 m-beam visiting catamaran this weekend, and why were other free berths rejected?*
2. *Which vessels arriving today have expiring or expired hull insurance or SSR registration?*
3. *Can a vessel in `A-06` depart right now, or is departure blocked by a harbour safety hold or overdue account?*
4. *Is the 35-tonne travel lift free Saturday morning, is wind gusting above the 25 kt lift limit, and when is the next open slot?*
5. *Which approved work orders are signed off and awaiting invoicing, and what is each owner's live exposure?*
6. *How is occupancy and revenue distributed across Pontoons A, B, Hammerheads H, and Boatyard resources?*
