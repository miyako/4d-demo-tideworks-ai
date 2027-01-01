// BerthService.4dm — Dimensional berth suitability, double-booking prevention, arrivals, moves, and departure hold enforcement

Class constructor()

Function normalizeMargins($margins : Object) : Object
	var $m : Object
	$m:=New object("lengthM"; 0.5; "beamM"; 0.6; "draftM"; 0.4)
	If ($margins#Null)
		If ($margins.lengthM#Null)
			$m.lengthM:=Num($margins.lengthM)
		End if 
		If ($margins.beamM#Null)
			$m.beamM:=Num($margins.beamM)
		End if 
		If ($margins.draftM#Null)
			$m.draftM:=Num($margins.draftM)
		End if 
	End if 
	return $m

Function evaluateBerth($vessel : cs.VesselEntity; $berth : cs.BerthEntity; $startDate : Date; $endDate : Date; $margins : Object; $excludeResID : Integer) : Object
	var $fmt : cs.FormatUtil
	$fmt:=cs.FormatUtil.new()
	var $m : Object
	$m:=This.normalizeMargins($margins)

	var $reasons : Collection
	$reasons:=New collection
	var $widthRejected : Boolean
	$widthRejected:=False
	var $lengthRejected : Boolean
	$lengthRejected:=False
	var $draftRejected : Boolean
	$draftRejected:=False
	var $overlapRejected : Boolean
	$overlapRejected:=False

	var $reqLen; $reqBeam; $reqDraft : Real
	$reqLen:=Round(($vessel.lengthM+$m.lengthM); 2)
	$reqBeam:=Round(($vessel.beamM+$m.beamM); 2)
	$reqDraft:=Round(($vessel.draftM+$m.draftM); 2)

	If (Not(Bool($berth.active)))
		$reasons.push("Berth inactive / maintenance closure")
	End if 

	If ($berth.berthCategory="Service")
		$reasons.push("Service-only dock ("+$berth.accessRestriction+")")
	End if 

	// Dimensional checks (explicitly reporting width/beam first for wide multihulls)
	If ($reqBeam>$berth.maxBeamM)
		$widthRejected:=True
		$reasons.push("Insufficient width: requires "+$fmt.numText($reqBeam; 2)+"m incl. margin, max "+$fmt.numText($berth.maxBeamM; 2)+"m")
	End if 

	If ($reqLen>$berth.maxLengthM)
		$lengthRejected:=True
		$reasons.push("Insufficient length: requires "+$fmt.numText($reqLen; 2)+"m incl. margin, max "+$fmt.numText($berth.maxLengthM; 2)+"m")
	End if 

	If ($reqDraft>$berth.minDepthM)
		$draftRejected:=True
		$reasons.push("Insufficient depth: requires "+$fmt.numText($reqDraft; 2)+"m incl. under-keel margin, depth "+$fmt.numText($berth.minDepthM; 2)+"m")
	End if 

	If (($berth.maxAirDraftM>0) && ($vessel.airDraftM>$berth.maxAirDraftM))
		$reasons.push("Air draft "+$fmt.numText($vessel.airDraftM; 1)+"m exceeds bridge/cable limit "+$fmt.numText($berth.maxAirDraftM; 1)+"m")
	End if 

	If ((($vessel.hullType="Catamaran") || ($vessel.hullType="Trimaran")) && Not(Bool($berth.allowMultihull)))
		If (Not($widthRejected))
			$reasons.push("Finger geometry unsuitable for "+$vessel.hullType+" hulls")
		End if 
	End if 

	If ($berth.shorePowerAmps<$vessel.shorePowerReqAmps)
		$reasons.push("Shore power "+String($berth.shorePowerAmps)+"A below vessel requirement "+String($vessel.shorePowerReqAmps)+"A")
	End if 

	If (($berth.availableFrom#Null) && ($berth.availableFrom#!00-00-00!) && ($startDate<$berth.availableFrom))
		$reasons.push("Outside availability window (opens "+$fmt.isoDate($berth.availableFrom)+")")
	End if 
	If (($berth.availableTo#Null) && ($berth.availableTo#!00-00-00!) && ($endDate>$berth.availableTo))
		$reasons.push("Outside availability window (closes "+$fmt.isoDate($berth.availableTo)+")")
	End if 

	// Active reservation overlap check
	var $activeStatuses : Collection
	$activeStatuses:=New collection("Reserved"; "Arrived")
	var $conflicts : 4D.EntitySelection
	If ($excludeResID>0)
		$conflicts:=ds.Reservation.query("berthID = :1 and ID # :2 and resStatus in :3 and startDate < :4 and endDate > :5"; \
			$berth.ID; $excludeResID; $activeStatuses; $endDate; $startDate)
	Else 
		$conflicts:=ds.Reservation.query("berthID = :1 and resStatus in :2 and startDate < :3 and endDate > :4"; \
			$berth.ID; $activeStatuses; $endDate; $startDate)
	End if 

	var $conflictLabel : Text
	$conflictLabel:=""
	If ($conflicts.length>0)
		$overlapRejected:=True
		var $firstConflict : cs.ReservationEntity
		$firstConflict:=$conflicts.orderBy("startDate asc").first()
		$conflictLabel:=$firstConflict.resRef+" ("+$firstConflict.vesselName+")"
		$reasons.push("Occupied/reserved by "+$conflictLabel+" ("+$fmt.isoDate($firstConflict.startDate)+" to "+$fmt.isoDate($firstConflict.endDate)+")")
	End if 

	var $nights : Integer
	$nights:=$endDate-$startDate
	If ($nights<1)
		$nights:=1
	End if 
	var $quotedTotal : Real
	$quotedTotal:=Round(($berth.dailyRateGBP*$nights); 2)

	// Fit score: lower excess slack = tighter optimal allocation
	var $excessLen; $excessBeam; $fitScore : Real
	$excessLen:=$berth.maxLengthM-$reqLen
	$excessBeam:=$berth.maxBeamM-$reqBeam
	$fitScore:=Round(($excessLen+($excessBeam*2)); 2)

	var $suitable : Boolean
	$suitable:=($reasons.length=0)

	return New object(\
		"berthID"; $berth.ID; \
		"code"; $berth.code; \
		"pontoon"; $berth.pontoon; \
		"category"; $berth.berthCategory; \
		"maxLengthM"; $berth.maxLengthM; \
		"maxBeamM"; $berth.maxBeamM; \
		"minDepthM"; $berth.minDepthM; \
		"shorePowerAmps"; $berth.shorePowerAmps; \
		"allowMultihull"; Bool($berth.allowMultihull); \
		"dailyRateGBP"; $berth.dailyRateGBP; \
		"quotedTotalGBP"; $quotedTotal; \
		"nights"; $nights; \
		"suitable"; $suitable; \
		"statusLabel"; $suitable ? "SUITABLE" : "REJECTED"; \
		"statusBadge"; $suitable ? "SUITABLE" : ($widthRejected ? "TOO NARROW" : ($overlapRejected ? "OCCUPIED" : "REJECTED")); \
		"widthRejected"; $widthRejected; \
		"lengthRejected"; $lengthRejected; \
		"draftRejected"; $draftRejected; \
		"overlapRejected"; $overlapRejected; \
		"reasons"; $reasons; \
		"primaryReason"; $suitable ? ("Fits with +"+$fmt.numText($excessLen; 1)+"m LOA / +"+$fmt.numText($excessBeam; 1)+"m beam clearance ("+String($berth.shorePowerAmps)+"A)") : $reasons.join("; "); \
		"reasonText"; $suitable ? ("Fits with +"+$fmt.numText($excessLen; 1)+"m LOA / +"+$fmt.numText($excessBeam; 1)+"m beam clearance ("+String($berth.shorePowerAmps)+"A)") : $reasons.join("; "); \
		"fitScore"; $fitScore; \
		"sortOrder"; $berth.sortOrder\
	)

Function recommendBerths($vesselID : Integer; $startDate : Date; $endDate : Date; $margins : Object; $excludeResID : Integer) : Object
	var $vessel : cs.VesselEntity
	$vessel:=ds.Vessel.get($vesselID)
	If ($vessel=Null)
		return New object("ok"; False; "error"; "Vessel not found.")
	End if 
	If (($startDate=!00-00-00!) || ($endDate=!00-00-00!) || ($endDate<=$startDate))
		return New object("ok"; False; "error"; "Departure date must be after arrival date.")
	End if 

	var $m : Object
	$m:=This.normalizeMargins($margins)
	var $berths : 4D.EntitySelection
	$berths:=ds.Berth.all().orderBy("sortOrder asc")

	var $suitable; $rejected; $allRows : Collection
	$suitable:=New collection
	$rejected:=New collection
	$allRows:=New collection
	var $widthRejections; $overlapRejections : Integer
	$widthRejections:=0
	$overlapRejections:=0
	var $freeButTooNarrow : Collection
	$freeButTooNarrow:=New collection

	var $b : cs.BerthEntity
	For each ($b; $berths)
		var $eval : Object
		$eval:=This.evaluateBerth($vessel; $b; $startDate; $endDate; $m; $excludeResID)
		$allRows.push($eval)
		If (Bool($eval.suitable))
			$suitable.push($eval)
		Else 
			$rejected.push($eval)
			If (Bool($eval.widthRejected))
				$widthRejections:=$widthRejections+1
				If (Not(Bool($eval.overlapRejected)) && ($b.berthCategory#"Service"))
					$freeButTooNarrow.push($eval)
				End if 
			End if 
			If (Bool($eval.overlapRejected))
				$overlapRejections:=$overlapRejections+1
			End if 
		End if 
	End for each 

	$suitable:=$suitable.orderBy("fitScore asc, sortOrder asc")
	var $recommended : Object
	$recommended:=($suitable.length>0) ? $suitable[0] : Null

	var $safetySvc : cs.SafetyService
	$safetySvc:=cs.SafetyService.new()
	var $compliance : Object
	$compliance:=$safetySvc.bookingCompliance($vessel; $startDate)

	return New object(\
		"ok"; True; \
		"vesselID"; $vessel.ID; \
		"vesselName"; $vessel.name; \
		"hullType"; $vessel.hullType; \
		"dimensions"; $vessel.dimensionsSummary; \
		"margins"; $m; \
		"compliance"; $compliance; \
		"recommended"; $recommended; \
		"suitable"; $suitable; \
		"rejected"; $rejected; \
		"freeButTooNarrow"; $freeButTooNarrow; \
		"widthRejectedCount"; $widthRejections; \
		"overlapRejectedCount"; $overlapRejections; \
		"allCandidates"; $allRows\
	)

Function nextReservationRef() : Text
	var $fmt : cs.FormatUtil
	$fmt:=cs.FormatUtil.new()
	var $maxNum : Integer
	$maxNum:=0
	var $all : 4D.EntitySelection
	$all:=ds.Reservation.all()
	var $r : cs.ReservationEntity
	For each ($r; $all)
		If (Position("RES-2027-"; $r.resRef)=1)
			var $n : Integer
			$n:=Num(Substring($r.resRef; 10))
			If ($n>$maxNum)
				$maxNum:=$n
			End if 
		End if 
	End for each 
	return "RES-2027-"+$fmt.pad4($maxNum+1)

Function reserveBerth($payload : Object) : Object
	var $fmt : cs.FormatUtil
	$fmt:=cs.FormatUtil.new()

	// Idempotency check before entering write path
	var $token : Text
	$token:=($payload.requestToken#Null) ? String($payload.requestToken) : ""
	If ($token#"")
		var $existingByToken : 4D.EntitySelection
		$existingByToken:=ds.Reservation.query("requestToken = :1"; $token)
		If ($existingByToken.length>0)
			var $dup : cs.ReservationEntity
			$dup:=$existingByToken.first()
			return New object(\
				"ok"; True; \
				"idempotentReplay"; True; \
				"reservationID"; $dup.ID; \
				"resRef"; $dup.resRef; \
				"berthCode"; $dup.berthCode; \
				"versionStamp"; $dup.versionStamp\
			)
		End if 
	End if 

	var $vesselID; $berthID; $resID : Integer
	$vesselID:=Num($payload.vesselID)
	$berthID:=Num($payload.berthID)
	$resID:=($payload.reservationID#Null) ? Num($payload.reservationID) : 0

	var $startDate; $endDate : Date
	$startDate:=$fmt.parseDate($payload.startDate)
	$endDate:=$fmt.parseDate($payload.endDate)
	If (($startDate=!00-00-00!) || ($endDate=!00-00-00!) || ($endDate<=$startDate))
		return New object("ok"; False; "error"; "Arrival and departure dates are invalid.")
	End if 

	var $margins : Object
	$margins:=This.normalizeMargins($payload.margins)

	var $savedID; $savedVersion : Integer
	var $savedRef; $savedBerthCode : Text
	var $complianceSnap : Object
	var $failReason : Text
	var $isStale : Boolean
	$isStale:=False
	$failReason:=""

	ds.startTransaction()
	Try
		// Re-read entities & re-check availability strictly inside transaction
		var $vessel : cs.VesselEntity
		$vessel:=ds.Vessel.get($vesselID)
		var $berth : cs.BerthEntity
		$berth:=ds.Berth.get($berthID)
		If (($vessel=Null) || ($berth=Null))
			$failReason:="Vessel or berth does not exist."
			throw(10; $failReason)
		End if 

		var $res : cs.ReservationEntity
		If ($resID>0)
			$res:=ds.Reservation.get($resID)
			If ($res=Null)
				$failReason:="Enquiry record no longer exists."
				throw(11; $failReason)
			End if 
			If (($payload.expectedVersionStamp#Null) && (Num($payload.expectedVersionStamp)>0))
				If ($res.versionStamp#Num($payload.expectedVersionStamp))
					$isStale:=True
					$failReason:="Stale reservation version (expected "+String(Num($payload.expectedVersionStamp))+", found "+String($res.versionStamp)+"). Reload before booking."
					throw(12; $failReason)
				End if 
			End if 
		Else 
			// Re-verify idempotency inside transaction
			If ($token#"")
				var $insideDup : 4D.EntitySelection
				$insideDup:=ds.Reservation.query("requestToken = :1"; $token)
				If ($insideDup.length>0)
					$failReason:="Duplicate request token detected inside transaction."
					throw(13; $failReason)
				End if 
			End if 
			$res:=ds.Reservation.new()
			$res.resRef:=This.nextReservationRef()
			$res.versionStamp:=0
		End if 

		var $targetStatus : Text
		$targetStatus:=($payload.resStatus#Null) ? String($payload.resStatus) : "Reserved"
		If ($targetStatus="")
			$targetStatus:="Reserved"
		End if 

		If (($targetStatus="Reserved") || ($targetStatus="Arrived"))
			var $eval : Object
			$eval:=This.evaluateBerth($vessel; $berth; $startDate; $endDate; $margins; $resID)
			If (Not(Bool($eval.suitable)))
				$failReason:="Berth "+$berth.code+" rejected inside commit transaction: "+String($eval.reasonText)
				throw(14; $failReason)
			End if 
		End if 

		var $safetySvc : cs.SafetyService
		$safetySvc:=cs.SafetyService.new()
		$complianceSnap:=$safetySvc.bookingCompliance($vessel; $startDate)

		$res.vessel:=$vessel
		$res.berth:=$berth
		$res.resKind:=($payload.resKind#Null) ? String($payload.resKind) : "Visitor"
		$res.resStatus:=$targetStatus
		$res.startDate:=$startDate
		$res.endDate:=$endDate
		$res.marginLengthM:=$margins.lengthM
		$res.marginBeamM:=$margins.beamM
		$res.marginDraftM:=$margins.draftM
		$res.quotedDailyGBP:=$berth.dailyRateGBP
		$res.displayCurrency:=($payload.displayCurrency#Null) ? String($payload.displayCurrency) : (($vessel.owner#Null) ? $vessel.owner.preferredCurrency : "GBP")
		If ($res.displayCurrency="")
			$res.displayCurrency:="GBP"
		End if 
		$res.fxRateSnapshot:=($payload.fxRateSnapshot#Null) ? Num($payload.fxRateSnapshot) : 1
		If ($res.fxRateSnapshot<=0)
			$res.fxRateSnapshot:=1
		End if 
		$res.insuranceStatusAtBooking:=$complianceSnap.insuranceStatus
		$res.registrationStatusAtBooking:=$complianceSnap.registrationStatus
		If ($token#"")
			$res.requestToken:=$token
		End if 
		If ($payload.notes#Null)
			$res.notes:=String($payload.notes)
		End if 
		$res.versionStamp:=$res.versionStamp+1

		var $saveSt : Object
		$saveSt:=$res.save(dk auto merge)
		If (Not(Bool($saveSt.success)))
			$isStale:=True
			$failReason:="Concurrent lock conflict while saving reservation "+$res.resRef+"."
			throw(15; $failReason)
		End if 

		If ($targetStatus="Reserved")
			var $mv : 4D.Entity
			$mv:=ds.VesselMovement.new()
			$mv.vessel:=$vessel
			$mv.reservation:=$res
			$mv.toBerth:=$berth
			$mv.movementKind:="BerthAssignment"
			$mv.occurredDate:=$startDate
			$mv.occurredTime:="12:00"
			$mv.recordedBy:=($payload.recordedBy#Null) ? String($payload.recordedBy) : "Marina Office"
			$mv.notes:="Reserved berth "+$berth.code+" ("+$res.resRef+")"
			var $mvSt : Object
			$mvSt:=$mv.save()
			If (Not(Bool($mvSt.success)))
				$failReason:="Could not record BerthAssignment movement."
				throw(16; $failReason)
			End if 
		End if 

		$savedID:=$res.ID
		$savedRef:=$res.resRef
		$savedBerthCode:=$berth.code
		$savedVersion:=$res.versionStamp

		ds.validateTransaction()
	Catch
		ds.cancelTransaction()
		return New object(\
			"ok"; False; \
			"staleConflict"; $isStale; \
			"error"; ($failReason#"") ? $failReason : Last errors[0].message\
		)
	End try

	return New object(\
		"ok"; True; \
		"idempotentReplay"; False; \
		"reservationID"; $savedID; \
		"resRef"; $savedRef; \
		"berthCode"; $savedBerthCode; \
		"versionStamp"; $savedVersion; \
		"compliance"; $complianceSnap\
	)

Function recordArrival($reservationID : Integer; $arrDate : Date; $arrTime : Text; $officer : Text) : Object
	var $fmt : cs.FormatUtil
	$fmt:=cs.FormatUtil.new()
	var $failReason : Text
	$failReason:=""
	var $compliance : Object

	ds.startTransaction()
	Try
		var $res : cs.ReservationEntity
		$res:=ds.Reservation.get($reservationID)
		If ($res=Null)
			$failReason:="Reservation not found."
			throw(20; $failReason)
		End if 
		If ($res.resStatus="Arrived")
			$failReason:="Vessel has already been marked Arrived on "+$res.resRef+"."
			throw(21; $failReason)
		End if 
		If ($res.resStatus#"Reserved")
			$failReason:="Only Reserved bookings can check in (current status: "+$res.resStatus+")."
			throw(22; $failReason)
		End if 
		If (($res.vessel=Null) || ($res.berth=Null))
			$failReason:="Reservation requires both an assigned vessel and berth."
			throw(23; $failReason)
		End if 

		var $effectiveDate : Date
		$effectiveDate:=($arrDate=!00-00-00!) ? $res.startDate : $arrDate
		var $effectiveTime : Text
		$effectiveTime:=($arrTime="") ? "14:00" : $arrTime
		var $who : Text
		$who:=($officer="") ? "Harbourmaster" : $officer

		var $safetySvc : cs.SafetyService
		$safetySvc:=cs.SafetyService.new()
		$compliance:=$safetySvc.bookingCompliance($res.vessel; $effectiveDate)

		$res.resStatus:="Arrived"
		$res.actualArrivalDate:=$effectiveDate
		$res.actualArrivalTime:=$effectiveTime
		$res.versionStamp:=$res.versionStamp+1
		var $st : Object
		$st:=$res.save()
		If (Not(Bool($st.success)))
			$failReason:="Failed saving arrival transition."
			throw(24; $failReason)
		End if 

		var $mv : 4D.Entity
		$mv:=ds.VesselMovement.new()
		$mv.vessel:=$res.vessel
		$mv.reservation:=$res
		$mv.toBerth:=$res.berth
		$mv.movementKind:="Arrival"
		$mv.occurredDate:=$effectiveDate
		$mv.occurredTime:=$effectiveTime
		$mv.recordedBy:=$who
		$mv.notes:="Arrived onto berth "+$res.berth.code+". "+$compliance.summaryBanner
		var $mvSt : Object
		$mvSt:=$mv.save()
		If (Not(Bool($mvSt.success)))
			$failReason:="Failed recording arrival movement history."
			throw(25; $failReason)
		End if 

		ds.validateTransaction()
	Catch
		ds.cancelTransaction()
		return New object("ok"; False; "error"; ($failReason#"") ? $failReason : Last errors[0].message)
	End try

	return New object(\
		"ok"; True; \
		"reservationID"; $reservationID; \
		"status"; "Arrived"; \
		"compliance"; $compliance\
	)

Function moveBerth($reservationID : Integer; $targetBerthID : Integer; $moveDate : Date; $moveTime : Text; $margins : Object; $officer : Text; $reason : Text) : Object
	var $failReason : Text
	$failReason:=""
	var $oldCode; $newCode : Text

	ds.startTransaction()
	Try
		var $res : cs.ReservationEntity
		$res:=ds.Reservation.get($reservationID)
		If ($res=Null)
			$failReason:="Reservation not found."
			throw(30; $failReason)
		End if 
		If (($res.resStatus#"Arrived") && ($res.resStatus#"Reserved"))
			$failReason:="Cannot move berth for reservation in status "+$res.resStatus+"."
			throw(31; $failReason)
		End if 
		var $targetBerth : cs.BerthEntity
		$targetBerth:=ds.Berth.get($targetBerthID)
		If ($targetBerth=Null)
			$failReason:="Target berth not found."
			throw(32; $failReason)
		End if 
		If (($res.berth#Null) && ($res.berth.ID=$targetBerth.ID))
			$failReason:="Vessel is already assigned to berth "+$targetBerth.code+"."
			throw(33; $failReason)
		End if 

		var $m : Object
		If ($margins#Null)
			$m:=This.normalizeMargins($margins)
		Else 
			$m:=New object("lengthM"; $res.marginLengthM; "beamM"; $res.marginBeamM; "draftM"; $res.marginDraftM)
		End if 

		var $checkStart : Date
		$checkStart:=($moveDate=!00-00-00!) ? $res.startDate : $moveDate
		If ($checkStart>=$res.endDate)
			$checkStart:=$res.startDate
		End if 

		var $eval : Object
		$eval:=This.evaluateBerth($res.vessel; $targetBerth; $checkStart; $res.endDate; $m; $res.ID)
		If (Not(Bool($eval.suitable)))
			$failReason:="Cannot move to "+$targetBerth.code+": "+String($eval.reasonText)
			throw(34; $failReason)
		End if 

		var $prevBerth : cs.BerthEntity
		$prevBerth:=$res.berth
		$oldCode:=($prevBerth#Null) ? $prevBerth.code : "Sea"
		$newCode:=$targetBerth.code

		$res.berth:=$targetBerth
		$res.quotedDailyGBP:=$targetBerth.dailyRateGBP
		$res.versionStamp:=$res.versionStamp+1
		var $st : Object
		$st:=$res.save()
		If (Not(Bool($st.success)))
			$failReason:="Failed updating reservation berth."
			throw(35; $failReason)
		End if 

		var $mv : 4D.Entity
		$mv:=ds.VesselMovement.new()
		$mv.vessel:=$res.vessel
		$mv.reservation:=$res
		If ($prevBerth#Null)
			$mv.fromBerth:=$prevBerth
		End if 
		$mv.toBerth:=$targetBerth
		$mv.movementKind:="BerthMove"
		$mv.occurredDate:=($moveDate=!00-00-00!) ? $res.startDate : $moveDate
		$mv.occurredTime:=($moveTime="") ? "11:00" : $moveTime
		$mv.recordedBy:=($officer="") ? "Harbourmaster" : $officer
		$mv.notes:="Moved from "+$oldCode+" to "+$newCode+(($reason#"") ? (" — "+$reason) : "")
		var $mvSt : Object
		$mvSt:=$mv.save()
		If (Not(Bool($mvSt.success)))
			$failReason:="Failed appending BerthMove history."
			throw(36; $failReason)
		End if 

		ds.validateTransaction()
	Catch
		ds.cancelTransaction()
		return New object("ok"; False; "error"; ($failReason#"") ? $failReason : Last errors[0].message)
	End try

	return New object("ok"; True; "fromBerth"; $oldCode; "toBerth"; $newCode)

Function recordDeparture($reservationID : Integer; $depDate : Date; $depTime : Text; $officer : Text; $overrideBy : Text; $overrideReason : Text) : Object
	var $failReason : Text
	$failReason:=""
	var $blockedByHold : Boolean
	$blockedByHold:=False
	var $holdReasons : Collection
	$holdReasons:=New collection
	var $usedOverride : Boolean
	$usedOverride:=False
	var $actualNights : Integer
	$actualNights:=0

	ds.startTransaction()
	Try
		var $res : cs.ReservationEntity
		$res:=ds.Reservation.get($reservationID)
		If ($res=Null)
			$failReason:="Reservation not found."
			throw(40; $failReason)
		End if 
		If ($res.resStatus="Departed")
			$failReason:="Vessel has already departed on "+$res.resRef+"."
			throw(41; $failReason)
		End if 
		If ($res.resStatus#"Arrived")
			$failReason:="Vessel must be in Arrived status before recording departure (current: "+$res.resStatus+")."
			throw(42; $failReason)
		End if 

		var $effectiveDep : Date
		$effectiveDep:=($depDate=!00-00-00!) ? $res.endDate : $depDate
		var $effectiveTime : Text
		$effectiveTime:=($depTime="") ? "10:30" : $depTime
		var $who : Text
		$who:=($officer="") ? "Harbourmaster" : $officer

		// Enforce mandatory safety + customer account hold check inside commit transaction
		var $holdCheck : Object
		$holdCheck:=$res.vessel.departureHoldCheck($effectiveDep)
		If (Bool($holdCheck.blocked))
			$holdReasons:=$holdCheck.reasons
			If (($overrideBy="") || (Length($overrideReason)<8))
				$blockedByHold:=True
				$failReason:="Departure blocked by unresolved holds: "+String($holdCheck.summary)+". Authorised override officer and reason (>=8 chars) required."
				throw(43; $failReason)
			End if 
			$usedOverride:=True
			$res.departureOverrideBy:=$overrideBy
			$res.departureOverrideReason:=$overrideReason

			var $ovMv : 4D.Entity
			$ovMv:=ds.VesselMovement.new()
			$ovMv.vessel:=$res.vessel
			$ovMv.reservation:=$res
			If ($res.berth#Null)
				$ovMv.fromBerth:=$res.berth
			End if 
			$ovMv.movementKind:="AuthorisedDepartureOverride"
			$ovMv.occurredDate:=$effectiveDep
			$ovMv.occurredTime:=$effectiveTime
			$ovMv.recordedBy:=$overrideBy
			$ovMv.notes:="Authorised override ("+$overrideReason+") clearing holds: "+String($holdCheck.summary)
			var $ovSt : Object
			$ovSt:=$ovMv.save()
			If (Not(Bool($ovSt.success)))
				$failReason:="Failed recording AuthorisedDepartureOverride audit entry."
				throw(44; $failReason)
			End if 
		End if 

		var $arrBase : Date
		$arrBase:=($res.actualArrivalDate#!00-00-00!) ? $res.actualArrivalDate : $res.startDate
		$actualNights:=$effectiveDep-$arrBase
		If ($actualNights<1)
			$actualNights:=1
		End if 

		$res.resStatus:="Departed"
		$res.actualDepartureDate:=$effectiveDep
		$res.actualDepartureTime:=$effectiveTime
		$res.versionStamp:=$res.versionStamp+1
		var $st : Object
		$st:=$res.save()
		If (Not(Bool($st.success)))
			$failReason:="Failed updating reservation departure state."
			throw(45; $failReason)
		End if 

		var $depMv : 4D.Entity
		$depMv:=ds.VesselMovement.new()
		$depMv.vessel:=$res.vessel
		$depMv.reservation:=$res
		If ($res.berth#Null)
			$depMv.fromBerth:=$res.berth
		End if 
		$depMv.movementKind:="Departure"
		$depMv.occurredDate:=$effectiveDep
		$depMv.occurredTime:=$effectiveTime
		$depMv.recordedBy:=$who
		$depMv.notes:="Departed berth "+$res.berthCode+" after "+String($actualNights)+" night(s) actual stay."
		var $depSt : Object
		$depSt:=$depMv.save()
		If (Not(Bool($depSt.success)))
			$failReason:="Failed recording Departure movement."
			throw(46; $failReason)
		End if 

		// Ensure actual stay berthage charge exists if Visitor stay not yet charged
		If ($res.resKind="Visitor")
			var $existingTx : 4D.EntitySelection
			$existingTx:=ds.ServiceTransaction.query("reservationID = :1 and chargeKind = :2"; $res.ID; "Berthage")
			If ($existingTx.length=0)
				var $billSvc : cs.BillingService
				$billSvc:=cs.BillingService.new()
				var $txRes : Object
				$txRes:=$billSvc.recordChargeInCurrentTx(New object(\
					"vesselID"; $res.vessel.ID; \
					"ownerID"; $res.vessel.ownerID; \
					"reservationID"; $res.ID; \
					"chargeKind"; "Berthage"; \
					"description"; "Visitor berthage "+$res.berthCode+" ("+$res.resRef+", "+String($actualNights)+" nights)"; \
					"serviceDate"; $effectiveDep; \
					"qty"; $actualNights; \
					"unitLabel"; "nights"; \
					"unitPriceGBP"; $res.quotedDailyGBP; \
					"vatRatePct"; 20\
				))
				If (Not(Bool($txRes.ok)))
					$failReason:=String($txRes.error)
					throw(47; $failReason)
				End if 
			End if 
		End if 

		ds.validateTransaction()
	Catch
		ds.cancelTransaction()
		return New object(\
			"ok"; False; \
			"blockedByHold"; $blockedByHold; \
			"holdReasons"; $holdReasons; \
			"error"; ($failReason#"") ? $failReason : Last errors[0].message\
		)
	End try

	return New object(\
		"ok"; True; \
		"reservationID"; $reservationID; \
		"status"; "Departed"; \
		"actualStayNights"; $actualNights; \
		"overrideRecorded"; $usedOverride\
	)
