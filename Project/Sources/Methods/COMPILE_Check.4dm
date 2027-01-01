// COMPILE_Check.4dm — Headless compiler check via tool4d
var $outDir : 4D.Folder
$outDir:=Folder(fk database folder).folder("docs").folder("evidence")
$outDir.create()

var $options : Object
$options:={targets: []}
var $res : Object
$res:=Compile project($options)

var $report : Object
$report:={\
  compiledAt: Timestamp; \
  applicationVersion: Application version; \
  success: Bool($res.success); \
  errorCount: ($res.errors#Null) ? $res.errors.query("isError = true").length : 0; \
  warningCount: ($res.errors#Null) ? $res.errors.query("isError = false").length : 0; \
  errors: ($res.errors#Null) ? $res.errors : []\
}

$outDir.file("compile.json").setText(JSON Stringify($report; *))
QUIT 4D(0)
