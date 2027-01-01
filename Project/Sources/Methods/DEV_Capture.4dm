// DEV_Capture.4dm — Automated live API, sample PDF, and 8-screen runtime capture driver for 4D.app
#DECLARE($ctx : Object)

If (Count parameters=0)
  CALL WORKER(1; "DEV_Capture"; {inWorker: True})
Else 
  var $evDir : 4D.Folder
  $evDir:=Folder(fk database folder).folder("docs").folder("evidence")
  $evDir.create()

  // 1. Ensure deterministic dataset & clean default light preferences
  cs.SeedService.new().ensureSeeded()
  var $prefSvc : cs.PreferencesService
  $prefSvc:=cs.PreferencesService.new()
  $prefSvc.resetToDefaults()
  SET APPLICATION COLOR SCHEME("light")
  SET MENU BAR(1)

  // 2. Live External API integration run (Open-Meteo Weather, Open-Meteo Marine, Frankfurter FX, Nager.Date Holidays)
  var $apiRun : Object
  $apiRun:=cs.ExternalApiService.new().refreshAllLive(6)
  $evDir.file("api-run.json").setText(JSON Stringify($apiRun; *))

  // 3. Export all native 4D printed vector PDFs on crisp light print stock
  var $pdfRun : Object
  $pdfRun:=cs.DocumentService.new().exportSampleSet()
  $evDir.file("pdf-run.json").setText(JSON Stringify($pdfRun; *))

  // 4. Open native Shell window in Light Mode and capture screens 01..07
  var $win : Integer
  $win:=Open form window("Shell"; Plain form window; Horizontally centered; Vertically centered)
  SET WINDOW TITLE("TideWorks — Bluehaven Marina & Boatyard Operations")
  var $lightCtx : Object
  $lightCtx:={autoCaptureMode: True}
  DIALOG("Shell"; $lightCtx)
  CLOSE WINDOW($win)

  // 5. Switch application appearance to Dark Mode and open fresh Shell window so @media (prefers-color-scheme: dark) resolves natively across all CSS rules for screen 08
  SET APPLICATION COLOR SCHEME("dark")
  var $darkPrefs : Object
  $darkPrefs:=$prefSvc.load()
  $darkPrefs.colorScheme:="dark"
  $darkPrefs.appearance:="dark"
  $darkPrefs.themeName:="Harbour Brass"
  $prefSvc.save($darkPrefs)

  var $darkWin : Integer
  $darkWin:=Open form window("Shell"; Plain form window; Horizontally centered; Vertically centered)
  SET WINDOW TITLE("TideWorks — Bluehaven Marina & Boatyard Operations (Dark)")
  var $darkCtx : Object
  $darkCtx:={darkCaptureOnly: True; capturedFiles: $lightCtx.capturedFiles}
  DIALOG("Shell"; $darkCtx)
  CLOSE WINDOW($darkWin)

  // Restore clean Light Mode defaults on disk
  SET APPLICATION COLOR SCHEME("light")
  $prefSvc.resetToDefaults()

  $evDir.file("capture-complete.json").setText(JSON Stringify({\
    completedAt: Timestamp; \
    pdfCount: $pdfRun.count\
  }; *))

  QUIT 4D(0)
End if
