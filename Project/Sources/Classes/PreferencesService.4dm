// PreferencesService.4dm — Persists user appearance, theme, margins, saved searches, and tutorial state outside .4DD business data

Class constructor()

Function prefsFile() : 4D.File
	return File("/PACKAGE/Settings/tideworks-preferences.json")

Function defaultPreferences() : Object
	var $prefs : Object
	$prefs:=New object
	$prefs.appearance:="light"
	$prefs.colorScheme:="light"
	$prefs.themeName:="Admiralty Navy"
	$prefs.accentColor:="#D97706"
	$prefs.rowDensity:="comfortable"
	$prefs.defaultLandingPage:=1
	$prefs.defaultPage:=1
	$prefs.marginLengthM:=0.5
	$prefs.marginBeamM:=0.6
	$prefs.marginDraftM:=0.4
	$prefs.tutorialOpen:=False
	$prefs.tutorialStep:=1
	$prefs.savedSearches:=New collection(\
		New object("name"; "Visiting Catamarans"; "entity"; "Vessel"; "keyword"; ""; "hullType"; "Catamaran"; "status"; "All"); \
		New object("name"; "Active Safety Holds"; "entity"; "SafetyDocument"; "keyword"; ""; "hullType"; "All"; "status"; "ActiveHold"); \
		New object("name"; "Unpaid Issued Invoices"; "entity"; "Invoice"; "keyword"; ""; "hullType"; "All"; "status"; "Issued")\
	)
	$prefs.searchHistory:=New collection("Solent Whisper"; "H-02"; "LIFT-35T")
	$prefs.recentRecords:=New collection
	return $prefs

Function load() : Object
	var $defaults : Object
	$defaults:=This.defaultPreferences()
	var $f : 4D.File
	$f:=This.prefsFile()
	If (Not($f.exists))
		return $defaults
	End if 
	var $parsed : Object
	Try
		$parsed:=JSON Parse($f.getText())
	Catch
		return $defaults
	End try
	If ($parsed=Null)
		return $defaults
	End if 
	var $key : Text
	For each ($key; $defaults)
		If ($parsed[$key]#Null)
			$defaults[$key]:=$parsed[$key]
		End if 
	End for each 
	return $defaults

Function save($prefs : Object) : Object
	var $f : 4D.File
	$f:=This.prefsFile()
	$f.parent.create()
	$f.setText(JSON Stringify($prefs; *))
	return New object("ok"; True; "path"; $f.path)

Function themePalette($themeName : Text; $isDark : Boolean) : Object
	var $p : Object
	$p:=New object
	If ($isDark)
		$p.canvas:="#0F172A"
		$p.surface:="#1E293B"
		$p.waterDeep:="#082F49"
		$p.waterShallow:="#0E7490"
		$p.pontoon:="#334155"
		$p.ink:="#F8FAFC"
		$p.muted:="#94A3B8"
		$p.accent:="#F59E0B"
		$p.ok:="#22C55E"
		$p.warn:="#FBBF24"
		$p.danger:="#EF4444"
		$p.reserved:="#38BDF8"
		return $p
	End if 
	Case of 
		: ($themeName="Solent Daylight")
			$p.canvas:="#F8F5EE"
			$p.surface:="#FFFCF5"
			$p.waterDeep:="#0F4C5C"
			$p.waterShallow:="#1A759F"
			$p.pontoon:="#D6CCC2"
			$p.ink:="#1E293B"
			$p.muted:="#64748B"
			$p.accent:="#B45309"
			$p.ok:="#15803D"
			$p.warn:="#B45309"
			$p.danger:="#B91C1C"
			$p.reserved:="#0284C7"
		: ($themeName="Harbour Brass")
			$p.canvas:="#F3F4F6"
			$p.surface:="#FFFFFF"
			$p.waterDeep:="#102A43"
			$p.waterShallow:="#243B53"
			$p.pontoon:="#CBD5E1"
			$p.ink:="#102A43"
			$p.muted:="#486581"
			$p.accent:="#D97706"
			$p.ok:="#166534"
			$p.warn:="#B45309"
			$p.danger:="#991B1B"
			$p.reserved:="#0369A1"
		Else 
			// Admiralty Navy default
			$p.canvas:="#F4F6F9"
			$p.surface:="#FFFFFF"
			$p.waterDeep:="#0B2545"
			$p.waterShallow:="#134074"
			$p.pontoon:="#CBD5E1"
			$p.ink:="#0F172A"
			$p.muted:="#475569"
			$p.accent:="#D97706"
			$p.ok:="#15803D"
			$p.warn:="#D97706"
			$p.danger:="#B91C1C"
			$p.reserved:="#0284C7"
	End case 
	return $p

Function applyColorScheme($appearance : Text)
	Case of 
		: ($appearance="dark")
			SET APPLICATION COLOR SCHEME("dark")
		: ($appearance="light")
			SET APPLICATION COLOR SCHEME("light")
		Else 
			SET APPLICATION COLOR SCHEME("inherited")
	End case 

Function recordRecent($recordType : Text; $recordID : Integer; $label : Text)
	If (($recordType="") || ($recordID<=0))
		return 
	End if 
	var $prefs : Object
	$prefs:=This.load()
	var $list : Collection
	$list:=($prefs.recentRecords#Null) ? $prefs.recentRecords : New collection
	var $filtered : Collection
	$filtered:=New collection
	var $entry : Text
	$entry:=$recordType+": "+$label+" (#"+String($recordID)+")"
	$filtered.push($entry)
	var $item : Variant
	For each ($item; $list)
		If ((String($item)#$entry) && ($filtered.length<12))
			$filtered.push(String($item))
		End if 
	End for each 
	$prefs.recentRecords:=$filtered
	This.save($prefs)

Function recordSearch($keyword : Text)
	var $kw : Text
	$kw:=Trim($keyword)
	If ($kw="")
		return 
	End if 
	var $prefs : Object
	$prefs:=This.load()
	var $list : Collection
	$list:=($prefs.searchHistory#Null) ? $prefs.searchHistory : New collection
	var $filtered : Collection
	$filtered:=New collection($kw)
	var $item : Variant
	For each ($item; $list)
		If ((String($item)#$kw) && ($filtered.length<12))
			$filtered.push(String($item))
		End if 
	End for each 
	$prefs.searchHistory:=$filtered
	This.save($prefs)

Function resetToDefaults() : Object
	var $defs : Object
	$defs:=This.defaultPreferences()
	This.save($defs)
	return $defs

Function saveSearchPreset($name : Text; $criteria : Object)
	If ($name="")
		return 
	End if 
	var $prefs : Object
	$prefs:=This.load()
	If ($prefs.savedSearches=Null)
		$prefs.savedSearches:=New collection
	End if 
	$prefs.savedSearches.push(New object(\
		"name"; $name; \
		"entity"; ($criteria.entity#Null) ? String($criteria.entity) : "All"; \
		"keyword"; ($criteria.keyword#Null) ? String($criteria.keyword) : ""; \
		"hullType"; ($criteria.hullType#Null) ? String($criteria.hullType) : "All"; \
		"status"; ($criteria.status#Null) ? String($criteria.status) : "All"\
	))
	This.save($prefs)

