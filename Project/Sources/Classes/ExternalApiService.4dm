// ExternalApiService.4dm — Live HTTP integrations (Open-Meteo Marine & Weather, Frankfurter FX, Nager.Date Holidays) with ApiCache persistence and offline fallback

Class constructor()

Function nowTimeText() : Text
	return Time string(Current time)

Function fetchHttpText($url : Text; $timeoutSec : Real) : Object
	var $opts : Object
	$opts:=New object("method"; "GET"; "timeout"; $timeoutSec)
	var $req : 4D.HTTPRequest
	Try
		$req:=4D.HTTPRequest.new($url; $opts)
		$req.wait($timeoutSec+1)
	Catch
		return New object("ok"; False; "statusCode"; 0; "body"; ""; "error"; "HTTP transport error")
	End try

	If (($req=Null) || ($req.response=Null))
		return New object("ok"; False; "statusCode"; 0; "body"; ""; "error"; "No HTTP response received")
	End if 

	var $code : Integer
	$code:=Num($req.response.status)
	var $raw : Variant
	$raw:=$req.response.body
	var $bodyText : Text
	$bodyText:=""
	Case of 
		: (Value type($raw)=Is text)
			$bodyText:=$raw
		: ((Value type($raw)=Is object) || (Value type($raw)=Is collection))
			$bodyText:=JSON Stringify($raw)
	End case 

	If (($code>=200) && ($code<300) && ($bodyText#""))
		return New object("ok"; True; "statusCode"; $code; "body"; $bodyText; "error"; "")
	End if 
	return New object("ok"; False; "statusCode"; $code; "body"; $bodyText; "error"; "HTTP status "+String($code))

Function saveCacheEntry($key : Text; $provider : Text; $url : Text; $statusCode : Integer; $payloadText : Text; $summaryText : Text)
	var $sel : 4D.EntitySelection
	$sel:=ds.ApiCache.query("cacheKey = :1"; $key)
	var $entry : 4D.Entity
	If ($sel.length>0)
		$entry:=$sel.first()
	Else 
		$entry:=ds.ApiCache.new()
		$entry.cacheKey:=$key
	End if 
	$entry.provider:=$provider
	$entry.requestURL:=$url
	$entry.fetchedDate:=Current date
	$entry.fetchedTime:=This.nowTimeText()
	$entry.statusCode:=$statusCode
	$entry.payloadText:=$payloadText
	$entry.summaryText:=$summaryText
	$entry.save()

Function getCacheEntry($key : Text) : 4D.Entity
	var $sel : 4D.EntitySelection
	$sel:=ds.ApiCache.query("cacheKey = :1"; $key)
	If ($sel.length>0)
		return $sel.first()
	End if 
	return Null

Function parseOpenMeteoWeather($jsonText : Text) : Object
	If ($jsonText="")
		return New object("ok"; False; "error"; "Empty weather payload")
	End if 
	var $data : Object
	Try
		$data:=JSON Parse($jsonText)
	Catch
		return New object("ok"; False; "error"; "Malformed weather JSON")
	End try
	If (($data=Null) || ($data.current=Null))
		return New object("ok"; False; "error"; "Missing current weather block")
	End if 
	var $cur : Object
	$cur:=$data.current
	If (($cur.wind_speed_10m=Null) || ($cur.temperature_2m=Null))
		return New object("ok"; False; "error"; "Missing required wind/temperature fields")
	End if 
	var $windKt; $gustKt; $tempC; $pressureHpa : Real
	var $windDir : Integer
	$windKt:=Round(Num($cur.wind_speed_10m); 1)
	$gustKt:=($cur.wind_gusts_10m#Null) ? Round(Num($cur.wind_gusts_10m); 1) : $windKt
	$tempC:=Round(Num($cur.temperature_2m); 1)
	$pressureHpa:=($cur.surface_pressure#Null) ? Round(Num($cur.surface_pressure); 0) : 1016
	$windDir:=($cur.wind_direction_10m#Null) ? Int(Num($cur.wind_direction_10m)) : 225

	var $liftCaution : Boolean
	$liftCaution:=($gustKt>=25)

	return New object(\
		"ok"; True; \
		"windKnots"; $windKt; \
		"gustKnots"; $gustKt; \
		"windDirectionDeg"; $windDir; \
		"tempC"; $tempC; \
		"pressureHpa"; $pressureHpa; \
		"liftHighWindCaution"; $liftCaution\
	)

Function parseOpenMeteoMarine($jsonText : Text) : Object
	If ($jsonText="")
		return New object("ok"; False; "error"; "Empty marine payload")
	End if 
	var $data : Object
	Try
		$data:=JSON Parse($jsonText)
	Catch
		return New object("ok"; False; "error"; "Malformed marine JSON")
	End try
	If (($data=Null) || ($data.current=Null))
		return New object("ok"; False; "error"; "Missing current marine block")
	End if 
	var $cur : Object
	$cur:=$data.current
	If ($cur.wave_height=Null)
		return New object("ok"; False; "error"; "Missing wave_height field")
	End if 
	var $waveM; $swellM; $periodS : Real
	$waveM:=Round(Num($cur.wave_height); 2)
	$swellM:=($cur.swell_wave_height#Null) ? Round(Num($cur.swell_wave_height); 2) : $waveM
	$periodS:=($cur.wave_period#Null) ? Round(Num($cur.wave_period); 1) : 6.5

	return New object(\
		"ok"; True; \
		"waveHeightM"; $waveM; \
		"swellHeightM"; $swellM; \
		"wavePeriodS"; $periodS\
	)

Function parseFrankfurterRates($jsonText : Text) : Object
	If ($jsonText="")
		return New object("ok"; False; "error"; "Empty FX payload")
	End if 
	var $data : Object
	Try
		$data:=JSON Parse($jsonText)
	Catch
		return New object("ok"; False; "error"; "Malformed FX JSON")
	End try
	If (($data=Null) || ($data.rates=Null))
		return New object("ok"; False; "error"; "Missing rates object")
	End if 
	var $r : Object
	$r:=$data.rates
	If (($r.EUR=Null) || ($r.USD=Null))
		return New object("ok"; False; "error"; "Missing EUR/USD rates")
	End if 
	var $fmt : cs.FormatUtil
	$fmt:=cs.FormatUtil.new()
	return New object(\
		"ok"; True; \
		"base"; "GBP"; \
		"rateDate"; ($data.date#Null) ? $fmt.isoDate($data.date) : "2027-05-28"; \
		"rates"; New object(\
			"GBP"; 1; \
			"EUR"; Round(Num($r.EUR); 4); \
			"USD"; Round(Num($r.USD); 4); \
			"NOK"; ($r.NOK#Null) ? Round(Num($r.NOK); 4) : 13.45; \
			"CHF"; ($r.CHF#Null) ? Round(Num($r.CHF); 4) : 1.12\
		)\
	)

Function parseNagerHolidays($jsonText : Text) : Object
	If ($jsonText="")
		return New object("ok"; False; "error"; "Empty holidays payload")
	End if 
	var $arr : Collection
	Try
		$arr:=JSON Parse($jsonText)
	Catch
		return New object("ok"; False; "error"; "Malformed holidays JSON")
	End try
	If (($arr=Null) || ($arr.length=0))
		return New object("ok"; False; "error"; "Empty holiday collection")
	End if 
	var $fmt : cs.FormatUtil
	$fmt:=cs.FormatUtil.new()
	var $holidays : Collection
	$holidays:=New collection
	var $item : Object
	For each ($item; $arr)
		If (($item.date#Null) && ($item.localName#Null))
			$holidays.push(New object(\
				"holidayDate"; $fmt.isoDate($item.date); \
				"name"; String($item.localName)\
			))
		End if 
	End for each 
	If ($holidays.length=0)
		return New object("ok"; False; "error"; "No valid holiday entries parsed")
	End if 
	return New object("ok"; True; "count"; $holidays.length; "holidays"; $holidays)

Function refreshAllLive($timeoutSec : Real) : Object
	var $fmt : cs.FormatUtil
	$fmt:=cs.FormatUtil.new()
	var $t : Real
	$t:=($timeoutSec>0) ? $timeoutSec : 6
	var $results : Object
	$results:=New object

	// 1. Open-Meteo Weather (Bluehaven / Falmouth 50.15N, -5.06W)
	var $wUrl : Text
	$wUrl:="https://api.open-meteo.com/v1/forecast?latitude=50.15&longitude=-5.06&current=temperature_2m,wind_speed_10m,wind_direction_10m,wind_gusts_10m,surface_pressure&wind_speed_unit=kn"
	var $wHttp : Object
	$wHttp:=This.fetchHttpText($wUrl; $t)
	If (Bool($wHttp.ok))
		var $wParsed : Object
		$wParsed:=This.parseOpenMeteoWeather(String($wHttp.body))
		If (Bool($wParsed.ok))
			var $wSum : Text
			$wSum:="Wind "+$fmt.numText($wParsed.windKnots; 1)+" kt (gusts "+$fmt.numText($wParsed.gustKnots; 1)+" kt), "+$fmt.numText($wParsed.tempC; 1)+" C, "+String(Int($wParsed.pressureHpa))+" hPa"
			This.saveCacheEntry("open-meteo-weather"; "Open-Meteo Weather"; $wUrl; $wHttp.statusCode; String($wHttp.body); $wSum)
			$results.weather:=New object("live"; True; "statusCode"; $wHttp.statusCode; "summary"; $wSum; "data"; $wParsed)
		End if 
	End if 
	If ($results.weather=Null)
		var $wCache : 4D.Entity
		$wCache:=This.getCacheEntry("open-meteo-weather")
		$results.weather:=New object("live"; False; "statusCode"; ($wCache#Null) ? $wCache.statusCode : 0; "summary"; ($wCache#Null) ? $wCache.summaryText : "Cached weather unavailable")
	End if 

	// 2. Open-Meteo Marine
	var $mUrl : Text
	$mUrl:="https://marine-api.open-meteo.com/v1/marine?latitude=50.15&longitude=-5.06&current=wave_height,wave_period,swell_wave_height"
	var $mHttp : Object
	$mHttp:=This.fetchHttpText($mUrl; $t)
	If (Bool($mHttp.ok))
		var $mParsed : Object
		$mParsed:=This.parseOpenMeteoMarine(String($mHttp.body))
		If (Bool($mParsed.ok))
			var $mSum : Text
			$mSum:="Wave "+$fmt.numText($mParsed.waveHeightM; 2)+"m, swell "+$fmt.numText($mParsed.swellHeightM; 2)+"m @ "+$fmt.numText($mParsed.wavePeriodS; 1)+"s"
			This.saveCacheEntry("open-meteo-marine"; "Open-Meteo Marine"; $mUrl; $mHttp.statusCode; String($mHttp.body); $mSum)
			$results.marine:=New object("live"; True; "statusCode"; $mHttp.statusCode; "summary"; $mSum; "data"; $mParsed)
		End if 
	End if 
	If ($results.marine=Null)
		var $mCache : 4D.Entity
		$mCache:=This.getCacheEntry("open-meteo-marine")
		$results.marine:=New object("live"; False; "statusCode"; ($mCache#Null) ? $mCache.statusCode : 0; "summary"; ($mCache#Null) ? $mCache.summaryText : "Cached sea state unavailable")
	End if 

	// 3. Frankfurter FX
	var $fxUrl : Text
	$fxUrl:="https://api.frankfurter.dev/v1/latest?base=GBP&symbols=EUR,USD,NOK,CHF"
	var $fxHttp : Object
	$fxHttp:=This.fetchHttpText($fxUrl; $t)
	If (Bool($fxHttp.ok))
		var $fxParsed : Object
		$fxParsed:=This.parseFrankfurterRates(String($fxHttp.body))
		If (Bool($fxParsed.ok))
			var $fxSum : Text
			$fxSum:="1 GBP = "+$fmt.numText($fxParsed.rates.EUR; 3)+" EUR | "+$fmt.numText($fxParsed.rates.USD; 3)+" USD | "+$fmt.numText($fxParsed.rates.NOK; 2)+" NOK"
			This.saveCacheEntry("frankfurter-fx-gbp"; "Frankfurter ECB FX"; $fxUrl; $fxHttp.statusCode; String($fxHttp.body); $fxSum)
			$results.fx:=New object("live"; True; "statusCode"; $fxHttp.statusCode; "summary"; $fxSum; "data"; $fxParsed)
		End if 
	End if 
	If ($results.fx=Null)
		var $fxCache : 4D.Entity
		$fxCache:=This.getCacheEntry("frankfurter-fx-gbp")
		$results.fx:=New object("live"; False; "statusCode"; ($fxCache#Null) ? $fxCache.statusCode : 0; "summary"; ($fxCache#Null) ? $fxCache.summaryText : "Cached FX rates")
	End if 

	// 4. Nager.Date UK Public Holidays 2027
	var $holUrl : Text
	$holUrl:="https://date.nager.at/api/v3/PublicHolidays/2027/GB"
	var $holHttp : Object
	$holHttp:=This.fetchHttpText($holUrl; $t)
	If (Bool($holHttp.ok))
		var $holParsed : Object
		$holParsed:=This.parseNagerHolidays(String($holHttp.body))
		If (Bool($holParsed.ok))
			var $holSum : Text
			$holSum:=String($holParsed.count)+" UK bank holidays cached for 2027 peak berth calendar"
			This.saveCacheEntry("nager-uk-holidays-2027"; "Nager.Date UK Holidays"; $holUrl; $holHttp.statusCode; String($holHttp.body); $holSum)
			$results.holidays:=New object("live"; True; "statusCode"; $holHttp.statusCode; "summary"; $holSum; "count"; $holParsed.count)
		End if 
	End if 
	If ($results.holidays=Null)
		var $hCache : 4D.Entity
		$hCache:=This.getCacheEntry("nager-uk-holidays-2027")
		$results.holidays:=New object("live"; False; "statusCode"; ($hCache#Null) ? $hCache.statusCode : 0; "summary"; ($hCache#Null) ? $hCache.summaryText : "Cached UK holidays")
	End if 

	return $results

Function currentHarbourConditions() : Object
	var $fmt : cs.FormatUtil
	$fmt:=cs.FormatUtil.new()
	var $wEnt; $mEnt; $fxEnt; $hEnt : 4D.Entity
	$wEnt:=This.getCacheEntry("open-meteo-weather")
	$mEnt:=This.getCacheEntry("open-meteo-marine")
	$fxEnt:=This.getCacheEntry("frankfurter-fx-gbp")
	$hEnt:=This.getCacheEntry("nager-uk-holidays-2027")

	var $wObj : Object
	$wObj:=($wEnt#Null) ? This.parseOpenMeteoWeather($wEnt.payloadText) : New object("ok"; False)
	var $mObj : Object
	$mObj:=($mEnt#Null) ? This.parseOpenMeteoMarine($mEnt.payloadText) : New object("ok"; False)
	var $fxObj : Object
	$fxObj:=($fxEnt#Null) ? This.parseFrankfurterRates($fxEnt.payloadText) : New object("ok"; False)

	var $windKt; $gustKt; $tempC; $waveM; $swellM : Real
	$windKt:=Bool($wObj.ok) ? Num($wObj.windKnots) : 14.2
	$gustKt:=Bool($wObj.ok) ? Num($wObj.gustKnots) : 19.5
	$tempC:=Bool($wObj.ok) ? Num($wObj.tempC) : 16.4
	$waveM:=Bool($mObj.ok) ? Num($mObj.waveHeightM) : 0.65
	$swellM:=Bool($mObj.ok) ? Num($mObj.swellHeightM) : 0.55

	var $provenance : Text
	If ($wEnt#Null)
		$provenance:="Open-Meteo ("+$fmt.isoDate($wEnt.fetchedDate)+" "+$wEnt.fetchedTime+", HTTP "+String($wEnt.statusCode)+")"
	Else 
		$provenance:="Seeded harbour baseline (offline)"
	End if 

	var $liftCaution : Boolean
	$liftCaution:=($gustKt>=25)

	return New object(\
		"windKnots"; $windKt; \
		"gustKnots"; $gustKt; \
		"tempC"; $tempC; \
		"waveHeightM"; $waveM; \
		"swellHeightM"; $swellM; \
		"liftCaution"; $liftCaution; \
		"liftAdvisory"; $liftCaution ? ("HIGH WIND CAUTION: Gusts "+$fmt.numText($gustKt; 1)+" kt >= 25 kt travel-lift threshold") : ("Lift Safe: Wind "+$fmt.numText($windKt; 1)+" kt / gusts "+$fmt.numText($gustKt; 1)+" kt (<25 kt limit)"); \
		"headerBadge"; "Bluehaven 50.15N 5.06W | "+$fmt.numText($windKt; 1)+" kt (gust "+$fmt.numText($gustKt; 1)+" kt) | Swell "+$fmt.numText($waveM; 2)+"m | "+$fmt.numText($tempC; 1)+" C"; \
		"fxSummary"; ($fxEnt#Null) ? $fxEnt.summaryText : "1 GBP = 1.172 EUR | 1.284 USD | 13.48 NOK"; \
		"holidaySummary"; ($hEnt#Null) ? $hEnt.summaryText : "Spring Bank Holiday peak window active"; \
		"rates"; Bool($fxObj.ok) ? $fxObj.rates : New object("GBP"; 1; "EUR"; 1.172; "USD"; 1.284; "NOK"; 13.48; "CHF"; 1.124); \
		"provenance"; $provenance\
	)

Function rateForCurrency($currency : Text) : Real
	var $ccy : Text
	$ccy:=Uppercase($currency)
	If (($ccy="") || ($ccy="GBP"))
		return 1
	End if 
	var $cond : Object
	$cond:=This.currentHarbourConditions()
	If (($cond.rates#Null) && ($cond.rates[$ccy]#Null))
		return Num($cond.rates[$ccy])
	End if 
	return 1
