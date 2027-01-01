// VesselEntity.4dm — ORDA Entity class for Vessel records

Class extends Entity

Function get ownerName() : Text
	If (This.owner#Null)
		return (This.owner.fullName#Null) ? This.owner.fullName : ""
	End if 
	return ""

Function get dimensionsSummary() : Text
	var $fmt : cs.FormatUtil
	$fmt:=cs.FormatUtil.new()
	var $l; $b; $d : Real
	$l:=(This.lengthM#Null) ? This.lengthM : 0
	$b:=(This.beamM#Null) ? This.beamM : 0
	$d:=(This.draftM#Null) ? This.draftM : 0
	return $fmt.numText($l; 1)+"m x "+$fmt.numText($b; 1)+"m x "+$fmt.numText($d; 2)+"m"

Function departureHoldCheck($asOf : Date) : Object
	var $reasons : Collection
	$reasons:=New collection
	var $fmt : cs.FormatUtil
	$fmt:=cs.FormatUtil.new()

	// 1. Vessel-level mandatory insurance & registration expiry
	If ((This.insuranceExpiry=Null) || (This.insuranceExpiry=!00-00-00!))
		$reasons.push("Hull insurance expiry date is missing")
	Else 
		If (This.insuranceExpiry<$asOf)
			$reasons.push("Hull insurance expired on "+$fmt.isoDate(This.insuranceExpiry))
		End if 
	End if 

	If ((This.registrationExpiry=Null) || (This.registrationExpiry=!00-00-00!))
		$reasons.push("Vessel registration expiry date is missing")
	Else 
		If (This.registrationExpiry<$asOf)
			$reasons.push("Vessel registration expired on "+$fmt.isoDate(This.registrationExpiry))
		End if 
	End if 

	// 2. SafetyDocument explicit departure holds or expired mandatory docs
	If (This.ID#Null)
		var $docs : 4D.EntitySelection
		$docs:=ds.SafetyDocument.query("vesselID = :1"; This.ID)
		var $doc : 4D.Entity
		For each ($doc; $docs)
			If (Bool($doc.blocksDeparture) || ($doc.docStatus="ActiveHold"))
				$reasons.push("Safety hold ("+$doc.docType+" "+$doc.referenceNo+"): "+$doc.notes)
			Else 
				If ((($doc.docType="HullInsurance") || ($doc.docType="SSRRegistration")) && (($doc.docStatus="Expired") || ($doc.docStatus="Missing")))
					$reasons.push("Mandatory "+$doc.docType+" is "+$doc.docStatus)
				End if 
			End if 
		End for each 
	End if 

	// 3. Owner account hold or overdue unpaid invoices
	If (This.owner#Null)
		If (Bool(This.owner.accountHold))
			var $holdWhy : Text
			$holdWhy:=(This.owner.accountHoldReason#"") ? This.owner.accountHoldReason : "Unsettled account hold"
			$reasons.push("Owner account hold ("+This.owner.accountCode+"): "+$holdWhy)
		End if 
		If (This.owner.hasOverdueInvoices($asOf))
			$reasons.push("Owner "+This.owner.fullName+" has overdue unpaid invoice(s)")
		End if 
	End if 

	return New object(\
		"blocked"; ($reasons.length>0); \
		"reasons"; $reasons; \
		"summary"; ($reasons.length>0) ? $reasons.join("; ") : "Clear for departure"\
	)
