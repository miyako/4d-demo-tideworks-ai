// YardService.4dm — Boatyard lift-out, wash-bay, hardstanding, winter storage capacity, and work-order lifecycle

Class constructor()

Function nextYardRef() : Text
	var $fmt : cs.FormatUtil
	$fmt:=cs.FormatUtil.new()
	var $maxNum : Integer
	$maxNum:=0
	var $all : 4D.EntitySelection
	$all:=ds.YardBooking.all()
	var $b : 4D.Entity
	For each ($b; $all)
		If (Position("YRD-2027-"; $b.bookingRef)=1)
			var $n : Integer
			$n:=Num(Substring($b.bookingRef; 10))
			If ($n>$maxNum)
				$maxNum:=$n
			End if 
		End if 
	End for each 
	return "YRD-2027-"+$fmt.pad4($maxNum+1)

Function nextWorkOrderRef() : Text
	var $fmt : cs.FormatUtil
	$fmt:=cs.FormatUtil.new()
	var $maxNum : Integer
	$maxNum:=0
	var $all : 4D.EntitySelection
	$all:=ds.WorkOrder.all()
	var $w : cs.WorkOrderEntity
	For each ($w; $all)
		If (Position("WO-2027-"; $w.woRef)=1)
			var $n : Integer
			$n:=Num(Substring($w.woRef; 9))
			If ($n>$maxNum)
				$maxNum:=$n
			End if 
		End if 
	End for each 
	return "WO-2027-"+$fmt.pad4($maxNum+1)

Function bookingsOverlap($aStartDate : Date; $aEndDate : Date; $aStartHr : Integer; $aEndHr : Integer; $bStartDate : Date; $bEndDate : Date; $bStartHr : Integer; $bEndHr : Integer) : Boolean
	var $epoch : Date
	$epoch:=Add to date(!00-00-00!; 2020; 1; 1)
	var $a0; $a1; $b0; $b1 : Real
	$a0:=(($aStartDate-$epoch)*24)+$aStartHr
	$a1:=(($aEndDate-$epoch)*24)+$aEndHr
	$b0:=(($bStartDate-$epoch)*24)+$bStartHr
	$b1:=(($bEndDate-$epoch)*24)+$bEndHr
	return (($a0<$b1) && ($a1>$b0))

Function evaluateYardSlot($vessel : cs.VesselEntity; $resource : 4D.Entity; $bookingDate : Date; $endDate : Date; $startHour : Integer; $endHour : Integer; $contractor : 4D.Entity; $excludeID : Integer) : Object
	var $fmt : cs.FormatUtil
	$fmt:=cs.FormatUtil.new()
	var $reasons : Collection
	$reasons:=New collection

	If (Not(Bool($resource.active)))
		$reasons.push("Yard resource "+$resource.code+" is out of service")
	End if 
	If (($resource.maxTonnes>0) && ($vessel.displacementTonnes>$resource.maxTonnes))
		$reasons.push("Vessel displacement "+$fmt.numText($vessel.displacementTonnes; 1)+"t exceeds "+$resource.code+" limit "+$fmt.numText($resource.maxTonnes; 1)+"t")
	End if 
	If (($resource.maxLengthM>0) && ($vessel.lengthM>$resource.maxLengthM))
		$reasons.push("Vessel LOA "+$fmt.numText($vessel.lengthM; 1)+"m exceeds "+$resource.code+" limit "+$fmt.numText($resource.maxLengthM; 1)+"m")
	End if 
	If (($resource.maxBeamM>0) && ($vessel.beamM>$resource.maxBeamM))
		$reasons.push("Vessel beam "+$fmt.numText($vessel.beamM; 1)+"m exceeds "+$resource.code+" width "+$fmt.numText($resource.maxBeamM; 1)+"m")
	End if 

	If ($contractor#Null)
		If (Not(Bool($contractor.active)))
			$reasons.push("Contractor "+$contractor.name+" is inactive")
		End if 
		If (($contractor.liabilityInsuranceExpiry=Null) || ($contractor.liabilityInsuranceExpiry=!00-00-00!) || ($contractor.liabilityInsuranceExpiry<$bookingDate))
			$reasons.push("Contractor "+$contractor.name+" public liability insurance expired ("+$fmt.isoDate($contractor.liabilityInsuranceExpiry)+")")
		End if 
	End if 

	// Concurrent slot capacity check
	var $activeStates : Collection
	$activeStates:=New collection("Scheduled"; "InProgress")
	var $candidates : 4D.EntitySelection
	If ($excludeID>0)
		$candidates:=ds.YardBooking.query("resourceID = :1 and ID # :2 and yardStatus in :3 and bookingDate <= :4 and endDate >= :5"; \
			$resource.ID; $excludeID; $activeStates; $endDate; $bookingDate)
	Else 
		$candidates:=ds.YardBooking.query("resourceID = :1 and yardStatus in :2 and bookingDate <= :3 and endDate >= :4"; \
			$resource.ID; $activeStates; $endDate; $bookingDate)
	End if 

	var $concurrentCount : Integer
	$concurrentCount:=0
	var $conflictRefs : Collection
	$conflictRefs:=New collection
	var $yb : 4D.Entity
	For each ($yb; $candidates)
		If (This.bookingsOverlap($bookingDate; $endDate; $startHour; $endHour; $yb.bookingDate; $yb.endDate; $yb.startHour; $yb.endHour))
			$concurrentCount:=$concurrentCount+1
			var $cVessel : Text
			$cVessel:=($yb.vessel#Null) ? $yb.vessel.name : "Vessel"
			$conflictRefs.push($yb.bookingRef+" ("+$cVessel+" "+String($yb.startHour)+":00-"+String($yb.endHour)+":00)")
		End if 
	End for each 

	var $capacityBlocked : Boolean
	$capacityBlocked:=False
	var $suggestedSlot : Text
	$suggestedSlot:=""
	If ($concurrentCount>=$resource.slotCapacity)
		$capacityBlocked:=True
		$reasons.push($resource.name+" ("+$resource.code+") at full capacity ("+String($concurrentCount)+"/"+String($resource.slotCapacity)+"): committed to "+$conflictRefs.join(", "))
		// Offer next open 2-hour window on same day or next day
		var $dur : Integer
		$dur:=($endHour>$startHour) ? ($endHour-$startHour) : 2
		var $tryHr : Integer
		For ($tryHr; 8; 16; 2)
			If ($suggestedSlot="")
				var $probeCount : Integer
				$probeCount:=0
				For each ($yb; $candidates)
					If (This.bookingsOverlap($bookingDate; $bookingDate; $tryHr; ($tryHr+$dur); $yb.bookingDate; $yb.endDate; $yb.startHour; $yb.endHour))
						$probeCount:=$probeCount+1
					End if 
				End for each 
				If ($probeCount<$resource.slotCapacity)
					$suggestedSlot:=$fmt.isoDate($bookingDate)+" "+String($tryHr)+":00-"+String($tryHr+$dur)+":00"
				End if 
			End if 
		End for 
		If ($suggestedSlot="")
			$suggestedSlot:=$fmt.isoDate(Add to date($bookingDate; 0; 0; 1))+" 09:00-"+String(9+$dur)+":00"
		End if 
	End if 

	return New object(\
		"available"; ($reasons.length=0); \
		"capacityBlocked"; $capacityBlocked; \
		"concurrentCount"; $concurrentCount; \
		"slotCapacity"; $resource.slotCapacity; \
		"reasons"; $reasons; \
		"reasonText"; ($reasons.length=0) ? ("Slot open ("+String($concurrentCount)+"/"+String($resource.slotCapacity)+" committed)") : $reasons.join("; "); \
		"suggestedSlot"; $suggestedSlot\
	)

Function scheduleYardBooking($payload : Object) : Object
	var $fmt : cs.FormatUtil
	$fmt:=cs.FormatUtil.new()

	var $token : Text
	$token:=($payload.requestToken#Null) ? String($payload.requestToken) : ""
	If ($token#"")
		var $dupSel : 4D.EntitySelection
		$dupSel:=ds.YardBooking.query("requestToken = :1"; $token)
		If ($dupSel.length>0)
			var $dup : 4D.Entity
			$dup:=$dupSel.first()
			return New object("ok"; True; "idempotentReplay"; True; "yardBookingID"; $dup.ID; "bookingRef"; $dup.bookingRef)
		End if 
	End if 

	var $vesselID; $resourceID; $contractorID : Integer
	$vesselID:=Num($payload.vesselID)
	$resourceID:=Num($payload.resourceID)
	$contractorID:=($payload.contractorID#Null) ? Num($payload.contractorID) : 0

	var $bDate; $eDate : Date
	$bDate:=$fmt.parseDate($payload.bookingDate)
	$eDate:=($payload.endDate#Null) ? $fmt.parseDate($payload.endDate) : $bDate
	If ($eDate=!00-00-00!)
		$eDate:=$bDate
	End if 
	If (($bDate=!00-00-00!) || ($eDate<$bDate))
		return New object("ok"; False; "error"; "Invalid yard booking dates.")
	End if 

	var $startHr; $endHr : Integer
	$startHr:=($payload.startHour#Null) ? Num($payload.startHour) : 9
	$endHr:=($payload.endHour#Null) ? Num($payload.endHour) : 11
	If (($bDate=$eDate) && ($endHr<=$startHr))
		return New object("ok"; False; "error"; "End hour must be after start hour.")
	End if 

	var $failReason; $suggested : Text
	$failReason:=""
	$suggested:=""
	var $capBlocked : Boolean
	$capBlocked:=False
	var $savedID : Integer
	var $savedRef : Text

	ds.startTransaction()
	Try
		var $vessel : cs.VesselEntity
		$vessel:=ds.Vessel.get($vesselID)
		var $resource : 4D.Entity
		$resource:=ds.YardResource.get($resourceID)
		If (($vessel=Null) || ($resource=Null))
			$failReason:="Vessel or yard resource not found."
			throw(50; $failReason)
		End if 
		var $contractor : 4D.Entity
		$contractor:=($contractorID>0) ? ds.Contractor.get($contractorID) : Null

		var $eval : Object
		$eval:=This.evaluateYardSlot($vessel; $resource; $bDate; $eDate; $startHr; $endHr; $contractor; 0)
		If (Not(Bool($eval.available)))
			$capBlocked:=Bool($eval.capacityBlocked)
			$suggested:=String($eval.suggestedSlot)
			$failReason:=String($eval.reasonText)
			throw(51; $failReason)
		End if 

		var $yb : 4D.Entity
		$yb:=ds.YardBooking.new()
		$yb.bookingRef:=This.nextYardRef()
		$yb.requestToken:=$token
		$yb.vessel:=$vessel
		$yb.resource:=$resource
		If ($contractor#Null)
			$yb.contractor:=$contractor
		End if 
		$yb.serviceKind:=($payload.serviceKind#Null) ? String($payload.serviceKind) : "LiftOut"
		$yb.yardStatus:="Scheduled"
		$yb.bookingDate:=$bDate
		$yb.endDate:=$eDate
		$yb.startHour:=$startHr
		$yb.endHour:=$endHr
		$yb.vesselTonnesSnapshot:=$vessel.displacementTonnes
		$yb.notes:=($payload.notes#Null) ? String($payload.notes) : ""

		var $st : Object
		$st:=$yb.save()
		If (Not(Bool($st.success)))
			$failReason:="Could not save yard booking."
			throw(52; $failReason)
		End if 

		$savedID:=$yb.ID
		$savedRef:=$yb.bookingRef
		ds.validateTransaction()
	Catch
		ds.cancelTransaction()
		return New object(\
			"ok"; False; \
			"capacityBlocked"; $capBlocked; \
			"suggestedSlot"; $suggested; \
			"error"; ($failReason#"") ? $failReason : Last errors[0].message\
		)
	End try

	return New object(\
		"ok"; True; \
		"idempotentReplay"; False; \
		"yardBookingID"; $savedID; \
		"bookingRef"; $savedRef\
	)

Function completeYardBooking($yardBookingID : Integer; $officer : Text) : Object
	var $failReason : Text
	$failReason:=""
	ds.startTransaction()
	Try
		var $yb : 4D.Entity
		$yb:=ds.YardBooking.get($yardBookingID)
		If ($yb=Null)
			$failReason:="Yard booking not found."
			throw(55; $failReason)
		End if 
		If ($yb.yardStatus="Completed")
			$failReason:="Yard booking "+$yb.bookingRef+" is already completed."
			throw(56; $failReason)
		End if 
		$yb.yardStatus:="Completed"
		var $st : Object
		$st:=$yb.save()
		If (Not(Bool($st.success)))
			$failReason:="Failed saving yard completion."
			throw(57; $failReason)
		End if 

		If (($yb.serviceKind="LiftOut") || ($yb.serviceKind="Relaunch"))
			var $mv : 4D.Entity
			$mv:=ds.VesselMovement.new()
			$mv.vessel:=$yb.vessel
			$mv.movementKind:=($yb.serviceKind="LiftOut") ? "YardHaulOut" : "YardLaunch"
			$mv.occurredDate:=$yb.bookingDate
			$mv.occurredTime:=String($yb.startHour)+":00"
			$mv.recordedBy:=($officer="") ? "Yard Manager" : $officer
			$mv.notes:=$yb.serviceKind+" completed via "+$yb.resource.code+" ("+$yb.bookingRef+")"
			var $mvSt : Object
			$mvSt:=$mv.save()
			If (Not(Bool($mvSt.success)))
				$failReason:="Failed recording yard movement."
				throw(58; $failReason)
			End if 
		End if 

		// Create billable ServiceTransaction for completed yard service
		var $billSvc : cs.BillingService
		$billSvc:=cs.BillingService.new()
		var $qty : Real
		$qty:=1
		If (($yb.serviceKind="Hardstanding") || ($yb.serviceKind="WinterStorage"))
			var $days : Integer
			$days:=($yb.endDate-$yb.bookingDate)
			$qty:=($days>0) ? $days : 1
		End if 
		var $chargeKind : Text
		$chargeKind:=($yb.serviceKind="WinterStorage") ? "WinterStorage" : "YardService"
		var $txRes : Object
		$txRes:=$billSvc.recordChargeInCurrentTx(New object(\
			"vesselID"; $yb.vessel.ID; \
			"ownerID"; $yb.vessel.ownerID; \
			"yardBookingID"; $yb.ID; \
			"chargeKind"; $chargeKind; \
			"description"; $yb.serviceKind+" on "+$yb.resource.name+" ("+$yb.bookingRef+")"; \
			"serviceDate"; $yb.bookingDate; \
			"qty"; $qty; \
			"unitLabel"; $yb.resource.billingUnit; \
			"unitPriceGBP"; $yb.resource.unitPriceGBP; \
			"vatRatePct"; 20\
		))
		If (Not(Bool($txRes.ok)))
			$failReason:=String($txRes.error)
			throw(59; $failReason)
		End if 

		ds.validateTransaction()
	Catch
		ds.cancelTransaction()
		return New object("ok"; False; "error"; ($failReason#"") ? $failReason : Last errors[0].message)
	End try
	return New object("ok"; True; "yardBookingID"; $yardBookingID; "status"; "Completed")

Function createWorkOrder($payload : Object) : Object
	var $fmt : cs.FormatUtil
	$fmt:=cs.FormatUtil.new()
	var $failReason : Text
	$failReason:=""
	var $savedID : Integer
	var $savedRef : Text

	ds.startTransaction()
	Try
		var $vessel : cs.VesselEntity
		$vessel:=ds.Vessel.get(Num($payload.vesselID))
		If ($vessel=Null)
			$failReason:="Vessel is required to open a work order."
			throw(60; $failReason)
		End if 
		var $title : Text
		$title:=($payload.title#Null) ? String($payload.title) : ""
		If ($title="")
			$failReason:="Work order title is required."
			throw(61; $failReason)
		End if 

		var $wo : cs.WorkOrderEntity
		$wo:=ds.WorkOrder.new()
		$wo.woRef:=This.nextWorkOrderRef()
		$wo.vessel:=$vessel
		If (($payload.contractorID#Null) && (Num($payload.contractorID)>0))
			var $con : 4D.Entity
			$con:=ds.Contractor.get(Num($payload.contractorID))
			If ($con#Null)
				$wo.contractor:=$con
			End if 
		End if 
		If (($payload.yardBookingID#Null) && (Num($payload.yardBookingID)>0))
			var $yb : 4D.Entity
			$yb:=ds.YardBooking.get(Num($payload.yardBookingID))
			If ($yb#Null)
				$wo.yardBooking:=$yb
			End if 
		End if 
		$wo.title:=$title
		$wo.tradeCategory:=($payload.tradeCategory#Null) ? String($payload.tradeCategory) : "Mechanical"
		$wo.woStatus:="Draft"
		$wo.estimateGBP:=0
		$wo.openedDate:=($payload.openedDate#Null) ? $fmt.parseDate($payload.openedDate) : cs.SafetyService.new().defaultRefDate()
		$wo.progressNotes:=($payload.progressNotes#Null) ? String($payload.progressNotes) : "Work order opened."

		var $st : Object
		$st:=$wo.save()
		If (Not(Bool($st.success)))
			$failReason:="Could not save work order."
			throw(62; $failReason)
		End if 

		var $runningEst : Real
		$runningEst:=0
		If ($payload.lines#Null)
			var $lnObj : Object
			For each ($lnObj; $payload.lines)
				var $qty; $unitCost; $lineTot : Real
				$qty:=Num($lnObj.qty)
				$unitCost:=Num($lnObj.unitCostGBP)
				If (($qty<=0) || ($unitCost<0))
					$failReason:="Work order line quantity must be > 0 and unit cost >= 0."
					throw(63; $failReason)
				End if 
				$lineTot:=Round(($qty*$unitCost); 2)
				var $ln : 4D.Entity
				$ln:=ds.WorkOrderLine.new()
				$ln.workOrder:=$wo
				$ln.lineKind:=($lnObj.lineKind#Null) ? String($lnObj.lineKind) : "Labour"
				$ln.itemCode:=($lnObj.itemCode#Null) ? String($lnObj.itemCode) : "LAB-STD"
				$ln.description:=String($lnObj.description)
				$ln.qty:=$qty
				$ln.unitCostGBP:=$unitCost
				$ln.lineTotalGBP:=$lineTot
				var $lnSt : Object
				$lnSt:=$ln.save()
				If (Not(Bool($lnSt.success)))
					$failReason:="Failed saving work order line."
					throw(64; $failReason)
				End if 
				$runningEst:=Round(($runningEst+$lineTot); 2)
			End for each 
		End if 

		If ($runningEst>0)
			$wo.estimateGBP:=$runningEst
			$wo.woStatus:="Estimated"
			var $st2 : Object
			$st2:=$wo.save()
			If (Not(Bool($st2.success)))
				$failReason:="Failed updating work order estimate."
				throw(65; $failReason)
			End if 
		End if 

		$savedID:=$wo.ID
		$savedRef:=$wo.woRef
		ds.validateTransaction()
	Catch
		ds.cancelTransaction()
		return New object("ok"; False; "error"; ($failReason#"") ? $failReason : Last errors[0].message)
	End try

	return New object("ok"; True; "workOrderID"; $savedID; "woRef"; $savedRef)

Function addWorkOrderLine($woID : Integer; $linePayload : Object) : Object
	var $failReason : Text
	$failReason:=""
	var $newTotal : Real
	$newTotal:=0
	ds.startTransaction()
	Try
		var $wo : cs.WorkOrderEntity
		$wo:=ds.WorkOrder.get($woID)
		If ($wo=Null)
			$failReason:="Work order not found."
			throw(66; $failReason)
		End if 
		If (($wo.woStatus="SignedOff") || ($wo.woStatus="Invoiced") || ($wo.woStatus="Cancelled"))
			$failReason:="Cannot add labour/parts after work order is "+$wo.woStatus+"."
			throw(67; $failReason)
		End if 
		var $qty; $unitCost : Real
		$qty:=Num($linePayload.qty)
		$unitCost:=Num($linePayload.unitCostGBP)
		If (($qty<=0) || ($unitCost<0))
			$failReason:="Quantity must be > 0 and unit cost >= 0."
			throw(68; $failReason)
		End if 

		var $ln : 4D.Entity
		$ln:=ds.WorkOrderLine.new()
		$ln.workOrder:=$wo
		$ln.lineKind:=($linePayload.lineKind#Null) ? String($linePayload.lineKind) : "Labour"
		$ln.itemCode:=($linePayload.itemCode#Null) ? String($linePayload.itemCode) : "LAB-01"
		$ln.description:=String($linePayload.description)
		$ln.qty:=$qty
		$ln.unitCostGBP:=$unitCost
		$ln.lineTotalGBP:=Round(($qty*$unitCost); 2)
		var $stLn : Object
		$stLn:=$ln.save()
		If (Not(Bool($stLn.success)))
			$failReason:="Failed saving work order line."
			throw(69; $failReason)
		End if 

		$newTotal:=$wo.recalculateEstimate()
		$wo.estimateGBP:=$newTotal
		If ($wo.woStatus="Draft")
			$wo.woStatus:="Estimated"
		End if 
		var $stWo : Object
		$stWo:=$wo.save()
		If (Not(Bool($stWo.success)))
			$failReason:="Failed updating work order total."
			throw(70; $failReason)
		End if 
		ds.validateTransaction()
	Catch
		ds.cancelTransaction()
		return New object("ok"; False; "error"; ($failReason#"") ? $failReason : Last errors[0].message)
	End try
	return New object("ok"; True; "estimateGBP"; $newTotal)

Function transitionWorkOrder($woID : Integer; $targetStatus : Text; $actor : Text; $note : Text; $actionDate : Date) : Object
	var $failReason : Text
	$failReason:=""
	var $effectiveDate : Date
	$effectiveDate:=($actionDate=!00-00-00!) ? cs.SafetyService.new().defaultRefDate() : $actionDate
	var $who : Text
	$who:=($actor="") ? "Maintenance Coordinator" : $actor
	var $generatedTxRef : Text
	$generatedTxRef:=""

	ds.startTransaction()
	Try
		var $wo : cs.WorkOrderEntity
		$wo:=ds.WorkOrder.get($woID)
		If ($wo=Null)
			$failReason:="Work order not found."
			throw(71; $failReason)
		End if 

		var $cur : Text
		$cur:=$wo.woStatus
		var $valid : Boolean
		$valid:=False
		Case of 
			: (($cur="Draft") && ($targetStatus="Estimated"))
				$valid:=True
			: ((($cur="Draft") || ($cur="Estimated")) && ($targetStatus="Approved"))
				$valid:=True
			: (($cur="Approved") && ($targetStatus="InProgress"))
				$valid:=True
			: ((($cur="Approved") || ($cur="InProgress")) && ($targetStatus="SignedOff"))
				$valid:=True
			: ((($cur="Draft") || ($cur="Estimated") || ($cur="Approved") || ($cur="InProgress")) && ($targetStatus="Cancelled"))
				$valid:=True
		End case 

		If (Not($valid))
			$failReason:="Invalid work order transition from "+$cur+" to "+$targetStatus+"."
			throw(72; $failReason)
		End if 

		var $recalc : Real
		$recalc:=$wo.recalculateEstimate()
		$wo.estimateGBP:=$recalc
		If ((($targetStatus="Estimated") || ($targetStatus="Approved") || ($targetStatus="SignedOff")) && ($recalc<=0))
			$failReason:="Work order requires at least one positive labour or parts line before "+$targetStatus+"."
			throw(73; $failReason)
		End if 

		$wo.woStatus:=$targetStatus
		If ($targetStatus="Approved")
			$wo.approvedBy:=$who
			$wo.approvedDate:=$effectiveDate
		End if 
		If ($targetStatus="SignedOff")
			$wo.signedOffBy:=$who
			$wo.signedOffDate:=$effectiveDate
		End if 
		If ($note#"")
			$wo.progressNotes:=($wo.progressNotes#"") ? ($wo.progressNotes+"\n"+$note) : $note
		End if 

		var $st : Object
		$st:=$wo.save()
		If (Not(Bool($st.success)))
			$failReason:="Failed saving work order transition."
			throw(74; $failReason)
		End if 

		// Signing off atomically generates billable ServiceTransaction
		If ($targetStatus="SignedOff")
			var $existingTx : 4D.EntitySelection
			$existingTx:=ds.ServiceTransaction.query("workOrderID = :1"; $wo.ID)
			If ($existingTx.length=0)
				var $billSvc : cs.BillingService
				$billSvc:=cs.BillingService.new()
				var $txRes : Object
				$txRes:=$billSvc.recordChargeInCurrentTx(New object(\
					"vesselID"; $wo.vessel.ID; \
					"ownerID"; $wo.vessel.ownerID; \
					"workOrderID"; $wo.ID; \
					"chargeKind"; "WorkOrder"; \
					"description"; "Signed-off work order "+$wo.woRef+": "+$wo.title; \
					"serviceDate"; $effectiveDate; \
					"qty"; 1; \
					"unitLabel"; "job"; \
					"unitPriceGBP"; $recalc; \
					"vatRatePct"; 20\
				))
				If (Not(Bool($txRes.ok)))
					$failReason:=String($txRes.error)
					throw(75; $failReason)
				End if 
				$generatedTxRef:=String($txRes.txRef)
			End if 
		End if 

		ds.validateTransaction()
	Catch
		ds.cancelTransaction()
		return New object("ok"; False; "error"; ($failReason#"") ? $failReason : Last errors[0].message)
	End try

	return New object(\
		"ok"; True; \
		"workOrderID"; $woID; \
		"status"; $targetStatus; \
		"generatedTxRef"; $generatedTxRef\
	)
