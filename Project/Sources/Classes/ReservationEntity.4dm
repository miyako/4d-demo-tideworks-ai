// ReservationEntity.4dm — ORDA Entity class for Berth Enquiries and Reservations

Class extends Entity

Function get vesselName() : Text
	If (This.vessel#Null)
		return (This.vessel.name#Null) ? This.vessel.name : ""
	End if 
	return ""

Function get berthCode() : Text
	If (This.berth#Null)
		return (This.berth.code#Null) ? This.berth.code : "Unassigned"
	End if 
	return "Unassigned"

Function get stayNights() : Integer
	If ((This.startDate=Null) || (This.endDate=Null))
		return 0
	End if 
	If ((This.startDate=!00-00-00!) || (This.endDate=!00-00-00!))
		return 0
	End if 
	var $n : Integer
	$n:=This.endDate-This.startDate
	return ($n>0) ? $n : 1

Function get estimatedBerthageGBP() : Real
	var $rate : Real
	$rate:=(This.quotedDailyGBP#Null) ? This.quotedDailyGBP : 0
	var $nights : Integer
	$nights:=This.stayNights
	return Round(($rate*$nights); 2)
