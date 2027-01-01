// TEST_Reopen.4dm — Reopens the same .4DD in a fresh tool4d process to verify persistence & idempotent startup
var $outDir : 4D.Folder
$outDir:=Folder(fk database folder).folder("docs").folder("evidence")
$outDir.create()

// Run ensureSeeded() just like onStartup to verify it preserves existing data without duplicating or wiping
var $seedCheck : Object
$seedCheck:=cs.SeedService.new().ensureSeeded()

var $catRes : cs.ReservationEntity
$catRes:=ds.Reservation.query("resRef = :1"; "RES-2027-0001").first()
var $kestrelRes : cs.ReservationEntity
$kestrelRes:=ds.Reservation.query("resRef = :1"; "RES-2027-0004").first()
var $overrideMovs : Integer
$overrideMovs:=ds.VesselMovement.query("movementKind = :1"; "AuthorisedDepartureOverride").length
var $creditedCount : Integer
$creditedCount:=ds.Invoice.query("invStatus = :1"; "Credited").length
var $creditNotes : Integer
$creditNotes:=ds.Invoice.query("docType = :1"; "CreditNote").length

var $checks : Collection
$checks:=[\
  {\
    id: "PERSIST-01"; \
    name: "Startup seed guard leaves populated datafile untouched on reopen"; \
    passed: (Not(Bool($seedCheck.seeded)) & (ds.Berth.all().length=18))\
  }; \
  {\
    id: "PERSIST-02"; \
    name: "Catamaran H-02 reservation & arrival check-in survived database restart"; \
    passed: (($catRes#Null) & ($catRes.resStatus="Arrived") & ($catRes.berth.code="H-02"))\
  }; \
  {\
    id: "PERSIST-03"; \
    name: "MY Kestrel authorised departure override & audit movement survived restart"; \
    passed: (($kestrelRes#Null) & ($kestrelRes.resStatus="Departed") & ($overrideMovs>=1))\
  }; \
  {\
    id: "PERSIST-04"; \
    name: "Credited invoices and negative Credit Notes survived restart intact"; \
    passed: (($creditedCount>=2) & ($creditNotes>=2))\
  }\
]

var $passed : Integer
$passed:=$checks.query("passed = true").length

var $report : Object
$report:={\
  reopenedAt: Timestamp; \
  allPassed: ($passed=$checks.length); \
  totalChecks: $checks.length; \
  passedChecks: $passed; \
  countsAfterReopen: {\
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
  checks: $checks\
}

$outDir.file("persistence-results.json").setText(JSON Stringify($report; *))
QUIT 4D(0)
