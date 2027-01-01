// InvoiceLineEntity.4dm — Prevents mutation or deletion of issued invoice lines

Class extends Entity

Function event validateSave($event : Object) : Object
	If (Not(This.isNew()))
		return New object(\
			"errCode"; 5011; \
			"message"; "Issued invoice line items are immutable and cannot be edited."; \
			"seriousError"; False\
		)
	End if 

Function event validateDrop($event : Object) : Object
	If ((Storage.systemMaintenance#Null) && Bool(Storage.systemMaintenance.resetInProgress))
		return Null
	End if 
	return New object(\
		"errCode"; 5012; \
		"message"; "Issued invoice line items cannot be deleted."; \
		"seriousError"; False\
	)
