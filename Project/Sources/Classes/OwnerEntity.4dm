// OwnerEntity.4dm — ORDA Entity class for Owner accounts

Class extends Entity

Function get displayLabel() : Text
	var $name : Text
	$name:=(This.fullName#Null) ? This.fullName : ""
	var $code : Text
	$code:=(This.accountCode#Null) ? This.accountCode : ""
	If (($code#"") && ($name#""))
		return $code+" — "+$name
	End if 
	return $name

Function get unbilledNetGBP() : Real
	If (This.ID=Null)
		return 0
	End if 
	var $txs : 4D.EntitySelection
	$txs:=ds.ServiceTransaction.query("ownerID = :1 and invoiceID = null"; This.ID)
	If ($txs.length=0)
		return 0
	End if 
	return Round($txs.sum("netAmountGBP"); 2)

Function get unpaidInvoicesGrossGBP() : Real
	If (This.ID=Null)
		return 0
	End if 
	var $invs : 4D.EntitySelection
	$invs:=ds.Invoice.query("ownerID = :1 and docType = :2 and invStatus = :3"; This.ID; "Invoice"; "Issued")
	If ($invs.length=0)
		return 0
	End if 
	return Round($invs.sum("grossTotalGBP"); 2)

Function get unbilledTotalGBP() : Real
	return This.unbilledNetGBP

Function get outstandingBalanceGBP() : Real
	return This.unpaidInvoicesGrossGBP

Function get accountExposureGBP() : Real
	var $u; $i : Real
	$u:=This.unbilledNetGBP
	$i:=This.unpaidInvoicesGrossGBP
	return Round(($u+$i); 2)

Function hasOverdueInvoices($asOf : Date) : Boolean
	If (This.ID=Null)
		return False
	End if 
	var $overdue : 4D.EntitySelection
	$overdue:=ds.Invoice.query("ownerID = :1 and docType = :2 and invStatus = :3 and dueDate < :4"; This.ID; "Invoice"; "Issued"; $asOf)
	return ($overdue.length>0)
