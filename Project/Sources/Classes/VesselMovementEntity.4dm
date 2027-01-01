// VesselMovementEntity.4dm — Append-only historical audit log for vessel movements

Class extends Entity

Function event validateSave($event : Object) : Object
	If (Not(This.isNew()))
		return New object(\
			"errCode"; 4001; \
			"message"; "VesselMovement records are append-only historical logs and cannot be overwritten."; \
			"seriousError"; False\
		)
	End if 

Function event validateDrop($event : Object) : Object
	If ((Storage.systemMaintenance#Null) && Bool(Storage.systemMaintenance.resetInProgress))
		return Null
	End if 
	return New object(\
		"errCode"; 4002; \
		"message"; "VesselMovement records are permanent harbour audit history and cannot be deleted."; \
		"seriousError"; False\
	)
