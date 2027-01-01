// WorkOrderEntity.4dm — ORDA Entity class for Boatyard Work Orders

Class extends Entity

Function get vesselName() : Text
	If (This.vessel#Null)
		return (This.vessel.name#Null) ? This.vessel.name : ""
	End if 
	return ""

Function get contractorName() : Text
	If (This.contractor#Null)
		return (This.contractor.name#Null) ? This.contractor.name : "In-House Yard"
	End if 
	return "In-House Yard"

Function recalculateEstimate() : Real
	If (This.ID=Null)
		return 0
	End if 
	var $lines : 4D.EntitySelection
	$lines:=ds.WorkOrderLine.query("workOrderID = :1"; This.ID)
	If ($lines.length=0)
		return 0
	End if 
	return Round($lines.sum("lineTotalGBP"); 2)
