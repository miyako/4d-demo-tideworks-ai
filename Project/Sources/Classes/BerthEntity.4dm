// BerthEntity.4dm — ORDA Entity class for Marina Berths

Class extends Entity

Function get dimensionsLabel() : Text
	var $fmt : cs.FormatUtil
	$fmt:=cs.FormatUtil.new()
	var $l; $b; $d : Real
	$l:=(This.maxLengthM#Null) ? This.maxLengthM : 0
	$b:=(This.maxBeamM#Null) ? This.maxBeamM : 0
	$d:=(This.minDepthM#Null) ? This.minDepthM : 0
	return $fmt.numText($l; 1)+"m LOA / "+$fmt.numText($b; 1)+"m Beam / "+$fmt.numText($d; 1)+"m Depth"

Function get powerLabel() : Text
	var $amps : Integer
	$amps:=(This.shorePowerAmps#Null) ? This.shorePowerAmps : 0
	return ($amps>0) ? (String($amps)+"A") : "None"
