## 2. TideWorks --- marina and boatyard operations

**Business:** Bluehaven Marina manages visitor berths, annual moorings,
a boatyard, maintenance contractors, fuel services, and winter storage.
The office currently coordinates these activities through spreadsheets
and paper forms.

**Product objective:** Build a marina management desktop application
that coordinates berth suitability, vessel movements, service work, yard
capacity, customer accounts, and safety records.

**Core users:** Harbourmaster, marina office, yard manager, maintenance
coordinator, accounts clerk.

**Principal workflows:** 1. Maintain vessel records including length,
beam, draft, air draft, registration, owner, insurance expiry, and
special handling notes. 2. Maintain berth characteristics: dimensions,
depth, shore power, water, access restrictions, and availability
windows. 3. Create visitor enquiries and reservations. Recommend
suitable berths and prevent overlapping or incompatible bookings. 4.
Record arrival, berth assignment, movement between berths, departure,
and actual stay. Keep a movement history. 5. Schedule lift-outs,
pressure washing, hardstanding, winter storage, and contractor work
against yard slots and equipment capacity. 6. Open work orders with
labour, parts, estimates, approvals, progress entries, and sign-off. 7.
Record fuel and service transactions and produce customer invoices from
the services actually delivered. 8. Track mandatory documents and safety
inspections, escalating expired or missing items.

**Rules the application must enforce:** - A vessel must fit a berth on
length, beam, draft, and service compatibility, with configurable safety
margins. - A berth cannot be double-booked; the reservation must recheck
availability inside the commit transaction. - A vessel cannot be marked
departed while unresolved safety or account holds remain, unless an
authorised override with reason is recorded. - Yard bookings must
respect lift capacity, hardstanding capacity, and equipment
availability. - Issued invoices are immutable; corrections use
credit/reissue records. - Insurance and registration status must be
visible at the point of reservation and arrival.

**Key screens and outputs:** Harbour overview; berth plan; vessel
register; arrivals/departures board; reservation calendar; yard capacity
planner; work-order desk; customer account; invoice; safety and document
expiry report.

**Demonstration scenario:** A visiting catamaran requests a berth during
a busy weekend. The planner rejects two berths for insufficient width,
offers a suitable alternative, and reserves it. A later lift-out request
is blocked because the travel lift is already committed.

**Acceptance evidence:** Berth fit and overlap tests; reservation
race/stale-data tests; vessel movement lifecycle tests; yard capacity
tests; invoice correction tests; expiry alerts; restart persistence.
