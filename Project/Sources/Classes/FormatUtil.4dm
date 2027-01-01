// FormatUtil.4dm — Centralised date, currency, number, and XML/SVG formatting helpers

Class constructor()

Function round2($val : Real) : Real
	return Round($val; 2)

Function numText($val : Real; $decimals : Integer) : Text
	var $r : Real
	$r:=Round($val; $decimals)
	If ($decimals<=0)
		return String(Int($r))
	End if 
	var $whole : Integer
	var $absVal : Real
	var $sign : Text
	$sign:=($r<0) ? "-" : ""
	$absVal:=Abs($r)
	$whole:=Int($absVal)
	var $scale : Real
	$scale:=10^$decimals
	var $frac : Integer
	$frac:=Round(($absVal-$whole)*$scale; 0)
	If ($frac>=Int($scale))
		$whole:=$whole+1
		$frac:=0
	End if 
	var $fracStr : Text
	$fracStr:=String($frac)
	While (Length($fracStr)<$decimals)
		$fracStr:="0"+$fracStr
	End while 
	return $sign+String($whole)+"."+$fracStr

Function gbp($amount : Real) : Text
	If ($amount<0)
		return "-GBP "+This.numText(Abs($amount); 2)
	End if 
	return "GBP "+This.numText($amount; 2)

Function money($amount : Real; $currency : Text) : Text
	var $ccy : Text
	$ccy:=($currency="") ? "GBP" : Uppercase($currency)
	If ($amount<0)
		return "-"+$ccy+" "+This.numText(Abs($amount); 2)
	End if 
	return $ccy+" "+This.numText($amount; 2)

Function isoDate($val : Variant) : Text
	var $vt : Integer
	$vt:=Value type($val)
	If ($vt=Is date)
		var $d : Date
		$d:=$val
		If ($d=!00-00-00!)
			return ""
		End if 
		var $yr; $mo; $dy : Integer
		$yr:=Year of($d)
		$mo:=Month of($d)
		$dy:=Day of($d)
		var $ms; $ds : Text
		$ms:=($mo<10) ? ("0"+String($mo)) : String($mo)
		$ds:=($dy<10) ? ("0"+String($dy)) : String($dy)
		return String($yr)+"-"+$ms+"-"+$ds
	End if 
	If ($vt=Is text)
		var $t : Text
		$t:=$val
		If (Length($t)>=10)
			return Substring($t; 1; 10)
		End if 
		return $t
	End if 
	return ""

Function parseDate($val : Variant) : Date
	var $vt : Integer
	$vt:=Value type($val)
	If ($vt=Is date)
		return $val
	End if 
	If ($vt=Is text)
		var $s : Text
		$s:=$val
		If (Length($s)>=10)
			var $yr; $mo; $dy : Integer
			$yr:=Num(Substring($s; 1; 4))
			$mo:=Num(Substring($s; 6; 2))
			$dy:=Num(Substring($s; 9; 2))
			If (($yr>1900) && ($mo>=1) && ($mo<=12) && ($dy>=1) && ($dy<=31))
				return Add to date(!00-00-00!; $yr; $mo; $dy)
			End if 
		End if 
	End if 
	return !00-00-00!

Function daysBetween($start : Date; $end : Date) : Integer
	If (($start=!00-00-00!) || ($end=!00-00-00!))
		return 0
	End if 
	var $diff : Integer
	$diff:=$end-$start
	return $diff

Function pad4($n : Integer) : Text
	var $s : Text
	$s:=String($n)
	While (Length($s)<4)
		$s:="0"+$s
	End while 
	return $s

Function xmlEscape($raw : Variant) : Text
	If (Value type($raw)#Is text)
		If ($raw=Null)
			return ""
		End if 
		return This.xmlEscape(String($raw))
	End if 
	var $out : Text
	$out:=$raw
	$out:=Replace string($out; "&"; "&amp;")
	$out:=Replace string($out; "<"; "&lt;")
	$out:=Replace string($out; ">"; "&gt;")
	$out:=Replace string($out; "\""; "&quot;")
	$out:=Replace string($out; "'"; "&apos;")
	return $out
