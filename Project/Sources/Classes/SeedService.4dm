// SeedService.4dm — Idempotent startup seeding and safeguarded demonstration data reset from Resources/seed/bluehaven.json

Class constructor()

Function ensureSeeded() : Object
	If (ds.Berth.all().length>0)
		return New object("ok"; True; "seeded"; False; "reason"; "Existing database populated ("+String(ds.Berth.all().length)+" berths)")
	End if 
	return This.loadDataset()

Function resetDemoData($confirmedToken : Text) : Object
	If ($confirmedToken#"CONFIRM_BLUEHAVEN_RESET")
		return New object("ok"; False; "error"; "Safeguarded reset requires confirmation token CONFIRM_BLUEHAVEN_RESET.")
	End if 

	Use (Storage)
		If (Storage.systemMaintenance=Null)
			Storage.systemMaintenance:=New shared object("resetInProgress"; True)
		Else 
			Use (Storage.systemMaintenance)
				Storage.systemMaintenance.resetInProgress:=True
			End use 
		End if 
	End use 

	ds.startTransaction()
	Try
		// Drop child tables first, then parents
		ds.InvoiceLine.all().drop()
		ds.ServiceTransaction.all().drop()
		ds.Invoice.all().drop()
		ds.WorkOrderLine.all().drop()
		ds.WorkOrder.all().drop()
		ds.YardBooking.all().drop()
		ds.VesselMovement.all().drop()
		ds.Reservation.all().drop()
		ds.SafetyDocument.all().drop()
		ds.Vessel.all().drop()
		ds.Owner.all().drop()
		ds.Berth.all().drop()
		ds.YardResource.all().drop()
		ds.Contractor.all().drop()
		ds.ApiCache.all().drop()
		ds.validateTransaction()
	Catch
		ds.cancelTransaction()
		Use (Storage.systemMaintenance)
			Storage.systemMaintenance.resetInProgress:=False
		End use 
		return New object("ok"; False; "error"; "Failed clearing tables during reset.")
	End try

	Use (Storage.systemMaintenance)
		Storage.systemMaintenance.resetInProgress:=False
	End use 

	return This.loadDataset()

Function loadDataset() : Object
	var $fmt : cs.FormatUtil
	$fmt:=cs.FormatUtil.new()
	var $seedFile : 4D.File
	$seedFile:=File("/RESOURCES/seed/bluehaven.json")
	If (Not($seedFile.exists))
		return New object("ok"; False; "error"; "Missing Resources/seed/bluehaven.json")
	End if 

	var $data : Object
	$data:=JSON Parse($seedFile.getText())

	var $ownerMap; $vesselMap; $berthMap; $resMap; $yardResMap; $contractorMap; $yardBookMap; $woMap; $invMap : Object
	$ownerMap:=New object
	$vesselMap:=New object
	$berthMap:=New object
	$resMap:=New object
	$yardResMap:=New object
	$contractorMap:=New object
	$yardBookMap:=New object
	$woMap:=New object
	$invMap:=New object

	ds.startTransaction()

	// 1. Owners
	var $oObj : Object
	For each ($oObj; $data.owners)
		var $o : cs.OwnerEntity
		$o:=ds.Owner.new()
		$o.accountCode:=String($oObj.code)
		$o.fullName:=String($oObj.fullName)
		$o.companyName:=String($oObj.companyName)
		$o.email:=String($oObj.email)
		$o.phone:=String($oObj.phone)
		$o.billingAddress:=String($oObj.address)
		$o.countryCode:="GB"
		$o.preferredCurrency:=String($oObj.preferredCurrency)
		$o.accountHold:=Bool($oObj.accountHold)
		$o.accountHoldReason:=String($oObj.accountHoldReason)
		$o.notes:=String($oObj.notes)
		$o.save()
		var $oKey : Text
		$oKey:=$o.accountCode
		$ownerMap[$oKey]:=$o.ID
	End for each 

	// 2. Vessels
	var $vObj : Object
	For each ($vObj; $data.vessels)
		var $v : cs.VesselEntity
		$v:=ds.Vessel.new()
		var $vOwnerKey : Text
		$vOwnerKey:=String($vObj.owner)
		$v.ownerID:=Num($ownerMap[$vOwnerKey])
		$v.name:=String($vObj.name)
		$v.registrationNo:=String($vObj.registrationNo)
		$v.flagState:=String($vObj.flagState)
		$v.hullType:=String($vObj.hullType)
		$v.lengthM:=Num($vObj.lengthM)
		$v.beamM:=Num($vObj.beamM)
		$v.draftM:=Num($vObj.draftM)
		$v.airDraftM:=Num($vObj.airDraftM)
		$v.displacementTonnes:=Num($vObj.displacementTonnes)
		$v.shorePowerReqAmps:=Int(Num($vObj.shorePowerReqAmps))
		$v.insuranceProvider:=String($vObj.insuranceProvider)
		$v.insurancePolicyNo:=String($vObj.insurancePolicyNo)
		$v.insuranceExpiry:=$fmt.parseDate($vObj.insuranceExpiry)
		$v.registrationExpiry:=$fmt.parseDate($vObj.registrationExpiry)
		$v.handlingNotes:=String($vObj.handlingNotes)
		$v.save()
		var $vKey : Text
		$vKey:=$v.registrationNo
		$vesselMap[$vKey]:=$v.ID
	End for each 

	// 3. Berths
	var $bObj : Object
	For each ($bObj; $data.berths)
		var $b : cs.BerthEntity
		$b:=ds.Berth.new()
		$b.code:=String($bObj.code)
		$b.pontoon:=String($bObj.pontoon)
		$b.berthCategory:=String($bObj.berthCategory)
		$b.maxLengthM:=Num($bObj.maxLengthM)
		$b.maxBeamM:=Num($bObj.maxBeamM)
		$b.minDepthM:=Num($bObj.minDepthM)
		$b.maxAirDraftM:=Num($bObj.maxAirDraftM)
		$b.allowMultihull:=Bool($bObj.allowMultihull)
		$b.shorePowerAmps:=Int(Num($bObj.shorePowerAmps))
		$b.hasFreshWater:=Bool($bObj.hasFreshWater)
		$b.accessRestriction:=String($bObj.accessRestriction)
		$b.availableFrom:=$fmt.parseDate($bObj.availableFrom)
		$b.availableTo:=$fmt.parseDate($bObj.availableTo)
		$b.dailyRateGBP:=Num($bObj.dailyRateGBP)
		$b.annualRateGBP:=Num($bObj.annualRateGBP)
		$b.mapX:=Int(Num($bObj.mapX))
		$b.mapY:=Int(Num($bObj.mapY))
		$b.mapW:=Int(Num($bObj.mapW))
		$b.mapH:=Int(Num($bObj.mapH))
		$b.sortOrder:=Int(Num($bObj.sortOrder))
		$b.active:=Bool($bObj.active)
		$b.save()
		var $bKey : Text
		$bKey:=$b.code
		$berthMap[$bKey]:=$b.ID
	End for each 

	// 4. Yard Resources
	var $yrObj : Object
	For each ($yrObj; $data.yardResources)
		var $yr : 4D.Entity
		$yr:=ds.YardResource.new()
		$yr.code:=String($yrObj.code)
		$yr.name:=String($yrObj.name)
		$yr.resourceKind:=String($yrObj.resourceKind)
		$yr.maxTonnes:=Num($yrObj.maxTonnes)
		$yr.maxLengthM:=Num($yrObj.maxLengthM)
		$yr.maxBeamM:=Num($yrObj.maxBeamM)
		$yr.slotCapacity:=Int(Num($yrObj.slotCapacity))
		$yr.unitPriceGBP:=Num($yrObj.unitPriceGBP)
		$yr.billingUnit:=String($yrObj.billingUnit)
		$yr.active:=True
		$yr.save()
		var $yrKey : Text
		$yrKey:=$yr.code
		$yardResMap[$yrKey]:=$yr.ID
	End for each 

	// 5. Contractors
	var $cIdx : Integer
	$cIdx:=1
	var $cObj : Object
	For each ($cObj; $data.contractors)
		var $c : 4D.Entity
		$c:=ds.Contractor.new()
		$c.contractorCode:="CON-"+$fmt.pad4($cIdx)
		$c.name:=String($cObj.name)
		$c.specialty:=String($cObj.specialty)
		$c.contactEmail:=String($cObj.contactEmail)
		$c.phone:=String($cObj.phone)
		$c.liabilityInsuranceExpiry:=$fmt.parseDate($cObj.liabilityInsuranceExpiry)
		$c.hotWorkCertified:=Bool($cObj.hotWorkCertified)
		$c.active:=Bool($cObj.active)
		$c.save()
		var $cKey : Text
		$cKey:=$c.name
		$contractorMap[$cKey]:=$c.ID
		$cIdx:=$cIdx+1
	End for each 

	// 6. Reservations
	var $rObj : Object
	For each ($rObj; $data.reservations)
		var $r : cs.ReservationEntity
		$r:=ds.Reservation.new()
		$r.resRef:=String($rObj.resRef)
		var $rvKey : Text
		$rvKey:=String($rObj.vessel)
		$r.vesselID:=Num($vesselMap[$rvKey])
		var $rbKey : Text
		$rbKey:=String($rObj.berth)
		If (($rbKey#"") && ($berthMap[$rbKey]#Null))
			$r.berthID:=Num($berthMap[$rbKey])
		End if 
		$r.resKind:=String($rObj.resKind)
		$r.resStatus:=String($rObj.resStatus)
		$r.startDate:=$fmt.parseDate($rObj.startDate)
		$r.endDate:=$fmt.parseDate($rObj.endDate)
		$r.actualArrivalDate:=$fmt.parseDate($rObj.actualArrivalDate)
		$r.actualArrivalTime:=($r.actualArrivalDate#!00-00-00!) ? "14:00" : ""
		$r.actualDepartureDate:=$fmt.parseDate($rObj.actualDepartureDate)
		$r.actualDepartureTime:=($r.actualDepartureDate#!00-00-00!) ? "10:30" : ""
		$r.marginLengthM:=Num($rObj.marginLengthM)
		$r.marginBeamM:=Num($rObj.marginBeamM)
		$r.marginDraftM:=Num($rObj.marginDraftM)
		$r.quotedDailyGBP:=Num($rObj.quotedDailyGBP)
		$r.displayCurrency:=String($rObj.displayCurrency)
		$r.fxRateSnapshot:=Num($rObj.fxRateSnapshot)
		$r.insuranceStatusAtBooking:=String($rObj.insuranceStatusAtBooking)
		$r.registrationStatusAtBooking:=String($rObj.registrationStatusAtBooking)
		$r.departureOverrideBy:=String($rObj.departureOverrideBy)
		$r.departureOverrideReason:=String($rObj.departureOverrideReason)
		$r.requestToken:="SEED-"+$r.resRef
		$r.versionStamp:=1
		$r.notes:=String($rObj.notes)
		$r.save()
		var $rKey : Text
		$rKey:=$r.resRef
		$resMap[$rKey]:=$r.ID
	End for each 

	// 7. Vessel Movements
	var $mObj : Object
	For each ($mObj; $data.movements)
		var $mv : cs.VesselMovementEntity
		$mv:=ds.VesselMovement.new()
		var $mvVKey : Text
		$mvVKey:=String($mObj.vessel)
		$mv.vesselID:=Num($vesselMap[$mvVKey])
		var $mvRKey : Text
		$mvRKey:=String($mObj.resRef)
		If (($mvRKey#"") && ($resMap[$mvRKey]#Null))
			$mv.reservationID:=Num($resMap[$mvRKey])
		End if 
		var $fbKey; $tbKey : Text
		$fbKey:=String($mObj.fromBerth)
		$tbKey:=String($mObj.toBerth)
		If (($fbKey#"") && ($berthMap[$fbKey]#Null))
			$mv.fromBerthID:=Num($berthMap[$fbKey])
		End if 
		If (($tbKey#"") && ($berthMap[$tbKey]#Null))
			$mv.toBerthID:=Num($berthMap[$tbKey])
		End if 
		$mv.movementKind:=String($mObj.movementKind)
		$mv.occurredDate:=$fmt.parseDate($mObj.occurredDate)
		$mv.occurredTime:=String($mObj.occurredTime)
		$mv.recordedBy:=String($mObj.recordedBy)
		$mv.notes:=String($mObj.notes)
		$mv.save()
	End for each 

	// 8. Yard Bookings
	var $ybObj : Object
	For each ($ybObj; $data.yardBookings)
		var $yb : 4D.Entity
		$yb:=ds.YardBooking.new()
		$yb.bookingRef:=String($ybObj.bookingRef)
		var $ybVKey; $ybResKey; $ybConKey : Text
		$ybVKey:=String($ybObj.vessel)
		$ybResKey:=String($ybObj.resource)
		$ybConKey:=String($ybObj.contractor)
		$yb.vesselID:=Num($vesselMap[$ybVKey])
		$yb.resourceID:=Num($yardResMap[$ybResKey])
		If (($ybConKey#"") && ($contractorMap[$ybConKey]#Null))
			$yb.contractorID:=Num($contractorMap[$ybConKey])
		End if 
		$yb.serviceKind:=String($ybObj.serviceKind)
		$yb.yardStatus:=String($ybObj.yardStatus)
		$yb.requestToken:="SEED-"+$yb.bookingRef
		$yb.bookingDate:=$fmt.parseDate($ybObj.bookingDate)
		$yb.startHour:=Int(Num($ybObj.startHour))
		$yb.endHour:=$yb.startHour+Int(Num($ybObj.durationHours))
		$yb.endDate:=$fmt.parseDate($ybObj.endDate)
		$yb.vesselTonnesSnapshot:=Num($ybObj.vesselTonnesSnapshot)
		$yb.notes:=String($ybObj.notes)
		$yb.save()
		var $ybKey : Text
		$ybKey:=$yb.bookingRef
		$yardBookMap[$ybKey]:=$yb.ID
	End for each 

	// 9. Work Orders & Lines
	var $woObj : Object
	For each ($woObj; $data.workOrders)
		var $wo : cs.WorkOrderEntity
		$wo:=ds.WorkOrder.new()
		$wo.woRef:=String($woObj.woRef)
		var $woVKey; $woConKey; $woYbKey : Text
		$woVKey:=String($woObj.vessel)
		$woConKey:=String($woObj.contractor)
		$woYbKey:=String($woObj.yardBooking)
		$wo.vesselID:=Num($vesselMap[$woVKey])
		If (($woConKey#"") && ($contractorMap[$woConKey]#Null))
			$wo.contractorID:=Num($contractorMap[$woConKey])
		End if 
		If (($woYbKey#"") && ($yardBookMap[$woYbKey]#Null))
			$wo.yardBookingID:=Num($yardBookMap[$woYbKey])
		End if 
		$wo.title:=String($woObj.title)
		$wo.tradeCategory:=String($woObj.tradeCategory)
		$wo.woStatus:=String($woObj.woStatus)
		$wo.approvedBy:=String($woObj.approvedBy)
		$wo.approvedDate:=$fmt.parseDate($woObj.approvedDate)
		$wo.progressNotes:=String($woObj.progressNotes)
		$wo.signedOffBy:=String($woObj.signedOffBy)
		$wo.signedOffDate:=$fmt.parseDate($woObj.signedOffDate)
		$wo.openedDate:=$fmt.parseDate($woObj.openedDate)
		$wo.estimateGBP:=0
		$wo.save()

		var $sumEst : Real
		$sumEst:=0
		var $lnObj : Object
		For each ($lnObj; $woObj.lines)
			var $ln : 4D.Entity
			$ln:=ds.WorkOrderLine.new()
			$ln.workOrderID:=$wo.ID
			$ln.lineKind:=String($lnObj.lineKind)
			$ln.itemCode:=String($lnObj.itemCode)
			$ln.description:=String($lnObj.description)
			$ln.qty:=Num($lnObj.qty)
			$ln.unitCostGBP:=Num($lnObj.unitCostGBP)
			$ln.lineTotalGBP:=Round(($ln.qty*$ln.unitCostGBP); 2)
			$ln.save()
			$sumEst:=Round(($sumEst+$ln.lineTotalGBP); 2)
		End for each 
		$wo.estimateGBP:=$sumEst
		$wo.save()
		var $woKey : Text
		$woKey:=$wo.woRef
		$woMap[$woKey]:=$wo.ID
	End for each 

	// 10. Invoices, InvoiceLines & billed ServiceTransactions
	var $pendingReplacements : Collection
	$pendingReplacements:=New collection

	var $invObj : Object
	For each ($invObj; $data.invoices)
		var $inv : cs.InvoiceEntity
		$inv:=ds.Invoice.new()
		$inv.invoiceNo:=String($invObj.invoiceNo)
		$inv.docType:=String($invObj.docType)
		var $ioKey; $ivKey; $origNo : Text
		$ioKey:=String($invObj.owner)
		$ivKey:=String($invObj.vessel)
		$origNo:=String($invObj.originalNo)
		$inv.ownerID:=Num($ownerMap[$ioKey])
		If (($ivKey#"") && ($vesselMap[$ivKey]#Null))
			$inv.vesselID:=Num($vesselMap[$ivKey])
		End if 
		If (($origNo#"") && ($invMap[$origNo]#Null))
			$inv.originalInvoiceID:=Num($invMap[$origNo])
		End if 
		$inv.invStatus:=String($invObj.invStatus)
		$inv.issueDate:=$fmt.parseDate($invObj.issueDate)
		$inv.dueDate:=$fmt.parseDate($invObj.dueDate)
		$inv.currencyCode:=String($invObj.currencyCode)
		$inv.fxRateToGBP:=Num($invObj.fxRateToGBP)
		$inv.creditReason:=String($invObj.creditReason)

		// Pre-compute lines & snapshot BEFORE saving Invoice so immutable InvoiceEntity needs zero post-mutation!
		var $srcLines : Collection
		$srcLines:=($invObj.charges#Null) ? $invObj.charges : $invObj.snapshotLines
		var $netSum; $vatSum; $grossSum : Real
		$netSum:=0
		$vatSum:=0
		$grossSum:=0
		var $snapLines : Collection
		$snapLines:=New collection

		var $sl : Object
		For each ($sl; $srcLines)
			var $lNet; $lVat; $lGross : Real
			If ($sl.netGBP#Null)
				$lNet:=Num($sl.netGBP)
				$lVat:=Num($sl.vatGBP)
				$lGross:=Num($sl.grossGBP)
			Else 
				$lNet:=Round((Num($sl.qty)*Num($sl.unitPriceGBP)); 2)
				$lVat:=Round(($lNet*(Num($sl.vatRatePct)/100)); 2)
				$lGross:=Round(($lNet+$lVat); 2)
			End if 
			$netSum:=Round(($netSum+$lNet); 2)
			$vatSum:=Round(($vatSum+$lVat); 2)
			$grossSum:=Round(($grossSum+$lGross); 2)
			$snapLines.push(New object(\
				"chargeKind"; String($sl.chargeKind); \
				"description"; String($sl.description); \
				"qty"; Num($sl.qty); \
				"unit"; ($sl.unit#Null) ? String($sl.unit) : "unit"; \
				"unitPriceGBP"; Num($sl.unitPriceGBP); \
				"vatRatePct"; Num($sl.vatRatePct); \
				"netGBP"; $lNet; \
				"vatGBP"; $lVat; \
				"grossGBP"; $lGross\
			))
		End for each 

		var $ownerEnt : cs.OwnerEntity
		$ownerEnt:=ds.Owner.get($inv.ownerID)
		var $vesselEnt : cs.VesselEntity
		$vesselEnt:=($inv.vesselID#Null) ? ds.Vessel.get($inv.vesselID) : Null

		$inv.netTotalGBP:=$netSum
		$inv.vatTotalGBP:=$vatSum
		$inv.grossTotalGBP:=$grossSum
		$inv.documentSnapshotJSON:=JSON Stringify(New object(\
			"invoiceNo"; $inv.invoiceNo; \
			"docType"; $inv.docType; \
			"issueDate"; $fmt.isoDate($inv.issueDate); \
			"dueDate"; $fmt.isoDate($inv.dueDate); \
			"creditReason"; $inv.creditReason; \
			"originalInvoiceNo"; $origNo; \
			"owner"; New object("accountCode"; $ownerEnt.accountCode; "fullName"; $ownerEnt.fullName; "companyName"; $ownerEnt.companyName; "address"; $ownerEnt.billingAddress; "email"; $ownerEnt.email); \
			"vessel"; ($vesselEnt#Null) ? New object("name"; $vesselEnt.name; "registrationNo"; $vesselEnt.registrationNo; "dimensions"; $vesselEnt.dimensionsSummary) : Null; \
			"currencyCode"; $inv.currencyCode; \
			"fxRateToGBP"; $inv.fxRateToGBP; \
			"netTotalGBP"; $netSum; \
			"vatTotalGBP"; $vatSum; \
			"grossTotalGBP"; $grossSum; \
			"foreignGrossTotal"; Round(($grossSum*$inv.fxRateToGBP); 2); \
			"lines"; $snapLines\
		))
		$inv.save()

		var $iKey : Text
		$iKey:=$inv.invoiceNo
		$invMap[$iKey]:=$inv.ID

		If (String($invObj.replacementNo)#"")
			$pendingReplacements.push(New object("invID"; $inv.ID; "repNo"; String($invObj.replacementNo)))
		End if 

		// Insert InvoiceLines
		var $snapItem : Object
		For each ($snapItem; $snapLines)
			var $il : cs.InvoiceLineEntity
			$il:=ds.InvoiceLine.new()
			$il.invoiceID:=$inv.ID
			$il.chargeKind:=String($snapItem.chargeKind)
			$il.description:=String($snapItem.description)
			$il.qty:=Num($snapItem.qty)
			$il.unitPriceGBP:=Num($snapItem.unitPriceGBP)
			$il.vatRatePct:=Num($snapItem.vatRatePct)
			$il.netGBP:=Num($snapItem.netGBP)
			$il.vatGBP:=Num($snapItem.vatGBP)
			$il.grossGBP:=Num($snapItem.grossGBP)
			$il.save()
		End for each 

		// Insert underlying ServiceTransactions if charges array present
		If ($invObj.charges#Null)
			var $ch : Object
			For each ($ch; $invObj.charges)
				var $st : 4D.Entity
				$st:=ds.ServiceTransaction.new()
				$st.txRef:=String($ch.chargeRef)
				$st.ownerID:=$inv.ownerID
				$st.vesselID:=$inv.vesselID
				$st.invoiceID:=$inv.ID
				If (($ch.woRef#Null) && (String($ch.woRef)#""))
					var $chWoKey : Text
					$chWoKey:=String($ch.woRef)
					$st.workOrderID:=Num($woMap[$chWoKey])
				End if 
				$st.chargeKind:=String($ch.chargeKind)
				$st.description:=String($ch.description)
				$st.serviceDate:=$fmt.parseDate($ch.serviceDate)
				$st.qty:=Num($ch.qty)
				$st.unitLabel:=String($ch.unit)
				$st.unitPriceGBP:=Num($ch.unitPriceGBP)
				$st.vatRatePct:=Num($ch.vatRatePct)
				$st.netAmountGBP:=Round((Num($ch.qty)*Num($ch.unitPriceGBP)); 2)
				$st.save()
			End for each 
		End if 
	End for each 

	// Link replacementInvoiceID on credited invoices (permitted by InvoiceEntity.validateSave)
	var $pr : Object
	For each ($pr; $pendingReplacements)
		var $credInv : cs.InvoiceEntity
		$credInv:=ds.Invoice.get(Num($pr.invID))
		var $repKey : Text
		$repKey:=String($pr.repNo)
		If (($credInv#Null) && ($invMap[$repKey]#Null))
			$credInv.replacementInvoiceID:=Num($invMap[$repKey])
			$credInv.save()
		End if 
	End for each 

	// 11. Unbilled ServiceTransactions
	var $uch : Object
	For each ($uch; $data.unbilledCharges)
		var $ust : 4D.Entity
		$ust:=ds.ServiceTransaction.new()
		$ust.txRef:=String($uch.chargeRef)
		var $uoKey; $uvKey; $uwoKey : Text
		$uoKey:=String($uch.owner)
		$uvKey:=String($uch.vessel)
		$uwoKey:=String($uch.woRef)
		$ust.ownerID:=Num($ownerMap[$uoKey])
		$ust.vesselID:=Num($vesselMap[$uvKey])
		If (($uwoKey#"") && ($woMap[$uwoKey]#Null))
			$ust.workOrderID:=Num($woMap[$uwoKey])
		End if 
		$ust.chargeKind:=String($uch.chargeKind)
		$ust.description:=String($uch.description)
		$ust.serviceDate:=$fmt.parseDate($uch.serviceDate)
		$ust.qty:=Num($uch.qty)
		$ust.unitLabel:=String($uch.unit)
		$ust.unitPriceGBP:=Num($uch.unitPriceGBP)
		$ust.vatRatePct:=Num($uch.vatRatePct)
		$ust.netAmountGBP:=Round((Num($uch.qty)*Num($uch.unitPriceGBP)); 2)
		$ust.save()
	End for each 

	// 12. Safety Documents
	var $sdObj : Object
	For each ($sdObj; $data.safetyDocuments)
		var $sd : 4D.Entity
		$sd:=ds.SafetyDocument.new()
		var $sdVKey : Text
		$sdVKey:=String($sdObj.vessel)
		$sd.vesselID:=Num($vesselMap[$sdVKey])
		$sd.docType:=String($sdObj.docType)
		$sd.referenceNo:=String($sdObj.referenceNo)
		$sd.issuedOn:=$fmt.parseDate($sdObj.issuedOn)
		$sd.expiresOn:=$fmt.parseDate($sdObj.expiresOn)
		$sd.docStatus:=String($sdObj.docStatus)
		$sd.blocksDeparture:=Bool($sdObj.blocksDeparture)
		$sd.notes:=String($sdObj.notes)
		$sd.save()
	End for each 

	// 13. ApiCache baseline
	var $acObj : Object
	For each ($acObj; $data.apiCache)
		var $ac : 4D.Entity
		$ac:=ds.ApiCache.new()
		$ac.cacheKey:=String($acObj.cacheKey)
		$ac.provider:=String($acObj.provider)
		$ac.requestURL:=String($acObj.requestURL)
		$ac.fetchedDate:=$fmt.parseDate($acObj.fetchedDate)
		$ac.fetchedTime:=String($acObj.fetchedTime)
		$ac.statusCode:=Int(Num($acObj.statusCode))
		$ac.payloadText:=String($acObj.payloadText)
		$ac.summaryText:=String($acObj.summaryText)
		$ac.save()
	End for each 

	ds.validateTransaction()

	return New object(\
		"ok"; True; \
		"seeded"; True; \
		"owners"; ds.Owner.all().length; \
		"vessels"; ds.Vessel.all().length; \
		"berths"; ds.Berth.all().length; \
		"reservations"; ds.Reservation.all().length; \
		"movements"; ds.VesselMovement.all().length; \
		"yardBookings"; ds.YardBooking.all().length; \
		"workOrders"; ds.WorkOrder.all().length; \
		"invoices"; ds.Invoice.all().length; \
		"safetyDocuments"; ds.SafetyDocument.all().length\
	)
