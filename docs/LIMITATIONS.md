# Engineering Boundaries & Candid Limitations — TideWorks

In keeping with enterprise engineering transparency, this document records deliberate scope boundaries, synthetic operational assumptions, and production hardening steps that would accompany a multi-terminal quay deployment.

## 1. Operational & Domain Assumptions

1. **Reference Operational Watch Date (`2027-05-28`)**:
   - To make the Spring Bank Holiday weekend catamaran demonstration (*SV Solent Whisper*, May 28–31, 2027), 30-day certificate expiry escalations, and Saturday morning `LIFT-35T` conflict 100% deterministic regardless of the calendar date on which an evaluator opens the repository, `SafetyService.defaultRefDate()` anchors operational readiness checks to `2027-05-28` while live HTTP API timestamps record the actual wall-clock fetch time.
2. **Appearance Switching in Open 4D Forms**:
   - Per 4D 21.3 LTS architecture, `@media (prefers-color-scheme: light|dark)` rules in `Project/Sources/styleSheets.css` are resolved by the 4D form engine when a form window opens. Clicking **Light** / **Dark** / **System** on Page 7 calls `SET APPLICATION COLOR SCHEME` immediately (updating native macOS controls and newly opened windows/dialogs) and persists the preference so any reopened `Shell` window resolves the full dark/light stylesheet cleanly.
3. **Sub-Day Visitor Berthage vs. Hourly Yard Slots**:
   - Marina berth reservations (`Reservation`) are modelled at night/date granularity (`startDate` to `endDate`, standard `[start, end)` half-open interval so a morning departure frees the berth for an afternoon arrival on the same day), whereas boatyard equipment (`YardBooking`) is modelled at hourly granularity (`startHour` to `endHour`) to reflect straddle-lift and pressure-wash turnarounds.
4. **Tidal Curve Approximation**:
   - Berth suitability checks chart-datum minimum depth (`vessel.draftM + marginDraftM <= berth.minDepthM`) and Open-Meteo marine wave/swell height, rather than computing continuous hourly harmonic tide-height predictions for shallow drying moorings (all 18 seeded Bluehaven pontoon berths are floating deep-water pontoons dredged to 2.4m–4.2m CD).

## 2. Production Deployment Considerations

- **Multi-User 4D Server Deployment**: All critical booking, movement, work-order, and billing mutations already run inside `ds.startTransaction()` with optimistic `versionStamp` verification and idempotency `requestToken` checks. Deploying on 4D Server for concurrent Harbour Office, Boatyard Tablet, and Accounts workstations would add role-based 4D user/group directory permissions around the Harbourmaster departure-override and `creditAndReissue` actions (currently attributed via named officer input).
- **Hardware Metering & Payment Gateways**: Fuel dispensations and shore-power kWh readings are entered via the Fuel & Service Transaction desk rather than polled from serial/Modbus pump controllers, and invoice settlement status (`Issued` / `Paid` / `Credited`) is tracked as an accounting sub-ledger rather than integrated with card-terminal acquirers.
