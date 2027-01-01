// SafetyService.4dm — Mandatory safety documents, insurance/SSR visibility, and expiry escalations

Class constructor()

Function defaultRefDate() : Date
	// Operational harbour date: Friday of Spring Bank Holiday weekend 2027
	return Add to date(!00-00-00!; 2027; 5; 28)

Function classifyExpiry($expiresOn : Variant; $asOf : Date; $warnDays : Integer) : Text
	var $fmt : cs.FormatUtil
	$fmt:=cs.FormatUtil.new()
	var $d : Date
	$d:=$fmt.parseDate($expiresOn)
	If ($d=!00-00-00!)
		return "Missing"
	End if 
	If ($d<$asOf)
		return "Expired"
	End if 
	var $daysLeft : Integer
	$daysLeft:=$d-$asOf
	If ($daysLeft<=$warnDays)
		return "ExpiringSoon"
	End if 
	return "Valid"

Function bookingCompliance($vessel : cs.VesselEntity; $asOf : Date) : Object
	var $fmt : cs.FormatUtil
	$fmt:=cs.FormatUtil.new()
	var $refDate : Date
	$refDate:=($asOf=!00-00-00!) ? This.defaultRefDate() : $asOf

	var $insStatus; $regStatus : Text
	$insStatus:=This.classifyExpiry($vessel.insuranceExpiry; $refDate; 30)
	$regStatus:=This.classifyExpiry($vessel.registrationExpiry; $refDate; 30)

	var $holdCheck : Object
	$holdCheck:=$vessel.departureHoldCheck($refDate)

	var $warnings : Collection
	$warnings:=New collection
	If ($insStatus#"Valid")
		$warnings.push("Insurance "+$insStatus+" ("+$fmt.isoDate($vessel.insuranceExpiry)+")")
	End if 
	If ($regStatus#"Valid")
		$warnings.push("Registration "+$regStatus+" ("+$fmt.isoDate($vessel.registrationExpiry)+")")
	End if 
	If (Bool($holdCheck.blocked))
		var $r : Text
		For each ($r; $holdCheck.reasons)
			If ($warnings.indexOf($r)<0)
				$warnings.push($r)
			End if 
		End for each 
	End if 

	var $banner : Text
	If ($warnings.length=0)
		$banner:="Insurance Valid ("+$fmt.isoDate($vessel.insuranceExpiry)+") | Registration Valid ("+$fmt.isoDate($vessel.registrationExpiry)+")"
	Else 
		$banner:="ATTENTION: "+$warnings.join(" | ")
	End if 

	return New object(\
		"insuranceStatus"; $insStatus; \
		"registrationStatus"; $regStatus; \
		"insuranceExpiry"; $fmt.isoDate($vessel.insuranceExpiry); \
		"registrationExpiry"; $fmt.isoDate($vessel.registrationExpiry); \
		"blocksDeparture"; Bool($holdCheck.blocked); \
		"holdReasons"; $holdCheck.reasons; \
		"warnings"; $warnings; \
		"summaryBanner"; $banner\
	)

Function runExpiryEscalation($asOf : Date) : Object
	var $refDate : Date
	$refDate:=($asOf=!00-00-00!) ? This.defaultRefDate() : $asOf
	var $fmt : cs.FormatUtil
	$fmt:=cs.FormatUtil.new()

	var $expiredCount; $expiringCount; $activeHoldCount; $newlyEscalated : Integer
	$expiredCount:=0
	$expiringCount:=0
	$activeHoldCount:=0
	$newlyEscalated:=0
	var $alerts : Collection
	$alerts:=New collection

	ds.startTransaction()
	Try
		var $docs : 4D.EntitySelection
		$docs:=ds.SafetyDocument.all().orderBy("ID asc")
		var $doc : 4D.Entity
		For each ($doc; $docs)
			var $vName : Text
			$vName:=($doc.vessel#Null) ? $doc.vessel.name : "Unknown Vessel"
			If ($doc.docType="HarbourSafetyHold")
				If ($doc.docStatus="ActiveHold")
					$doc.blocksDeparture:=True
					$activeHoldCount:=$activeHoldCount+1
					$alerts.push(New object(\
						"ID"; $doc.ID; \
						"vesselName"; $vName; \
						"docType"; $doc.docType; \
						"referenceNo"; $doc.referenceNo; \
						"status"; "ActiveHold"; \
						"expiresOn"; $fmt.isoDate($doc.expiresOn); \
						"blocksDeparture"; True; \
						"notes"; $doc.notes\
					))
				End if 
			Else 
				var $computed : Text
				If ($doc.docStatus="Missing")
					$computed:="Missing"
				Else 
					$computed:=This.classifyExpiry($doc.expiresOn; $refDate; 30)
				End if 
				var $prevStatus : Text
				$prevStatus:=$doc.docStatus
				$doc.docStatus:=$computed

				If (($computed="Expired") || ($computed="Missing"))
					$expiredCount:=$expiredCount+1
					If (($doc.docType="HullInsurance") || ($doc.docType="SSRRegistration"))
						$doc.blocksDeparture:=True
					End if 
					If (($doc.escalatedOn=Null) || ($doc.escalatedOn=!00-00-00!) || ($prevStatus#$computed))
						$doc.escalatedOn:=$refDate
						$newlyEscalated:=$newlyEscalated+1
					End if 
					$alerts.push(New object(\
						"ID"; $doc.ID; \
						"vesselName"; $vName; \
						"docType"; $doc.docType; \
						"referenceNo"; $doc.referenceNo; \
						"status"; $computed; \
						"expiresOn"; $fmt.isoDate($doc.expiresOn); \
						"blocksDeparture"; Bool($doc.blocksDeparture); \
						"notes"; $doc.notes\
					))
				Else 
					If ($computed="ExpiringSoon")
						$expiringCount:=$expiringCount+1
						$alerts.push(New object(\
							"ID"; $doc.ID; \
							"vesselName"; $vName; \
							"docType"; $doc.docType; \
							"referenceNo"; $doc.referenceNo; \
							"status"; "ExpiringSoon"; \
							"expiresOn"; $fmt.isoDate($doc.expiresOn); \
							"blocksDeparture"; Bool($doc.blocksDeparture); \
							"notes"; $doc.notes\
						))
					Else 
						If (($doc.docType="HullInsurance") || ($doc.docType="SSRRegistration"))
							$doc.blocksDeparture:=False
						End if 
					End if 
				End if 
			End if 

			var $st : Object
			$st:=$doc.save()
			If (Not(Bool($st.success)))
				throw(1; "Failed saving escalated safety document "+String($doc.ID))
			End if 
		End for each 
		ds.validateTransaction()
	Catch
		ds.cancelTransaction()
		return New object("ok"; False; "error"; Last errors[0].message)
	End try

	return New object(\
		"ok"; True; \
		"asOfDate"; $fmt.isoDate($refDate); \
		"totalChecked"; ds.SafetyDocument.getCount(); \
		"expiredOrMissingCount"; $expiredCount; \
		"expiringSoonCount"; $expiringCount; \
		"activeHoldCount"; $activeHoldCount; \
		"newlyEscalatedCount"; $newlyEscalated; \
		"alerts"; $alerts\
	)

Function upsertSafetyDocument($payload : Object) : Object
	var $fmt : cs.FormatUtil
	$fmt:=cs.FormatUtil.new()
	var $vesselID : Integer
	$vesselID:=Num($payload.vesselID)
	var $vessel : cs.VesselEntity
	$vessel:=ds.Vessel.get($vesselID)
	If ($vessel=Null)
		return New object("ok"; False; "error"; "Vessel not found.")
	End if 

	var $docType : Text
	$docType:=String($payload.docType)
	If ($docType="")
		return New object("ok"; False; "error"; "Document type is required.")
	End if 

	var $refDate : Date
	$refDate:=($payload.asOfDate#Null) ? $fmt.parseDate($payload.asOfDate) : This.defaultRefDate()
	If ($refDate=!00-00-00!)
		$refDate:=This.defaultRefDate()
	End if 

	var $savedID : Integer
	ds.startTransaction()
	Try
		var $doc : 4D.Entity
		If (($payload.docID#Null) && (Num($payload.docID)>0))
			$doc:=ds.SafetyDocument.get(Num($payload.docID))
		End if 
		If ($doc=Null)
			$doc:=ds.SafetyDocument.new()
			$doc.vessel:=$vessel
		End if 
		$doc.docType:=$docType
		$doc.referenceNo:=($payload.referenceNo#Null) ? String($payload.referenceNo) : "DOC-NEW"
		$doc.issuedOn:=($payload.issuedOn#Null) ? $fmt.parseDate($payload.issuedOn) : $refDate
		$doc.expiresOn:=($payload.expiresOn#Null) ? $fmt.parseDate($payload.expiresOn) : !00-00-00!
		$doc.notes:=($payload.notes#Null) ? String($payload.notes) : ""

		If ($docType="HarbourSafetyHold")
			var $clearHold : Boolean
			$clearHold:=Bool($payload.clearHold)
			$doc.docStatus:=$clearHold ? "Valid" : "ActiveHold"
			$doc.blocksDeparture:=Not($clearHold)
			If (Not($clearHold))
				$doc.escalatedOn:=$refDate
			End if 
		Else 
			$doc.docStatus:=This.classifyExpiry($doc.expiresOn; $refDate; 30)
			$doc.blocksDeparture:=((($docType="HullInsurance") || ($docType="SSRRegistration")) && (($doc.docStatus="Expired") || ($doc.docStatus="Missing")))
			If ($payload.blocksDeparture#Null)
				$doc.blocksDeparture:=Bool($payload.blocksDeparture)
			End if 
		End if 

		var $saveSt : Object
		$saveSt:=$doc.save()
		If (Not(Bool($saveSt.success)))
			throw(2; "Could not save safety document.")
		End if 
		$savedID:=$doc.ID

		// Keep primary Vessel expiry dates aligned when renewing Insurance or Registration
		If (($docType="HullInsurance") && ($doc.expiresOn#!00-00-00!))
			$vessel.insuranceExpiry:=$doc.expiresOn
			If ($doc.referenceNo#"")
				$vessel.insurancePolicyNo:=$doc.referenceNo
			End if 
			var $vSt1 : Object
			$vSt1:=$vessel.save()
			If (Not(Bool($vSt1.success)))
				throw(3; "Could not update vessel insurance expiry.")
			End if 
		End if 
		If (($docType="SSRRegistration") && ($doc.expiresOn#!00-00-00!))
			$vessel.registrationExpiry:=$doc.expiresOn
			var $vSt2 : Object
			$vSt2:=$vessel.save()
			If (Not(Bool($vSt2.success)))
				throw(4; "Could not update vessel registration expiry.")
			End if 
		End if 

		ds.validateTransaction()
	Catch
		ds.cancelTransaction()
		return New object("ok"; False; "error"; Last errors[0].message)
	End try

	return New object("ok"; True; "documentID"; $savedID)
