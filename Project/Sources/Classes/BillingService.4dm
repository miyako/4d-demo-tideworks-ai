// BillingService.4dm — Fuel & service charges, statutory immutable invoices, and atomic Credit Note & Reissue

Class constructor()

Function nextTxRef() : Text
	var $fmt : cs.FormatUtil
	$fmt:=cs.FormatUtil.new()
	var $maxNum : Integer
	$maxNum:=0
	var $all : 4D.EntitySelection
	$all:=ds.ServiceTransaction.all()
	var $t : 4D.Entity
	For each ($t; $all)
		If (Position("CHG-2027-"; $t.txRef)=1)
			var $n : Integer
			$n:=Num(Substring($t.txRef; 10))
			If ($n>$maxNum)
				$maxNum:=$n
			End if 
		End if 
	End for each 
	return "CHG-2027-"+$fmt.pad4($maxNum+1)

Function nextInvoiceNo($prefix : Text) : Text
	var $fmt : cs.FormatUtil
	$fmt:=cs.FormatUtil.new()
	var $maxNum : Integer
	$maxNum:=0
	var $tag : Text
	$tag:=$prefix+"-2027-"
	var $all : 4D.EntitySelection
	$all:=ds.Invoice.all()
	var $inv : cs.InvoiceEntity
	For each ($inv; $all)
		If (Position($tag; $inv.invoiceNo)=1)
			var $n : Integer
			$n:=Num(Substring($inv.invoiceNo; Length($tag)+1))
			If ($n>$maxNum)
				$maxNum:=$n
			End if 
		End if 
	End for each 
	return $tag+$fmt.pad4($maxNum+1)

Function recordChargeInCurrentTx($payload : Object) : Object
	var $fmt : cs.FormatUtil
	$fmt:=cs.FormatUtil.new()
	var $qty; $unitPrice; $vatPct : Real
	$qty:=Num($payload.qty)
	$unitPrice:=Num($payload.unitPriceGBP)
	$vatPct:=($payload.vatRatePct#Null) ? Num($payload.vatRatePct) : 20
	If (($qty<=0) || ($unitPrice<0) || ($vatPct<0))
		return New object("ok"; False; "error"; "Charge quantity must be > 0 and unit price / VAT >= 0.")
	End if 

	var $owner : cs.OwnerEntity
	$owner:=ds.Owner.get(Num($payload.ownerID))
	var $vessel : cs.VesselEntity
	$vessel:=($payload.vesselID#Null) ? ds.Vessel.get(Num($payload.vesselID)) : Null
	If (($owner=Null) && ($vessel#Null))
		$owner:=$vessel.owner
	End if 
	If ($owner=Null)
		return New object("ok"; False; "error"; "Customer owner account is required for charge.")
	End if 

	var $tx : 4D.Entity
	$tx:=ds.ServiceTransaction.new()
	$tx.txRef:=This.nextTxRef()
	$tx.owner:=$owner
	If ($vessel#Null)
		$tx.vessel:=$vessel
	End if 
	If (($payload.reservationID#Null) && (Num($payload.reservationID)>0))
		var $res : cs.ReservationEntity
		$res:=ds.Reservation.get(Num($payload.reservationID))
		If ($res#Null)
			$tx.reservation:=$res
		End if 
	End if 
	If (($payload.workOrderID#Null) && (Num($payload.workOrderID)>0))
		var $wo : cs.WorkOrderEntity
		$wo:=ds.WorkOrder.get(Num($payload.workOrderID))
		If ($wo#Null)
			$tx.workOrder:=$wo
		End if 
	End if 
	If (($payload.yardBookingID#Null) && (Num($payload.yardBookingID)>0))
		var $yb : 4D.Entity
		$yb:=ds.YardBooking.get(Num($payload.yardBookingID))
		If ($yb#Null)
			$tx.yardBooking:=$yb
		End if 
	End if 

	$tx.chargeKind:=($payload.chargeKind#Null) ? String($payload.chargeKind) : "FuelDiesel"
	$tx.description:=($payload.description#Null) ? String($payload.description) : $tx.chargeKind
	$tx.serviceDate:=($payload.serviceDate#Null) ? $fmt.parseDate($payload.serviceDate) : cs.SafetyService.new().defaultRefDate()
	If ($tx.serviceDate=!00-00-00!)
		$tx.serviceDate:=cs.SafetyService.new().defaultRefDate()
	End if 
	$tx.qty:=$qty
	$tx.unitLabel:=($payload.unitLabel#Null) ? String($payload.unitLabel) : "units"
	$tx.unitPriceGBP:=$unitPrice
	$tx.vatRatePct:=$vatPct
	$tx.netAmountGBP:=Round(($qty*$unitPrice); 2)

	var $st : Object
	$st:=$tx.save()
	If (Not(Bool($st.success)))
		return New object("ok"; False; "error"; "Failed saving service charge.")
	End if 
	return New object("ok"; True; "txID"; $tx.ID; "txRef"; $tx.txRef; "netAmountGBP"; $tx.netAmountGBP)

Function recordCharge($payload : Object) : Object
	var $res : Object
	ds.startTransaction()
	Try
		$res:=This.recordChargeInCurrentTx($payload)
		If (Not(Bool($res.ok)))
			throw(80; String($res.error))
		End if 
		ds.validateTransaction()
	Catch
		ds.cancelTransaction()
		return New object("ok"; False; "error"; (($res#Null) && ($res.error#Null)) ? String($res.error) : Last errors[0].message)
	End try
	return $res

Function buildSnapshotJSON($inv : cs.InvoiceEntity; $owner : cs.OwnerEntity; $vessel : cs.VesselEntity; $lineRows : Collection; $origInvoiceNo : Text) : Text
	var $fmt : cs.FormatUtil
	$fmt:=cs.FormatUtil.new()
	var $snap : Object
	$snap:=New object
	$snap.invoiceNo:=$inv.invoiceNo
	$snap.docType:=$inv.docType
	$snap.issueDate:=$fmt.isoDate($inv.issueDate)
	$snap.dueDate:=$fmt.isoDate($inv.dueDate)
	$snap.ownerCode:=$owner.accountCode
	$snap.ownerName:=$owner.fullName
	$snap.companyName:=$owner.companyName
	$snap.billingAddress:=$owner.billingAddress
	$snap.email:=$owner.email
	$snap.owner:=New object("accountCode"; $owner.accountCode; "fullName"; $owner.fullName; "companyName"; $owner.companyName; "address"; $owner.billingAddress; "email"; $owner.email)
	$snap.vesselName:=($vessel#Null) ? $vessel.name : ""
	$snap.vesselReg:=($vessel#Null) ? $vessel.registrationNo : ""
	$snap.vessel:=($vessel#Null) ? New object("name"; $vessel.name; "registrationNo"; $vessel.registrationNo; "dimensions"; $vessel.dimensionsSummary) : Null
	$snap.currencyCode:=$inv.currencyCode
	$snap.fxRateToGBP:=$inv.fxRateToGBP
	$snap.netTotalGBP:=$inv.netTotalGBP
	$snap.vatTotalGBP:=$inv.vatTotalGBP
	$snap.grossTotalGBP:=$inv.grossTotalGBP
	$snap.foreignGrossTotal:=Round(($inv.grossTotalGBP*$inv.fxRateToGBP); 2)
	$snap.originalInvoiceNo:=$origInvoiceNo
	$snap.creditReason:=$inv.creditReason
	$snap.lines:=$lineRows
	return JSON Stringify($snap)

Function issueInvoice($payload : Object) : Object
	var $fmt : cs.FormatUtil
	$fmt:=cs.FormatUtil.new()
	var $failReason : Text
	$failReason:=""
	var $savedID : Integer
	var $savedNo : Text
	var $savedGross : Real

	ds.startTransaction()
	Try
		var $ownerID : Integer
		$ownerID:=Num($payload.ownerID)
		var $owner : cs.OwnerEntity
		$owner:=ds.Owner.get($ownerID)
		If ($owner=Null)
			$failReason:="Owner account not found."
			throw(81; $failReason)
		End if 

		var $txSel : 4D.EntitySelection
		If (($payload.txIDs#Null) && ($payload.txIDs.length>0))
			$txSel:=ds.ServiceTransaction.query("ID in :1 and ownerID = :2 and invoiceID = null"; $payload.txIDs; $ownerID).orderBy("ID asc")
			If ($txSel.length#$payload.txIDs.length)
				$failReason:="One or more selected charges are already invoiced or belong to another account."
				throw(82; $failReason)
			End if 
		Else 
			$txSel:=ds.ServiceTransaction.query("ownerID = :1 and invoiceID = null"; $ownerID).orderBy("ID asc")
		End if 

		If ($txSel.length=0)
			$failReason:="No unbilled service transactions available to invoice for "+$owner.fullName+"."
			throw(83; $failReason)
		End if 

		var $issueDate; $dueDate : Date
		$issueDate:=($payload.issueDate#Null) ? $fmt.parseDate($payload.issueDate) : cs.SafetyService.new().defaultRefDate()
		If ($issueDate=!00-00-00!)
			$issueDate:=cs.SafetyService.new().defaultRefDate()
		End if 
		$dueDate:=Add to date($issueDate; 0; 0; 14)

		var $ccy : Text
		$ccy:=($payload.currencyCode#Null) ? String($payload.currencyCode) : $owner.preferredCurrency
		If ($ccy="")
			$ccy:="GBP"
		End if 
		var $fx : Real
		$fx:=($payload.fxRateToGBP#Null) ? Num($payload.fxRateToGBP) : cs.ExternalApiService.new().rateForCurrency($ccy)
		If ($fx<=0)
			$fx:=1
		End if 

		var $vessel : cs.VesselEntity
		$vessel:=($payload.vesselID#Null) ? ds.Vessel.get(Num($payload.vesselID)) : Null
		If ($vessel=Null)
			var $firstTx : 4D.Entity
			$firstTx:=$txSel.first()
			If ($firstTx.vessel#Null)
				$vessel:=$firstTx.vessel
			End if 
		End if 

		var $netSum; $vatSum; $grossSum : Real
		$netSum:=0
		$vatSum:=0
		$grossSum:=0
		var $snapLines : Collection
		$snapLines:=New collection

		var $txItem : 4D.Entity
		For each ($txItem; $txSel)
			var $lnNet; $lnVat; $lnGross : Real
			$lnNet:=Round(($txItem.qty*$txItem.unitPriceGBP); 2)
			$lnVat:=Round(($lnNet*($txItem.vatRatePct/100)); 2)
			$lnGross:=Round(($lnNet+$lnVat); 2)
			$netSum:=Round(($netSum+$lnNet); 2)
			$vatSum:=Round(($vatSum+$lnVat); 2)
			$grossSum:=Round(($grossSum+$lnGross); 2)
			$snapLines.push(New object(\
				"chargeKind"; $txItem.chargeKind; \
				"description"; $txItem.description; \
				"qty"; $txItem.qty; \
				"unitPriceGBP"; $txItem.unitPriceGBP; \
				"vatRatePct"; $txItem.vatRatePct; \
				"netGBP"; $lnNet; \
				"vatGBP"; $lnVat; \
				"grossGBP"; $lnGross\
			))
		End for each 

		var $inv : cs.InvoiceEntity
		$inv:=ds.Invoice.new()
		$inv.invoiceNo:=This.nextInvoiceNo("INV")
		$inv.docType:="Invoice"
		$inv.owner:=$owner
		If ($vessel#Null)
			$inv.vessel:=$vessel
		End if 
		$inv.invStatus:="Issued"
		$inv.issueDate:=$issueDate
		$inv.dueDate:=$dueDate
		$inv.currencyCode:=$ccy
		$inv.fxRateToGBP:=$fx
		$inv.netTotalGBP:=$netSum
		$inv.vatTotalGBP:=$vatSum
		$inv.grossTotalGBP:=$grossSum
		$inv.creditReason:=""
		$inv.documentSnapshotJSON:=This.buildSnapshotJSON($inv; $owner; $vessel; $snapLines; "")

		var $invSt : Object
		$invSt:=$inv.save()
		If (Not(Bool($invSt.success)))
			$failReason:="Failed saving issued invoice."
			throw(84; $failReason)
		End if 

		var $sl : Object
		For each ($sl; $snapLines)
			var $il : cs.InvoiceLineEntity
			$il:=ds.InvoiceLine.new()
			$il.invoice:=$inv
			$il.chargeKind:=$sl.chargeKind
			$il.description:=$sl.description
			$il.qty:=$sl.qty
			$il.unitPriceGBP:=$sl.unitPriceGBP
			$il.vatRatePct:=$sl.vatRatePct
			$il.netGBP:=$sl.netGBP
			$il.vatGBP:=$sl.vatGBP
			$il.grossGBP:=$sl.grossGBP
			var $ilSt : Object
			$ilSt:=$il.save()
			If (Not(Bool($ilSt.success)))
				$failReason:="Failed saving immutable invoice line."
				throw(85; $failReason)
			End if 
		End for each 

		// Link ServiceTransactions & mark any linked WorkOrders as Invoiced
		var $i : Integer
		For ($i; 0; ($txSel.length-1))
			var $txRow : 4D.Entity
			$txRow:=$txSel[$i]
			$txRow.invoice:=$inv
			var $txSt : Object
			$txSt:=$txRow.save()
			If (Not(Bool($txSt.success)))
				$failReason:="Failed linking charge "+$txRow.txRef+" to invoice."
				throw(86; $failReason)
			End if 
			If ($txRow.workOrder#Null)
				var $woEnt : cs.WorkOrderEntity
				$woEnt:=$txRow.workOrder
				If ($woEnt.woStatus="SignedOff")
					$woEnt.woStatus:="Invoiced"
					$woEnt.save()
				End if 
			End if 
		End for 

		$savedID:=$inv.ID
		$savedNo:=$inv.invoiceNo
		$savedGross:=$inv.grossTotalGBP
		ds.validateTransaction()
	Catch
		ds.cancelTransaction()
		return New object("ok"; False; "error"; ($failReason#"") ? $failReason : Last errors[0].message)
	End try

	return New object(\
		"ok"; True; \
		"invoiceID"; $savedID; \
		"invoiceNo"; $savedNo; \
		"grossTotalGBP"; $savedGross\
	)

Function markPaid($invoiceID : Integer) : Object
	var $failReason : Text
	$failReason:=""
	ds.startTransaction()
	Try
		var $inv : cs.InvoiceEntity
		$inv:=ds.Invoice.get($invoiceID)
		If ($inv=Null)
			$failReason:="Invoice not found."
			throw(88; $failReason)
		End if 
		If ($inv.docType#"Invoice")
			$failReason:="Only customer invoices can be marked Paid."
			throw(89; $failReason)
		End if 
		If ($inv.invStatus="Credited")
			$failReason:="Credited invoice "+$inv.invoiceNo+" cannot be marked Paid."
			throw(90; $failReason)
		End if 
		$inv.invStatus:="Paid"
		var $st : Object
		$st:=$inv.save()
		If (Not(Bool($st.success)))
			$failReason:="Failed updating invoice payment status."
			throw(91; $failReason)
		End if 
		ds.validateTransaction()
	Catch
		ds.cancelTransaction()
		return New object("ok"; False; "error"; ($failReason#"") ? $failReason : Last errors[0].message)
	End try
	return New object("ok"; True; "invoiceID"; $invoiceID; "status"; "Paid")

Function creditAndReissue($payload : Object) : Object
	var $fmt : cs.FormatUtil
	$fmt:=cs.FormatUtil.new()
	var $failReason : Text
	$failReason:=""
	var $crnID; $newInvID : Integer
	var $crnNo; $newInvNo : Text
	var $newGross : Real

	ds.startTransaction()
	Try
		var $origID : Integer
		$origID:=Num($payload.invoiceID)
		var $orig : cs.InvoiceEntity
		$orig:=ds.Invoice.get($origID)
		If ($orig=Null)
			$failReason:="Original invoice not found."
			throw(92; $failReason)
		End if 
		If ($orig.docType#"Invoice")
			$failReason:="Cannot credit a credit note; select an Invoice."
			throw(93; $failReason)
		End if 
		If ($orig.invStatus="Credited")
			$failReason:="Invoice "+$orig.invoiceNo+" has already been credited."
			throw(94; $failReason)
		End if 

		var $reason : Text
		$reason:=($payload.creditReason#Null) ? String($payload.creditReason) : ""
		If (Length($reason)<5)
			$failReason:="A statutory credit reason (>=5 chars) is required for Credit & Reissue."
			throw(95; $failReason)
		End if 

		var $reissueDate : Date
		$reissueDate:=($payload.reissueDate#Null) ? $fmt.parseDate($payload.reissueDate) : cs.SafetyService.new().defaultRefDate()
		If ($reissueDate=!00-00-00!)
			$reissueDate:=cs.SafetyService.new().defaultRefDate()
		End if 

		var $owner : cs.OwnerEntity
		$owner:=$orig.owner
		var $vessel : cs.VesselEntity
		$vessel:=$orig.vessel

		// 1. Build reversing Credit Note mirroring original lines
		var $origLines : 4D.EntitySelection
		$origLines:=ds.InvoiceLine.query("invoiceID = :1"; $orig.ID).orderBy("ID asc")
		var $crnSnapLines : Collection
		$crnSnapLines:=New collection
		var $ol : cs.InvoiceLineEntity
		For each ($ol; $origLines)
			$crnSnapLines.push(New object(\
				"chargeKind"; $ol.chargeKind; \
				"description"; "CREDIT REVERSAL ("+$orig.invoiceNo+"): "+$ol.description; \
				"qty"; (0-$ol.qty); \
				"unitPriceGBP"; $ol.unitPriceGBP; \
				"vatRatePct"; $ol.vatRatePct; \
				"netGBP"; (0-$ol.netGBP); \
				"vatGBP"; (0-$ol.vatGBP); \
				"grossGBP"; (0-$ol.grossGBP)\
			))
		End for each 

		var $crn : cs.InvoiceEntity
		$crn:=ds.Invoice.new()
		$crn.invoiceNo:=This.nextInvoiceNo("CRN")
		$crn.docType:="CreditNote"
		$crn.owner:=$owner
		If ($vessel#Null)
			$crn.vessel:=$vessel
		End if 
		$crn.invStatus:="Issued"
		$crn.issueDate:=$reissueDate
		$crn.dueDate:=$reissueDate
		$crn.currencyCode:=$orig.currencyCode
		$crn.fxRateToGBP:=$orig.fxRateToGBP
		$crn.netTotalGBP:=(0-$orig.netTotalGBP)
		$crn.vatTotalGBP:=(0-$orig.vatTotalGBP)
		$crn.grossTotalGBP:=(0-$orig.grossTotalGBP)
		$crn.originalInvoice:=$orig
		$crn.creditReason:=$reason
		$crn.documentSnapshotJSON:=This.buildSnapshotJSON($crn; $owner; $vessel; $crnSnapLines; $orig.invoiceNo)

		var $crnSt : Object
		$crnSt:=$crn.save()
		If (Not(Bool($crnSt.success)))
			$failReason:="Failed saving Credit Note."
			throw(96; $failReason)
		End if 

		var $csl : Object
		For each ($csl; $crnSnapLines)
			var $cil : cs.InvoiceLineEntity
			$cil:=ds.InvoiceLine.new()
			$cil.invoice:=$crn
			$cil.chargeKind:=$csl.chargeKind
			$cil.description:=$csl.description
			$cil.qty:=$csl.qty
			$cil.unitPriceGBP:=$csl.unitPriceGBP
			$cil.vatRatePct:=$csl.vatRatePct
			$cil.netGBP:=$csl.netGBP
			$cil.vatGBP:=$csl.vatGBP
			$cil.grossGBP:=$csl.grossGBP
			var $cilSt : Object
			$cilSt:=$cil.save()
			If (Not(Bool($cilSt.success)))
				$failReason:="Failed saving Credit Note line."
				throw(97; $failReason)
			End if 
		End for each 

		// 2. Build replacement Invoice from adjustedLines (or corrected quantity/price)
		var $adjLines : Collection
		$adjLines:=($payload.adjustedLines#Null) ? $payload.adjustedLines : New collection
		If ($adjLines.length=0)
			$failReason:="Adjusted replacement lines are required when reissuing an invoice."
			throw(98; $failReason)
		End if 

		var $newNet; $newVat; $newGrossSum : Real
		$newNet:=0
		$newVat:=0
		$newGrossSum:=0
		var $newSnapLines : Collection
		$newSnapLines:=New collection

		var $al : Object
		For each ($al; $adjLines)
			var $aqty; $aunit; $avat : Real
			$aqty:=Num($al.qty)
			$aunit:=Num($al.unitPriceGBP)
			$avat:=($al.vatRatePct#Null) ? Num($al.vatRatePct) : 20
			If (($aqty<=0) || ($aunit<0) || ($avat<0))
				$failReason:="Replacement invoice line must have qty > 0 and unitPriceGBP >= 0."
				throw(99; $failReason)
			End if 
			var $anet; $avatAmt; $agross : Real
			$anet:=Round(($aqty*$aunit); 2)
			$avatAmt:=Round(($anet*($avat/100)); 2)
			$agross:=Round(($anet+$avatAmt); 2)
			$newNet:=Round(($newNet+$anet); 2)
			$newVat:=Round(($newVat+$avatAmt); 2)
			$newGrossSum:=Round(($newGrossSum+$agross); 2)
			$newSnapLines.push(New object(\
				"chargeKind"; ($al.chargeKind#Null) ? String($al.chargeKind) : "Service"; \
				"description"; String($al.description); \
				"qty"; $aqty; \
				"unitPriceGBP"; $aunit; \
				"vatRatePct"; $avat; \
				"netGBP"; $anet; \
				"vatGBP"; $avatAmt; \
				"grossGBP"; $agross\
			))
		End for each 

		var $newInv : cs.InvoiceEntity
		$newInv:=ds.Invoice.new()
		$newInv.invoiceNo:=This.nextInvoiceNo("INV")
		$newInv.docType:="Invoice"
		$newInv.owner:=$owner
		If ($vessel#Null)
			$newInv.vessel:=$vessel
		End if 
		$newInv.invStatus:="Issued"
		$newInv.issueDate:=$reissueDate
		$newInv.dueDate:=Add to date($reissueDate; 0; 0; 14)
		$newInv.currencyCode:=$orig.currencyCode
		$newInv.fxRateToGBP:=$orig.fxRateToGBP
		$newInv.netTotalGBP:=$newNet
		$newInv.vatTotalGBP:=$newVat
		$newInv.grossTotalGBP:=$newGrossSum
		$newInv.originalInvoice:=$orig
		$newInv.creditReason:="Reissued replacement for "+$orig.invoiceNo+" ("+$crn.invoiceNo+")"
		$newInv.documentSnapshotJSON:=This.buildSnapshotJSON($newInv; $owner; $vessel; $newSnapLines; $orig.invoiceNo)

		var $newInvSt : Object
		$newInvSt:=$newInv.save()
		If (Not(Bool($newInvSt.success)))
			$failReason:="Failed saving replacement invoice."
			throw(100; $failReason)
		End if 

		var $nsl : Object
		For each ($nsl; $newSnapLines)
			var $nil : cs.InvoiceLineEntity
			$nil:=ds.InvoiceLine.new()
			$nil.invoice:=$newInv
			$nil.chargeKind:=$nsl.chargeKind
			$nil.description:=$nsl.description
			$nil.qty:=$nsl.qty
			$nil.unitPriceGBP:=$nsl.unitPriceGBP
			$nil.vatRatePct:=$nsl.vatRatePct
			$nil.netGBP:=$nsl.netGBP
			$nil.vatGBP:=$nsl.vatGBP
			$nil.grossGBP:=$nsl.grossGBP
			var $nilSt : Object
			$nilSt:=$nil.save()
			If (Not(Bool($nilSt.success)))
				$failReason:="Failed saving replacement invoice line."
				throw(101; $failReason)
			End if 
		End for each 

		// 3. Transition original invoice to Credited & link replacementInvoice
		$orig.invStatus:="Credited"
		$orig.creditReason:=$reason
		$orig.replacementInvoice:=$newInv
		var $origSt : Object
		$origSt:=$orig.save()
		If (Not(Bool($origSt.success)))
			$failReason:="Failed transitioning original invoice to Credited."
			throw(102; $failReason)
		End if 

		$crnID:=$crn.ID
		$crnNo:=$crn.invoiceNo
		$newInvID:=$newInv.ID
		$newInvNo:=$newInv.invoiceNo
		$newGross:=$newInv.grossTotalGBP
		ds.validateTransaction()
	Catch
		ds.cancelTransaction()
		return New object("ok"; False; "error"; ($failReason#"") ? $failReason : Last errors[0].message)
	End try

	return New object(\
		"ok"; True; \
		"originalInvoiceID"; Num($payload.invoiceID); \
		"creditNoteID"; $crnID; \
		"creditNoteNo"; $crnNo; \
		"replacementInvoiceID"; $newInvID; \
		"replacementInvoiceNo"; $newInvNo; \
		"replacementGrossGBP"; $newGross\
	)
