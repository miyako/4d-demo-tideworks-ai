// ShellController.4dm — Presentation & interaction controller for the 7-page TideWorks native workbench

Class constructor()

Function dropInit($values : Collection; $index : Integer) : Object
	var $cur : Text
	$cur:=""
	If (($index>=0) && ($index<$values.length))
		$cur:=String($values[$index])
	End if 
	return New object("values"; $values; "index"; $index; "currentValue"; $cur)

Function dropSelected($dd : Object) : Text
	If (($dd=Null) || ($dd.values=Null))
		return ""
	End if 
	var $idx : Integer
	$idx:=Int(Num($dd.index))
	If (($idx>=0) && ($idx<$dd.values.length))
		return String($dd.values[$idx])
	End if 
	return ""

Function initForm()
	var $prefsSvc : cs.PreferencesService
	$prefsSvc:=cs.PreferencesService.new()
	var $prefs : Object
	$prefs:=$prefsSvc.load()
	var $fmt : cs.FormatUtil
	$fmt:=cs.FormatUtil.new()

	Form.prefs:=$prefs
	Form.refDate:=cs.SafetyService.new().defaultRefDate()
	Form.selectedBerthCode:="H-02"
	Form.tutorialVisible:=Bool($prefs.tutorialOpen)
	Form.tutorialStep:=Int(Num($prefs.tutorialStep))
	If (Form.tutorialStep<1)
		Form.tutorialStep:=1
	End if 

	Form.quickSearchText:=""
	Form.lastActionBanner:="Ready — Bluehaven Marina operational workbench loaded (18 berths, 22 vessels, 6 yard resources)."

	// Populate dropdown value collections from persisted records
	var $vesselItems : Collection
	$vesselItems:=New collection
	var $v : cs.VesselEntity
	For each ($v; ds.Vessel.all().orderBy("ID asc"))
		$vesselItems.push($v.registrationNo+" | "+$v.name)
	End for each 

	var $berthCodes : Collection
	$berthCodes:=ds.Berth.all().orderBy("sortOrder asc").extract("code")

	var $resCodes : Collection
	$resCodes:=ds.YardResource.all().orderBy("ID asc").extract("code")

	var $ownerItems : Collection
	$ownerItems:=New collection
	var $o : cs.OwnerEntity
	For each ($o; ds.Owner.all().orderBy("accountCode asc"))
		$ownerItems.push($o.accountCode+" | "+$o.fullName)
	End for each 

	// Page 2 Planner defaults (SV Solent Whisper Bank Holiday weekend)
	Form.ddPlanVessel:=This.dropInit($vesselItems; 0)
	Form.planStartText:="2027-05-28"
	Form.planEndText:="2027-05-31"
	Form.ddMoveBerth:=This.dropInit($berthCodes; 15)
	Form.overrideByInput:="Capt. R. Trelawney (Harbourmaster)"
	Form.overrideReasonInput:="Interim written P&I undertaking & director payment guarantee lodged."

	// Page 3 Vessel Register & Safety defaults
	Form.vesselFilterText:=""
	Form.ddDocType:=This.dropInit(New collection("HullInsurance"; "SSRRegistration"; "GasSafetyBSS"; "ShorePowerTest"; "HotWorkPermit"; "HarbourSafetyHold"); 0)
	Form.newDocRef:="CERT-2027-9901"
	Form.newDocExpiry:="2028-05-28"

	// Page 4 Boatyard & Work Orders defaults (Saturday 09:00 LIFT-35T demo ready)
	Form.ddYardVessel:=This.dropInit($vesselItems; 0)
	Form.ddYardResource:=This.dropInit($resCodes; 0)
	Form.ddYardService:=This.dropInit(New collection("LiftOut"; "PressureWash"; "Hardstanding"; "WinterStorage"; "Relaunch"); 0)
	Form.yardDateText:="2027-05-29"
	Form.yardStartHourText:="9"
	Form.yardDurationText:="2"
	Form.yardSlotFeedback:="Select vessel, equipment & time slot to check 35t Travel Lift & apron capacity."
	Form.ddWoLineKind:=This.dropInit(New collection("Labour"; "Part"); 0)
	Form.newWoDesc:="Marine engineer inspection (1 hr)"
	Form.newWoQty:="1"
	Form.newWoUnitCost:="78"

	// Page 5 Fuel & Billing defaults
	Form.ddBillVessel:=This.dropInit($vesselItems; 0)
	Form.ddBillOwner:=This.dropInit($ownerItems; 14)
	Form.ddBillCurrency:=This.dropInit(New collection("GBP"; "EUR"; "USD"; "NOK"; "CHF"); 0)
	Form.ddChargeKind:=This.dropInit(New collection("FuelDiesel"; "FuelPetrol"; "ShorePower"; "Berthage"; "YardService"; "WinterStorage"); 0)
	Form.billQtyText:="120"
	Form.billUnitPriceText:="1.48"
	Form.billDescText:="Marine ULSD Propulsion Diesel bunker"
	Form.creditReasonInput:="Tariff rate correction verified against harbour metering log"
	Form.adjustedUnitPriceInput:="1.40"

	// Page 6 Search & Analytics defaults
	Form.searchKeyword:=""
	Form.ddSearchEntity:=This.dropInit(New collection("All"; "Vessel"; "Reservation"; "WorkOrder"; "YardBooking"; "Invoice"; "SafetyDocument"); 0)
	Form.ddSearchHull:=This.dropInit(New collection("All"; "Monohull"; "Catamaran"; "Trimaran"; "Motor"); 0)
	Form.searchStatusText:="All"
	Form.searchMinText:=""
	Form.searchMaxText:=""
	Form.ddSearchSort:=This.dropInit(New collection("Reference"; "Metric Desc"; "Status"; "Party"); 0)
	var $presetNames : Collection
	$presetNames:=New collection("Select Saved Preset...")
	var $sp : Object
	For each ($sp; $prefs.savedSearches)
		$presetNames.push(String($sp.name))
	End for each 
	Form.ddSavedPresets:=This.dropInit($presetNames; 0)

	// Page 7 Preferences inputs
	Form.prefMarginLen:=$fmt.numText(Num($prefs.marginLengthM); 2)
	Form.prefMarginBeam:=$fmt.numText(Num($prefs.marginBeamM); 2)
	Form.prefMarginDraft:=$fmt.numText(Num($prefs.marginDraftM); 2)
	Form.ddDefaultPage:=This.dropInit(New collection("1 - Harbour Overview"; "2 - Berth Planner"; "3 - Vessel Register"; "4 - Boatyard & Works"; "5 - Fuel & Billing"; "6 - Search & Analytics"); Int(Num($prefs.defaultPage))-1)
	Form.resetConfirmInput:=""

	// Evaluate initial Catamaran suitability and refresh all operational views
	This.evaluatePlannerSuitability()
	This.refreshAll()

	var $startPage : Integer
	$startPage:=Int(Num($prefs.defaultPage))
	If (($startPage<1) || ($startPage>7))
		$startPage:=1
	End if 
	This.gotoPage($startPage)
	GOTO OBJECT(*; "")

	// If launched by DEV_Capture for automated runtime evidence, arm timer
	If (Bool(Form.autoCaptureMode) || Bool(Form.darkCaptureOnly))
		Form.capturePhase:=Bool(Form.darkCaptureOnly) ? 100 : 0
		SET TIMER(40)
	End if 

Function hexToInt($hex : Text) : Integer
	var $s : Text
	$s:=Uppercase(Replace string($hex; "#"; ""))
	If (Length($s)#6)
		return 0x001E293B
	End if 
	var $digits : Text
	$digits:="0123456789ABCDEF"
	var $val; $i; $d : Integer
	$val:=0
	For ($i; 1; 6)
		$d:=Position(Substring($s; $i; 1); $digits)-1
		If ($d<0)
			$d:=0
		End if 
		$val:=($val*16)+$d
	End for 
	return $val

Function vesselFromDropdown($dd : Object) : cs.VesselEntity
	var $txt : Text
	$txt:=This.dropSelected($dd)
	var $pos : Integer
	$pos:=Position(" | "; $txt)
	If ($pos>1)
		var $reg : Text
		$reg:=Substring($txt; 1; ($pos-1))
		var $sel : 4D.EntitySelection
		$sel:=ds.Vessel.query("registrationNo = :1"; $reg)
		If ($sel.length>0)
			return $sel.first()
		End if 
	End if 
	return ds.Vessel.all().first()

Function ownerFromDropdown($dd : Object) : cs.OwnerEntity
	var $txt : Text
	$txt:=This.dropSelected($dd)
	var $pos : Integer
	$pos:=Position(" | "; $txt)
	If ($pos>1)
		var $code : Text
		$code:=Substring($txt; 1; ($pos-1))
		var $sel : 4D.EntitySelection
		$sel:=ds.Owner.query("accountCode = :1"; $code)
		If ($sel.length>0)
			return $sel.first()
		End if 
	End if 
	return ds.Owner.all().first()

Function gotoPage($pageNum : Integer)
	var $p : Integer
	$p:=$pageNum
	If ($p<1)
		$p:=1
	End if 
	If ($p>7)
		$p:=7
	End if 
	Form.currentPage:=$p
	FORM GOTO PAGE($p)

	var $titles : Collection
	$titles:=New collection(\
		"Harbour Overview & Pontoon Plan"; \
		"Berth Suitability Planner & Movements"; \
		"Vessel Register & Safety Compliance"; \
		"Boatyard Capacity & Work Orders"; \
		"Fuel Services, Accounts & Billing"; \
		"Intelligent Search & Analytics"; \
		"Preferences, Themes & API Cache"\
	)
	Form.pageHeading:=$titles[$p-1]
	Form.activePageLabel:="ACTIVE VIEW: PAGE "+String($p)+" OF 7"
	This.syncTutorialBar()
	This.applyVisualChrome()

Function syncTutorialBar()
	var $vis : Boolean
	$vis:=Bool(Form.tutorialVisible)
	OBJECT SET VISIBLE(*; "tut@"; $vis)
	OBJECT SET VISIBLE(*; "statusStrip@"; Not($vis))

	If ($vis)
		var $stepObj : Object
		$stepObj:=cs.TutorialService.new().getStep(Int(Num(Form.tutorialStep)))
		Form.tutStepTitle:=String($stepObj.title)
		Form.tutStepBody:=String($stepObj.body)
	End if 

Function applyVisualChrome()
	var $prefsSvc : cs.PreferencesService
	$prefsSvc:=cs.PreferencesService.new()
	var $isDark : Boolean
	$isDark:=(String(Form.prefs.colorScheme)="dark")
	var $pal : Object
	$pal:=$prefsSvc.themePalette(String(Form.prefs.themeName); $isDark)
	Form.palette:=$pal
	Form.railThemeLabel:="Theme: "+String(Form.prefs.themeName)+" ("+Uppercase(String(Form.prefs.colorScheme))+")"
	Form.railDbSummary:=String(ds.Vessel.all().length)+" Vessels | "+String(ds.Berth.all().length)+" Berths | "+String(ds.Invoice.all().length)+" Docs"

	// Apply active palette accent to left-rail theme indicator; styleSheets.css governs all light/dark surfaces & text
	var $accentHex : Integer
	$accentHex:=This.hexToInt(String($pal.accent))
	Try
		OBJECT SET RGB COLORS(*; "railTheme@"; $accentHex; Background color none)
	Catch
	End try

	// Apply row density across list boxes
	var $rh : Integer
	$rh:=(String(Form.prefs.rowDensity)="compact") ? 24 : 28
	var $lbs : Collection
	$lbs:=New collection("lbOverviewMovements"; "lbOverviewAlerts"; "lbSuitability"; "lbPlannerReservations"; "lbVessels"; "lbVesselSafetyDocs"; "lbVesselMovements"; "lbWorkOrders"; "lbWoLines"; "lbUnbilledCharges"; "lbInvoices"; "lbInvoiceLines"; "lbSearchResults"; "lbRecentHistory"; "lbApiCache")
	var $lbName : Text
	For each ($lbName; $lbs)
		Try
			LISTBOX SET ROWS HEIGHT(*; $lbName; $rh)
		Catch
		End try
	End for each 

Function refreshAll()
	This.refreshHeaderAndOverview()
	This.refreshPlannerLists()
	This.refreshVesselRegister()
	This.refreshBoatyard()
	This.refreshBilling()
	This.refreshSearchAndAnalytics()
	This.refreshPreferencesView()
	This.syncTutorialBar()

Function refreshHeaderAndOverview()
	var $fmt : cs.FormatUtil
	$fmt:=cs.FormatUtil.new()
	var $cond : Object
	$cond:=cs.ExternalApiService.new().currentHarbourConditions()
	var $an : Object
	$an:=cs.SearchAnalyticsService.new().computeAnalytics(Form.refDate)
	var $k : Object
	$k:=$an.kpis

	Form.weatherPill:=String($cond.headerBadge)
	Form.holdsPill:="Holds: "+String($k.vesselsWithHold)+" | Enquiries: "+String($k.enquiriesCount)+" | "+String($cond.fxSummary)
	Form.overviewWeatherBody:="Wind: "+$fmt.numText($cond.windKnots; 1)+" kt (Gusts "+$fmt.numText($cond.gustKnots; 1)+" kt)\nWaves: "+$fmt.numText($cond.waveHeightM; 2)+"m | Swell: "+$fmt.numText($cond.swellHeightM; 2)+"m\nTemp: "+$fmt.numText($cond.tempC; 1)+" C\n\n"+String($cond.liftAdvisory)+"\n\nFX: "+String($cond.fxSummary)+"\nCalendar: "+String($cond.holidaySummary)+"\nSource: "+String($cond.provenance)

	Form.kpiCard1:=String($k.arrivedCount)+" Arrived / "+String($k.reservedCount)+" Reserved"
	Form.kpiCard2:=String($k.enquiriesCount)+" Open ("+String($k.totalBerths)+" Berths)"
	Form.kpiCard3:=String($k.vesselsWithHold)+" Vessels Flagged"
	Form.kpiCard4:=String($k.openWorkOrders)+" Active Yard Jobs"
	Form.kpiCard5:=$fmt.gbp(Num($k.unbilledGBP))+" Unbilled"

	Form.harbourMapPicture:=cs.ChartService.new().renderHarbourBasinPlan(Form.refDate; String(Form.selectedBerthCode); Form.palette)

	// Overview reservations board
	var $ovRows : Collection
	$ovRows:=New collection
	var $r : cs.ReservationEntity
	For each ($r; ds.Reservation.query("resStatus in :1 and endDate >= :2"; New collection("Arrived"; "Reserved"; "Enquiry"); Form.refDate).orderBy("resStatus asc, startDate asc"))
		$ovRows.push(New object(\
			"ID"; $r.ID; \
			"berthCode"; $r.berthCode; \
			"vesselName"; $r.vesselName; \
			"hullType"; ($r.vessel#Null) ? $r.vessel.hullType : ""; \
			"stayWindow"; $fmt.isoDate($r.startDate)+" -> "+$fmt.isoDate($r.endDate); \
			"status"; $r.resStatus\
		))
	End for each 
	Form.overviewReservations:=$ovRows

	// Overview safety escalations
	var $alRows : Collection
	$alRows:=New collection
	var $sd : 4D.Entity
	For each ($sd; ds.SafetyDocument.query("docStatus # :1 or blocksDeparture = true"; "Valid").orderBy("blocksDeparture desc, expiresOn asc"))
		$alRows.push(New object(\
			"vesselName"; ($sd.vessel#Null) ? $sd.vessel.name : ""; \
			"docType"; $sd.docType; \
			"status"; $sd.docStatus; \
			"expiresText"; ($sd.expiresOn#!00-00-00!) ? $fmt.isoDate($sd.expiresOn) : "MISSING"\
		))
	End for each 
	Form.overviewAlerts:=$alRows

Function evaluatePlannerSuitability()
	var $fmt : cs.FormatUtil
	$fmt:=cs.FormatUtil.new()
	var $v : cs.VesselEntity
	$v:=This.vesselFromDropdown(Form.ddPlanVessel)
	If ($v=Null)
		return 
	End if 
	var $sDate; $eDate : Date
	$sDate:=$fmt.parseDate(Form.planStartText)
	$eDate:=$fmt.parseDate(Form.planEndText)
	var $margins : Object
	$margins:=New object(\
		"lengthM"; Num(Form.prefs.marginLengthM); \
		"beamM"; Num(Form.prefs.marginBeamM); \
		"draftM"; Num(Form.prefs.marginDraftM)\
	)
	Form.planMarginsLabel:="Vessel: "+$v.name+" ("+$v.hullType+" "+$v.dimensionsSummary+") | Safety Margins +"+$fmt.numText($margins.lengthM; 2)+"m L / +"+$fmt.numText($margins.beamM; 2)+"m B / +"+$fmt.numText($margins.draftM; 2)+"m D"

	var $enqSel : 4D.EntitySelection
	$enqSel:=ds.Reservation.query("vesselID = :1 and resStatus = :2"; $v.ID; "Enquiry")
	var $exclID : Integer
	$exclID:=($enqSel.length>0) ? $enqSel.first().ID : 0

	var $rec : Object
	$rec:=cs.BerthService.new().recommendBerths($v.ID; $sDate; $eDate; $margins; $exclID)
	// Surface suitable berths first (H-02), followed immediately by free-but-too-narrow rejections (A-04, B-02), then remaining berths
	var $orderedRows; $seenCodes : Collection
	$orderedRows:=New collection
	$seenCodes:=New collection
	var $cand : Object
	For each ($cand; $rec.suitable)
		$orderedRows.push($cand)
		$seenCodes.push(String($cand.code))
	End for each 
	For each ($cand; $rec.freeButTooNarrow)
		If ($seenCodes.indexOf(String($cand.code))<0)
			$orderedRows.push($cand)
			$seenCodes.push(String($cand.code))
		End if 
	End for each 
	For each ($cand; $rec.allCandidates)
		If ($seenCodes.indexOf(String($cand.code))<0)
			$orderedRows.push($cand)
			$seenCodes.push(String($cand.code))
		End if 
	End for each 
	Form.suitabilityRows:=$orderedRows
	var $topCode : Text
	$topCode:=($rec.recommended#Null) ? String($rec.recommended.code) : ""
	Form.suitabilitySummaryText:=String($rec.suitable.length)+" suitable"+(($topCode#"") ? (" (Best: "+$topCode+")") : "")+" | "+String($rec.freeButTooNarrow.length)+" free rejected for width ("+$rec.freeButTooNarrow.extract("code").join(", ")+")"

	If ($rec.recommended#Null)
		Form.selectedBerthCode:=$topCode
		Form.selectedSuitabilityItem:=$rec.recommended
	Else 
		If ($rec.allCandidates.length>0)
			Form.selectedSuitabilityItem:=$rec.allCandidates[0]
		End if 
	End if 
	Form.suitabilityDetailText:=(Form.selectedSuitabilityItem#Null) ? (String(Form.selectedSuitabilityItem.code)+" ("+String(Form.selectedSuitabilityItem.pontoon)+"): "+String(Form.selectedSuitabilityItem.primaryReason)) : ""
	Form.berthTimelinePicture:=cs.ChartService.new().renderBerthTimeline(Add to date(Form.refDate; 0; 0; -2); Form.suitabilityRows; Form.palette)

Function refreshPlannerLists()
	var $fmt : cs.FormatUtil
	$fmt:=cs.FormatUtil.new()
	var $rows : Collection
	$rows:=New collection
	var $r : cs.ReservationEntity
	For each ($r; ds.Reservation.all().orderBy("ID asc"))
		$rows.push(New object(\
			"ID"; $r.ID; \
			"resRef"; $r.resRef; \
			"berthCode"; $r.berthCode; \
			"vesselName"; $r.vesselName; \
			"hullType"; ($r.vessel#Null) ? $r.vessel.hullType : ""; \
			"stayText"; $fmt.isoDate($r.startDate)+".."+$fmt.isoDate($r.endDate); \
			"resStatus"; $r.resStatus; \
			"versionStamp"; $r.versionStamp; \
			"complianceText"; "Ins: "+$r.insuranceStatusAtBooking+" | Reg: "+$r.registrationStatusAtBooking\
		))
	End for each 
	Form.plannerReservations:=$rows
	If ((Form.selectedPlannerRes=Null) && ($rows.length>0))
		Form.selectedPlannerRes:=$rows[0]
	End if 
	This.updatePlannerSelectionInfo()

Function updatePlannerSelectionInfo()
	If (Form.selectedPlannerRes=Null)
		Form.selResSummaryText:="Select a reservation to record arrival, berth move, or harbour departure."
		return 
	End if 
	var $r : cs.ReservationEntity
	$r:=ds.Reservation.get(Num(Form.selectedPlannerRes.ID))
	If ($r=Null)
		return 
	End if 
	var $holdTxt : Text
	$holdTxt:="Clear for departure"
	If ($r.vessel#Null)
		var $hc : Object
		$hc:=$r.vessel.departureHoldCheck(Form.refDate)
		If (Bool($hc.blocked))
			$holdTxt:="HOLD ACTIVE: "+$hc.reasons.join(" | ")
		End if 
	End if 
	Form.selResSummaryText:=$r.resRef+" — "+$r.vesselName+" @ "+$r.berthCode+" ["+$r.resStatus+"]\nBooking Check: Ins "+$r.insuranceStatusAtBooking+", Reg "+$r.registrationStatusAtBooking+"\nDeparture Gate: "+$holdTxt

Function refreshVesselRegister()
	var $fmt : cs.FormatUtil
	$fmt:=cs.FormatUtil.new()
	var $vSel : 4D.EntitySelection
	$vSel:=ds.Vessel.all()
	If (String(Form.vesselFilterText)#"")
		var $pat : Text
		$pat:="@"+String(Form.vesselFilterText)+"@"
		$vSel:=$vSel.query("name = :1 or registrationNo = :1 or hullType = :1 or owner.fullName = :1"; $pat)
	End if 
	var $vRows : Collection
	$vRows:=New collection
	var $v : cs.VesselEntity
	For each ($v; $vSel.orderBy("ID asc"))
		var $blocked : Boolean
		$blocked:=Bool($v.departureHoldCheck(Form.refDate).blocked)
		$vRows.push(New object(\
			"ID"; $v.ID; \
			"name"; $v.name; \
			"registrationNo"; $v.registrationNo; \
			"hullType"; $v.hullType; \
			"dimShort"; $fmt.numText($v.lengthM; 1)+"x"+$fmt.numText($v.beamM; 1)+"m"; \
			"gateText"; $blocked ? "HOLD" : "OK"\
		))
	End for each 
	Form.vesselRows:=$vRows
	If ((Form.selectedVesselRow=Null) && ($vRows.length>0))
		Form.selectedVesselRow:=$vRows[0]
	End if 
	This.loadSelectedVesselDetail()

Function loadSelectedVesselDetail()
	var $fmt : cs.FormatUtil
	$fmt:=cs.FormatUtil.new()
	If (Form.selectedVesselRow=Null)
		return 
	End if 
	var $v : cs.VesselEntity
	$v:=ds.Vessel.get(Num(Form.selectedVesselRow.ID))
	If ($v=Null)
		return 
	End if 
	Form.selVesselID:=$v.ID
	Form.selVesselHeader:=$v.name+" ("+$v.registrationNo+" • "+$v.flagState+" • "+$v.hullType+")"
	Form.selVesselSpecs:="Specs: "+$v.dimensionsSummary+" | Air Draft "+$fmt.numText($v.airDraftM; 1)+"m | "+$fmt.numText($v.displacementTonnes; 1)+"t | Shore Power "+String($v.shorePowerReqAmps)+"A\nOwner: "+$v.ownerName+(($v.owner#Null && Bool($v.owner.accountHold)) ? (" [ACCOUNT HOLD: "+$v.owner.accountHoldReason+"]") : " [Account Clear]")+"\nInsurance: "+$v.insuranceProvider+" ("+$v.insurancePolicyNo+", exp "+$fmt.isoDate($v.insuranceExpiry)+")"
	Form.selVesselHandling:=$v.handlingNotes

	var $dRows : Collection
	$dRows:=New collection
	var $sd : 4D.Entity
	For each ($sd; $v.safetyDocuments.orderBy("expiresOn asc"))
		$dRows.push(New object(\
			"ID"; $sd.ID; \
			"docType"; $sd.docType; \
			"referenceNo"; $sd.referenceNo; \
			"expiresText"; ($sd.expiresOn#!00-00-00!) ? $fmt.isoDate($sd.expiresOn) : "MISSING"; \
			"docStatus"; $sd.docStatus; \
			"gateText"; Bool($sd.blocksDeparture) ? "BLOCKS DEPART" : "Advisory"\
		))
	End for each 
	Form.selVesselDocs:=$dRows

	var $mRows : Collection
	$mRows:=New collection
	var $mv : 4D.Entity
	For each ($mv; $v.movements.orderBy("occurredDate desc, ID desc"))
		var $route : Text
		$route:=(($mv.fromBerth#Null) ? $mv.fromBerth.code : "Sea/Yard")+" -> "+(($mv.toBerth#Null) ? $mv.toBerth.code : "Sea/Yard")
		$mRows.push(New object(\
			"dateText"; $fmt.isoDate($mv.occurredDate); \
			"timeText"; $mv.occurredTime; \
			"movementKind"; $mv.movementKind; \
			"routeText"; $route; \
			"notes"; $mv.notes\
		))
	End for each 
	Form.selVesselMovements:=$mRows

Function refreshBoatyard()
	var $fmt : cs.FormatUtil
	$fmt:=cs.FormatUtil.new()
	var $yDate : Date
	$yDate:=$fmt.parseDate(Form.yardDateText)
	Form.yardBoardPicture:=cs.ChartService.new().renderYardCapacityBoard($yDate; Form.palette)

	var $woRows : Collection
	$woRows:=New collection
	var $wo : cs.WorkOrderEntity
	For each ($wo; ds.WorkOrder.all().orderBy("ID asc"))
		$woRows.push(New object(\
			"ID"; $wo.ID; \
			"woRef"; $wo.woRef; \
			"vesselName"; $wo.vesselName; \
			"tradeCategory"; $wo.tradeCategory; \
			"woStatus"; $wo.woStatus; \
			"estimateText"; $fmt.gbp($wo.estimateGBP)\
		))
	End for each 
	Form.workOrderRows:=$woRows
	If ((Form.selectedWoRow=Null) && ($woRows.length>0))
		Form.selectedWoRow:=$woRows[0]
	End if 
	This.loadSelectedWorkOrder()

Function loadSelectedWorkOrder()
	var $fmt : cs.FormatUtil
	$fmt:=cs.FormatUtil.new()
	If (Form.selectedWoRow=Null)
		return 
	End if 
	var $wo : cs.WorkOrderEntity
	$wo:=ds.WorkOrder.get(Num(Form.selectedWoRow.ID))
	If ($wo=Null)
		return 
	End if 
	Form.selWoID:=$wo.ID
	var $shortWoTitle : Text
	$shortWoTitle:=(Length($wo.title)>34) ? (Substring($wo.title; 1; 32)+"..") : $wo.title
	Form.selWoHeader:=$wo.woRef+" — "+$shortWoTitle+" ["+$wo.woStatus+"]"
	Form.selWoMeta:="Vessel: "+$wo.vesselName+" | Contractor: "+$wo.contractorName+" | Estimate: "+$fmt.gbp($wo.estimateGBP)
	Form.selWoProgress:=$wo.progressNotes

	var $lRows : Collection
	$lRows:=New collection
	var $ln : 4D.Entity
	For each ($ln; $wo.lines.orderBy("ID asc"))
		$lRows.push(New object(\
			"lineKind"; $ln.lineKind; \
			"itemCode"; $ln.itemCode; \
			"description"; $ln.description; \
			"qtyText"; $fmt.numText($ln.qty; 1); \
			"totalText"; $fmt.gbp($ln.lineTotalGBP)\
		))
	End for each 
	Form.selWoLines:=$lRows

Function refreshBilling()
	var $fmt : cs.FormatUtil
	$fmt:=cs.FormatUtil.new()
	var $owner : cs.OwnerEntity
	$owner:=This.ownerFromDropdown(Form.ddBillOwner)
	var $ccy : Text
	$ccy:=This.dropSelected(Form.ddBillCurrency)
	If ($ccy="")
		$ccy:="GBP"
	End if 
	var $fx : Real
	$fx:=cs.ExternalApiService.new().rateForCurrency($ccy)

	If ($owner#Null)
		var $unb : Real
		$unb:=$owner.unbilledTotalGBP
		Form.billAccountSummary:=$owner.accountCode+" — "+$owner.fullName+(Bool($owner.accountHold) ? " [HOLD ACTIVE]" : " [Account Clear]")+"\nUnbilled Delivered Charges: "+$fmt.gbp($unb)+" | Outstanding Issued: "+$fmt.gbp($owner.outstandingBalanceGBP)+"\nFX Preview ("+$ccy+" @ "+$fmt.numText($fx; 3)+"): "+$fmt.money(Round(($unb*$fx); 2); $ccy)
	End if 

	var $uRows : Collection
	$uRows:=New collection
	var $st : 4D.Entity
	For each ($st; ds.ServiceTransaction.query("invoiceID = null").orderBy("ID desc"))
		$uRows.push(New object(\
			"ID"; $st.ID; \
			"chargeRef"; $st.txRef; \
			"vesselName"; ($st.vessel#Null) ? $st.vessel.name : ""; \
			"ownerID"; $st.ownerID; \
			"chargeKind"; $st.chargeKind; \
			"qtyText"; $fmt.numText($st.qty; 1)+" "+$st.unitLabel; \
			"netText"; $fmt.gbp($st.netAmountGBP)\
		))
	End for each 
	Form.unbilledRows:=$uRows

	var $iRows : Collection
	$iRows:=New collection
	var $inv : cs.InvoiceEntity
	For each ($inv; ds.Invoice.all().orderBy("ID desc"))
		$iRows.push(New object(\
			"ID"; $inv.ID; \
			"invoiceNo"; $inv.invoiceNo; \
			"docType"; $inv.docType; \
			"ownerName"; ($inv.owner#Null) ? $inv.owner.fullName : ""; \
			"invStatus"; $inv.invStatus; \
			"grossText"; $fmt.gbp($inv.grossTotalGBP)\
		))
	End for each 
	Form.invoiceRows:=$iRows
	If ((Form.selectedInvoiceRow=Null) && ($iRows.length>0))
		Form.selectedInvoiceRow:=$iRows[0]
	End if 
	This.loadSelectedInvoice()

Function loadSelectedInvoice()
	var $fmt : cs.FormatUtil
	$fmt:=cs.FormatUtil.new()
	If (Form.selectedInvoiceRow=Null)
		return 
	End if 
	var $inv : cs.InvoiceEntity
	$inv:=ds.Invoice.get(Num(Form.selectedInvoiceRow.ID))
	If ($inv=Null)
		return 
	End if 
	Form.selInvoiceID:=$inv.ID
	var $lineage : Text
	$lineage:="Issued: "+$fmt.isoDate($inv.issueDate)+" | Status: "+$inv.invStatus+" (Immutable Snapshot Locked)"
	If ($inv.originalInvoice#Null)
		$lineage:=$lineage+" | Origin: "+$inv.originalInvoice.invoiceNo
	End if 
	If ($inv.replacementInvoice#Null)
		$lineage:=$lineage+" | Replaced By: "+$inv.replacementInvoice.invoiceNo
	End if 
	If ($inv.creditReason#"")
		$lineage:=$lineage+"\nReason: "+$inv.creditReason
	End if 
	Form.selInvoiceMeta:=$inv.invoiceNo+" ("+$inv.docType+") — Net "+$fmt.gbp($inv.netTotalGBP)+" + VAT "+$fmt.gbp($inv.vatTotalGBP)+" = "+$fmt.gbp($inv.grossTotalGBP)+"\n"+$lineage

	var $ilRows : Collection
	$ilRows:=New collection
	var $il : cs.InvoiceLineEntity
	For each ($il; $inv.lines.orderBy("ID asc"))
		$ilRows.push(New object(\
			"chargeKind"; $il.chargeKind; \
			"description"; $il.description; \
			"qtyText"; $fmt.numText($il.qty; 1); \
			"vatText"; $fmt.numText($il.vatRatePct; 0)+"%"; \
			"grossText"; $fmt.gbp($il.grossGBP)\
		))
	End for each 
	Form.selInvoiceLines:=$ilRows

Function refreshSearchAndAnalytics()
	var $anSvc : cs.SearchAnalyticsService
	$anSvc:=cs.SearchAnalyticsService.new()
	var $an : Object
	$an:=$anSvc.computeAnalytics(Form.refDate)
	Form.analyticsPicture:=cs.ChartService.new().renderAnalyticsChart($an; Form.palette)
	This.executeSearchFromControls(New object)
	This.refreshHistoryList()

Function executeSearchFromControls($extra : Object)
	var $crit : Object
	$crit:=New object(\
		"keyword"; String(Form.searchKeyword); \
		"entity"; This.dropSelected(Form.ddSearchEntity); \
		"hullType"; This.dropSelected(Form.ddSearchHull); \
		"status"; String(Form.searchStatusText); \
		"minVal"; Num(Form.searchMinText); \
		"maxVal"; Num(Form.searchMaxText); \
		"sortBy"; This.dropSelected(Form.ddSearchSort)\
	)
	If ($extra#Null)
		var $k : Text
		For each ($k; $extra)
			$crit[$k]:=$extra[$k]
		End for each 
	End if 
	Form.searchResults:=cs.SearchAnalyticsService.new().searchRecords($crit)
	Form.searchCountLabel:=String(Form.searchResults.length)+" matching persisted records"

Function refreshHistoryList()
	var $hRows : Collection
	$hRows:=New collection
	var $prefs : Object
	$prefs:=cs.PreferencesService.new().load()
	var $rec : Object
	For each ($rec; $prefs.recentRecords)
		$hRows.push(New object("kind"; "Recent"; "label"; String($rec.label)))
	End for each 
	var $qTxt : Text
	For each ($qTxt; $prefs.searchHistory)
		$hRows.push(New object("kind"; "Query"; "label"; $qTxt))
	End for each 
	Form.historyRows:=$hRows

Function refreshPreferencesView()
	var $fmt : cs.FormatUtil
	$fmt:=cs.FormatUtil.new()
	var $cRows : Collection
	$cRows:=New collection
	var $ac : 4D.Entity
	For each ($ac; ds.ApiCache.all().orderBy("cacheKey asc"))
		$cRows.push(New object(\
			"provider"; $ac.provider; \
			"statusCode"; String($ac.statusCode); \
			"fetchedText"; $fmt.isoDate($ac.fetchedDate)+" "+$ac.fetchedTime; \
			"summaryText"; $ac.summaryText\
		))
	End for each 
	Form.apiCacheRows:=$cRows
	Form.prefsPathLabel:="Preferences stored outside business DB: "+cs.PreferencesService.new().prefsFile().path

Function handleFormEvent($ev : Object)
	If ($ev=Null)
		return 
	End if 
	var $code : Integer
	$code:=Int(Num($ev.code))
	var $obj : Text
	$obj:=($ev.objectName#Null) ? String($ev.objectName) : ""

	If ($code=On Load)
		This.initForm()
		return 
	End if 

	If ($code=On Timer)
		This.handleCaptureTimer()
		return 
	End if 

	If ($code=On Selection Change)
		Case of 
			: ($obj="lbSuitability")
				If (Form.selectedSuitabilityItem#Null)
					Form.selectedBerthCode:=String(Form.selectedSuitabilityItem.code)
					Form.suitabilityDetailText:=String(Form.selectedSuitabilityItem.code)+" ("+String(Form.selectedSuitabilityItem.pontoon)+"): "+String(Form.selectedSuitabilityItem.primaryReason)
				End if 
			: ($obj="lbPlannerReservations")
				This.updatePlannerSelectionInfo()
			: ($obj="lbVessels")
				This.loadSelectedVesselDetail()
				If (Form.selectedVesselRow#Null)
					cs.PreferencesService.new().recordRecent("Vessel"; Num(Form.selectedVesselRow.ID); String(Form.selectedVesselRow.name))
				End if 
			: ($obj="lbWorkOrders")
				This.loadSelectedWorkOrder()
				If (Form.selectedWoRow#Null)
					cs.PreferencesService.new().recordRecent("WorkOrder"; Num(Form.selectedWoRow.ID); String(Form.selectedWoRow.woRef))
				End if 
			: ($obj="lbInvoices")
				This.loadSelectedInvoice()
				If (Form.selectedInvoiceRow#Null)
					cs.PreferencesService.new().recordRecent("Invoice"; Num(Form.selectedInvoiceRow.ID); String(Form.selectedInvoiceRow.invoiceNo))
				End if 
		End case 
		return 
	End if 

	If (($code=On Double Clicked) && ($obj="lbSearchResults"))
		This.openSelectedSearchResult()
		return 
	End if 

	If ($code=On Clicked)
		This.handleClick($obj)
	End if 

Function handleClick($obj : Text)
	var $fmt : cs.FormatUtil
	$fmt:=cs.FormatUtil.new()
	var $docSvc : cs.DocumentService
	$docSvc:=cs.DocumentService.new()
	var $prefsSvc : cs.PreferencesService
	$prefsSvc:=cs.PreferencesService.new()

	Case of 
		// Navigation Rail
		: ($obj="navPage1")
			This.gotoPage(1)
		: ($obj="navPage2")
			This.gotoPage(2)
		: ($obj="navPage3")
			This.gotoPage(3)
		: ($obj="navPage4")
			This.gotoPage(4)
		: ($obj="navPage5")
			This.gotoPage(5)
		: ($obj="navPage6")
			This.gotoPage(6)
		: ($obj="navPage7")
			This.gotoPage(7)

		// Global Quick Search
		: ($obj="btnQuickSearch")
			Form.searchKeyword:=String(Form.quickSearchText)
			Form.ddSearchEntity.index:=0
			$prefsSvc.recordSearch(Form.searchKeyword)
			This.refreshSearchAndAnalytics()
			This.gotoPage(6)

		// Guided Tutorial controls
		: ($obj="btnToggleTutorial")
			Form.tutorialVisible:=Not(Bool(Form.tutorialVisible))
			Form.prefs.tutorialOpen:=Form.tutorialVisible
			$prefsSvc.save(Form.prefs)
			This.syncTutorialBar()
		: ($obj="btnTutClose")
			Form.tutorialVisible:=False
			Form.prefs.tutorialOpen:=False
			$prefsSvc.save(Form.prefs)
			This.syncTutorialBar()
		: ($obj="btnTutPrev")
			If (Form.tutorialStep>1)
				Form.tutorialStep:=Form.tutorialStep-1
			End if 
			Form.prefs.tutorialStep:=Form.tutorialStep
			$prefsSvc.save(Form.prefs)
			This.gotoPage(Int(Num(cs.TutorialService.new().getStep(Form.tutorialStep).page)))
		: ($obj="btnTutNext")
			If (Form.tutorialStep<7)
				Form.tutorialStep:=Form.tutorialStep+1
			End if 
			Form.prefs.tutorialStep:=Form.tutorialStep
			$prefsSvc.save(Form.prefs)
			This.gotoPage(Int(Num(cs.TutorialService.new().getStep(Form.tutorialStep).page)))
		: ($obj="btnTutReset")
			Form.tutorialStep:=1
			Form.prefs.tutorialStep:=1
			$prefsSvc.save(Form.prefs)
			This.gotoPage(1)
		: ($obj="btnTutRun")
			This.runTutorialStepAction()

		// Quick PDF buttons
		: ($obj="btnQuickBerthPdf")
			var $bpRes : Object
			$bpRes:=$docSvc.printHarbourBerthPlan(Form.refDate; Folder(fk database folder).file("docs/samples/harbour-berth-plan.pdf"))
			Form.lastActionBanner:="Exported Harbour Berth Plan PDF -> "+String($bpRes.path)
		: (($obj="btnQuickSafetyPdf") || ($obj="btnVesselSafetyPdf"))
			var $sfRes : Object
			$sfRes:=$docSvc.printSafetyExpiryReport(Form.refDate; Folder(fk database folder).file("docs/samples/safety-expiry-report.pdf"))
			Form.lastActionBanner:="Exported Safety & Expiry Audit PDF -> "+String($sfRes.path)
		: (($obj="btnQuickInvoicePdf") || ($obj="btnReprintInvoicePdf"))
			var $invTargetID : Integer
			$invTargetID:=(Form.selInvoiceID#Null) ? Int(Num(Form.selInvoiceID)) : ds.Invoice.all().first().ID
			var $invEnt : cs.InvoiceEntity
			$invEnt:=ds.Invoice.get($invTargetID)
			var $invPdfRes : Object
			$invPdfRes:=$docSvc.printInvoice($invTargetID; Folder(fk database folder).file("docs/samples/export-"+$invEnt.invoiceNo+".pdf"))
			Form.lastActionBanner:="Rendered statutory snapshot PDF -> "+String($invPdfRes.path)
		: (($obj="btnQuickWoPdf") || ($obj="btnPrintWo"))
			var $woTargetID : Integer
			$woTargetID:=(Form.selWoID#Null) ? Int(Num(Form.selWoID)) : ds.WorkOrder.all().first().ID
			var $woEnt : cs.WorkOrderEntity
			$woEnt:=ds.WorkOrder.get($woTargetID)
			var $woPdfRes : Object
			$woPdfRes:=$docSvc.printWorkOrder($woTargetID; Folder(fk database folder).file("docs/samples/work-order-"+$woEnt.woRef+".pdf"))
			Form.lastActionBanner:="Exported Work Order PDF -> "+String($woPdfRes.path)

		// Page 1 & 7 Live API Refresh
		: (($obj="btnOverviewRefreshApi") || ($obj="btnRefreshLiveApis"))
			var $liveRes : Object
			$liveRes:=cs.ExternalApiService.new().refreshAllLive(6)
			This.refreshHeaderAndOverview()
			This.refreshBilling()
			This.refreshPreferencesView()
			Form.lastActionBanner:="Refreshed Open-Meteo Marine/Weather, Frankfurter FX & Nager.Date Holiday APIs."

		// Page 2 Berth Planner & Movements
		: (($obj="btnEvaluateBerths") || ($obj="ddPlanVessel"))
			This.evaluatePlannerSuitability()
		: ($obj="btnLoadCatDemo")
			Form.ddPlanVessel.index:=0
			Form.planStartText:="2027-05-28"
			Form.planEndText:="2027-05-31"
			This.evaluatePlannerSuitability()
			Form.lastActionBanner:="Catamaran SV Solent Whisper (7.2m beam): A-04 & B-02 rejected for width; H-02 recommended."
		: ($obj="btnReserveSelected")
			This.reserveCurrentBerthSelection()
		: ($obj="btnRecordArrival")
			If (Form.selectedPlannerRes#Null)
				var $arrRes : Object
				$arrRes:=cs.BerthService.new().recordArrival(Num(Form.selectedPlannerRes.ID); Form.refDate; "14:00"; "Marina Office")
				Form.lastActionBanner:=Bool($arrRes.ok) ? ("Arrival recorded ("+String($arrRes.compliance.summaryBanner)+")") : ("Arrival blocked: "+String($arrRes.error))
				This.refreshAll()
			End if 
		: ($obj="btnMoveBerth")
			If (Form.selectedPlannerRes#Null)
				var $targetCode : Text
				$targetCode:=This.dropSelected(Form.ddMoveBerth)
				var $tbSel : 4D.EntitySelection
				$tbSel:=ds.Berth.query("code = :1"; $targetCode)
				If ($tbSel.length>0)
					var $mvRes : Object
					$mvRes:=cs.BerthService.new().moveBerth(Num(Form.selectedPlannerRes.ID); $tbSel.first().ID; Form.refDate; "11:00"; Null; "Harbourmaster"; "Operational berth move via planner")
					Form.lastActionBanner:=Bool($mvRes.ok) ? ("Moved vessel from "+String($mvRes.fromBerth)+" to "+String($mvRes.toBerth)) : ("Berth move rejected: "+String($mvRes.error))
					This.refreshAll()
				End if 
			End if 
		: ($obj="btnRecordDeparture")
			If (Form.selectedPlannerRes#Null)
				var $depRes : Object
				$depRes:=cs.BerthService.new().recordDeparture(Num(Form.selectedPlannerRes.ID); Form.refDate; "10:30"; "Marina Office"; ""; "")
				Form.lastActionBanner:=Bool($depRes.ok) ? ("Vessel departed cleanly.") : ("DEPARTURE BLOCKED: "+String($depRes.error))
				This.refreshAll()
			End if 
		: ($obj="btnOverrideDeparture")
			If (Form.selectedPlannerRes#Null)
				var $ovDepRes : Object
				$ovDepRes:=cs.BerthService.new().recordDeparture(Num(Form.selectedPlannerRes.ID); Form.refDate; "10:30"; "Harbourmaster"; String(Form.overrideByInput); String(Form.overrideReasonInput))
				Form.lastActionBanner:=Bool($ovDepRes.ok) ? ("Authorised Departure Override logged in VesselMovement.") : ("Override rejected: "+String($ovDepRes.error))
				This.refreshAll()
			End if 

		// Page 3 Vessel Register & Safety
		: ($obj="btnFilterVessels")
			This.refreshVesselRegister()
		: ($obj="btnSaveVesselNotes")
			If (Form.selVesselID#Null)
				var $ve : cs.VesselEntity
				$ve:=ds.Vessel.get(Num(Form.selVesselID))
				If ($ve#Null)
					$ve.handlingNotes:=String(Form.selVesselHandling)
					$ve.save()
					Form.lastActionBanner:="Saved handling notes for "+$ve.name+"."
				End if 
			End if 
		: ($obj="btnRenewSafetyDoc")
			If (Form.selVesselID#Null)
				var $upRes : Object
				$upRes:=cs.SafetyService.new().upsertSafetyDocument(New object(\
					"vesselID"; Num(Form.selVesselID); \
					"docType"; This.dropSelected(Form.ddDocType); \
					"referenceNo"; String(Form.newDocRef); \
					"issuedOn"; Form.refDate; \
					"expiresOn"; $fmt.parseDate(Form.newDocExpiry); \
					"blocksDeparture"; False; \
					"notes"; "Verified in Marina Safety Office"\
				))
				Form.lastActionBanner:=Bool($upRes.ok) ? ("Recorded safety certificate ("+String($upRes.docStatus)+")") : String($upRes.error)
				This.refreshAll()
			End if 
		: ($obj="btnRunEscalation")
			var $escOut : Object
			$escOut:=cs.SafetyService.new().runExpiryEscalation(Form.refDate)
			Form.lastActionBanner:="Escalation complete: "+String($escOut.expiredOrMissingCount)+" expired/missing, "+String($escOut.expiringSoonCount)+" expiring <=30d, "+String($escOut.activeHoldCount)+" active holds."
			This.refreshAll()

		// Page 4 Boatyard & Work Orders
		: ($obj="btnTestLiftConflict")
			Form.ddYardVessel.index:=0
			Form.ddYardResource.index:=0
			Form.ddYardService.index:=0
			Form.yardDateText:="2027-05-29"
			Form.yardStartHourText:="9"
			Form.yardDurationText:="2"
			This.checkCurrentYardSlot()
		: ($obj="btnCheckYardSlot")
			This.checkCurrentYardSlot()
		: ($obj="btnBookYardSlot")
			This.bookCurrentYardSlot()
		: ($obj="btnAddWoLine")
			If (Form.selWoID#Null)
				var $addLnRes : Object
				$addLnRes:=cs.YardService.new().addWorkOrderLine(Num(Form.selWoID); New object(\
					"lineKind"; This.dropSelected(Form.ddWoLineKind); \
					"itemCode"; "YARD-ADD"; \
					"description"; String(Form.newWoDesc); \
					"qty"; Num(Form.newWoQty); \
					"unitCostGBP"; Num(Form.newWoUnitCost)\
				))
				Form.lastActionBanner:=Bool($addLnRes.ok) ? ("Added line item — new estimate "+$fmt.gbp(Num($addLnRes.estimateGBP))) : String($addLnRes.error)
				This.refreshBoatyard()
			End if 
		: ($obj="btnWoEstimate")
			This.advanceWorkOrder("Estimated")
		: ($obj="btnWoApprove")
			This.advanceWorkOrder("Approved")
		: ($obj="btnWoStart")
			This.advanceWorkOrder("InProgress")
		: ($obj="btnWoSignOff")
			This.advanceWorkOrder("SignedOff")

		// Page 5 Fuel & Billing
		: (($obj="ddBillOwner") || ($obj="ddBillCurrency"))
			This.refreshBilling()
		: ($obj="btnRecordCharge")
			var $bv : cs.VesselEntity
			$bv:=This.vesselFromDropdown(Form.ddBillVessel)
			If ($bv#Null)
				var $chRes : Object
				$chRes:=cs.BillingService.new().recordCharge(New object(\
					"vesselID"; $bv.ID; \
					"ownerID"; $bv.ownerID; \
					"chargeKind"; This.dropSelected(Form.ddChargeKind); \
					"description"; String(Form.billDescText); \
					"serviceDate"; Form.refDate; \
					"qty"; Num(Form.billQtyText); \
					"unitLabel"; "unit"; \
					"unitPriceGBP"; Num(Form.billUnitPriceText)\
				))
				Form.lastActionBanner:=Bool($chRes.ok) ? ("Recorded delivered service "+String($chRes.txRef)+" ("+$fmt.gbp(Num($chRes.netAmountGBP))+" net)") : String($chRes.error)
				This.refreshAll()
			End if 
		: ($obj="btnToggleAccountHold")
			var $bo : cs.OwnerEntity
			$bo:=This.ownerFromDropdown(Form.ddBillOwner)
			If ($bo#Null)
				$bo.accountHold:=Not(Bool($bo.accountHold))
				$bo.accountHoldReason:=Bool($bo.accountHold) ? "Manual credit control hold set by Accounts Clerk" : ""
				$bo.save()
				Form.lastActionBanner:="Updated credit hold for "+$bo.fullName+" -> "+(Bool($bo.accountHold) ? "ON HOLD" : "CLEAR")
				This.refreshAll()
			End if 
		: ($obj="btnIssueInvoice")
			var $invOwner : cs.OwnerEntity
			$invOwner:=This.ownerFromDropdown(Form.ddBillOwner)
			If ($invOwner#Null)
				var $issRes : Object
				$issRes:=cs.BillingService.new().issueInvoice(New object(\
					"ownerID"; $invOwner.ID; \
					"currencyCode"; This.dropSelected(Form.ddBillCurrency); \
					"issueDate"; Form.refDate\
				))
				Form.lastActionBanner:=Bool($issRes.ok) ? ("Issued immutable invoice "+String($issRes.invoiceNo)+" ("+$fmt.gbp(Num($issRes.grossTotalGBP))+")") : String($issRes.error)
				This.refreshAll()
			End if 
		: ($obj="btnMarkInvoicePaid")
			If (Form.selInvoiceID#Null)
				var $paidRes : Object
				$paidRes:=cs.BillingService.new().markPaid(Num(Form.selInvoiceID))
				Form.lastActionBanner:=Bool($paidRes.ok) ? ("Marked invoice #"+String(Form.selInvoiceID)+" as Paid.") : String($paidRes.error)
				This.refreshAll()
			End if 
		: ($obj="btnCreditAndReissue")
			If (Form.selInvoiceID#Null)
				var $adjLines : Collection
				$adjLines:=New collection(New object(\
					"chargeKind"; "FuelDiesel"; \
					"description"; "Corrected Metered Marine Diesel (tariff adjusted)"; \
					"qty"; 200; \
					"unit"; "L"; \
					"unitPriceGBP"; Num(Form.adjustedUnitPriceInput); \
					"vatRatePct"; 20\
				))
				var $crRes : Object
				$crRes:=cs.BillingService.new().creditAndReissue(New object(\
					"invoiceID"; Num(Form.selInvoiceID); \
					"creditReason"; String(Form.creditReasonInput); \
					"adjustedLines"; $adjLines; \
					"reissueDate"; Form.refDate\
				))
				Form.lastActionBanner:=Bool($crRes.ok) ? ("Credited via "+String($crRes.creditNoteNo)+" -> Reissued "+String($crRes.replacementInvoiceNo)) : String($crRes.error)
				This.refreshAll()
			End if 

		// Page 6 Search & Analytics
		: ($obj="btnRunSearch")
			$prefsSvc.recordSearch(String(Form.searchKeyword))
			This.executeSearchFromControls(New object)
			This.refreshHistoryList()
		: ($obj="btnDrillPontoonA")
			Form.ddSearchEntity.index:=2
			This.executeSearchFromControls(New object("pontoon"; "Pontoon A"))
			Form.lastActionBanner:="Analytics Drill-Down -> Reservations on Pontoon A"
		: ($obj="btnDrillHammerhead")
			Form.ddSearchEntity.index:=2
			This.executeSearchFromControls(New object("pontoon"; "Hammerhead H"))
			Form.lastActionBanner:="Analytics Drill-Down -> Multihull Hammerhead H Reservations"
		: ($obj="btnDrillLift35T")
			Form.ddSearchEntity.index:=4
			This.executeSearchFromControls(New object("resourceCode"; "LIFT-35T"))
			Form.lastActionBanner:="Analytics Drill-Down -> 35t Travel Lift Bookings"
		: ($obj="btnDrillExpired")
			Form.ddSearchEntity.index:=6
			Form.searchStatusText:="Expired"
			This.executeSearchFromControls(New object)
			Form.lastActionBanner:="Analytics Drill-Down -> Expired Safety Certificates"
		: ($obj="btnSavePreset")
			var $pLabel : Text
			$pLabel:="Filter "+((String(Form.searchKeyword)#"") ? String(Form.searchKeyword) : This.dropSelected(Form.ddSearchEntity))
			$prefsSvc.saveSearchPreset($pLabel; New object(\
				"keyword"; String(Form.searchKeyword); \
				"entity"; This.dropSelected(Form.ddSearchEntity); \
				"hullType"; This.dropSelected(Form.ddSearchHull); \
				"status"; String(Form.searchStatusText)\
			))
			Form.ddSavedPresets.values.push($pLabel)
			Form.lastActionBanner:="Saved search preset '"+$pLabel+"' to user preferences."
		: ($obj="ddSavedPresets")
			var $selP : Integer
			$selP:=Int(Num(Form.ddSavedPresets.index))-1
			var $loadedPrefs : Object
			$loadedPrefs:=$prefsSvc.load()
			If (($selP>=0) && ($selP<$loadedPrefs.savedSearches.length))
				var $presetObj : Object
				$presetObj:=$loadedPrefs.savedSearches[$selP].criteria
				Form.searchKeyword:=String($presetObj.keyword)
				Form.searchStatusText:=String($presetObj.status)
				This.executeSearchFromControls($presetObj)
			End if 
		: ($obj="btnExportCsv")
			var $csvFile : 4D.File
			$csvFile:=Folder(fk database folder).file("docs/samples/tideworks-search-export.csv")
			var $csvRes : Object
			$csvRes:=cs.SearchAnalyticsService.new().exportCSV(Form.searchResults; $csvFile)
			Form.lastActionBanner:="Exported "+String($csvRes.rowCount)+" rows to "+String($csvRes.path)
		: ($obj="btnOpenSearchResult")
			This.openSelectedSearchResult()

		// Page 7 Preferences, Themes & Reset
		: ($obj="btnSchemeLight")
			Form.prefs.colorScheme:="light"
			$prefsSvc.applyColorScheme("light")
			$prefsSvc.save(Form.prefs)
			This.applyVisualChrome()
		: ($obj="btnSchemeDark")
			Form.prefs.colorScheme:="dark"
			$prefsSvc.applyColorScheme("dark")
			$prefsSvc.save(Form.prefs)
			This.applyVisualChrome()
		: ($obj="btnSchemeSystem")
			Form.prefs.colorScheme:="inherited"
			$prefsSvc.applyColorScheme("inherited")
			$prefsSvc.save(Form.prefs)
			This.applyVisualChrome()
		: ($obj="btnThemeAdmiralty")
			Form.prefs.themeName:="Admiralty Navy"
			$prefsSvc.save(Form.prefs)
			This.applyVisualChrome()
			This.refreshHeaderAndOverview()
		: ($obj="btnThemeSolent")
			Form.prefs.themeName:="Solent Daylight"
			$prefsSvc.save(Form.prefs)
			This.applyVisualChrome()
			This.refreshHeaderAndOverview()
		: ($obj="btnThemeBrass")
			Form.prefs.themeName:="Harbour Brass"
			$prefsSvc.save(Form.prefs)
			This.applyVisualChrome()
			This.refreshHeaderAndOverview()
		: ($obj="btnDensityComfort")
			Form.prefs.rowDensity:="comfortable"
			$prefsSvc.save(Form.prefs)
			This.applyVisualChrome()
		: ($obj="btnDensityCompact")
			Form.prefs.rowDensity:="compact"
			$prefsSvc.save(Form.prefs)
			This.applyVisualChrome()
		: ($obj="btnSaveMargins")
			Form.prefs.marginLengthM:=Num(Form.prefMarginLen)
			Form.prefs.marginBeamM:=Num(Form.prefMarginBeam)
			Form.prefs.marginDraftM:=Num(Form.prefMarginDraft)
			Form.prefs.defaultPage:=Int(Num(Form.ddDefaultPage.index))+1
			$prefsSvc.save(Form.prefs)
			This.evaluatePlannerSuitability()
			Form.lastActionBanner:="Saved berth safety margins & default landing page to user preferences."
		: ($obj="btnResetDemoData")
			If (Uppercase(String(Form.resetConfirmInput))="RESET")
				var $rst : Object
				$rst:=cs.SeedService.new().resetDemoData("CONFIRM_BLUEHAVEN_RESET")
				Form.resetConfirmInput:=""
				Form.selectedPlannerRes:=Null
				Form.selectedVesselRow:=Null
				Form.selectedWoRow:=Null
				Form.selectedInvoiceRow:=Null
				This.evaluatePlannerSuitability()
				This.refreshAll()
				Form.lastActionBanner:="Safeguarded Reset Complete — restored baseline Bluehaven Marina dataset."
			Else 
				Form.lastActionBanner:="Reset blocked: type RESET in the confirmation box first."
			End if 
	End case 

Function reserveCurrentBerthSelection()
	var $v : cs.VesselEntity
	$v:=This.vesselFromDropdown(Form.ddPlanVessel)
	If (($v=Null) || (Form.selectedSuitabilityItem=Null))
		return 
	End if 
	var $enqSel : 4D.EntitySelection
	$enqSel:=ds.Reservation.query("vesselID = :1 and resStatus = :2"; $v.ID; "Enquiry")
	var $enqID; $vStamp : Integer
	$enqID:=($enqSel.length>0) ? $enqSel.first().ID : 0
	$vStamp:=($enqSel.length>0) ? $enqSel.first().versionStamp : 0

	var $resOut : Object
	$resOut:=cs.BerthService.new().reserveBerth(New object(\
		"reservationID"; $enqID; \
		"expectedVersionStamp"; $vStamp; \
		"vesselID"; $v.ID; \
		"berthID"; Num(Form.selectedSuitabilityItem.berthID); \
		"startDate"; Form.planStartText; \
		"endDate"; Form.planEndText; \
		"margins"; New object("lengthM"; Num(Form.prefs.marginLengthM); "beamM"; Num(Form.prefs.marginBeamM); "draftM"; Num(Form.prefs.marginDraftM)); \
		"requestToken"; "UI-RES-"+String($v.ID)+"-"+String(Form.selectedSuitabilityItem.code)+"-"+Form.planStartText; \
		"recordedBy"; "Marina Office"; \
		"notes"; "Booked via Berth Suitability Planner"\
	))
	If (Bool($resOut.ok))
		Form.lastActionBanner:="Reserved "+String($resOut.berthCode)+" for "+$v.name+" ("+String($resOut.resRef)+") — Ins: "+String($resOut.compliance.insuranceStatus)+", Reg: "+String($resOut.compliance.registrationStatus)
	Else 
		Form.lastActionBanner:="Reservation rejected: "+String($resOut.error)
	End if 
	This.evaluatePlannerSuitability()
	This.refreshAll()

Function checkCurrentYardSlot()
	var $v : cs.VesselEntity
	$v:=This.vesselFromDropdown(Form.ddYardVessel)
	var $rCode : Text
	$rCode:=This.dropSelected(Form.ddYardResource)
	var $rSel : 4D.EntitySelection
	$rSel:=ds.YardResource.query("code = :1"; $rCode)
	If (($v=Null) || ($rSel.length=0))
		return 
	End if 
	var $bDate : Date
	$bDate:=cs.FormatUtil.new().parseDate(Form.yardDateText)
	var $sHr; $dur : Integer
	$sHr:=Int(Num(Form.yardStartHourText))
	$dur:=Int(Num(Form.yardDurationText))
	If ($dur<1)
		$dur:=2
	End if 
	var $ev : Object
	$ev:=cs.YardService.new().evaluateYardSlot(\
		$v; $rSel.first(); $bDate; $bDate; $sHr; ($sHr+$dur); Null; 0\
	)
	If (Bool($ev.available))
		Form.yardSlotFeedback:="SLOT AVAILABLE: "+$rCode+" ("+String($ev.concurrentCount)+"/"+String($ev.slotCapacity)+" committed) — safe for "+$v.name+" ("+String($v.displacementTonnes)+"t)."
	Else 
		var $altTxt : Text
		$altTxt:=(String($ev.suggestedSlot)#"") ? (" Next open slot: "+String($ev.suggestedSlot)+".") : ""
		Form.yardSlotFeedback:="BLOCKED: "+$ev.reasons.join(" | ")+$altTxt
	End if 
	Form.lastActionBanner:=Form.yardSlotFeedback

Function bookCurrentYardSlot()
	var $v : cs.VesselEntity
	$v:=This.vesselFromDropdown(Form.ddYardVessel)
	var $rCode : Text
	$rCode:=This.dropSelected(Form.ddYardResource)
	var $rSel : 4D.EntitySelection
	$rSel:=ds.YardResource.query("code = :1"; $rCode)
	If (($v=Null) || ($rSel.length=0))
		return 
	End if 
	var $sHr; $dur : Integer
	$sHr:=Int(Num(Form.yardStartHourText))
	$dur:=Int(Num(Form.yardDurationText))
	If ($dur<1)
		$dur:=2
	End if 
	var $bk : Object
	$bk:=cs.YardService.new().scheduleYardBooking(New object(\
		"vesselID"; $v.ID; \
		"resourceID"; $rSel.first().ID; \
		"serviceKind"; This.dropSelected(Form.ddYardService); \
		"bookingDate"; Form.yardDateText; \
		"startHour"; $sHr; \
		"endHour"; ($sHr+$dur); \
		"endDate"; Form.yardDateText; \
		"notes"; "Scheduled via Boatyard Capacity Board"\
	))
	If (Bool($bk.ok))
		Form.yardSlotFeedback:="BOOKED "+String($bk.bookingRef)+" on "+$rCode+" for "+$v.name+"."
	Else 
		var $alt : Text
		$alt:=(String($bk.suggestedSlot)#"") ? (" Suggested next open slot: "+String($bk.suggestedSlot)+".") : ""
		Form.yardSlotFeedback:="BOOKING BLOCKED: "+String($bk.error)+$alt
	End if 
	Form.lastActionBanner:=Form.yardSlotFeedback
	This.refreshAll()

Function advanceWorkOrder($nextStatus : Text)
	If (Form.selWoID=Null)
		return 
	End if 
	var $tr : Object
	$tr:=cs.YardService.new().transitionWorkOrder(Num(Form.selWoID); $nextStatus; "Yard Manager"; String(Form.selWoProgress); Form.refDate)
	Form.lastActionBanner:=Bool($tr.ok) ? ("Work Order transitioned -> "+$nextStatus+((String($tr.generatedTxRef)#"") ? (" (Staged charge "+String($tr.generatedTxRef)+")") : "")) : String($tr.error)
	This.refreshAll()

Function openSelectedSearchResult()
	If (Form.selectedSearchRow=Null)
		return 
	End if 
	var $tp : Integer
	$tp:=Int(Num(Form.selectedSearchRow.targetPage))
	cs.PreferencesService.new().recordRecent(String(Form.selectedSearchRow.recordType); Num(Form.selectedSearchRow.recordID); String(Form.selectedSearchRow.refCode)+" "+String(Form.selectedSearchRow.title))
	This.refreshHistoryList()
	This.gotoPage($tp)

Function runTutorialStepAction()
	var $step : Object
	$step:=cs.TutorialService.new().getStep(Int(Num(Form.tutorialStep)))
	var $act : Text
	$act:=String($step.actionCode)

	Case of 
		: ($act="OVERVIEW_REFRESH")
			This.gotoPage(1)
			Form.selectedBerthCode:="H-02"
			This.refreshHeaderAndOverview()
			Form.lastActionBanner:="Tutorial 1/7: Highlighted Hammerhead H-02 & refreshed Falmouth marine telemetry."
		: ($act="CATAMARAN_EVALUATE")
			This.gotoPage(2)
			Form.ddPlanVessel.index:=0
			Form.planStartText:="2027-05-28"
			Form.planEndText:="2027-05-31"
			This.evaluatePlannerSuitability()
			Form.lastActionBanner:="Tutorial 2/7: Evaluated SV Solent Whisper (7.2m beam) — A-04 & B-02 rejected for width; H-02 recommended."
		: ($act="CATAMARAN_RESERVE")
			This.gotoPage(2)
			This.evaluatePlannerSuitability()
			This.reserveCurrentBerthSelection()
		: ($act="YARD_CONFLICT")
			This.gotoPage(4)
			Form.ddYardVessel.index:=0
			Form.ddYardResource.index:=0
			Form.ddYardService.index:=0
			Form.yardDateText:="2027-05-29"
			Form.yardStartHourText:="9"
			Form.yardDurationText:="2"
			This.bookCurrentYardSlot()
		: ($act="WORKORDER_SIGNOFF")
			This.gotoPage(4)
			If (Form.workOrderRows.length>0)
				Form.selectedWoRow:=Form.workOrderRows[0]
				This.loadSelectedWorkOrder()
				var $wo1 : cs.WorkOrderEntity
				$wo1:=ds.WorkOrder.get(Num(Form.selWoID))
				If ($wo1.woStatus="Approved")
					This.advanceWorkOrder("InProgress")
				End if 
				This.advanceWorkOrder("SignedOff")
			End if 
		: ($act="DEPARTURE_HOLD_CHECK")
			This.gotoPage(2)
			var $kRes : 4D.EntitySelection
			$kRes:=ds.Reservation.query("resRef = :1"; "RES-2027-0004")
			If ($kRes.length>0)
				var $blk : Object
				$blk:=cs.BerthService.new().recordDeparture($kRes.first().ID; Form.refDate; "10:30"; "Marina Office"; ""; "")
				Form.lastActionBanner:="Tutorial 6/7: MY Kestrel departure blocked -> "+String($blk.error)
				This.refreshAll()
			End if 
		: ($act="BILLING_LINEAGE")
			This.gotoPage(5)
			var $crInv : 4D.EntitySelection
			$crInv:=ds.Invoice.query("invoiceNo = :1"; "CRN-2027-0001")
			If ($crInv.length>0)
				var $rowMatch : Collection
				$rowMatch:=Form.invoiceRows.query("invoiceNo = :1"; "CRN-2027-0001")
				If ($rowMatch.length>0)
					Form.selectedInvoiceRow:=$rowMatch[0]
					This.loadSelectedInvoice()
				End if 
			End if 
			Form.lastActionBanner:="Tutorial 7/7: Inspecting Credit Note CRN-2027-0001 reversing INV-2027-0002 -> replacement INV-2027-0003."
	End case 

Function saveScreenshot($filename : Text)
	var $outDir : 4D.Folder
	$outDir:=Folder(fk database folder).folder("docs/screenshots")
	$outDir.create()
	var $pic : Picture
	FORM SCREENSHOT($pic)
	var $f : 4D.File
	$f:=$outDir.file($filename)
	WRITE PICTURE FILE($f.platformPath; $pic; ".png")
	If (Form.capturedFiles=Null)
		Form.capturedFiles:=New collection
	End if 
	Form.capturedFiles.push(New object("file"; $filename; "size"; $f.exists ? $f.size : 0))

Function handleCaptureTimer()
	SET TIMER(0)
	Form.capturePhase:=Int(Num(Form.capturePhase))+1
	var $phase : Integer
	$phase:=Form.capturePhase

	Case of 
		: ($phase=1)
			// 1. Harbour Overview (Light, Tutorial step 1 visible)
			Form.tutorialVisible:=True
			Form.tutorialStep:=1
			This.gotoPage(1)
			SET TIMER(25)
		: ($phase=2)
			This.saveScreenshot("01-harbour-overview.png")
			// Prepare Page 2 Catamaran Suitability & Width Rejection
			Form.tutorialStep:=2
			This.gotoPage(2)
			Form.ddPlanVessel.index:=0
			Form.planStartText:="2027-05-28"
			Form.planEndText:="2027-05-31"
			This.evaluatePlannerSuitability()
			var $kRow : Collection
			$kRow:=Form.plannerReservations.query("resRef = :1"; "RES-2027-0004")
			If ($kRow.length>0)
				Form.selectedPlannerRes:=$kRow[0]
				This.updatePlannerSelectionInfo()
			End if 
			SET TIMER(25)
		: ($phase=3)
			This.saveScreenshot("02-berth-planner-catamaran.png")
			// Prepare Page 3 Vessel Register & Safety Hold
			Form.tutorialVisible:=False
			This.gotoPage(3)
			var $kVes : Collection
			$kVes:=Form.vesselRows.query("registrationNo = :1"; "GBR-61209")
			If ($kVes.length>0)
				Form.selectedVesselRow:=$kVes[0]
				This.loadSelectedVesselDetail()
			End if 
			Form.lastActionBanner:="Inspecting MY Kestrel (GBR-61209) — Active LPG HarbourSafetyHold & Owner Account Hold."
			SET TIMER(25)
		: ($phase=4)
			This.saveScreenshot("03-vessel-register-safety.png")
			// Prepare Page 4 Boatyard & 35t Lift Conflict
			Form.tutorialVisible:=True
			Form.tutorialStep:=4
			This.gotoPage(4)
			Form.ddYardVessel.index:=0
			Form.ddYardResource.index:=0
			Form.yardDateText:="2027-05-29"
			Form.yardStartHourText:="9"
			Form.yardDurationText:="2"
			This.bookCurrentYardSlot()
			var $wo2 : Collection
			$wo2:=Form.workOrderRows.query("woRef = :1"; "WO-2027-0002")
			If ($wo2.length>0)
				Form.selectedWoRow:=$wo2[0]
				This.loadSelectedWorkOrder()
			End if 
			SET TIMER(25)
		: ($phase=5)
			This.saveScreenshot("04-boatyard-lift-conflict.png")
			// Prepare Page 5 Fuel, Accounts & Credit/Reissue
			Form.tutorialVisible:=False
			This.gotoPage(5)
			var $crnRow : Collection
			$crnRow:=Form.invoiceRows.query("invoiceNo = :1"; "CRN-2027-0001")
			If ($crnRow.length>0)
				Form.selectedInvoiceRow:=$crnRow[0]
				This.loadSelectedInvoice()
			End if 
			Form.lastActionBanner:="Statutory Audit Lineage: INV-2027-0002 (Credited) -> CRN-2027-0001 -> INV-2027-0003 (Paid)."
			SET TIMER(25)
		: ($phase=6)
			This.saveScreenshot("05-fuel-accounts-billing.png")
			// Prepare Page 6 Search & Analytics
			This.gotoPage(6)
			Form.lastActionBanner:="Combined persisted ORDA search & 3-panel SVG analytics with live drill-down."
			SET TIMER(25)
		: ($phase=7)
			This.saveScreenshot("06-search-analytics.png")
			// Prepare Page 7 Preferences & API Cache
			This.gotoPage(7)
			Form.lastActionBanner:="Personalisation, 3 named maritime themes, safety margins, live API cache & safeguarded reset."
			SET TIMER(25)
		: ($phase=8)
			This.saveScreenshot("07-preferences-themes.png")
			CANCEL
		: ($phase=101)
			// Fresh Dark Mode Shell window — @media (prefers-color-scheme: dark) resolved natively!
			Form.tutorialVisible:=True
			Form.tutorialStep:=3
			This.gotoPage(1)
			This.refreshHeaderAndOverview()
			SET TIMER(35)
		: ($phase=102)
			This.saveScreenshot("08-harbour-overview-dark.png")
			var $evFile : 4D.File
			$evFile:=Folder(fk database folder).file("docs/evidence/capture-run.json")
			$evFile.parent.create()
			$evFile.setText(JSON Stringify(New object("ok"; True; "screenshots"; Form.capturedFiles); *))
			CANCEL
	End case 
