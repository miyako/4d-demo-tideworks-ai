// TutorialService.4dm — 7-step interactive in-application guided walkthrough for Bluehaven Marina

Class constructor()

Function steps() : Collection
	return New collection(\
		New object(\
			"step"; 1; \
			"page"; 1; \
			"title"; "Step 1/7 — Harbour Overview & Live Marine Telemetry"; \
			"body"; "Inspect the 18-berth SVG Harbour Basin Plan, Open-Meteo Falmouth wind/swell telemetry, active vessel holds, and Bank Holiday arrivals. Click 'Run Demo Step' to refresh telemetry & highlight H-02."; \
			"actionCode"; "OVERVIEW_REFRESH"\
		); \
		New object(\
			"step"; 2; \
			"page"; 2; \
			"title"; "Step 2/7 — Catamaran Suitability & Width Rejections (Brief Scenario Part 1)"; \
			"body"; "Visiting catamaran SV Solent Whisper (13.8m LOA x 7.2m beam) requests May 28-31. Click 'Run Demo Step' to evaluate all berths: free berths A-04 (4.4m) & B-02 (4.8m) are rejected for width; H-02 (8.6m) is recommended."; \
			"actionCode"; "CATAMARAN_EVALUATE"\
		); \
		New object(\
			"step"; 3; \
			"page"; 2; \
			"title"; "Step 3/7 — Atomic Berth Reservation & Check-In"; \
			"body"; "Click 'Run Demo Step' to reserve Hammerhead H-02 inside ds.startTransaction() (rechecking overlap + optimistic versionStamp) and record SV Solent Whisper's arrival in VesselMovement."; \
			"actionCode"; "CATAMARAN_RESERVE"\
		); \
		New object(\
			"step"; 4; \
			"page"; 4; \
			"title"; "Step 4/7 — 35t Travel-Lift Conflict & Alternative Slot (Brief Scenario Part 2)"; \
			"body"; "Attempt a Saturday 2027-05-29 09:00 lift-out on LIFT-35T (capacity 1). Click 'Run Demo Step' to see the scheduler block 09:00 (already committed to SY Astral) and offer the open 14:00 slot."; \
			"actionCode"; "YARD_CONFLICT"\
		); \
		New object(\
			"step"; 5; \
			"page"; 4; \
			"title"; "Step 5/7 — Boatyard Work Order Sign-Off -> Billable Service Charge"; \
			"body"; "Select Work Order WO-2027-0001 (SY Astral Cutless Bearing & Prop Overhaul). Click 'Run Demo Step' to progress and sign off the job, atomically staging its billable charge."; \
			"actionCode"; "WORKORDER_SIGNOFF"\
		); \
		New object(\
			"step"; 6; \
			"page"; 2; \
			"title"; "Step 6/7 — Departure Hold Gate & Authorised Harbourmaster Override"; \
			"body"; "MY Kestrel at A-03 has an active LPG HarbourSafetyHold and Owner Account Hold. Click 'Run Demo Step' to verify un-overridden departure is blocked, then inspect the override workflow."; \
			"actionCode"; "DEPARTURE_HOLD_CHECK"\
		); \
		New object(\
			"step"; 7; \
			"page"; 5; \
			"title"; "Step 7/7 — Immutable Invoice Snapshot, Credit Note & Reissue"; \
			"body"; "Issued invoices cannot be edited or deleted. Click 'Run Demo Step' to inspect the Credited -> Credit Note (CRN-2027-0001) -> Replacement (INV-2027-0003) lineage and export a print-safe PDF."; \
			"actionCode"; "BILLING_LINEAGE"\
		)\
	)

Function getStep($stepNum : Integer) : Object
	var $all : Collection
	$all:=This.steps()
	var $idx : Integer
	$idx:=$stepNum
	If ($idx<1)
		$idx:=1
	End if 
	If ($idx>$all.length)
		$idx:=$all.length
	End if 
	return $all[$idx-1]
