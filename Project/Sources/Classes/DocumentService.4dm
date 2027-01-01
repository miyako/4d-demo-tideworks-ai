// DocumentService.4dm — Native 4D PDF document generation for Invoices/Credit Notes, Work Orders, Berth Plans, and Safety Audit Reports

Class constructor()

Function executePrintJob($formName : Text; $pages : Collection; $outFile : 4D.File) : Object
	If ($outFile=Null)
		return New object("ok"; False; "error"; "Output PDF file target is required.")
	End if 
	$outFile.parent.create()
	If ($outFile.exists)
		$outFile.delete()
	End if 

	Try
		SET PRINT OPTION(Paper option; "A4")
		SET PRINT OPTION(Orientation option; 1)
		SET PRINT OPTION(Destination option; 3; $outFile.platformPath)
		OPEN PRINTING JOB
		var $pCtx : Object
		For each ($pCtx; $pages)
			var $printedH : Integer
			$printedH:=Print form($formName; $pCtx)
		End for each 
		CLOSE PRINTING JOB
	Catch
		return New object("ok"; False; "error"; "Printing job failed for "+$formName)
	End try

	var $sizeBytes : Real
	$sizeBytes:=$outFile.exists ? $outFile.size : 0
	return New object(\
		"ok"; ($outFile.exists && ($sizeBytes>1000)); \
		"form"; $formName; \
		"pageCount"; $pages.length; \
		"path"; $outFile.path; \
		"platformPath"; $outFile.platformPath; \
		"sizeBytes"; $sizeBytes\
	)

Function printInvoice($invoiceID : Integer; $outFile : 4D.File) : Object
	var $fmt : cs.FormatUtil
	$fmt:=cs.FormatUtil.new()
	var $chart : cs.ChartService
	$chart:=cs.ChartService.new()

	var $inv : cs.InvoiceEntity
	$inv:=ds.Invoice.get($invoiceID)
	If ($inv=Null)
		return New object("ok"; False; "error"; "Invoice not found.")
	End if 

	// Read exclusively from statutory documentSnapshotJSON when present for 100% reprint fidelity
	var $snap : Object
	If ($inv.documentSnapshotJSON#"")
		$snap:=JSON Parse($inv.documentSnapshotJSON)
	End if 
	If ($snap=Null)
		$snap:=New object(\
			"invoiceNo"; $inv.invoiceNo; \
			"docType"; $inv.docType; \
			"issueDate"; $fmt.isoDate($inv.issueDate); \
			"dueDate"; $fmt.isoDate($inv.dueDate); \
			"creditReason"; $inv.creditReason; \
			"originalInvoiceNo"; ""; \
			"owner"; New object("accountCode"; $inv.owner.accountCode; "fullName"; $inv.owner.fullName; "companyName"; $inv.owner.companyName; "address"; $inv.owner.address; "email"; $inv.owner.email); \
			"vessel"; ($inv.vessel#Null) ? New object("name"; $inv.vessel.name; "registrationNo"; $inv.vessel.registrationNo; "dimensions"; $inv.vessel.dimensionsSummary) : Null; \
			"currencyCode"; $inv.currencyCode; \
			"fxRateToGBP"; $inv.fxRateToGBP; \
			"netTotalGBP"; $inv.netTotalGBP; \
			"vatTotalGBP"; $inv.vatTotalGBP; \
			"grossTotalGBP"; $inv.grossTotalGBP; \
			"lines"; $inv.lines.toCollection()\
		)
	End if 

	var $isCredit : Boolean
	$isCredit:=(String($snap.docType)="CreditNote")
	var $docTitle : Text
	$docTitle:=$isCredit ? "CREDIT NOTE" : "TAX INVOICE"

	var $svg : Collection
	$svg:=New collection
	$svg.push("<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"532\" height=\"500\" viewBox=\"0 0 532 500\" font-family=\"Helvetica Neue, Arial, sans-serif\">")
	$svg.push("<rect x=\"0\" y=\"0\" width=\"532\" height=\"500\" fill=\"#FFFFFF\"/>")

	//Immutable status & lineage banner
	var $bannerBg; $bannerStroke; $bannerText : Text
	If ($isCredit)
		$bannerBg:="#FEF2F2"
		$bannerStroke:="#DC2626"
		$bannerText:="CREDIT REVERSAL OF "+String($snap.originalInvoiceNo)+" — Reason: "+String($snap.creditReason)
	Else 
		$bannerBg:="#F0F9FF"
		$bannerStroke:="#0284C7"
		$bannerText:="STATUTORY IMMUTABLE SNAPSHOT  |  Status: "+$inv.invStatus+((String($snap.originalInvoiceNo)#"") ? ("  |  Replaces "+String($snap.originalInvoiceNo)) : "")
	End if 
	$svg.push("<rect x=\"0\" y=\"2\" width=\"532\" height=\"26\" rx=\"4\" fill=\""+$bannerBg+"\" stroke=\""+$bannerStroke+"\" stroke-width=\"1\"/>")
	$svg.push("<text x=\"10\" y=\"18\" fill=\"#0F172A\" font-size=\"8.5\" font-weight=\"700\">"+$fmt.xmlEscape($bannerText)+"</text>")

	// Table header
	$svg.push("<rect x=\"0\" y=\"36\" width=\"532\" height=\"22\" rx=\"3\" fill=\"#0F172A\"/>")
	$svg.push("<text x=\"8\" y=\"50\" fill=\"#FFFFFF\" font-size=\"8.5\" font-weight=\"700\">CATEGORY</text>")
	$svg.push("<text x=\"86\" y=\"50\" fill=\"#FFFFFF\" font-size=\"8.5\" font-weight=\"700\">DESCRIPTION OF DELIVERED SERVICE</text>")
	$svg.push("<text x=\"328\" y=\"50\" fill=\"#FFFFFF\" font-size=\"8.5\" font-weight=\"700\" text-anchor=\"end\">QTY</text>")
	$svg.push("<text x=\"392\" y=\"50\" fill=\"#FFFFFF\" font-size=\"8.5\" font-weight=\"700\" text-anchor=\"end\">UNIT £</text>")
	$svg.push("<text x=\"452\" y=\"50\" fill=\"#FFFFFF\" font-size=\"8.5\" font-weight=\"700\" text-anchor=\"end\">VAT %</text>")
	$svg.push("<text x=\"524\" y=\"50\" fill=\"#FFFFFF\" font-size=\"8.5\" font-weight=\"700\" text-anchor=\"end\">GROSS £</text>")

	var $idx : Integer
	$idx:=0
	var $ln : Object
	For each ($ln; $snap.lines)
		If ($idx<13)
			var $ry : Integer
			$ry:=60+($idx*24)
			If (($idx%2)=1)
				$svg.push("<rect x=\"0\" y=\""+String($ry)+"\" width=\"532\" height=\"24\" fill=\"#F8FAFC\"/>")
			End if 
			$svg.push("<line x1=\"0\" y1=\""+String($ry+24)+"\" x2=\"532\" y2=\""+String($ry+24)+"\" stroke=\"#E2E8F0\" stroke-width=\"0.8\"/>")
			var $desc : Text
			$desc:=String($ln.description)
			If (Length($desc)>44)
				$desc:=Substring($desc; 1; 42)+".."
			End if 
			$svg.push("<text x=\"8\" y=\""+String($ry+15)+"\" fill=\"#334155\" font-size=\"8\" font-weight=\"700\">"+$fmt.xmlEscape(String($ln.chargeKind))+"</text>")
			$svg.push("<text x=\"86\" y=\""+String($ry+15)+"\" fill=\"#0F172A\" font-size=\"8.2\">"+$fmt.xmlEscape($desc)+"</text>")
			$svg.push("<text x=\"328\" y=\""+String($ry+15)+"\" fill=\"#334155\" font-size=\"8.2\" text-anchor=\"end\">"+$fmt.numText(Num($ln.qty); 1)+"</text>")
			$svg.push("<text x=\"392\" y=\""+String($ry+15)+"\" fill=\"#334155\" font-size=\"8.2\" text-anchor=\"end\">"+$fmt.numText(Num($ln.unitPriceGBP); 2)+"</text>")
			$svg.push("<text x=\"452\" y=\""+String($ry+15)+"\" fill=\"#334155\" font-size=\"8.2\" text-anchor=\"end\">"+$fmt.numText(Num($ln.vatRatePct); 0)+"%</text>")
			$svg.push("<text x=\"524\" y=\""+String($ry+15)+"\" fill=\"#0F172A\" font-size=\"8.5\" font-weight=\"700\" text-anchor=\"end\">"+$fmt.gbp(Num($ln.grossGBP))+"</text>")
		End if 
		$idx:=$idx+1
	End for each 

	// Financial breakdown box at bottom right of SVG body
	$svg.push("<rect x=\"296\" y=\"392\" width=\"236\" height=\"98\" rx=\"4\" fill=\"#F8FAFC\" stroke=\"#94A3B8\" stroke-width=\"1\"/>")
	$svg.push("<text x=\"308\" y=\"412\" fill=\"#334155\" font-size=\"9\">Net Subtotal (GBP):</text>")
	$svg.push("<text x=\"522\" y=\"412\" fill=\"#0F172A\" font-size=\"9\" font-weight=\"700\" text-anchor=\"end\">"+$fmt.gbp(Num($snap.netTotalGBP))+"</text>")
	$svg.push("<text x=\"308\" y=\"430\" fill=\"#334155\" font-size=\"9\">UK VAT Total (GBP):</text>")
	$svg.push("<text x=\"522\" y=\"430\" fill=\"#0F172A\" font-size=\"9\" font-weight=\"700\" text-anchor=\"end\">"+$fmt.gbp(Num($snap.vatTotalGBP))+"</text>")
	$svg.push("<line x1=\"308\" y1=\"440\" x2=\"522\" y2=\"440\" stroke=\"#CBD5E1\" stroke-width=\"1\"/>")
	$svg.push("<text x=\"308\" y=\"458\" fill=\"#0F172A\" font-size=\"10.5\" font-weight=\"700\">TOTAL (GBP):</text>")
	$svg.push("<text x=\"522\" y=\"458\" fill=\"#0F172A\" font-size=\"10.5\" font-weight=\"700\" text-anchor=\"end\">"+$fmt.gbp(Num($snap.grossTotalGBP))+"</text>")

	var $ccy : Text
	$ccy:=String($snap.currencyCode)
	If (($ccy#"") && ($ccy#"GBP"))
		var $fxGross : Real
		$fxGross:=Round((Num($snap.grossTotalGBP)*Num($snap.fxRateToGBP)); 2)
		$svg.push("<text x=\"308\" y=\"478\" fill=\"#0369A1\" font-size=\"8.5\" font-weight=\"700\">FX Equiv ("+$ccy+" @ "+$fmt.numText(Num($snap.fxRateToGBP); 3)+"):</text>")
		$svg.push("<text x=\"522\" y=\"478\" fill=\"#0369A1\" font-size=\"8.5\" font-weight=\"700\" text-anchor=\"end\">"+$fmt.money($fxGross; $ccy)+"</text>")
	Else 
		$svg.push("<text x=\"308\" y=\"478\" fill=\"#64748B\" font-size=\"8\">Settlement Currency: Pound Sterling (GBP)</text>")
	End if 

	// Remittance & Immutability Note on left
	$svg.push("<rect x=\"0\" y=\"392\" width=\"284\" height=\"98\" rx=\"4\" fill=\"#FFFBEB\" stroke=\"#F59E0B\" stroke-width=\"1\"/>")
	$svg.push("<text x=\"10\" y=\"410\" fill=\"#92400E\" font-size=\"8.5\" font-weight=\"700\">ACCOUNTING &amp; AUDIT NOTICE</text>")
	$svg.push("<text x=\"10\" y=\"426\" fill=\"#334155\" font-size=\"8\"> VAT Reg: GB 419 8820 14  |  Sort: 40-21-09  |  Acct: 81402911</text>")
	$svg.push("<text x=\"10\" y=\"442\" fill=\"#334155\" font-size=\"8\">Issued financial documents are locked against modification.</text>")
	$svg.push("<text x=\"10\" y=\"456\" fill=\"#334155\" font-size=\"8\">Adjustments are processed exclusively via numbered Credit</text>")
	$svg.push("<text x=\"10\" y=\"470\" fill=\"#334155\" font-size=\"8\">Notes (CRN) and linked replacement Invoices.</text>")

	$svg.push("</svg>")

	var $vBlock : Text
	If ($snap.vessel#Null)
		$vBlock:=String($snap.vessel.name)+" ("+String($snap.vessel.registrationNo)+")\n"+String($snap.vessel.dimensions)+"\nDue Date: "+String($snap.dueDate)
	Else 
		$vBlock:="General Marina Account\nDue Date: "+String($snap.dueDate)
	End if 

	var $pageCtx : Object
	$pageCtx:=New object(\
		"docTitle"; $docTitle; \
		"docNumber"; String($snap.invoiceNo); \
		"issueDateText"; "Issued: "+String($snap.issueDate)+"  |  Status: "+$inv.invStatus; \
		"partyTitle"; "BILLED CUSTOMER ACCOUNT ("+String($snap.owner.accountCode)+")"; \
		"partyLines"; String($snap.owner.fullName)+((String($snap.owner.companyName)#"") ? (" — "+String($snap.owner.companyName)) : "")+"\n"+String($snap.owner.address)+"\n"+String($snap.owner.email); \
		"subjectTitle"; "VESSEL & SETTLEMENT TERMS"; \
		"subjectLines"; $vBlock; \
		"bodyPicture"; $chart.svgToPicture($svg.join("\n")); \
		"summaryLeft"; "Rendered from immutable statutory snapshot ("+String($snap.lines.length)+" line items)."; \
		"summaryRight"; "AMOUNT: "+$fmt.gbp(Num($snap.grossTotalGBP)); \
		"footerLeft"; "TideWorks Marina Operations — Bluehaven Harbour Authority Ltd"; \
		"footerRight"; "Page 1 of 1"\
	)

	return This.executePrintJob("PrintInvoice"; New collection($pageCtx); $outFile)

Function printWorkOrder($workOrderID : Integer; $outFile : 4D.File) : Object
	var $fmt : cs.FormatUtil
	$fmt:=cs.FormatUtil.new()
	var $chart : cs.ChartService
	$chart:=cs.ChartService.new()

	var $wo : cs.WorkOrderEntity
	$wo:=ds.WorkOrder.get($workOrderID)
	If ($wo=Null)
		return New object("ok"; False; "error"; "Work order not found.")
	End if 

	var $svg : Collection
	$svg:=New collection
	$svg.push("<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"532\" height=\"500\" viewBox=\"0 0 532 500\" font-family=\"Helvetica Neue, Arial, sans-serif\">")
	$svg.push("<rect x=\"0\" y=\"0\" width=\"532\" height=\"500\" fill=\"#FFFFFF\"/>")

	$svg.push("<rect x=\"0\" y=\"2\" width=\"532\" height=\"28\" rx=\"4\" fill=\"#EFF6FF\" stroke=\"#3B82F6\" stroke-width=\"1\"/>")
	$svg.push("<text x=\"10\" y=\"19\" fill=\"#1E3A8A\" font-size=\"9\" font-weight=\"700\">SCOPE: "+$fmt.xmlEscape($wo.title)+"  ["+$fmt.xmlEscape($wo.tradeCategory)+" | Status: "+$fmt.xmlEscape($wo.woStatus)+"]</text>")

	$svg.push("<rect x=\"0\" y=\"38\" width=\"532\" height=\"22\" rx=\"3\" fill=\"#112A45\"/>")
	$svg.push("<text x=\"8\" y=\"52\" fill=\"#FFFFFF\" font-size=\"8.5\" font-weight=\"700\">TYPE</text>")
	$svg.push("<text x=\"68\" y=\"52\" fill=\"#FFFFFF\" font-size=\"8.5\" font-weight=\"700\">ITEM CODE</text>")
	$svg.push("<text x=\"148\" y=\"52\" fill=\"#FFFFFF\" font-size=\"8.5\" font-weight=\"700\">ENGINEERING LABOUR / MARINE PART</text>")
	$svg.push("<text x=\"382\" y=\"52\" fill=\"#FFFFFF\" font-size=\"8.5\" font-weight=\"700\" text-anchor=\"end\">QTY</text>")
	$svg.push("<text x=\"452\" y=\"52\" fill=\"#FFFFFF\" font-size=\"8.5\" font-weight=\"700\" text-anchor=\"end\">RATE £</text>")
	$svg.push("<text x=\"524\" y=\"52\" fill=\"#FFFFFF\" font-size=\"8.5\" font-weight=\"700\" text-anchor=\"end\">LINE £</text>")

	var $labourSum; $partsSum : Real
	$labourSum:=0
	$partsSum:=0
	var $idx : Integer
	$idx:=0
	var $ln : 4D.Entity
	For each ($ln; $wo.lines.orderBy("ID asc"))
		If ($ln.lineKind="Labour")
			$labourSum:=Round(($labourSum+$ln.lineTotalGBP); 2)
		Else 
			$partsSum:=Round(($partsSum+$ln.lineTotalGBP); 2)
		End if 
		If ($idx<11)
			var $ry : Integer
			$ry:=62+($idx*24)
			If (($idx%2)=1)
				$svg.push("<rect x=\"0\" y=\""+String($ry)+"\" width=\"532\" height=\"24\" fill=\"#F8FAFC\"/>")
			End if 
			$svg.push("<line x1=\"0\" y1=\""+String($ry+24)+"\" x2=\"532\" y2=\""+String($ry+24)+"\" stroke=\"#E2E8F0\" stroke-width=\"0.8\"/>")
			$svg.push("<text x=\"8\" y=\""+String($ry+15)+"\" fill=\"#0369A1\" font-size=\"8\" font-weight=\"700\">"+$fmt.xmlEscape($ln.lineKind)+"</text>")
			$svg.push("<text x=\"68\" y=\""+String($ry+15)+"\" fill=\"#475569\" font-size=\"8\">"+$fmt.xmlEscape($ln.itemCode)+"</text>")
			$svg.push("<text x=\"148\" y=\""+String($ry+15)+"\" fill=\"#0F172A\" font-size=\"8.2\">"+$fmt.xmlEscape($ln.description)+"</text>")
			$svg.push("<text x=\"382\" y=\""+String($ry+15)+"\" fill=\"#334155\" font-size=\"8.2\" text-anchor=\"end\">"+$fmt.numText($ln.qty; 1)+"</text>")
			$svg.push("<text x=\"452\" y=\""+String($ry+15)+"\" fill=\"#334155\" font-size=\"8.2\" text-anchor=\"end\">"+$fmt.numText($ln.unitCostGBP; 2)+"</text>")
			$svg.push("<text x=\"524\" y=\""+String($ry+15)+"\" fill=\"#0F172A\" font-size=\"8.5\" font-weight=\"700\" text-anchor=\"end\">"+$fmt.gbp($ln.lineTotalGBP)+"</text>")
		End if 
		$idx:=$idx+1
	End for each 

	// Progress & Engineering Log box
	$svg.push("<rect x=\"0\" y=\"340\" width=\"532\" height=\"64\" rx=\"4\" fill=\"#F8FAFC\" stroke=\"#CBD5E1\" stroke-width=\"1\"/>")
	$svg.push("<text x=\"10\" y=\"356\" fill=\"#0F172A\" font-size=\"8.5\" font-weight=\"700\">YARD &amp; ENGINEERING PROGRESS LOG</text>")
	$svg.push("<text x=\"10\" y=\"374\" fill=\"#334155\" font-size=\"8.2\">"+$fmt.xmlEscape($wo.progressNotes)+"</text>")
	var $yardInfo : Text
	$yardInfo:=($wo.yardBooking#Null) ? ("Linked Yard Slot: "+$wo.yardBooking.bookingRef+" ("+$wo.yardBooking.serviceKind+" on "+$fmt.isoDate($wo.yardBooking.bookingDate)+")") : "Alongside Pontoon Service"
	$svg.push("<text x=\"10\" y=\"392\" fill=\"#0369A1\" font-size=\"8\" font-weight=\"700\">"+$fmt.xmlEscape($yardInfo)+"</text>")

	// Sign-off & Cost Summary boxes
	$svg.push("<rect x=\"0\" y=\"414\" width=\"276\" height=\"78\" rx=\"4\" fill=\"#FFFFFF\" stroke=\"#94A3B8\" stroke-width=\"1\"/>")
	$svg.push("<text x=\"10\" y=\"430\" fill=\"#0F172A\" font-size=\"8.5\" font-weight=\"700\">AUTHORISATION &amp; COMPLETION SIGN-OFF</text>")
	$svg.push("<text x=\"10\" y=\"448\" fill=\"#334155\" font-size=\"8\">Owner Approval: "+(String($wo.approvedBy)#"" ? ($fmt.xmlEscape($wo.approvedBy)+" ("+$fmt.isoDate($wo.approvedDate)+")") : "Pending owner signature")+"</text>")
	$svg.push("<text x=\"10\" y=\"466\" fill=\"#334155\" font-size=\"8\">Yard Sign-Off: "+(String($wo.signedOffBy)#"" ? ($fmt.xmlEscape($wo.signedOffBy)+" ("+$fmt.isoDate($wo.signedOffDate)+")") : "Open — awaiting completion test")+"</text>")
	$svg.push("<line x1=\"10\" y1=\"484\" x2=\"260\" y2=\"484\" stroke=\"#CBD5E1\" stroke-dasharray=\"3,3\"/>")

	var $vatEst : Real
	$vatEst:=Round(($wo.estimateGBP*0.2); 2)
	$svg.push("<rect x=\"288\" y=\"414\" width=\"244\" height=\"78\" rx=\"4\" fill=\"#F8FAFC\" stroke=\"#94A3B8\" stroke-width=\"1\"/>")
	$svg.push("<text x=\"300\" y=\"432\" fill=\"#334155\" font-size=\"8.5\">Labour Subtotal: "+$fmt.gbp($labourSum)+"</text>")
	$svg.push("<text x=\"300\" y=\"448\" fill=\"#334155\" font-size=\"8.5\">Parts &amp; Materials: "+$fmt.gbp($partsSum)+"</text>")
	$svg.push("<text x=\"300\" y=\"464\" fill=\"#334155\" font-size=\"8.5\">Estimated VAT (20%): "+$fmt.gbp($vatEst)+"</text>")
	$svg.push("<text x=\"300\" y=\"482\" fill=\"#0F172A\" font-size=\"9.5\" font-weight=\"700\">ESTIMATE INC. VAT: "+$fmt.gbp($wo.estimateGBP+$vatEst)+"</text>")

	$svg.push("</svg>")

	var $v : cs.VesselEntity
	$v:=$wo.vessel
	var $conLines : Text
	If ($wo.contractor#Null)
		$conLines:=$wo.contractor.name+"\nSpecialty: "+$wo.contractor.specialty+"\nLiability Cover Exp: "+$fmt.isoDate($wo.contractor.liabilityInsuranceExpiry)
	Else 
		$conLines:="Bluehaven Marina In-House Engineering Team"
	End if 

	var $pageCtx : Object
	$pageCtx:=New object(\
		"docTitle"; "WORK ORDER"; \
		"docNumber"; $wo.woRef; \
		"issueDateText"; "Opened: "+$fmt.isoDate($wo.openedDate)+"  |  "+$wo.woStatus; \
		"partyTitle"; "VESSEL & OWNER DETAILS"; \
		"partyLines"; (($v#Null) ? ($v.name+" ("+$v.registrationNo+") — "+$v.ownerName+"\n"+$v.dimensionsSummary+"\n"+$v.handlingNotes) : ""); \
		"subjectTitle"; "ASSIGNED MARINE CONTRACTOR"; \
		"subjectLines"; $conLines; \
		"bodyPicture"; $chart.svgToPicture($svg.join("\n")); \
		"summaryLeft"; "Lifecycle: Draft -> Estimated -> Approved -> InProgress -> SignedOff -> Invoiced"; \
		"summaryRight"; "NET ESTIMATE: "+$fmt.gbp($wo.estimateGBP); \
		"footerLeft"; "TideWorks Boatyard Engineering Control — Falmouth Haven"; \
		"footerRight"; "Page 1 of 1"\
	)

	return This.executePrintJob("PrintWorkOrder"; New collection($pageCtx); $outFile)

Function printHarbourBerthPlan($asOf : Date; $outFile : 4D.File) : Object
	var $fmt : cs.FormatUtil
	$fmt:=cs.FormatUtil.new()
	var $chart : cs.ChartService
	$chart:=cs.ChartService.new()
	var $refDate : Date
	$refDate:=($asOf=!00-00-00!) ? cs.SafetyService.new().defaultRefDate() : $asOf
	var $endWin : Date
	$endWin:=Add to date($refDate; 0; 0; 3)

	var $svg : Collection
	$svg:=New collection
	$svg.push("<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"532\" height=\"500\" viewBox=\"0 0 532 500\" font-family=\"Helvetica Neue, Arial, sans-serif\">")
	$svg.push("<rect x=\"0\" y=\"0\" width=\"532\" height=\"500\" fill=\"#FFFFFF\"/>")

	// Embedded Print-Safe Vector Pontoon Occupancy Diagram (top 140pt)
	$svg.push("<rect x=\"0\" y=\"2\" width=\"532\" height=\"138\" rx=\"5\" fill=\"#F0F9FF\" stroke=\"#0284C7\" stroke-width=\"1\"/>")
	$svg.push("<text x=\"10\" y=\"18\" fill=\"#0F172A\" font-size=\"9\" font-weight=\"700\">PONTOON OCCUPANCY SCHEMATIC ("+$fmt.isoDate($refDate)+" TO "+$fmt.isoDate($endWin)+")</text>")

	var $idxB : Integer
	$idxB:=0
	var $b : cs.BerthEntity
	For each ($b; ds.Berth.all().orderBy("sortOrder asc"))
		var $col; $row : Integer
		$col:=$idxB%6
		$row:=Int($idxB/6)
		var $bx; $by : Integer
		$bx:=10+($col*86)
		$by:=28+($row*35)

		var $act : 4D.EntitySelection
		$act:=ds.Reservation.query("berthID = :1 and resStatus in :2 and startDate <= :3 and endDate >= :4"; \
			$b.ID; New collection("Arrived"; "Reserved"); $endWin; $refDate)
		var $bg; $fg; $stTxt : Text
		If ($act.length>0)
			var $rTop : cs.ReservationEntity
			$rTop:=$act.first()
			If ($rTop.resStatus="Arrived")
				$bg:="#DCFCE7"
				$fg:="#166534"
				$stTxt:="ARRIVED"
			Else 
				$bg:="#E0F2FE"
				$fg:="#075985"
				$stTxt:="RESERVED"
			End if 
		Else 
			$bg:="#FEF3C7"
			$fg:="#92400E"
			$stTxt:="OPEN "+$fmt.numText($b.maxBeamM; 1)+"m"
		End if 
		$svg.push("<rect x=\""+String($bx)+"\" y=\""+String($by)+"\" width=\"80\" height=\"29\" rx=\"3\" fill=\""+$bg+"\" stroke=\""+$fg+"\" stroke-width=\"1\"/>")
		$svg.push("<text x=\""+String($bx+6)+"\" y=\""+String($by+12)+"\" fill=\""+$fg+"\" font-size=\"8\" font-weight=\"700\">"+$fmt.xmlEscape($b.code)+"</text>")
		$svg.push("<text x=\""+String($bx+6)+"\" y=\""+String($by+23)+"\" fill=\"#334155\" font-size=\"7\">"+$fmt.xmlEscape($stTxt)+"</text>")
		$idxB:=$idxB+1
	End for each 

	// Active Reservations & Movements Table below schematic
	$svg.push("<rect x=\"0\" y=\"148\" width=\"532\" height=\"21\" rx=\"3\" fill=\"#0E293C\"/>")
	$svg.push("<text x=\"8\" y=\"162\" fill=\"#FFFFFF\" font-size=\"8\" font-weight=\"700\">BERTH</text>")
	$svg.push("<text x=\"56\" y=\"162\" fill=\"#FFFFFF\" font-size=\"8\" font-weight=\"700\">VESSEL &amp; HULL</text>")
	$svg.push("<text x=\"208\" y=\"162\" fill=\"#FFFFFF\" font-size=\"8\" font-weight=\"700\">LOA x BEAM</text>")
	$svg.push("<text x=\"282\" y=\"162\" fill=\"#FFFFFF\" font-size=\"8\" font-weight=\"700\">STAY WINDOW</text>")
	$svg.push("<text x=\"408\" y=\"162\" fill=\"#FFFFFF\" font-size=\"8\" font-weight=\"700\">STATUS</text>")
	$svg.push("<text x=\"468\" y=\"162\" fill=\"#FFFFFF\" font-size=\"8\" font-weight=\"700\">COMPLIANCE</text>")

	var $rSel : 4D.EntitySelection
	$rSel:=ds.Reservation.query("resStatus in :1 and endDate >= :2"; New collection("Arrived"; "Reserved"; "Enquiry"); $refDate).orderBy("berth.sortOrder asc, startDate asc")
	var $rIdx : Integer
	$rIdx:=0
	var $r : cs.ReservationEntity
	For each ($r; $rSel)
		If ($rIdx<15)
			var $ry : Integer
			$ry:=171+($rIdx*21)
			If (($rIdx%2)=1)
				$svg.push("<rect x=\"0\" y=\""+String($ry)+"\" width=\"532\" height=\"21\" fill=\"#F8FAFC\"/>")
			End if 
			$svg.push("<line x1=\"0\" y1=\""+String($ry+21)+"\" x2=\"532\" y2=\""+String($ry+21)+"\" stroke=\"#E2E8F0\" stroke-width=\"0.7\"/>")
			var $vEnt : cs.VesselEntity
			$vEnt:=$r.vessel
			var $compTxt; $compCol : Text
			$compTxt:="Clear"
			$compCol:="#15803D"
			If (($vEnt#Null) && Bool($vEnt.departureHoldCheck($refDate).blocked))
				$compTxt:="HOLD"
				$compCol:="#DC2626"
			End if 
			$svg.push("<text x=\"8\" y=\""+String($ry+14)+"\" fill=\"#0F172A\" font-size=\"8\" font-weight=\"700\">"+$fmt.xmlEscape($r.berthCode)+"</text>")
			$svg.push("<text x=\"56\" y=\""+String($ry+14)+"\" fill=\"#0F172A\" font-size=\"8\">"+$fmt.xmlEscape($r.vesselName+" ("+(($vEnt#Null) ? $vEnt.hullType : "")+")")+"</text>")
			$svg.push("<text x=\"208\" y=\""+String($ry+14)+"\" fill=\"#334155\" font-size=\"8\">"+(($vEnt#Null) ? ($fmt.numText($vEnt.lengthM; 1)+"x"+$fmt.numText($vEnt.beamM; 1)+"m") : "")+"</text>")
			$svg.push("<text x=\"282\" y=\""+String($ry+14)+"\" fill=\"#334155\" font-size=\"7.8\">"+$fmt.isoDate($r.startDate)+".."+$fmt.isoDate($r.endDate)+"</text>")
			$svg.push("<text x=\"408\" y=\""+String($ry+14)+"\" fill=\"#0369A1\" font-size=\"8\" font-weight=\"700\">"+$fmt.xmlEscape($r.resStatus)+"</text>")
			$svg.push("<text x=\"468\" y=\""+String($ry+14)+"\" fill=\""+$compCol+"\" font-size=\"8\" font-weight=\"700\">"+$compTxt+"</text>")
		End if 
		$rIdx:=$rIdx+1
	End for each 

	$svg.push("</svg>")

	var $cond : Object
	$cond:=cs.ExternalApiService.new().currentHarbourConditions()
	var $kpis : Object
	$kpis:=cs.SearchAnalyticsService.new().computeAnalytics($refDate).kpis

	var $pageCtx : Object
	$pageCtx:=New object(\
		"docTitle"; "BERTH & MOVEMENT PLAN"; \
		"docNumber"; "HMP-"+Replace string($fmt.isoDate($refDate); "-"; ""); \
		"issueDateText"; "Operational Date: "+$fmt.isoDate($refDate); \
		"partyTitle"; "HARBOURMASTER WATCH SUMMARY"; \
		"partyLines"; "Active Berths: "+String($kpis.totalBerths)+"  |  Arrived: "+String($kpis.arrivedCount)+"  |  Reserved: "+String($kpis.reservedCount)+"\nPending Enquiries: "+String($kpis.enquiriesCount)+"  |  Active Departure Holds: "+String($kpis.vesselsWithHold); \
		"subjectTitle"; "MARINE WEATHER & TIDAL BRIEF"; \
		"subjectLines"; String($cond.headerBadge)+"\n"+String($cond.liftAdvisory)+"\n"+String($cond.holidaySummary); \
		"bodyPicture"; $chart.svgToPicture($svg.join("\n")); \
		"summaryLeft"; "Generated from live ORDA Berth, Reservation & VesselMovement tables."; \
		"summaryRight"; String($rSel.length)+" ACTIVE ALLOCATIONS"; \
		"footerLeft"; "Bluehaven Harbour Office — VHF Ch 80 Watch Desk"; \
		"footerRight"; "Page 1 of 1"\
	)

	return This.executePrintJob("PrintBerthPlan"; New collection($pageCtx); $outFile)

Function printSafetyExpiryReport($asOf : Date; $outFile : 4D.File) : Object
	var $fmt : cs.FormatUtil
	$fmt:=cs.FormatUtil.new()
	var $chart : cs.ChartService
	$chart:=cs.ChartService.new()
	var $safety : cs.SafetyService
	$safety:=cs.SafetyService.new()
	var $refDate : Date
	$refDate:=($asOf=!00-00-00!) ? $safety.defaultRefDate() : $asOf

	// Run escalation scan first so statuses are current
	var $esc : Object
	$esc:=$safety.runExpiryEscalation($refDate)

	// Collect all non-valid or departure-blocking documents first, then sample valid documents
	var $flaggedSel : 4D.EntitySelection
	$flaggedSel:=ds.SafetyDocument.query("docStatus # :1 or blocksDeparture = true"; "Valid").orderBy("blocksDeparture desc, expiresOn asc")
	var $validSel : 4D.EntitySelection
	$validSel:=ds.SafetyDocument.query("docStatus = :1 and blocksDeparture = false"; "Valid").orderBy("expiresOn asc")

	var $allRows : Collection
	$allRows:=New collection
	var $d : 4D.Entity
	For each ($d; $flaggedSel)
		$allRows.push($d)
	End for each 
	var $vAdded : Integer
	$vAdded:=0
	For each ($d; $validSel)
		If ($vAdded<8)
			$allRows.push($d)
			$vAdded:=$vAdded+1
		End if 
	End for each 

	var $perPage; $totalPages; $pNum : Integer
	$perPage:=17
	$totalPages:=Int((($allRows.length-1)/$perPage))+1
	If ($totalPages<1)
		$totalPages:=1
	End if 

	var $pages : Collection
	$pages:=New collection
	For ($pNum; 1; $totalPages)
		var $startIdx; $endIdx : Integer
		$startIdx:=($pNum-1)*$perPage
		$endIdx:=$startIdx+$perPage-1
		If ($endIdx>=($allRows.length))
			$endIdx:=$allRows.length-1
		End if 

		var $svg : Collection
		$svg:=New collection
		$svg.push("<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"532\" height=\"500\" viewBox=\"0 0 532 500\" font-family=\"Helvetica Neue, Arial, sans-serif\">")
		$svg.push("<rect x=\"0\" y=\"0\" width=\"532\" height=\"500\" fill=\"#FFFFFF\"/>")

		$svg.push("<rect x=\"0\" y=\"2\" width=\"532\" height=\"22\" rx=\"3\" fill=\"#2B1620\"/>")
		$svg.push("<text x=\"8\" y=\"16\" fill=\"#FFFFFF\" font-size=\"8\" font-weight=\"700\">VESSEL</text>")
		$svg.push("<text x=\"126\" y=\"16\" fill=\"#FFFFFF\" font-size=\"8\" font-weight=\"700\">DOCUMENT TYPE</text>")
		$svg.push("<text x=\"236\" y=\"16\" fill=\"#FFFFFF\" font-size=\"8\" font-weight=\"700\">REFERENCE</text>")
		$svg.push("<text x=\"334\" y=\"16\" fill=\"#FFFFFF\" font-size=\"8\" font-weight=\"700\">EXPIRES</text>")
		$svg.push("<text x=\"404\" y=\"16\" fill=\"#FFFFFF\" font-size=\"8\" font-weight=\"700\">STATUS</text>")
		$svg.push("<text x=\"478\" y=\"16\" fill=\"#FFFFFF\" font-size=\"8\" font-weight=\"700\">GATE</text>")

		var $rowLocal : Integer
		$rowLocal:=0
		var $rIdx : Integer
		For ($rIdx; $startIdx; $endIdx)
			var $sd : 4D.Entity
			$sd:=$allRows[$rIdx]
			var $ry : Integer
			$ry:=26+($rowLocal*26)
			If (($rowLocal%2)=1)
				$svg.push("<rect x=\"0\" y=\""+String($ry)+"\" width=\"532\" height=\"26\" fill=\"#F8FAFC\"/>")
			End if 
			$svg.push("<line x1=\"0\" y1=\""+String($ry+26)+"\" x2=\"532\" y2=\""+String($ry+26)+"\" stroke=\"#E2E8F0\" stroke-width=\"0.8\"/>")

			var $stCol : Text
			Case of 
				: (($sd.docStatus="Expired") || ($sd.docStatus="ActiveHold") || ($sd.docStatus="Missing"))
					$stCol:="#DC2626"
				: ($sd.docStatus="ExpiringSoon")
					$stCol:="#D97706"
				Else 
					$stCol:="#15803D"
			End case 

			var $vName : Text
			$vName:=($sd.vessel#Null) ? $sd.vessel.name : ""
			$svg.push("<text x=\"8\" y=\""+String($ry+16)+"\" fill=\"#0F172A\" font-size=\"8\" font-weight=\"700\">"+$fmt.xmlEscape($vName)+"</text>")
			$svg.push("<text x=\"126\" y=\""+String($ry+16)+"\" fill=\"#334155\" font-size=\"8\">"+$fmt.xmlEscape($sd.docType)+"</text>")
			$svg.push("<text x=\"236\" y=\""+String($ry+16)+"\" fill=\"#334155\" font-size=\"8\">"+$fmt.xmlEscape($sd.referenceNo)+"</text>")
			$svg.push("<text x=\"334\" y=\""+String($ry+16)+"\" fill=\"#334155\" font-size=\"8\">"+(($sd.expiresOn#!00-00-00!) ? $fmt.isoDate($sd.expiresOn) : "MISSING")+"</text>")
			$svg.push("<text x=\"404\" y=\""+String($ry+16)+"\" fill=\""+$stCol+"\" font-size=\"8\" font-weight=\"700\">"+$fmt.xmlEscape($sd.docStatus)+"</text>")
			$svg.push("<text x=\"478\" y=\""+String($ry+16)+"\" fill=\""+(Bool($sd.blocksDeparture) ? "#DC2626" : "#64748B")+"\" font-size=\"7.8\" font-weight=\"700\">"+(Bool($sd.blocksDeparture) ? "BLOCK" : "Clear")+"</text>")
			$rowLocal:=$rowLocal+1
		End for 

		$svg.push("</svg>")

		$pages.push(New object(\
			"docTitle"; "SAFETY & EXPIRY AUDIT"; \
			"docNumber"; "SAF-"+Replace string($fmt.isoDate($refDate); "-"; ""); \
			"issueDateText"; "Audit Date: "+$fmt.isoDate($refDate); \
			"partyTitle"; "ESCALATION SUMMARY"; \
			"partyLines"; "Expired / Missing: "+String($esc.expiredOrMissingCount)+"  |  Expiring <=30d: "+String($esc.expiringSoonCount)+"\nActive Safety Holds: "+String($esc.activeHoldCount)+"  |  Total Audited: "+String($esc.totalChecked); \
			"subjectTitle"; "DEPARTURE CLEARANCE POLICY"; \
			"subjectLines"; "Vessels marked BLOCK cannot be cleared for harbour departure\nwithout resolving the hold or recording a signed Harbourmaster\nAuthorisedDepartureOverride in VesselMovement."; \
			"bodyPicture"; $chart.svgToPicture($svg.join("\n")); \
			"summaryLeft"; "Mandatory insurance, registration, LPG BSS & hot-work register."; \
			"summaryRight"; String($flaggedSel.length)+" ESCALATED ITEMS"; \
			"footerLeft"; "Bluehaven Marina Safety & Compliance Office"; \
			"footerRight"; "Page "+String($pNum)+" of "+String($totalPages)\
		))
	End for 

	return This.executePrintJob("PrintSafetyReport"; $pages; $outFile)

Function exportSampleSet() : Object
	var $samplesDir : 4D.Folder
	$samplesDir:=Folder(fk database folder).folder("docs").folder("samples")
	$samplesDir.create()

	var $refDate : Date
	$refDate:=cs.SafetyService.new().defaultRefDate()
	var $files : Collection
	$files:=New collection

	var $inv1 : cs.InvoiceEntity
	$inv1:=ds.Invoice.query("invoiceNo = :1"; "INV-2027-0001").first()
	If ($inv1#Null)
		$files.push(This.printInvoice($inv1.ID; $samplesDir.file("invoice-INV-2027-0001.pdf")))
	End if 

	var $crn1 : cs.InvoiceEntity
	$crn1:=ds.Invoice.query("invoiceNo = :1"; "CRN-2027-0001").first()
	If ($crn1#Null)
		$files.push(This.printInvoice($crn1.ID; $samplesDir.file("credit-note-CRN-2027-0001.pdf")))
	End if 

	var $wo2 : cs.WorkOrderEntity
	$wo2:=ds.WorkOrder.query("woRef = :1"; "WO-2027-0002").first()
	If ($wo2#Null)
		$files.push(This.printWorkOrder($wo2.ID; $samplesDir.file("work-order-WO-2027-0002.pdf")))
	End if 

	$files.push(This.printHarbourBerthPlan($refDate; $samplesDir.file("harbour-berth-plan.pdf")))
	$files.push(This.printSafetyExpiryReport($refDate; $samplesDir.file("safety-expiry-report.pdf")))

	return New object(\
		"ok"; True; \
		"generatedAt"; Timestamp; \
		"count"; $files.length; \
		"files"; $files\
	)
