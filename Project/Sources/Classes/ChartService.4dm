// ChartService.4dm — Native 4D SVG picture generators for Harbour Basin Map, 14-Day Berth Timeline, Boatyard Board, and Analytics

Class constructor()

Function svgToPicture($svgXml : Text) : Picture
	var $blob : Blob
	CONVERT FROM TEXT($svgXml; "UTF-8"; $blob)
	var $pic : Picture
	BLOB TO PICTURE($blob; $pic; ".svg")
	return $pic

Function renderHarbourBasinPlan($asOf : Date; $selectedBerthCode : Text; $palette : Object) : Picture
	var $fmt : cs.FormatUtil
	$fmt:=cs.FormatUtil.new()
	var $refDate : Date
	$refDate:=($asOf=!00-00-00!) ? cs.SafetyService.new().defaultRefDate() : $asOf
	var $windowEnd : Date
	$windowEnd:=Add to date($refDate; 0; 0; 3)

	var $p : Object
	$p:=($palette#Null) ? $palette : cs.PreferencesService.new().themePalette("Admiralty Navy"; False)

	var $svg : Collection
	$svg:=New collection
	$svg.push("<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"680\" height=\"360\" viewBox=\"0 0 680 360\" font-family=\"Helvetica Neue, Arial, sans-serif\">")
	$svg.push("<defs>")
	$svg.push("<linearGradient id=\"seaGrad\" x1=\"0\" y1=\"0\" x2=\"1\" y2=\"1\">")
	$svg.push("<stop offset=\"0%\" stop-color=\""+$p.waterDeep+"\"/>")
	$svg.push("<stop offset=\"100%\" stop-color=\""+$p.waterShallow+"\"/>")
	$svg.push("</linearGradient>")
	$svg.push("</defs>")

	// Basin water & bathymetric contours
	$svg.push("<rect x=\"0\" y=\"0\" width=\"680\" height=\"360\" rx=\"8\" fill=\"url(#seaGrad)\"/>")
	$svg.push("<path d=\"M 40 48 Q 340 24 650 68\" fill=\"none\" stroke=\"#38BDF8\" stroke-opacity=\"0.22\" stroke-width=\"1.5\" stroke-dasharray=\"5,5\"/>")
	$svg.push("<path d=\"M 40 185 Q 350 165 650 205\" fill=\"none\" stroke=\"#38BDF8\" stroke-opacity=\"0.18\" stroke-width=\"1.5\" stroke-dasharray=\"5,5\"/>")
	$svg.push("<text x=\"668\" y=\"34\" fill=\"#BAE6FD\" font-size=\"10\" font-weight=\"700\" text-anchor=\"end\">HARBOUR ENTRANCE (4.2m CD)</text>")

	// Breakwater & Quay wall (left) + Boatyard slipway (bottom right)
	$svg.push("<rect x=\"0\" y=\"0\" width=\"54\" height=\"360\" fill=\"#1E293B\"/>")
	$svg.push("<text x=\"27\" y=\"180\" fill=\"#CBD5E1\" font-size=\"11\" font-weight=\"700\" text-anchor=\"middle\" transform=\"rotate(-90 27 180)\">BLUEHAVEN QUAY WALL</text>")
	$svg.push("<path d=\"M 54 18 L 440 18 L 465 34 L 54 34 Z\" fill=\"#334155\" stroke=\"#64748B\" stroke-width=\"1\"/>")
	$svg.push("<text x=\"255\" y=\"29\" fill=\"#E2E8F0\" font-size=\"9\" font-weight=\"700\" text-anchor=\"middle\">NORTH BREAKWATER</text>")

	// Pontoon walkways
	// Pontoon A spine
	$svg.push("<rect x=\"54\" y=\"100\" width=\"420\" height=\"12\" fill=\"#94A3B8\"/>")
	$svg.push("<text x=\"64\" y=\"109\" fill=\"#0F172A\" font-size=\"9\" font-weight=\"700\">PONTOON A (VISITOR &amp; CRUISING FINGERS)</text>")
	// Pontoon B spine
	$svg.push("<rect x=\"54\" y=\"224\" width=\"330\" height=\"12\" fill=\"#94A3B8\"/>")
	$svg.push("<text x=\"64\" y=\"233\" fill=\"#0F172A\" font-size=\"9\" font-weight=\"700\">PONTOON B (ANNUAL &amp; MID-BEAM)</text>")
	// Hammerhead H outer T-pier
	$svg.push("<rect x=\"505\" y=\"56\" width=\"16\" height=\"218\" fill=\"#CBD5E1\"/>")
	$svg.push("<rect x=\"474\" y=\"100\" width=\"31\" height=\"12\" fill=\"#94A3B8\"/>")
	$svg.push("<rect x=\"384\" y=\"224\" width=\"121\" height=\"12\" fill=\"#94A3B8\"/>")
	$svg.push("<text x=\"513\" y=\"50\" fill=\"#FDE68A\" font-size=\"9\" font-weight=\"700\" text-anchor=\"middle\">HAMMERHEADS (MULTIHULL)</text>")

	// Boatyard & Fuel Dock zone
	$svg.push("<rect x=\"460\" y=\"292\" width=\"208\" height=\"56\" rx=\"6\" fill=\"#1E293B\" stroke=\"#F59E0B\" stroke-width=\"1.2\"/>")
	$svg.push("<text x=\"472\" y=\"311\" fill=\"#FDE68A\" font-size=\"10\" font-weight=\"700\">BOATYARD &amp; 35t TRAVEL LIFT</text>")
	$svg.push("<text x=\"472\" y=\"326\" fill=\"#CBD5E1\" font-size=\"9\">Slipway + Wash Bay + Hardstanding</text>")
	$svg.push("<text x=\"472\" y=\"340\" fill=\"#38BDF8\" font-size=\"9\">Sat 09:00 LIFT-35T: SY Astral (1/1)</text>")

	// Draw each persisted Berth from catalog coordinates
	var $berths : 4D.EntitySelection
	$berths:=ds.Berth.all().orderBy("sortOrder asc")
	var $b : cs.BerthEntity
	For each ($b; $berths)
		var $bx; $by; $bw; $bh : Integer
		$bx:=$b.mapX
		$by:=$b.mapY
		$bw:=$b.mapW
		$bh:=$b.mapH

		var $activeRes : 4D.EntitySelection
		$activeRes:=ds.Reservation.query("berthID = :1 and resStatus in :2 and startDate <= :3 and endDate >= :4"; \
			$b.ID; New collection("Arrived"; "Reserved"); $windowEnd; $refDate).orderBy("resStatus asc, startDate asc")

		var $fillCol; $strokeCol; $subText : Text
		$fillCol:="#0F766E"
		$strokeCol:="#5EEAD4"
		$subText:="FREE "+$fmt.numText($b.maxBeamM; 1)+"m"

		If ($b.berthCategory="Service")
			$fillCol:="#475569"
			$strokeCol:="#FBBF24"
			$subText:="FUEL 16A"
		End if 

		If ($activeRes.length>0)
			var $topRes : cs.ReservationEntity
			$topRes:=$activeRes.first()
			var $vShort : Text
			$vShort:=$topRes.vesselName
			If (Length($vShort)>11)
				$vShort:=Substring($vShort; 1; 10)+"."
			End if 
			If ($topRes.resStatus="Arrived")
				$fillCol:="#15803D"
				$strokeCol:="#86EFAC"
				If (($topRes.vessel#Null) && Bool($topRes.vessel.departureHoldCheck($refDate).blocked))
					$fillCol:="#B91C1C"
					$strokeCol:="#FCA5A5"
					$vShort:="HOLD "+$vShort
				End if 
			Else 
				$fillCol:="#0369A1"
				$strokeCol:="#7DD3FC"
			End if 
			$subText:=$vShort
		Else 
			// Highlight pending enquiry demo berth H-02
			If ($b.code="H-02")
				$fillCol:="#B45309"
				$strokeCol:="#FDE68A"
				$subText:="OPEN 8.6m CAT"
			End if 
		End if 

		var $strokeW : Text
		$strokeW:=($b.code=$selectedBerthCode) ? "3" : "1.4"
		If ($b.code=$selectedBerthCode)
			$strokeCol:="#F59E0B"
		End if 

		$svg.push("<rect x=\""+String($bx)+"\" y=\""+String($by)+"\" width=\""+String($bw)+"\" height=\""+String($bh)+"\" rx=\"4\" fill=\""+$fillCol+"\" stroke=\""+$strokeCol+"\" stroke-width=\""+$strokeW+"\"/>")
		var $cx : Integer
		$cx:=$bx+Int($bw/2)
		$svg.push("<text x=\""+String($cx)+"\" y=\""+String($by+14)+"\" fill=\"#FFFFFF\" font-size=\"9.5\" font-weight=\"700\" text-anchor=\"middle\">"+$fmt.xmlEscape($b.code)+"</text>")
		$svg.push("<text x=\""+String($cx)+"\" y=\""+String($by+26)+"\" fill=\"#E2E8F0\" font-size=\"7.8\" text-anchor=\"middle\">"+$fmt.xmlEscape($subText)+"</text>")
	End for each 

	// Legend strip at bottom-left
	$svg.push("<rect x=\"64\" y=\"318\" width=\"384\" height=\"30\" rx=\"5\" fill=\"#0F172A\" fill-opacity=\"0.82\"/>")
	$svg.push("<rect x=\"74\" y=\"327\" width=\"11\" height=\"11\" rx=\"2\" fill=\"#15803D\"/><text x=\"90\" y=\"336\" fill=\"#F8FAFC\" font-size=\"9\">Arrived</text>")
	$svg.push("<rect x=\"136\" y=\"327\" width=\"11\" height=\"11\" rx=\"2\" fill=\"#0369A1\"/><text x=\"152\" y=\"336\" fill=\"#F8FAFC\" font-size=\"9\">Reserved</text>")
	$svg.push("<rect x=\"208\" y=\"327\" width=\"11\" height=\"11\" rx=\"2\" fill=\"#0F766E\"/><text x=\"224\" y=\"336\" fill=\"#F8FAFC\" font-size=\"9\">Available</text>")
	$svg.push("<rect x=\"280\" y=\"327\" width=\"11\" height=\"11\" rx=\"2\" fill=\"#B45309\"/><text x=\"296\" y=\"336\" fill=\"#F8FAFC\" font-size=\"9\">Catamaran Ready</text>")
	$svg.push("<rect x=\"384\" y=\"327\" width=\"11\" height=\"11\" rx=\"2\" fill=\"#B91C1C\"/><text x=\"400\" y=\"336\" fill=\"#F8FAFC\" font-size=\"9\">Hold</text>")

	$svg.push("</svg>")
	return This.svgToPicture($svg.join("\n"))

Function renderBerthTimeline($anchorDate : Date; $suitabilityRows : Collection; $palette : Object) : Picture
	var $fmt : cs.FormatUtil
	$fmt:=cs.FormatUtil.new()
	var $startD : Date
	$startD:=($anchorDate=!00-00-00!) ? Add to date(cs.SafetyService.new().defaultRefDate(); 0; 0; -2) : $anchorDate
	var $days : Integer
	$days:=14
	var $endD : Date
	$endD:=Add to date($startD; 0; 0; $days)

	var $suitByCode : Object
	$suitByCode:=New object
	If ($suitabilityRows#Null)
		var $sr : Object
		For each ($sr; $suitabilityRows)
			var $kCode : Text
			$kCode:=String($sr.code)
			$suitByCode[$kCode]:=$sr
		End for each 
	End if 

	var $berths : 4D.EntitySelection
	$berths:=ds.Berth.all().orderBy("sortOrder asc")
	var $rowH; $leftW; $topH; $dayW; $totalW; $totalH : Integer
	$rowH:=17
	$leftW:=138
	$topH:=34
	$dayW:=36
	$totalW:=$leftW+($days*$dayW)+16
	$totalH:=$topH+($berths.length*$rowH)+28

	var $svg : Collection
	$svg:=New collection
	$svg.push("<svg xmlns=\"http://www.w3.org/2000/svg\" width=\""+String($totalW)+"\" height=\""+String($totalH)+"\" viewBox=\"0 0 "+String($totalW)+" "+String($totalH)+"\" font-family=\"Helvetica Neue, Arial, sans-serif\">")
	$svg.push("<rect x=\"0\" y=\"0\" width=\""+String($totalW)+"\" height=\""+String($totalH)+"\" rx=\"6\" fill=\"#0F172A\"/>")

	// Header day columns + Bank Holiday highlight (May 29-31)
	var $dIdx : Integer
	For ($dIdx; 0; ($days-1))
		var $colDate : Date
		$colDate:=Add to date($startD; 0; 0; $dIdx)
		var $dx : Integer
		$dx:=$leftW+($dIdx*$dayW)
		var $isPeak : Boolean
		$isPeak:=((Month of($colDate)=5) && (Day of($colDate)>=29) && (Day of($colDate)<=31))
		If ($isPeak)
			$svg.push("<rect x=\""+String($dx)+"\" y=\""+String($topH)+"\" width=\""+String($dayW)+"\" height=\""+String($berths.length*$rowH)+"\" fill=\"#F59E0B\" fill-opacity=\"0.12\"/>")
		End if 
		$svg.push("<line x1=\""+String($dx)+"\" y1=\"16\" x2=\""+String($dx)+"\" y2=\""+String($topH+($berths.length*$rowH))+"\" stroke=\"#334155\" stroke-width=\"0.8\"/>")
		var $dLabel : Text
		$dLabel:=String(Day of($colDate))+"/"+String(Month of($colDate))
		$svg.push("<text x=\""+String($dx+Int($dayW/2))+"\" y=\"25\" fill=\""+($isPeak ? "#FDE68A" : "#CBD5E1")+"\" font-size=\"8.5\" font-weight=\"700\" text-anchor=\"middle\">"+$dLabel+"</text>")
	End for 

	// Berth rows and reservation bars
	var $rIdx : Integer
	$rIdx:=0
	var $b : cs.BerthEntity
	For each ($b; $berths)
		var $ry : Integer
		$ry:=$topH+($rIdx*$rowH)
		If (($rIdx%2)=1)
			$svg.push("<rect x=\"0\" y=\""+String($ry)+"\" width=\""+String($totalW)+"\" height=\""+String($rowH)+"\" fill=\"#1E293B\" fill-opacity=\"0.55\"/>")
		End if 

		var $badgeCol : Text
		$badgeCol:="#94A3B8"
		var $bCode : Text
		$bCode:=$b.code
		If ($suitByCode[$bCode]#Null)
			var $stObj : Object
			$stObj:=$suitByCode[$bCode]
			If (Bool($stObj.suitable))
				$badgeCol:="#4ADE80"
			Else 
				$badgeCol:=Bool($stObj.widthRejected) ? "#F87171" : "#FBBF24"
			End if 
		End if 

		$svg.push("<circle cx=\"12\" cy=\""+String($ry+9)+"\" r=\"4\" fill=\""+$badgeCol+"\"/>")
		$svg.push("<text x=\"22\" y=\""+String($ry+12)+"\" fill=\"#F8FAFC\" font-size=\"9\" font-weight=\"700\">"+$fmt.xmlEscape($b.code)+"</text>")
		$svg.push("<text x=\"60\" y=\""+String($ry+12)+"\" fill=\"#94A3B8\" font-size=\"8\">"+$fmt.numText($b.maxLengthM; 0)+"x"+$fmt.numText($b.maxBeamM; 1)+"m</text>")

		var $resSel : 4D.EntitySelection
		$resSel:=ds.Reservation.query("berthID = :1 and resStatus in :2 and startDate < :3 and endDate > :4"; \
			$b.ID; New collection("Arrived"; "Reserved"); $endD; $startD)
		var $res : cs.ReservationEntity
		For each ($res; $resSel)
			var $sOff; $eOff : Integer
			$sOff:=$res.startDate-$startD
			$eOff:=$res.endDate-$startD
			If ($sOff<0)
				$sOff:=0
			End if 
			If ($eOff>$days)
				$eOff:=$days
			End if 
			var $barX; $barW : Integer
			$barX:=$leftW+($sOff*$dayW)+1
			$barW:=(($eOff-$sOff)*$dayW)-2
			If ($barW<10)
				$barW:=10
			End if 
			var $barCol : Text
			$barCol:=($res.resStatus="Arrived") ? "#16A34A" : "#0284C7"
			$svg.push("<rect x=\""+String($barX)+"\" y=\""+String($ry+2)+"\" width=\""+String($barW)+"\" height=\""+String($rowH-4)+"\" rx=\"3\" fill=\""+$barCol+"\"/>")
			var $vLbl : Text
			$vLbl:=$res.vesselName
			If (Length($vLbl)>14)
				$vLbl:=Substring($vLbl; 1; 13)+"."
			End if 
			If ($barW>=48)
				$svg.push("<text x=\""+String($barX+5)+"\" y=\""+String($ry+11)+"\" fill=\"#FFFFFF\" font-size=\"7.8\" font-weight=\"700\">"+$fmt.xmlEscape($vLbl)+"</text>")
			End if 
		End for each 

		$rIdx:=$rIdx+1
	End for each 

	var $footY : Integer
	$footY:=$totalH-9
	$svg.push("<text x=\"12\" y=\""+String($footY)+"\" fill=\"#FDE68A\" font-size=\"8.5\">Amber band = UK Bank Holiday weekend | Dots: Green = Suitable, Red = Width Rejected, Amber = Occupied/Other</text>")
	$svg.push("</svg>")
	return This.svgToPicture($svg.join("\n"))

Function renderYardCapacityBoard($targetDate : Date; $palette : Object) : Picture
	var $fmt : cs.FormatUtil
	$fmt:=cs.FormatUtil.new()
	var $d : Date
	$d:=($targetDate=!00-00-00!) ? Add to date(cs.SafetyService.new().defaultRefDate(); 0; 0; 1) : $targetDate

	var $svg : Collection
	$svg:=New collection
	$svg.push("<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"560\" height=\"236\" viewBox=\"0 0 560 236\" font-family=\"Helvetica Neue, Arial, sans-serif\">")
	$svg.push("<rect x=\"0\" y=\"0\" width=\"560\" height=\"236\" rx=\"6\" fill=\"#0F172A\"/>")
	$svg.push("<text x=\"14\" y=\"21\" fill=\"#F8FAFC\" font-size=\"11\" font-weight=\"700\">BOATYARD SLOT &amp; EQUIPMENT CAPACITY — "+$fmt.isoDate($d)+"</text>")

	var $cond : Object
	$cond:=cs.ExternalApiService.new().currentHarbourConditions()
	var $windCol : Text
	$windCol:=Bool($cond.liftCaution) ? "#F87171" : "#4ADE80"
	$svg.push("<text x=\"546\" y=\"21\" fill=\""+$windCol+"\" font-size=\"9\" font-weight=\"700\" text-anchor=\"end\">"+$fmt.xmlEscape(String($cond.liftAdvisory))+"</text>")

	var $resources : 4D.EntitySelection
	$resources:=ds.YardResource.all().orderBy("ID asc")
	var $idx : Integer
	$idx:=0
	var $yr : 4D.Entity
	For each ($yr; $resources)
		var $ry : Integer
		$ry:=36+($idx*31)
		$svg.push("<rect x=\"12\" y=\""+String($ry)+"\" width=\"536\" height=\"25\" rx=\"4\" fill=\"#1E293B\"/>")
		$svg.push("<text x=\"20\" y=\""+String($ry+16)+"\" fill=\"#F8FAFC\" font-size=\"9.5\" font-weight=\"700\">"+$fmt.xmlEscape($yr.code)+"</text>")
		$svg.push("<text x=\"98\" y=\""+String($ry+16)+"\" fill=\"#94A3B8\" font-size=\"8.5\">"+$fmt.xmlEscape($yr.name)+" ("+String($yr.slotCapacity)+" slot)</text>")

		var $activeSel : 4D.EntitySelection
		$activeSel:=ds.YardBooking.query("resourceID = :1 and yardStatus in :2 and bookingDate <= :3 and endDate >= :3"; \
			$yr.ID; New collection("Scheduled"; "InProgress"); $d).orderBy("startHour asc")

		var $used : Integer
		$used:=$activeSel.length
		var $cap; $peakUsed : Integer
		$cap:=($yr.slotCapacity>0) ? $yr.slotCapacity : 1
		$peakUsed:=($used>$cap) ? $cap : $used
		var $ratio : Real
		$ratio:=$peakUsed/$cap
		If ($ratio>1)
			$ratio:=1
		End if 
		var $barMaxW; $fillW : Integer
		$barMaxW:=150
		$fillW:=Int($barMaxW*$ratio)
		var $barCol : Text
		$barCol:=($peakUsed>=$cap) ? "#DC2626" : (($peakUsed>0) ? "#D97706" : "#15803D")

		$svg.push("<rect x=\"265\" y=\""+String($ry+6)+"\" width=\""+String($barMaxW)+"\" height=\"13\" rx=\"3\" fill=\"#0F172A\"/>")
		If ($fillW>0)
			$svg.push("<rect x=\"265\" y=\""+String($ry+6)+"\" width=\""+String($fillW)+"\" height=\"13\" rx=\"3\" fill=\""+$barCol+"\"/>")
		End if 

		var $slotNote : Text
		If ($activeSel.length>0)
			var $firstB : 4D.Entity
			$firstB:=$activeSel.orderBy("startHour asc").first()
			var $vn : Text
			$vn:=($firstB.vessel#Null) ? $firstB.vessel.name : ""
			var $queueSuffix : Text
			$queueSuffix:=($used>$cap) ? (" ("+String($used)+" jobs)") : ""
			$slotNote:=String($peakUsed)+"/"+String($cap)+$queueSuffix+" — "+$vn+" ("+String($firstB.startHour)+":00)"
		Else 
			$slotNote:="0/"+String($cap)+" — Open"
		End if 
		$svg.push("<text x=\"424\" y=\""+String($ry+16)+"\" fill=\"#E2E8F0\" font-size=\"8.2\">"+$fmt.xmlEscape($slotNote)+"</text>")

		$idx:=$idx+1
	End for each 

	$svg.push("</svg>")
	return This.svgToPicture($svg.join("\n"))

Function renderAnalyticsChart($analytics : Object; $palette : Object) : Picture
	var $fmt : cs.FormatUtil
	$fmt:=cs.FormatUtil.new()
	var $svg : Collection
	$svg:=New collection
	$svg.push("<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"1000\" height=\"235\" viewBox=\"0 0 1000 235\" font-family=\"Helvetica Neue, Arial, sans-serif\">")
	$svg.push("<rect x=\"0\" y=\"0\" width=\"1000\" height=\"235\" rx=\"8\" fill=\"#0F172A\"/>")

	// Panel 1: Occupancy & Revenue by Pontoon
	$svg.push("<rect x=\"12\" y=\"12\" width=\"330\" height=\"211\" rx=\"6\" fill=\"#1E293B\"/>")
	$svg.push("<text x=\"24\" y=\"32\" fill=\"#F8FAFC\" font-size=\"11\" font-weight=\"700\">1. OCCUPANCY &amp; REVENUE BY PONTOON</text>")
	var $pIdx : Integer
	$pIdx:=0
	var $ps : Object
	For each ($ps; $analytics.pontoonStats)
		var $py : Integer
		$py:=54+($pIdx*40)
		var $pw : Integer
		$pw:=Int((Num($ps.occupancyPct)/100)*175)
		$svg.push("<text x=\"24\" y=\""+String($py+11)+"\" fill=\"#E2E8F0\" font-size=\"9.5\" font-weight=\"700\">"+$fmt.xmlEscape(String($ps.pontoon))+"</text>")
		$svg.push("<text x=\"24\" y=\""+String($py+24)+"\" fill=\"#94A3B8\" font-size=\"8.2\">"+$fmt.gbp(Num($ps.revenueGBP))+"</text>")
		$svg.push("<rect x=\"132\" y=\""+String($py+4)+"\" width=\"175\" height=\"14\" rx=\"3\" fill=\"#0F172A\"/>")
		If ($pw>0)
			$svg.push("<rect x=\"132\" y=\""+String($py+4)+"\" width=\""+String($pw)+"\" height=\"14\" rx=\"3\" fill=\"#0284C7\"/>")
		End if 
		$svg.push("<text x=\"313\" y=\""+String($py+15)+"\" fill=\"#FDE68A\" font-size=\"8.5\" font-weight=\"700\">"+String(Int(Num($ps.occupancyPct)))+"%</text>")
		$pIdx:=$pIdx+1
	End for each 

	// Panel 2: Boatyard Resource Utilisation
	$svg.push("<rect x=\"354\" y=\"12\" width=\"324\" height=\"211\" rx=\"6\" fill=\"#1E293B\"/>")
	$svg.push("<text x=\"366\" y=\"32\" fill=\"#F8FAFC\" font-size=\"11\" font-weight=\"700\">2. BOATYARD CAPACITY UTILISATION</text>")
	var $yIdx : Integer
	$yIdx:=0
	var $ys : Object
	For each ($ys; $analytics.yardStats)
		If ($yIdx<6)
			var $yy : Integer
			$yy:=50+($yIdx*28)
			var $yw : Integer
			$yw:=Int((Num($ys.utilisationPct)/100)*150)
			var $yCol : Text
			$yCol:=(Num($ys.utilisationPct)>=100) ? "#EF4444" : "#F59E0B"
			$svg.push("<text x=\"366\" y=\""+String($yy+12)+"\" fill=\"#E2E8F0\" font-size=\"9\" font-weight=\"700\">"+$fmt.xmlEscape(String($ys.code))+"</text>")
			$svg.push("<rect x=\"468\" y=\""+String($yy+2)+"\" width=\"150\" height=\"13\" rx=\"3\" fill=\"#0F172A\"/>")
			If ($yw>0)
				$svg.push("<rect x=\"468\" y=\""+String($yy+2)+"\" width=\""+String($yw)+"\" height=\"13\" rx=\"3\" fill=\""+$yCol+"\"/>")
			End if 
			var $actCnt; $slotCap; $peakCnt : Integer
			$actCnt:=Int(Num($ys.activeBookings))
			$slotCap:=Int(Num($ys.slotCapacity))
			$peakCnt:=($actCnt>$slotCap) ? $slotCap : $actCnt
			var $yLbl : Text
			$yLbl:=($actCnt>$slotCap) ? (String($peakCnt)+"/"+String($slotCap)+" ("+String($actCnt)+"q)") : (String($peakCnt)+"/"+String($slotCap))
			$svg.push("<text x=\"622\" y=\""+String($yy+12)+"\" fill=\"#CBD5E1\" font-size=\"8.2\">"+$yLbl+"</text>")
		End if 
		$yIdx:=$yIdx+1
	End for each 

	// Panel 3: Mandatory Safety & Document Health
	$svg.push("<rect x=\"690\" y=\"12\" width=\"298\" height=\"211\" rx=\"6\" fill=\"#1E293B\"/>")
	$svg.push("<text x=\"702\" y=\"32\" fill=\"#F8FAFC\" font-size=\"11\" font-weight=\"700\">3. SAFETY &amp; DOCUMENT COMPLIANCE</text>")
	var $cIdx : Integer
	$cIdx:=0
	var $csItem : Object
	For each ($csItem; $analytics.complianceStats)
		var $cy : Integer
		$cy:=52+($cIdx*33)
		var $cnt : Integer
		$cnt:=Int(Num($csItem.count))
		var $cw : Integer
		$cw:=$cnt*6
		If ($cw>140)
			$cw:=140
		End if 
		var $sCol : Text
		Case of 
			: ($csItem.status="Valid")
				$sCol:="#22C55E"
			: ($csItem.status="ExpiringSoon")
				$sCol:="#FBBF24"
			Else 
				$sCol:="#EF4444"
		End case 
		$svg.push("<text x=\"702\" y=\""+String($cy+12)+"\" fill=\"#E2E8F0\" font-size=\"9\" font-weight=\"700\">"+$fmt.xmlEscape(String($csItem.status))+"</text>")
		$svg.push("<rect x=\"804\" y=\""+String($cy+2)+"\" width=\"140\" height=\"14\" rx=\"3\" fill=\"#0F172A\"/>")
		If ($cw>0)
			$svg.push("<rect x=\"804\" y=\""+String($cy+2)+"\" width=\""+String($cw)+"\" height=\"14\" rx=\"3\" fill=\""+$sCol+"\"/>")
		End if 
		$svg.push("<text x=\"952\" y=\""+String($cy+13)+"\" fill=\"#F8FAFC\" font-size=\"9\" font-weight=\"700\">"+String($cnt)+"</text>")
		$cIdx:=$cIdx+1
	End for each 

	$svg.push("</svg>")
	return This.svgToPicture($svg.join("\n"))
