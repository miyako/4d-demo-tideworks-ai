// SearchAnalyticsService.4dm — Multi-criteria persisted ORDA search, analytical KPIs, chart drill-down, and CSV export

Class constructor()

Function searchRecords($criteria : Object) : Collection
	var $fmt : cs.FormatUtil
	$fmt:=cs.FormatUtil.new()
	var $entityKind : Text
	$entityKind:=($criteria.entity#Null) ? String($criteria.entity) : "All"
	If ($entityKind="")
		$entityKind:="All"
	End if 
	var $kw : Text
	$kw:=($criteria.keyword#Null) ? String($criteria.keyword) : ""
	var $kwPat : Text
	$kwPat:="@"+$kw+"@"
	var $hullFilter : Text
	$hullFilter:=($criteria.hullType#Null) ? String($criteria.hullType) : "All"
	var $statusFilter : Text
	$statusFilter:=($criteria.status#Null) ? String($criteria.status) : "All"
	var $pontoonFilter : Text
	$pontoonFilter:=($criteria.pontoon#Null) ? String($criteria.pontoon) : "All"
	var $resourceFilter : Text
	$resourceFilter:=($criteria.resourceCode#Null) ? String($criteria.resourceCode) : "All"
	var $minVal; $maxVal : Real
	$minVal:=($criteria.minVal#Null) ? Num($criteria.minVal) : 0
	$maxVal:=($criteria.maxVal#Null) ? Num($criteria.maxVal) : 0
	var $fromDate; $toDate : Date
	$fromDate:=($criteria.fromDate#Null) ? $fmt.parseDate($criteria.fromDate) : !00-00-00!
	$toDate:=($criteria.toDate#Null) ? $fmt.parseDate($criteria.toDate) : !00-00-00!

	var $rows : Collection
	$rows:=New collection

	// 1. Vessels
	If (($entityKind="All") || ($entityKind="Vessel"))
		var $vSel : 4D.EntitySelection
		$vSel:=ds.Vessel.all()
		If ($kw#"")
			$vSel:=$vSel.query("name = :1 or registrationNo = :1 or owner.fullName = :1 or flagState = :1"; $kwPat)
		End if 
		If (($hullFilter#"") && ($hullFilter#"All"))
			$vSel:=$vSel.query("hullType = :1"; $hullFilter)
		End if 
		If ($minVal>0)
			$vSel:=$vSel.query("lengthM >= :1"; $minVal)
		End if 
		If ($maxVal>0)
			$vSel:=$vSel.query("lengthM <= :1"; $maxVal)
		End if 
		var $v : cs.VesselEntity
		For each ($v; $vSel.orderBy("name asc"))
			var $vHold : Object
			$vHold:=$v.departureHoldCheck(cs.SafetyService.new().defaultRefDate())
			var $vStat : Text
			$vStat:=Bool($vHold.blocked) ? "Hold" : "Clear"
			If (($statusFilter="All") || ($statusFilter="") || ($statusFilter=$vStat))
				$rows.push(New object(\
					"recordType"; "Vessel"; \
					"recordID"; $v.ID; \
					"refCode"; $v.registrationNo; \
					"title"; $v.name+" ("+$v.hullType+")"; \
					"party"; $v.ownerName; \
					"status"; $vStat; \
					"dateText"; $fmt.isoDate($v.insuranceExpiry); \
					"metricText"; $v.dimensionsSummary; \
					"numericMetric"; $v.lengthM; \
					"targetPage"; 3\
				))
			End if 
		End for each 
	End if 

	// 2. Reservations
	If (($entityKind="All") || ($entityKind="Reservation"))
		var $rSel : 4D.EntitySelection
		$rSel:=ds.Reservation.all()
		If ($kw#"")
			$rSel:=$rSel.query("resRef = :1 or vessel.name = :1 or berth.code = :1 or vessel.owner.fullName = :1"; $kwPat)
		End if 
		If (($hullFilter#"") && ($hullFilter#"All"))
			$rSel:=$rSel.query("vessel.hullType = :1"; $hullFilter)
		End if 
		If (($statusFilter#"") && ($statusFilter#"All"))
			$rSel:=$rSel.query("resStatus = :1"; $statusFilter)
		End if 
		If (($pontoonFilter#"") && ($pontoonFilter#"All"))
			$rSel:=$rSel.query("berth.pontoon = :1"; $pontoonFilter)
		End if 
		If ($fromDate#!00-00-00!)
			$rSel:=$rSel.query("endDate >= :1"; $fromDate)
		End if 
		If ($toDate#!00-00-00!)
			$rSel:=$rSel.query("startDate <= :1"; $toDate)
		End if 
		var $r : cs.ReservationEntity
		For each ($r; $rSel.orderBy("startDate desc"))
			var $est : Real
			$est:=$r.estimatedBerthageGBP
			If ((($minVal<=0) || ($est>=$minVal)) && (($maxVal<=0) || ($est<=$maxVal)))
				$rows.push(New object(\
					"recordType"; "Reservation"; \
					"recordID"; $r.ID; \
					"refCode"; $r.resRef; \
					"title"; $r.vesselName+" @ "+$r.berthCode; \
					"party"; ($r.vessel#Null) ? $r.vessel.ownerName : ""; \
					"status"; $r.resStatus; \
					"dateText"; $fmt.isoDate($r.startDate)+" -> "+$fmt.isoDate($r.endDate); \
					"metricText"; $fmt.gbp($est); \
					"numericMetric"; $est; \
					"targetPage"; 2\
				))
			End if 
		End for each 
	End if 

	// 3. Work Orders
	If (($entityKind="All") || ($entityKind="WorkOrder"))
		var $wSel : 4D.EntitySelection
		$wSel:=ds.WorkOrder.all()
		If ($kw#"")
			$wSel:=$wSel.query("woRef = :1 or title = :1 or vessel.name = :1 or tradeCategory = :1"; $kwPat)
		End if 
		If (($statusFilter#"") && ($statusFilter#"All"))
			$wSel:=$wSel.query("woStatus = :1"; $statusFilter)
		End if 
		If ($minVal>0)
			$wSel:=$wSel.query("estimateGBP >= :1"; $minVal)
		End if 
		If ($maxVal>0)
			$wSel:=$wSel.query("estimateGBP <= :1"; $maxVal)
		End if 
		If ($fromDate#!00-00-00!)
			$wSel:=$wSel.query("openedDate >= :1"; $fromDate)
		End if 
		If ($toDate#!00-00-00!)
			$wSel:=$wSel.query("openedDate <= :1"; $toDate)
		End if 
		var $w : cs.WorkOrderEntity
		For each ($w; $wSel.orderBy("openedDate desc"))
			$rows.push(New object(\
				"recordType"; "WorkOrder"; \
				"recordID"; $w.ID; \
				"refCode"; $w.woRef; \
				"title"; $w.title+" ("+$w.vesselName+")"; \
				"party"; $w.contractorName; \
				"status"; $w.woStatus; \
				"dateText"; $fmt.isoDate($w.openedDate); \
				"metricText"; $fmt.gbp($w.estimateGBP); \
				"numericMetric"; $w.estimateGBP; \
				"targetPage"; 4\
			))
		End for each 
	End if 

	// 4. Yard Bookings
	If (($entityKind="All") || ($entityKind="YardBooking"))
		var $ySel : 4D.EntitySelection
		$ySel:=ds.YardBooking.all()
		If ($kw#"")
			$ySel:=$ySel.query("bookingRef = :1 or vessel.name = :1 or resource.code = :1 or serviceKind = :1"; $kwPat)
		End if 
		If (($statusFilter#"") && ($statusFilter#"All"))
			$ySel:=$ySel.query("yardStatus = :1"; $statusFilter)
		End if 
		If (($resourceFilter#"") && ($resourceFilter#"All"))
			$ySel:=$ySel.query("resource.code = :1"; $resourceFilter)
		End if 
		var $yb : 4D.Entity
		For each ($yb; $ySel.orderBy("bookingDate desc"))
			$rows.push(New object(\
				"recordType"; "YardBooking"; \
				"recordID"; $yb.ID; \
				"refCode"; $yb.bookingRef; \
				"title"; $yb.serviceKind+" on "+(($yb.resource#Null) ? $yb.resource.code : ""); \
				"party"; ($yb.vessel#Null) ? $yb.vessel.name : ""; \
				"status"; $yb.yardStatus; \
				"dateText"; $fmt.isoDate($yb.bookingDate)+" "+String($yb.startHour)+":00"; \
				"metricText"; $fmt.numText($yb.vesselTonnesSnapshot; 1)+" t"; \
				"numericMetric"; $yb.vesselTonnesSnapshot; \
				"targetPage"; 4\
			))
		End for each 
	End if 

	// 5. Invoices & Credit Notes
	If (($entityKind="All") || ($entityKind="Invoice"))
		var $iSel : 4D.EntitySelection
		$iSel:=ds.Invoice.all()
		If ($kw#"")
			$iSel:=$iSel.query("invoiceNo = :1 or owner.fullName = :1 or vessel.name = :1"; $kwPat)
		End if 
		If (($statusFilter#"") && ($statusFilter#"All"))
			$iSel:=$iSel.query("invStatus = :1"; $statusFilter)
		End if 
		If ($fromDate#!00-00-00!)
			$iSel:=$iSel.query("issueDate >= :1"; $fromDate)
		End if 
		If ($toDate#!00-00-00!)
			$iSel:=$iSel.query("issueDate <= :1"; $toDate)
		End if 
		var $inv : cs.InvoiceEntity
		For each ($inv; $iSel.orderBy("ID desc"))
			var $absGross : Real
			$absGross:=Abs($inv.grossTotalGBP)
			If ((($minVal<=0) || ($absGross>=$minVal)) && (($maxVal<=0) || ($absGross<=$maxVal)))
				$rows.push(New object(\
					"recordType"; "Invoice"; \
					"recordID"; $inv.ID; \
					"refCode"; $inv.invoiceNo; \
					"title"; $inv.docType+" ("+(($inv.vessel#Null) ? $inv.vessel.name : "Account")+")"; \
					"party"; ($inv.owner#Null) ? $inv.owner.fullName : ""; \
					"status"; $inv.invStatus; \
					"dateText"; $fmt.isoDate($inv.issueDate); \
					"metricText"; $fmt.gbp($inv.grossTotalGBP); \
					"numericMetric"; $inv.grossTotalGBP; \
					"targetPage"; 5\
				))
			End if 
		End for each 
	End if 

	// 6. Safety Documents
	If (($entityKind="All") || ($entityKind="SafetyDocument"))
		var $sSel : 4D.EntitySelection
		$sSel:=ds.SafetyDocument.all()
		If ($kw#"")
			$sSel:=$sSel.query("referenceNo = :1 or docType = :1 or vessel.name = :1 or notes = :1"; $kwPat)
		End if 
		If (($statusFilter#"") && ($statusFilter#"All"))
			$sSel:=$sSel.query("docStatus = :1"; $statusFilter)
		End if 
		var $sd : 4D.Entity
		For each ($sd; $sSel.orderBy("expiresOn asc"))
			$rows.push(New object(\
				"recordType"; "SafetyDocument"; \
				"recordID"; $sd.ID; \
				"refCode"; $sd.referenceNo; \
				"title"; $sd.docType+" — "+(($sd.vessel#Null) ? $sd.vessel.name : ""); \
				"party"; (($sd.vessel#Null) && ($sd.vessel.owner#Null)) ? $sd.vessel.owner.fullName : ""; \
				"status"; $sd.docStatus; \
				"dateText"; $fmt.isoDate($sd.expiresOn); \
				"metricText"; Bool($sd.blocksDeparture) ? "BLOCKS DEPARTURE" : "Advisory"; \
				"numericMetric"; Bool($sd.blocksDeparture) ? 1 : 0; \
				"targetPage"; 3\
			))
		End for each 
	End if 

	var $sortBy : Text
	$sortBy:=($criteria.sortBy#Null) ? String($criteria.sortBy) : "refCode"
	Case of 
		: ($sortBy="Metric Desc")
			$rows:=$rows.orderBy("numericMetric desc")
		: ($sortBy="Status")
			$rows:=$rows.orderBy("status asc, refCode asc")
		: ($sortBy="Party")
			$rows:=$rows.orderBy("party asc, refCode asc")
		Else 
			$rows:=$rows.orderBy("recordType asc, refCode asc")
	End case 

	return $rows

Function exportCSV($rows : Collection; $targetFile : 4D.File) : Object
	var $lines : Collection
	$lines:=New collection("Type,Reference,Title,OwnerOrParty,Status,DateOrSpan,Value")
	var $r : Object
	For each ($r; $rows)
		var $cells : Collection
		$cells:=New collection(\
			"\""+Replace string(String($r.recordType); "\""; "\"\"")+"\""; \
			"\""+Replace string(String($r.refCode); "\""; "\"\"")+"\""; \
			"\""+Replace string(String($r.title); "\""; "\"\"")+"\""; \
			"\""+Replace string(String($r.party); "\""; "\"\"")+"\""; \
			"\""+Replace string(String($r.status); "\""; "\"\"")+"\""; \
			"\""+Replace string(String($r.dateText); "\""; "\"\"")+"\""; \
			"\""+Replace string(String($r.metricText); "\""; "\"\"")+"\""\
		)
		$lines.push($cells.join(","))
	End for each 
	$targetFile.parent.create()
	$targetFile.setText($lines.join("\n"))
	return New object("ok"; True; "rowCount"; $rows.length; "path"; $targetFile.path)

Function computeAnalytics($asOf : Date) : Object
	var $refDate : Date
	$refDate:=($asOf=!00-00-00!) ? cs.SafetyService.new().defaultRefDate() : $asOf
	var $windowEnd : Date
	$windowEnd:=Add to date($refDate; 0; 0; 3)

	var $totalBerths : Integer
	$totalBerths:=ds.Berth.query("active = true").length

	var $arrivedRes; $reservedRes : 4D.EntitySelection
	$arrivedRes:=ds.Reservation.query("resStatus = :1 and startDate <= :2 and endDate >= :3"; "Arrived"; $windowEnd; $refDate)
	$reservedRes:=ds.Reservation.query("resStatus = :1 and startDate <= :2 and endDate >= :3"; "Reserved"; $windowEnd; $refDate)

	var $enquiriesCount : Integer
	$enquiriesCount:=ds.Reservation.query("resStatus = :1"; "Enquiry").length

	// Active vessel holds count
	var $vesselsWithHold : Integer
	$vesselsWithHold:=0
	var $v : cs.VesselEntity
	For each ($v; ds.Vessel.all())
		If (Bool($v.departureHoldCheck($refDate).blocked))
			$vesselsWithHold:=$vesselsWithHold+1
		End if 
	End for each 

	var $openWOs : Integer
	$openWOs:=ds.WorkOrder.query("woStatus in :1"; New collection("Draft"; "Estimated"; "Approved"; "InProgress"; "SignedOff")).length

	var $unbilledSel : 4D.EntitySelection
	$unbilledSel:=ds.ServiceTransaction.query("invoiceID = null")
	var $unbilledGBP : Real
	$unbilledGBP:=($unbilledSel.length>0) ? Round($unbilledSel.sum("netAmountGBP"); 2) : 0

	var $paidSel; $issuedSel : 4D.EntitySelection
	$paidSel:=ds.Invoice.query("docType = :1 and invStatus = :2"; "Invoice"; "Paid")
	$issuedSel:=ds.Invoice.query("docType = :1 and invStatus = :2"; "Invoice"; "Issued")
	var $paidGBP; $issuedGBP : Real
	$paidGBP:=($paidSel.length>0) ? Round($paidSel.sum("grossTotalGBP"); 2) : 0
	$issuedGBP:=($issuedSel.length>0) ? Round($issuedSel.sum("grossTotalGBP"); 2) : 0

	// 1. Pontoon breakdown
	var $pontoons : Collection
	$pontoons:=New collection("Pontoon A"; "Pontoon B"; "Hammerhead H"; "Fuel Dock F")
	var $pontoonStats : Collection
	$pontoonStats:=New collection
	var $pName : Text
	For each ($pName; $pontoons)
		var $pBerths : 4D.EntitySelection
		$pBerths:=ds.Berth.query("pontoon = :1 and active = true"; $pName)
		var $pTotal; $pBusy : Integer
		$pTotal:=$pBerths.length
		$pBusy:=0
		var $pRev : Real
		$pRev:=0
		var $pb : cs.BerthEntity
		For each ($pb; $pBerths)
			var $bActive : 4D.EntitySelection
			$bActive:=ds.Reservation.query("berthID = :1 and resStatus in :2 and startDate <= :3 and endDate >= :4"; \
				$pb.ID; New collection("Reserved"; "Arrived"); $windowEnd; $refDate)
			If ($bActive.length>0)
				$pBusy:=$pBusy+1
			End if 
			var $bAllRes : 4D.EntitySelection
			$bAllRes:=ds.Reservation.query("berthID = :1 and resStatus in :2"; $pb.ID; New collection("Reserved"; "Arrived"; "Departed"))
			var $br : cs.ReservationEntity
			For each ($br; $bAllRes)
				$pRev:=Round(($pRev+$br.estimatedBerthageGBP); 2)
			End for each 
		End for each 
		var $occPct : Real
		$occPct:=($pTotal>0) ? Round((($pBusy/$pTotal)*100); 0) : 0
		$pontoonStats.push(New object(\
			"pontoon"; $pName; \
			"berthCount"; $pTotal; \
			"occupiedOrBooked"; $pBusy; \
			"occupancyPct"; $occPct; \
			"revenueGBP"; $pRev\
		))
	End for each 

	// 2. Yard resource utilisation
	var $yardStats : Collection
	$yardStats:=New collection
	var $yr : 4D.Entity
	For each ($yr; ds.YardResource.all().orderBy("ID asc"))
		var $ybActive : 4D.EntitySelection
		$ybActive:=ds.YardBooking.query("resourceID = :1 and yardStatus in :2"; $yr.ID; New collection("Scheduled"; "InProgress"))
		var $utilPct : Real
		$utilPct:=($yr.slotCapacity>0) ? Round((($ybActive.length/$yr.slotCapacity)*100); 0) : 0
		If ($utilPct>100)
			$utilPct:=100
		End if 
		$yardStats.push(New object(\
			"code"; $yr.code; \
			"name"; $yr.name; \
			"activeBookings"; $ybActive.length; \
			"slotCapacity"; $yr.slotCapacity; \
			"utilisationPct"; $utilPct\
		))
	End for each 

	// 3. Safety compliance breakdown
	var $docStatuses : Collection
	$docStatuses:=New collection("Valid"; "ExpiringSoon"; "Expired"; "Missing"; "ActiveHold")
	var $complianceStats : Collection
	$complianceStats:=New collection
	var $stName : Text
	For each ($stName; $docStatuses)
		var $cCount : Integer
		$cCount:=ds.SafetyDocument.query("docStatus = :1"; $stName).length
		$complianceStats.push(New object("status"; $stName; "count"; $cCount))
	End for each 

	return New object(\
		"kpis"; New object(\
			"totalBerths"; $totalBerths; \
			"arrivedCount"; $arrivedRes.length; \
			"reservedCount"; $reservedRes.length; \
			"enquiriesCount"; $enquiriesCount; \
			"vesselsWithHold"; $vesselsWithHold; \
			"openWorkOrders"; $openWOs; \
			"unbilledGBP"; $unbilledGBP; \
			"paidInvoicesGBP"; $paidGBP; \
			"issuedInvoicesGBP"; $issuedGBP\
		); \
		"pontoonStats"; $pontoonStats; \
		"yardStats"; $yardStats; \
		"complianceStats"; $complianceStats\
	)
