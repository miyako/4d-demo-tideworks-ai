// InvoiceEntity.4dm — Enforces statutory immutability on issued Invoices and Credit Notes

Class extends Entity

Function event validateSave($event : Object) : Object
	If (This.isNew())
		If ((This.invoiceNo=Null) || (This.invoiceNo=""))
			return New object("errCode"; 5001; "message"; "Invoice number is required."; "seriousError"; False)
		End if 
		return Null
	End if 

	// Existing issued financial document: inspect touched attributes
	var $touched : Collection
	$touched:=This.touchedAttributes()
	var $allowed : Collection
	$allowed:=New collection("invStatus"; "replacementInvoiceID"; "replacementInvoice"; "creditReason")
	var $attr : Text
	For each ($attr; $touched)
		If ($allowed.indexOf($attr)<0)
			return New object(\
				"errCode"; 5002; \
				"message"; "Issued invoice "+This.invoiceNo+" is immutable; attribute '"+$attr+"' cannot be modified. Use Credit Note & Reissue."; \
				"seriousError"; False\
			)
		End if 
	End for each 

	If (($touched.indexOf("invStatus")>=0) && (This.invStatus#"Paid") && (This.invStatus#"Credited"))
		return New object(\
			"errCode"; 5003; \
			"message"; "Issued invoice status can only transition to Paid or Credited."; \
			"seriousError"; False\
		)
	End if 

Function event validateDrop($event : Object) : Object
	If ((Storage.systemMaintenance#Null) && Bool(Storage.systemMaintenance.resetInProgress))
		return Null
	End if 
	return New object(\
		"errCode"; 5004; \
		"message"; "Issued financial documents are immutable and cannot be deleted. Issue a Credit Note instead."; \
		"seriousError"; False\
	)
