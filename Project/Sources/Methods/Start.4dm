//%attributes = {}
#DECLARE($init : Object)

SET MENU BAR(1)

var $win : Integer
$win:=Open form window("Shell"; Plain form window; Horizontally centered; Vertically centered)
SET WINDOW TITLE("TideWorks — Bluehaven Marina & Boatyard Operations")

var $ctx : Object
$ctx:=($init#Null) ? $init : New object
DIALOG("Shell"; $ctx; *)
