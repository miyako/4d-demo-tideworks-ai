// onStartup.4dm — Idempotent database startup hook launching the desktop workbench

var $seed : Object
$seed:=cs.SeedService.new().ensureSeeded()

// Apply saved colour scheme preference
var $prefs : Object
$prefs:=cs.PreferencesService.new().load()
cs.PreferencesService.new().applyColorScheme(String($prefs.colorScheme))

// Launch UI worker on application process
CALL WORKER(1; "Start"; New object("seedResult"; $seed))
