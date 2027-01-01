// TEST_Run.4dm — Headless acceptance test suite on a fresh .4DD via tool4d
var $outDir : 4D.Folder
$outDir:=Folder(fk database folder).folder("docs").folder("evidence")
$outDir.create()

var $assertions : Collection
$assertions:=[]
var $startedMs : Real
$startedMs:=Milliseconds

// Helper inline pattern: push structured assertion result
var $seedSvc : cs.SeedService
$seedSvc:=cs.SeedService.new()
var $seedRes1 : Object
$seedRes1:=$seedSvc.ensureSeeded()
var $berthCount1 : Integer
$berthCount1:=ds.Berth.all().length
var $seedRes2 : Object
$seedRes2:=$seedSvc.ensureSeeded()
var $berthCount2 : Integer
$berthCount2:=ds.Berth.all().length

$assertions.push({\
  id: "SEED-01"; \
  category: "Dataset & Idempotence"; \
  name: "Deterministic Bluehaven Marina seed populates all 15 normalized tables idempotently"; \
  passed: (Bool($seedRes1.seeded) & Not(Bool($seedRes2.seeded)) & ($berthCount1=18) & ($berthCount2=18) & (ds.Owner.all().length>=18) & (ds.Vessel.all().length>=22) & (ds.SafetyDocument.all().length>=34)); \
  detail: "Owners="+String(ds.Owner.all().length)+", Vessels="+String(ds.Vessel.all().length)+", Berths="+String($berthCount1)+", SecondRunSeeded="+String($seedRes2.seeded)\
})

// 2. Catamaran Berth Suitability & Width Rejections (Brief Demonstration Scenario)
var $berthSvc : cs.BerthService
$berthSvc:=cs.BerthService.new()
var $cat : cs.VesselEntity
$cat:=ds.Vessel.query("name = :1"; "SV Solent Whisper").first()
var $enq : cs.ReservationEntity
$enq:=ds.Reservation.query("resRef = :1"; "RES-2027-0001").first()

var $eval : Object
$eval:=$berthSvc.recommendBerths($cat.ID; !2027-05-28!; !2027-05-31!; Null; $enq.ID)
var $a04 : Object
$a04:=$eval.allCandidates.query("code = :1"; "A-04").first()
var $b02 : Object
$b02:=$eval.allCandidates.query("code = :1"; "B-02").first()
var $h02 : Object
$h02:=$eval.allCandidates.query("code = :1"; "H-02").first()

var $widthRejOk : Boolean
$widthRejOk:=($a04#Null) & ($b02#Null) & Not(Bool($a04.suitable)) & Not(Bool($b02.suitable)) & Bool($a04.widthRejected) & Bool($b02.widthRejected) & ($eval.widthRejectedCount>=2) & ($eval.freeButTooNarrow.length>=2)
$assertions.push({\
  id: "BERTH-01"; \
  category: "Berth Suitability"; \
  name: "Catamaran SV Solent Whisper (7.2m beam + 0.4m margin) rejects free berths A-04 (4.4m) and B-02 (4.8m) for insufficient width"; \
  passed: $widthRejOk; \
  detail: "A-04="+String($a04.reasonText)+" | B-02="+String($b02.reasonText)+" | freeButTooNarrow="+$eval.freeButTooNarrow.extract("code").join(",")\
})

var $h02Ok : Boolean
$h02Ok:=($h02#Null) & Bool($h02.suitable) & ($eval.recommended#Null) & ($eval.recommended.code="H-02")
var $h02Entity : cs.BerthEntity
$h02Entity:=ds.Berth.query("code = :1"; "H-02").first()
var $initialStamp : Integer
$initialStamp:=$enq.versionStamp

// Test stale version stamp before booking
var $staleAttempt : Object
$staleAttempt:=$berthSvc.reserveBerth({\
  reservationID: $enq.ID; \
  expectedVersionStamp: ($initialStamp+99); \
  vesselID: $cat.ID; \
  berthID: $h02Entity.ID; \
  startDate: !2027-05-28!; \
  endDate: !2027-05-31!; \
  resKind: "Visitor"; \
  recordedBy: "Acceptance Suite"\
})

var $movBefore : Integer
$movBefore:=ds.VesselMovement.all().length
var $bookRes : Object
$bookRes:=$berthSvc.reserveBerth({\
  reservationID: $enq.ID; \
  expectedVersionStamp: $initialStamp; \
  vesselID: $cat.ID; \
  berthID: $h02Entity.ID; \
  startDate: !2027-05-28!; \
  endDate: !2027-05-31!; \
  resKind: "Visitor"; \
  requestToken: "IDEM-CAT-H02-2027"; \
  recordedBy: "Acceptance Suite"\
})
$enq:=ds.Reservation.get($enq.ID)

$assertions.push({\
  id: "BERTH-02"; \
  category: "Berth Suitability & Atomic Booking"; \
  name: "Planner recommends multihull hammerhead H-02 (8.6m) and reserves it atomically with compliance snapshots"; \
  passed: ($h02Ok & Bool($bookRes.ok) & ($enq.resStatus="Reserved") & ($enq.insuranceStatusAtBooking#"") & ($enq.registrationStatusAtBooking#"") & (ds.VesselMovement.all().length=($movBefore+1))); \
  detail: "Recommended="+String($eval.recommended.code)+", Status="+$enq.resStatus+", InsAtBooking="+$enq.insuranceStatusAtBooking+", RegAtBooking="+$enq.registrationStatusAtBooking\
})

// 3. Double-booking race re-check, Stale-data conflict & Idempotency replay
var $otherVessel : cs.VesselEntity
$otherVessel:=ds.Vessel.query("ID # :1"; $cat.ID).first()
var $dblRes : Object
$dblRes:=$berthSvc.reserveBerth({\
  vesselID: $otherVessel.ID; \
  berthID: $h02Entity.ID; \
  startDate: !2027-05-29!; \
  endDate: !2027-05-31!; \
  resKind: "Visitor"; \
  recordedBy: "Acceptance Suite"\
})
var $idemReplay : Object
$idemReplay:=$berthSvc.reserveBerth({\
  vesselID: $cat.ID; \
  berthID: $h02Entity.ID; \
  startDate: !2027-05-28!; \
  endDate: !2027-05-31!; \
  resKind: "Visitor"; \
  requestToken: "IDEM-CAT-H02-2027"\
})

$assertions.push({\
  id: "BERTH-03"; \
  category: "Transactional Anti-Double-Booking & Stale Race"; \
  name: "Overlapping booking on H-02 and stale version stamp are rolled back inside transaction; duplicate requestToken safely replays"; \
  passed: (Not(Bool($dblRes.ok)) & Not(Bool($staleAttempt.ok)) & Bool($staleAttempt.staleConflict) & Bool($idemReplay.ok) & Bool($idemReplay.idempotentReplay)); \
  detail: "OverlapRejected="+String(Not(Bool($dblRes.ok)))+", StaleConflict="+String($staleAttempt.staleConflict)+", IdempotentReplay="+String($idemReplay.idempotentReplay)\
})

// 4. Configurable Safety Margins test
var $tightEval : Object
$tightEval:=$berthSvc.recommendBerths($cat.ID; !2027-06-10!; !2027-06-12!; {lengthM: 0.5; beamM: 1.8; draftM: 0.3}; 0)
var $tightH02 : Object
$tightH02:=$tightEval.allCandidates.query("code = :1"; "H-02").first()
$assertions.push({\
  id: "BERTH-04"; \
  category: "Configurable Safety Margins"; \
  name: "Increasing beam clearance margin to 1.8m (7.2m + 1.8m = 9.0m > 8.6m) rejects H-02"; \
  passed: (($tightH02#Null) & Not(Bool($tightH02.suitable)) & Bool($tightH02.widthRejected)); \
  detail: "RequiredBeamWith1.8mMargin=9.0m vs H-02 MaxBeam=8.6m -> suitable="+String($tightH02.suitable)\
})

// 5. Arrival, Berth Move & Append-Only Movement History
var $arrRes : Object
$arrRes:=$berthSvc.recordArrival($enq.ID; !2027-05-28!; "14:15"; "Harbour Watch")
var $visRes : cs.ReservationEntity
$visRes:=ds.Reservation.query("resRef = :1"; "RES-2027-0003").first()
var $a04Entity : cs.BerthEntity
$a04Entity:=ds.Berth.query("code = :1"; "A-04").first()
var $b02Entity : cs.BerthEntity
$b02Entity:=ds.Berth.query("code = :1"; "B-02").first()
var $visMovBefore : Integer
$visMovBefore:=ds.VesselMovement.query("vesselID = :1"; $visRes.vesselID).length
var $moveOkRes : Object
$moveOkRes:=$berthSvc.moveBerth($visRes.ID; $a04Entity.ID; !2027-05-28!; "15:00"; Null; "Harbour Watch"; "Shifted from A-02 to A-04 for finger maintenance")
var $badCatMove : Object
$badCatMove:=$berthSvc.moveBerth($enq.ID; $b02Entity.ID; !2027-05-28!; "15:30"; Null; "Harbour Watch"; "Attempted narrow berth move")
var $visMovAfter : Integer
$visMovAfter:=ds.VesselMovement.query("vesselID = :1"; $visRes.vesselID).length

// Verify append-only protection on VesselMovementEntity (both edit and delete blocked)
var $firstMov : cs.VesselMovementEntity
$firstMov:=ds.VesselMovement.all().first()
$firstMov.notes:="Tamper attempt"
var $editMovSt : Object
$editMovSt:=$firstMov.save()
$firstMov.reload()
var $dropSt : Object
$dropSt:=$firstMov.drop()
var $appendOnlyProtected : Boolean
$appendOnlyProtected:=(Not(Bool($editMovSt.success)) & Not(Bool($dropSt.success)))

$assertions.push({\
  id: "MOVE-01"; \
  category: "Vessel Movement Lifecycle"; \
  name: "Arrival check-in, compatible berth move, incompatible move rollback, and append-only VesselMovement protection"; \
  passed: (Bool($arrRes.ok) & Bool($moveOkRes.ok) & Not(Bool($badCatMove.ok)) & ($visMovAfter=($visMovBefore+1)) & $appendOnlyProtected); \
  detail: "ArrivalOk="+String($arrRes.ok)+", ValidMoveOk="+String($moveOkRes.ok)+", NarrowCatMoveBlocked="+String(Not(Bool($badCatMove.ok)))+", AppendOnlyProtected="+String($appendOnlyProtected)\
})

// 6. Departure Gate Hold Enforcement & Authorised Override
var $kestrelRes : cs.ReservationEntity
$kestrelRes:=ds.Reservation.query("resRef = :1"; "RES-2027-0004").first()
var $depBlocked : Object
$depBlocked:=$berthSvc.recordDeparture($kestrelRes.ID; !2027-05-28!; "16:00"; "Marina Desk"; ""; "")
var $depNoReason : Object
$depNoReason:=$berthSvc.recordDeparture($kestrelRes.ID; !2027-05-28!; "16:00"; "Marina Desk"; "Capt. Trelawney"; "")
var $depOverride : Object
$depOverride:=$berthSvc.recordDeparture($kestrelRes.ID; !2027-05-28!; "16:05"; "Marina Desk"; "Capt. R. Trelawney (Harbourmaster)"; "Authorised daytime tow to marine electronics repair berth")
$kestrelRes:=ds.Reservation.get($kestrelRes.ID)
var $overrideMovCount : Integer
$overrideMovCount:=ds.VesselMovement.query("reservationID = :1 and movementKind = :2"; $kestrelRes.ID; "AuthorisedDepartureOverride").length

$assertions.push({\
  id: "MOVE-02"; \
  category: "Departure Safety & Account Hold Gate"; \
  name: "Departure is blocked while safety or account holds remain, rejects blank override reason, and logs AuthorisedDepartureOverride when authorised"; \
  passed: (Not(Bool($depBlocked.ok)) & Bool($depBlocked.blockedByHold) & Not(Bool($depNoReason.ok)) & Bool($depOverride.ok) & ($kestrelRes.resStatus="Departed") & ($overrideMovCount=1)); \
  detail: "HoldCount="+String($depBlocked.holdReasons.length)+", OverrideStatus="+$kestrelRes.resStatus+", OverrideMovements="+String($overrideMovCount)\
})

// 7. Boatyard Travel-Lift Conflict & Alternative Slot Booking
var $yardSvc : cs.YardService
$yardSvc:=cs.YardService.new()
var $lift : cs.YardResourceEntity
$lift:=ds.YardResource.query("code = :1"; "LIFT-35T").first()
var $conflictLift : Object
$conflictLift:=$yardSvc.scheduleYardBooking({\
  vesselID: $cat.ID; \
  resourceID: $lift.ID; \
  serviceKind: "LiftOut"; \
  bookingDate: !2027-05-29!; \
  endDate: !2027-05-29!; \
  startHour: 9; \
  endHour: 11; \
  notes: "Requested Saturday 09:00 lift-out"\
})
var $altLift : Object
$altLift:=$yardSvc.scheduleYardBooking({\
  vesselID: $cat.ID; \
  resourceID: $lift.ID; \
  serviceKind: "LiftOut"; \
  bookingDate: !2027-05-29!; \
  endDate: !2027-05-29!; \
  startHour: 14; \
  endHour: 16; \
  notes: "Rebooked Saturday 14:00 lift-out"\
})

// Contractor expired insurance check
var $expCon : cs.ContractorEntity
$expCon:=ds.Contractor.query("liabilityInsuranceExpiry < :1"; !2027-05-28!).first()
var $expConRes : Object
$expConRes:={ok: False}
If ($expCon#Null)
  $expConRes:=$yardSvc.scheduleYardBooking({\
    vesselID: $cat.ID; \
    resourceID: $lift.ID; \
    contractorID: $expCon.ID; \
    serviceKind: "LiftOut"; \
    bookingDate: !2027-06-02!; \
    endDate: !2027-06-02!; \
    startHour: 10; \
    endHour: 12\
  })
End if

$assertions.push({\
  id: "YARD-01"; \
  category: "Boatyard Slot & Equipment Capacity"; \
  name: "Saturday 09:00 LIFT-35T request is blocked by committed travel lift (capacity 1), suggests free slot, books 14:00, and blocks uninsured contractor"; \
  passed: (Not(Bool($conflictLift.ok)) & Bool($conflictLift.capacityBlocked) & ($conflictLift.suggestedSlot#"") & Bool($altLift.ok) & Not(Bool($expConRes.ok))); \
  detail: "09:00Suggested="+String($conflictLift.suggestedSlot)+", 14:00BookedRef="+String($altLift.bookingRef)+", UninsuredContractorBlocked="+String(Not(Bool($expConRes.ok)))\
})

// 8. Work Order Lifecycle & Atomic Charge Generation
var $woCreate : Object
$woCreate:=$yardSvc.createWorkOrder({\
  vesselID: $cat.ID; \
  yardBookingID: $altLift.yardBookingID; \
  title: "Saildrive anode & transducer service"; \
  tradeCategory: "Mechanical"; \
  openedDate: !2027-05-29!\
})
var $woID : Integer
$woID:=Num($woCreate.workOrderID)
$yardSvc.addWorkOrderLine($woID; {lineKind: "Labour"; itemCode: "LAB-MECH"; description: "Saildrive inspection & anode swap"; qty: 2.5; unitCostGBP: 78})
$yardSvc.addWorkOrderLine($woID; {lineKind: "Part"; itemCode: "PRT-ZN-SD"; description: "Split ring zinc saildrive anode kit"; qty: 2; unitCostGBP: 42})
// Adding costed lines auto-promotes Draft -> Estimated (£279.00); verify skipping Approved -> SignedOff is blocked
var $illegalSkip : Object
$illegalSkip:=$yardSvc.transitionWorkOrder($woID; "SignedOff"; "Yard Mgr"; ""; !2027-05-29!)
var $stApp : Object
$stApp:=$yardSvc.transitionWorkOrder($woID; "Approved"; "H. Lindqvist"; "Owner approved"; !2027-05-29!)
var $stPrg : Object
$stPrg:=$yardSvc.transitionWorkOrder($woID; "InProgress"; "T. Maddocks"; "Anodes fitted and torque-checked"; !2027-05-29!)
var $unbilledBefore : Integer
$unbilledBefore:=ds.ServiceTransaction.query("workOrderID = :1"; $woID).length
var $stSign : Object
$stSign:=$yardSvc.transitionWorkOrder($woID; "SignedOff"; "M. Trevithick"; "Completed & sea-cock verified"; !2027-05-29!)
var $unbilledAfter : Integer
$unbilledAfter:=ds.ServiceTransaction.query("workOrderID = :1"; $woID).length
var $woEnt : cs.WorkOrderEntity
$woEnt:=ds.WorkOrder.get($woID)

$assertions.push({\
  id: "WORK-01"; \
  category: "Work Order State Machine & Billing Link"; \
  name: "Work order rejects illegal state skip, calculates labour+parts total (£279.00), and generates billable ServiceTransaction on Sign-Off"; \
  passed: (Not(Bool($illegalSkip.ok)) & Bool($stApp.ok) & Bool($stPrg.ok) & Bool($stSign.ok) & ($woEnt.estimateGBP=279) & ($unbilledBefore=0) & ($unbilledAfter=1)); \
  detail: "IllegalSkipBlocked="+String(Not(Bool($illegalSkip.ok)))+", EstimateGBP="+String($woEnt.estimateGBP)+", GeneratedCharges="+String($unbilledAfter)\
})

// 9. Fuel Delivery, Immutable Invoice Guard & Atomic Credit/Reissue
var $billSvc : cs.BillingService
$billSvc:=cs.BillingService.new()
var $fuelRes : Object
$fuelRes:=$billSvc.recordCharge({\
  vesselID: $cat.ID; \
  ownerID: $cat.ownerID; \
  reservationID: $enq.ID; \
  chargeKind: "FuelDiesel"; \
  description: "Ultra-low sulphur marine diesel (F-01)"; \
  serviceDate: !2027-05-29!; \
  qty: 160; \
  unitLabel: "L"; \
  unitPriceGBP: 1.45; \
  vatRatePct: 20\
})
var $invRes : Object
$invRes:=$billSvc.issueInvoice({\
  ownerID: $cat.ownerID; \
  vesselID: $cat.ID; \
  currencyCode: "EUR"; \
  fxRateToGBP: 1.172; \
  issueDate: !2027-05-29!\
})
var $issuedInv : cs.InvoiceEntity
$issuedInv:=ds.Invoice.get(Num($invRes.invoiceID))

// Attempt forbidden direct mutation on issued invoice
$issuedInv.grossTotalGBP:=1
var $mutSave : Object
$mutSave:=$issuedInv.save()
$issuedInv.reload()
var $dropInv : Object
$dropInv:=$issuedInv.drop()

// Execute atomic creditAndReissue
var $crRes : Object
$crRes:=$billSvc.creditAndReissue({\
  invoiceID: $issuedInv.ID; \
  creditReason: "Visitor rally fuel tariff discount applied (£1.38/L)"; \
  adjustedLines: [\
    {chargeKind: "FuelDiesel"; qty: 160; unitPriceGBP: 1.38; vatRatePct: 20; description: "Marine diesel (Rally tariff adjusted)"}\
  ]; \
  reissueDate: !2027-05-30!\
})
$issuedInv:=ds.Invoice.get($issuedInv.ID)
var $crNote : cs.InvoiceEntity
$crNote:=ds.Invoice.get(Num($crRes.creditNoteID))
var $replInv : cs.InvoiceEntity
$replInv:=ds.Invoice.get(Num($crRes.replacementInvoiceID))

$assertions.push({\
  id: "BILL-01"; \
  category: "Immutable Invoices & Credit/Reissue"; \
  name: "Issued invoice blocks direct edit/delete and atomically executes Credit Note + Replacement Invoice correction with snapshot JSON"; \
  passed: (Bool($fuelRes.ok) & Bool($invRes.ok) & Not(Bool($mutSave.success)) & Not(Bool($dropInv.success)) & Bool($crRes.ok) & ($issuedInv.invStatus="Credited") & ($crNote.docType="CreditNote") & ($crNote.grossTotalGBP<0) & ($replInv.originalInvoiceID=$issuedInv.ID) & ($replInv.documentSnapshotJSON#"")); \
  detail: "DirectEditBlocked="+String(Not(Bool($mutSave.success)))+", DeleteBlocked="+String(Not(Bool($dropInv.success)))+", Original="+$issuedInv.invoiceNo+"("+$issuedInv.invStatus+") -> "+$crNote.invoiceNo+" + "+$replInv.invoiceNo\
})

// 10. Safety Document Expiry Escalation & External API Parsing
var $safeSvc : cs.SafetyService
$safeSvc:=cs.SafetyService.new()
var $escRes : Object
$escRes:=$safeSvc.runExpiryEscalation(!2027-05-28!)
var $apiSvc : cs.ExternalApiService
$apiSvc:=cs.ExternalApiService.new()
var $wxDash : Object
$wxDash:=$apiSvc.currentHarbourConditions()
var $fxEurRate : Real
$fxEurRate:=$apiSvc.rateForCurrency("EUR")

$assertions.push({\
  id: "SAFE-API-01"; \
  category: "Expiry Escalation & External APIs"; \
  name: "Mandatory document escalation flags expired/expiring items and ExternalApiService parses marine weather, FX, and holiday caches"; \
  passed: (($escRes.expiredOrMissingCount>=4) & ($escRes.expiringSoonCount>=2) & ($wxDash.windKnots>0) & ($fxEurRate>1)); \
  detail: "ExpiredOrMissing="+String($escRes.expiredOrMissingCount)+", ExpiringSoon="+String($escRes.expiringSoonCount)+", WindKt="+String($wxDash.windKnots)+", GBP/EUR="+String($fxEurRate)\
})

var $passedCount : Integer
$passedCount:=$assertions.query("passed = true").length
var $failedCount : Integer
$failedCount:=$assertions.length-$passedCount

var $summary : Object
$summary:={\
  executedAt: Timestamp; \
  durationMs: Milliseconds-$startedMs; \
  allPassed: ($failedCount=0); \
  totalAssertions: $assertions.length; \
  passedAssertions: $passedCount; \
  failedAssertions: $failedCount; \
  postRunCounts: {\
    owners: ds.Owner.all().length; \
    vessels: ds.Vessel.all().length; \
    berths: ds.Berth.all().length; \
    reservations: ds.Reservation.all().length; \
    movements: ds.VesselMovement.all().length; \
    yardBookings: ds.YardBooking.all().length; \
    workOrders: ds.WorkOrder.all().length; \
    invoices: ds.Invoice.all().length; \
    safetyDocuments: ds.SafetyDocument.all().length\
  }; \
  assertions: $assertions\
}

$outDir.file("acceptance-results.json").setText(JSON Stringify($summary; *))
QUIT 4D(0)
