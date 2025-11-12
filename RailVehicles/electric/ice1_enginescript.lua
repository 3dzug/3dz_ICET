------------ 			ICE 1 Enginescript 			------------
------------ 	Copyright (c) Railworks Austria		------------

--include=[inplace]script-modules/tsutils.lua
--include=[inplace]script-modules/locobasics.lua
--include=[inplace]script-modules/pzb.lua
--include=[inplace]script-modules/lzb.lua
--include=[inplace]script-modules/zeitsifa.lua

Sprachausgabewerte = {Timer = 0, AFB = 0, Stoerung = 0, Zugbeeinflussung = 0, Zwangsbremsung = 0}
TBS = {TuersteuerWahl = 0, Tuerschalter = 0, Tuerstatus = 0, TuerstatusDisplay = 0, Tuersperre = 0, TuersperreTimer = 0, TuersignalZUB = 0, TuerSchliessvorgang = 0, Ein_Message = 0, Schliessen = 0, State = {Left = false, LeftTimeout = 2, Right = false, RightTimeout = 2}}
Scheibenwischer = {Intervalldauer = 8, Intervallzeit = 0, Anim = 0, State = 0}
WTBTBSL = 912
WTBTBSR = 913
WTBUICNUM = 914
WTBMGBREMSE = 990
WTB_FSPTK2_Control = 922
WTB_FSPTK2_Status = 923

DIR_Ist = 0
DIR_Soll = 0
DIR_Prellbockbetrieb = 0
FbrvLocked = 1
SchluesselLock = 0
ZwangsbremsungSpeed = 280
Stromrichter = 0
Primaerspannung = 0

TraktionIstTk2 = {0,0,0,0,0}
lastDelayI = 1
lastDelayTime = 0

Delay_Bremse_1 = 0
Delay_Bremse_2 = 0
Delay_Bremse_3 = 0
Delay_Bremse_4 = 0

VsollBel = 0
AFBBel = 0

FspBrTK1 = 0
FspBrTK1Timer = 0
FspBrTK2 = 0
FspBrTK2Timer = 0
MG_Bremse = 0

TraktionIst = 0
TraktionSoll = 0
TraktionSollSoll = 0
Fahrschalter = 0
Fbrv = 0
FML_State1 = 0
FML_State2 = 0
FML_Timer = 0
FML_Timer2 = 0

AFB_Aktiv = 0
AFB_Knopf_pressed = 0
AFB_Modusknopf_pressed = 0
AFB_Modus = 1
AFB_Nadel = 0
AFB_Speed = 0
AFB_Soll = 0
AFB_Haltebremse = 0
AFB_HLLBremsung = 0
AFB_Timer = 0
Reverser = 0
DisplayAus = 1
DisplayAusTimer = 0
Panto = 0
Zugkraftfaktor = function()
	if locobasics.speedKPH ~= nil then
		if TraktionIst >= 0 then
			if locobasics.speedKPH < 280 then
				return math.min(0.0000112*locobasics.speedKPH^2-0.0057*locobasics.speedKPH+1.2,1)
				--return (math.min(0.007*locobasics.speedKPH^2-3.75*locobasics.speedKPH+705, 450)/460)
			else
				return math.max((-0.1*(locobasics.speedKPH-280))+0.45288889,0)
			end
		else
			return (-0.00001*(locobasics.speedKPH+50)^2+0.0025*locobasics.speedKPH+0.969)*math.min(math.max(locobasics.speedKPH, 1)/10, 1)
		end
	else
		return 1
	end
end
FahrschalterGesperrt = true
FahrschalterGesperrt2 = true
FahrschalterSperrtimer = 0
FahrschalterSperrtimerAdd = false
HauptschalterState = 1
PantoZeit = 0

Traktionssperre = 0
Zwangsbremsung = 0

SetupWerte = 0

lastDisplayTime = 0
Tacho = 0

EBuLa = {TurnedOn = false, Sets = {48, 102, 117, 74}, CurrentPage = 0, CurrentSet = 1, Button_Pressed = false, Daytime = true}
						-- Sets = {{Min = 48, Max = 101}, {Min = 102, Max = 116}, {Min = 117, Max = 73}, {Min = 74, Max = 88}}

RolloL = 0
RolloR = 0
Cablight = 0.1
Sander = 0

TK = 1
--resumeTime = 0
--tractionRandomValue = math.random(70,100)
tractionRandomValue = 280
Instrumentenbeleuchtung = 0.1
HLL = 5

function Initialise()
	tsutils:init("ICE 1")
	locobasics:init({speedKPH = "SpeedometerKPH"},{simulationTime = "GetSimulationTime"},{}) -- tickCV, tickCall, ocvc
	PZB:init(0)
	LZB:init(280, 0.6, false)
	SIFA:init()
	Call("BeginUpdate")
end

function OnResume()
	LZB:onResume()
	local rev = Call("GetControlValue", "Reverser", 0)
	if rev == 1 or rev == -1 then
		Reverser = 1
	end
	local AFBModus = Call("GetControlValue", "AFBModus", 0)
	if AFBModus >= 1 then
		AFB_Aktiv = 1
		AFB_Modus = math.floor(AFBModus)
		AFB_Nadel = Call("GetControlValue", "AFB", 0)
	end
	FbrvLocked = Call("GetControlValue", "Schluessel", 0) < 0.5 and 1 or 0
	Call("SetControlValue", "VirtualThrottle", 0, -0.35)
	Call("SetControlTargetValue", "FahrschalterKnopf", 0, 0)
	FML_State1 = math.floor(Call("GetControlValue", "FMLState1", 0)+0.1)
	FML_State2 = FML_State1
	
	RolloL = 0.1
	RolloR = 0.1
	
	Call("EBuLa:SetText","", 0)
	Call("EBuLa:SetText","", 1)
	Call("CabLight:Activate", 0)
	Call("Fahrplanleuchte:Activate", 0)
	TK = Call("GetControlMaximum", "TK", 0) -- TK 1 oder 2
	SetupWerte = 2
end

function Update(time)
	locobasics:update(time)
	Zuglaenge = Call("GetConsistLength")
	Beschleunigung = Call("GetAcceleration")
	local Steigung = Call("GetGradient")
	local Ammeter = Call("GetControlValue", "Ammeter", 0)
	local AbsAmmeter = math.abs(Ammeter)
	--if Zuglaenge < 400 and Ammeter < 0 then AbsAmmeter = AbsAmmeter * 2 end
	
	if SetupWerte == 0 then
		Call("Childs_MittleresDisplay:ActivateNode","LZBBesch", 0)
		Call("Numbers_LZB:SetText", "", 0)
		Call("Numbers_LZB:SetText", "", 1)
		Call("EBuLa:SetText","", 0)
		Call("EBuLa:SetText","", 1)
		Call("CabLight:Activate", 0)
		Call("Fahrplanleuchte:Activate", 0)
		Call("SetControlValue", "VirtualThrottle", 0, -0.35)
		Call("SetControlValue", "AFBModus", 0, 0.5)
		Call("SetControlValue", "Fsp1_LM", 0, math.min(FspBrTK1+0.5, 1))
		Call("SetControlValue", "Fsp2_LM", 0, math.min(FspBrTK2+0.5, 1))
		Call("ActivateNode", "sunblend_L-B", 0)
		Call("ActivateNode", "sunblend_L-C", 0)
		Call("ActivateNode", "sunblend_L-D", 0)
		Call("ActivateNode", "sunblend_R-B", 0)
		Call("ActivateNode", "sunblend_R-C", 0)
		Call("ActivateNode", "sunblend_R-D", 0)
		TK = Call("GetControlMaximum", "TK", 0) -- TK 1 oder 2
		SetupWerte = 1
	elseif SetupWerte == 1 and locobasics.simulationTime > 0.5 then
		if TK == 1 then
			local icenumber = Call("GetRVNumber")
			Call("SendConsistMessage", WTBUICNUM, "01_"..icenumber, 1)
		end
		SetupWerte = 2
	end
	
	--Tacho--
	Tacho = math.floor(locobasics.speedKPH+0.5)
	Call("Numbers_Tacho:SetText", Tacho, 0)

	Call("SetControlValue", "Tacho", 0, Tacho)
	
	Fahrschalter = Call("GetControlValue", "VirtualThrottle", 0)
	if Traktionssperre == 0 then 
		TraktionSollSoll = math.max(Fahrschalter, 0)
	end
	Fbrv = Call("GetControlValue", "TrainBrakeControl", 0)
	if Fbrv < 1 and Sprachausgabewerte.Zwangsbremsung ~= 0 then Sprachausgabewerte.Zwangsbremsung = 0 end
	
	local Luefterschalter = Call("GetControlValue", "Luefterschalter", 0)
	local TKDelay = (TK-1)/2
	--if (((Fahrschalter >= -0.15 and Fahrschalter < 0 and AFB_Aktiv == 0) or (Fahrschalter >= -0.15 and Fahrschalter < 0 and AFB_Aktiv == 1 and AFB_Nadel > 0)) or Luefterschalter == 1) and HauptschalterState == 1 and Traktionssperre == 0 then
	if ((Fahrschalter >= -0.15 and Fahrschalter < 0) or Luefterschalter == 1) and HauptschalterState == 1 and Traktionssperre == 0 then
		if FML_State1 == 0 then
			FML_Timer = math.random()+3.5+TKDelay
			FML_State1 = 0.1
			Call("SetControlValue", "FMLState1", 0, FML_State1)
		end
		if FML_State2 == 0 then
			FML_Timer2 = math.random()+3.5+TKDelay
			FML_State2 = 0.1
			Call("SetControlValue", "FMLState2", 0, FML_State2)
		end
	end
	if FML_State1 == 0.1 then
		if FML_Timer > 0 then
			FML_Timer = math.max(FML_Timer - time, 0)
		else
			FML_State1 = 0.5
			FML_Timer = 5.5
			Call("SetControlValue", "FMLState1", 0, FML_State1)
		end
	end
	if FML_State2 == 0.1 then
		if FML_Timer2 > 0 then
			FML_Timer2 = math.max(FML_Timer2 - time, 0)
		else
			FML_State2 = 0.5
			FML_Timer2 = 5.5
			Call("SetControlValue", "FMLState2", 0, FML_State2)
		end
	end
	if FML_State1 == 0.5 then
		if FML_Timer > 0 then
			FML_Timer = math.max(FML_Timer - time, 0)
		else
			FML_State1 = 1
			Call("SetControlValue", "FMLState1", 0, FML_State1)
		end
	end
	if FML_State2 == 0.5 then
		if FML_Timer2 > 0 then
			FML_Timer2 = math.max(FML_Timer2 - time, 0)
		else
			FML_State2 = 1
			Call("SetControlValue", "FMLState2", 0, FML_State2)
		end
	end
	if Luefterschalter == -1 then
		if FML_State1 == 1 then
			FML_Timer = math.random()*2+1+TKDelay
			FML_State1 = 0.4
			--Call("SetControlValue", "FMLState1", 0, FML_State1)
		end
		if FML_State2 == 1 then
			FML_Timer2 = math.random()*2+1+TKDelay
			FML_State2 = 0.4
			--Call("SetControlValue", "FMLState2", 0, FML_State2)
		end
	end
	if FML_State1 == 0.4 or HauptschalterState == 0 then
		if FML_Timer > 0 then
			FML_Timer = math.max(FML_Timer - time, 0)
		else
			FML_State1 = 0
			Call("SetControlValue", "FMLState1", 0, FML_State1)
		end
	end
	if FML_State2 == 0.4 or HauptschalterState == 0 then
		if FML_Timer2 > 0 then
			FML_Timer2 = math.max(FML_Timer2 - time, 0)
		else
			FML_State2 = 0
			Call("SetControlValue", "FMLState2", 0, FML_State2)
		end
	end
	
	if Fahrschalter >= -0.15 and Traktionssperre == 0 and FML_State1 >= 0.5 and FML_Timer < 3 and Stromrichter == 0 then
		Call("SetControlTargetValue", "Stromrichter", 0, 1)
		Stromrichter = 1
	elseif (Fahrschalter < -0.15 or Traktionssperre == 1 or FML_State1 < 0.5) and Stromrichter == 1 then
		Call("SetControlTargetValue", "Stromrichter", 0, 0)
		Call("SetControlValue", "Stromrichter", 0, 0)
		Stromrichter = 0
	end
	
	--- Schluessel ---
	local Schluessel = Call("GetControlValue", "Schluessel", 0)
	if Schluessel == 1 and Fbrv < 0.8 and SchluesselLock == 0 then
		Call("LockControl", "Schluessel", 0, 1)
		SchluesselLock = 1
	elseif Schluessel == 1 and Fbrv >= 0.8 and SchluesselLock == 1 then
		Call("LockControl", "Schluessel", 0, 0)
		SchluesselLock = 0
	end
	if Schluessel == 0 and SchluesselLock == 1 then
		Call("LockControl", "Schluessel", 0, 0)
		SchluesselLock = 0
	end
	if Schluessel == 0 and FbrvLocked == 0 then
		FbrvLocked = 1
	elseif Schluessel == 1 and FbrvLocked == 1 then
		FbrvLocked = 0
	end
	
	--- AFB ---
	local AFBHebel = Call("GetControlValue", "AFBHebel", 0)
	local AFBKnopf = Call("GetControlValue", "AFBKnopf", 0)
	
	if AFBKnopf > 0.8 and AFB_Knopf_pressed == 0 then
		AFB_Aktiv = 1 - AFB_Aktiv
		if AFB_Aktiv == 0 then
			AFBModus = 1
			Call("SetControlValue", "AFBModus", 0, 0)
			Traktionssperre = 1
		else
			AFB_Modus = 1
			Call("SetControlValue", "AFBModus", 0, AFB_Modus)
		end
		SprachausgabeAdd("AFB", 2, true)
		AFB_Knopf_pressed = 1
	elseif AFBKnopf < 0.1 and AFB_Knopf_pressed == 1 then
		AFB_Knopf_pressed = 0
		AFB_Timer = 10
	end
	if AFB_Timer > 0 then
		AFB_Timer = math.max(AFB_Timer - time, 0)
		if AFB_Timer <= 0 then
			Call("SetControlValue", "AFBModus", 0, AFB_Aktiv + 0.5)
		end
	end
	
	if AFBHebel == 0 and LZB.nullstellungszwangAFB == 1 then
		LZB.nullstellungszwangAFB = 2
	elseif AFBHebel > locobasics.speedKPH and LZB.nullstellungszwangAFB == 2 then
		LZB.nullstellungszwangAFB = 0
	end
	
	local AFBSollSpeed = AFBHebel
	if AFB_Modus == 1 then
		AFBSollSpeed = math.max(math.floor((AFBHebel+2)/5)*5, 0)
	elseif AFB_Modus == 2 then
		AFBSollSpeed = math.floor(AFBHebel/280*25)
	elseif AFB_Modus == 3 then
		AFBSollSpeed = math.floor(AFBHebel/260*10)
	elseif AFB_Modus == 4 then
		AFBSollSpeed = math.floor(AFBHebel/250*5)
	elseif AFB_Modus == 5 then
		AFBSollSpeed = math.floor(AFBHebel/200*2)
	end
	
	AFB_Nadel = AFBSollSpeed
	if LZB.nullstellungszwangAFB == 1 then
		AFB_Nadel = 0
	end
	
	if LZB.running == 1 then
		AFB_Speed = math.min(AFBSollSpeed, LZB.speedAFB)
	elseif LZB.running < 1 and PZB.aktiv == 1 then
		AFB_Speed = math.min(AFBSollSpeed, PZB.ueberwachung.pruefVmax[PZB.zugart]-5)
	else
		AFB_Speed = AFBSollSpeed
	end
	Call("SetControlValue", "AFB", 0, AFB_Nadel)
	if AFB_Aktiv == 1 then
		AFB_Soll = math.max(math.min((AFB_Speed-locobasics.speedKPH)/2*(1-math.abs(Beschleunigung))^2,1)*math.max(0.01*(locobasics.speedKPH-110)+1, 1)*math.max(0.02*(locobasics.speedKPH-160)+1, 1),-1) --*(1+math.abs(Steigung))
		if Fbrv <= 0 and LZB.nullstellungszwangAFB == 0 then TraktionSollSoll = math.min(AFB_Soll, TraktionSollSoll) end
		if locobasics.speedKPH < 0.3 and TraktionIst <= 0 then AFB_Haltebremse = 1 end
		
		local AFBVsollFreigabe = Call("GetControlValue", "AFBVsollFreigabe", 0)
		local AFBRangieren = Call("GetControlValue", "AFBRangieren", 0)		-- 25 km/h
		local AFBAusfahrt = Call("GetControlValue", "AFBAusfahrt", 0) 		-- 10 km/h
		local AFBEinfahrt = Call("GetControlValue", "AFBEinfahrt", 0) 		-- 5 km/h
		local AFBWaschgang = Call("GetControlValue", "AFBWaschgang", 0) 	-- 2 km/h
		
		if AFBVsollFreigabe > 0.8 and AFB_Modusknopf_pressed == 0 and AFB_Modus ~= 1 then
			AFB_Modus = 1
			Call("SetControlValue", "AFBModus", 0, AFB_Modus)
			AFB_Modusknopf_pressed = 1
		elseif AFBRangieren > 0.8 and AFB_Modusknopf_pressed == 0 and AFB_Modus ~= 2 then
			AFB_Modus = 2
			Call("SetControlValue", "AFBModus", 0, AFB_Modus)
			AFB_Modusknopf_pressed = 1
		elseif AFBAusfahrt > 0.8 and AFB_Modusknopf_pressed == 0 and AFB_Modus ~= 3 then
			AFB_Modus = 3
			Call("SetControlValue", "AFBModus", 0, AFB_Modus)
			AFB_Modusknopf_pressed = 1
		elseif AFBEinfahrt > 0.8 and AFB_Modusknopf_pressed == 0 and AFB_Modus ~= 4 then
			AFB_Modus = 4
			Call("SetControlValue", "AFBModus", 0, AFB_Modus)
			AFB_Modusknopf_pressed = 1
		elseif AFBWaschgang > 0.8 and AFB_Modusknopf_pressed == 0 and AFB_Modus ~= 5 then
			AFB_Modus = 5
			Call("SetControlValue", "AFBModus", 0, AFB_Modus)
			AFB_Modusknopf_pressed = 1
		end
		if AFB_Modusknopf_pressed == 1 and AFBVsollFreigabe < 0.1 and AFBRangieren < 0.1 and AFBAusfahrt < 0.1 and AFBEinfahrt < 0.1 and AFBWaschgang < 0.1 then
			AFB_Modusknopf_pressed = 0
		end
	else
		if AFB_Haltebremse == 1 then AFB_Haltebremse = 0 end
	end
	if AFB_Haltebremse == 1 and TraktionIst > 0.025 then AFB_Haltebremse = 0 end
	
	if AFB_Aktiv == 0 then 
		Call("Childs_MittleresDisplay:ActivateNode", "SchriftAFB", 0)
		Call("Numbers_AFB:SetText", "", 0)
	else 
		Call("Childs_MittleresDisplay:ActivateNode", "SchriftAFB", 1)
		Call("Numbers_AFB:SetText", math.floor(AFB_Nadel+0.25), 0)
	end
	
	--- Bremssteuerung ---
	if Fbrv > 0 then
		TraktionSollSoll = -math.min(math.max(Fbrv*3.1, 0), 1)
	end
	if LZB.nullstellungszwangAFB > 0 and AFB_Aktiv == 1 then
		TraktionSollSoll = math.min(TraktionSollSoll, 0)
	elseif LZB.nullstellungszwangAFB > 0 and AFB_Aktiv == 0 then
		LZB.nullstellungszwangAFB = 0
	end
	DIR_Soll = math.min(math.max(Fbrv-0.25,0)*1.34, 1)
	if AFB_Aktiv == 1 and AFB_Soll <= -1 and TraktionIst <= -0.9 and (locobasics.speedKPH - AFB_Speed) > 6 and AFB_HLLBremsung ~= 1 then 
		AFB_HLLBremsung = 1
	end
	if (AFB_Soll > -0.7 or (locobasics.speedKPH - AFB_Speed) < 3 or AFB_Aktiv == 0) and AFB_HLLBremsung ~= 0 then 
		AFB_HLLBremsung = 0
	end
	if AFB_HLLBremsung == 1 and Fbrv == 0 then
		DIR_Soll = math.min(math.max((locobasics.speedKPH - AFB_Speed)/40, 0.05), 0.4)
	end
	--local BrvzSoll = math.max(-TraktionSollSoll*0.5,0)+DIR_Soll*0.5
	if (locobasics.speedKPH < 10 and DIR_Prellbockbetrieb == 0) or (locobasics.speedKPH <= 40 and DIR_Prellbockbetrieb == 1) or HauptschalterState == 0 then
		if TraktionSollSoll < 0 then TraktionSollSoll = 0 end
		if locobasics.speedKPH < 1 and TraktionIst < 0 then TraktionIst = 0 end
		if Fbrv > 0 then
			DIR_Soll = Fbrv
		elseif Fbrv <= 0 and AFB_Aktiv == 1 and AFB_Soll < 0 then
			DIR_Soll = 0.6
		end
	end
	
	local oldzwbvalue = Zwangsbremsung
	Zwangsbremsung = math.max(PZB.zwangsbremsung, SIFA.zwangsbremsung, LZB.zwangsbremsung, 0)
	if Zwangsbremsung >= 0.5 and oldzwbvalue == 0 then
		ZwangsbremsungSpeed = locobasics.speedKPH
	elseif Zwangsbremsung == 0 and oldzwbvalue >= 0.5 then
		ZwangsbremsungSpeed = 280
	end
	
	if Fbrv == 1 or Zwangsbremsung == 1 then
		if DIR_Prellbockbetrieb == 0 and locobasics.speedKPH > 80 and ZwangsbremsungSpeed > 105 then
			TraktionSollSoll = -1
		else
			TraktionSollSoll = 0
		end
		DIR_Soll = 1
		if locobasics.speedKPH > 25 and ZwangsbremsungSpeed > 50 and MG_Bremse ~= 1 then
			Call("SendConsistMessage", WTBMGBREMSE, 1, 0)
			Call("SendConsistMessage", WTBMGBREMSE, 1, 1)
			Call("SetControlTargetValue", "MG_Bremse", 0, 1)
			MG_Bremse = 1
		end
	end
	if (locobasics.speedKPH <= 25 or ZwangsbremsungSpeed <= 50 or (Zwangsbremsung == 0 and Fbrv < 1)) and MG_Bremse ~= 0 and locobasics.isEngineWithKey == 1 then
		MG_Bremse = 0
		Call("SendConsistMessage", WTBMGBREMSE, 0, 0)
		Call("SendConsistMessage", WTBMGBREMSE, 0, 1)
		Call("SetControlTargetValue", "MG_Bremse", 0, 0)
	end
	if Zwangsbremsung == 0.5 then
		Traktionssperre = 1
		DIR_Soll = math.max(0.6, DIR_Soll)
	end
	if Fbrv >= 0.2 then Traktionssperre = 3 end
	
	if AFB_Haltebremse == 1 then DIR_Soll = math.max(DIR_Soll, 0.4) end
	
	if Fbrv < -0.05 and Zwangsbremsung == 0 then
		DIR_Soll = -0.1
	end
	
	if locobasics.speedKPH <= 30 and TraktionIst == 0 and DIR_Prellbockbetrieb ~= 1 then
		DIR_Prellbockbetrieb = 1
	elseif locobasics.speedKPH > 30 and DIR_Prellbockbetrieb ~= 0 then
		DIR_Prellbockbetrieb = 0
	end
	
	if DIR_Soll > DIR_Ist then
		DIR_Ist = math.min(DIR_Ist + time, DIR_Soll)
	elseif DIR_Soll < DIR_Ist and FbrvLocked == 0 then
		DIR_Ist = math.max(DIR_Ist - time, DIR_Soll)
	end
	if DIR_Soll == 1 then DIR_Ist = 1 end
	if FbrvLocked == 1 then DIR_Ist = math.max(0.9, DIR_Ist) end
	Call("SetControlValue", "VirtualTrainBrakeControl", 0, DIR_Ist)
	
	local Fsp1_Anlegen = Call("GetControlValue", "Fsp1_Anlegen", 0)
	local Fsp1_Loesen = Call("GetControlValue", "Fsp1_Loesen", 0)
	local Fsp2_Anlegen = Call("GetControlValue", "Fsp2_Anlegen", 0)
	local Fsp2_Loesen = Call("GetControlValue", "Fsp2_Loesen", 0)
	if Fsp1_Anlegen == 1 and locobasics.speedKPH < 1 and FspBrTK1 ~= 1 then
		FspBrTK1 = 1
		Call("SetControlValue", "HandBrake", 0, 1)
		Call("SetControlValue", "Fsp1_LM", 0, 1)
		FspBrTK1Timer = 0
	end
	if Fsp1_Loesen == 1 and FspBrTK1 ~= 0 then
		FspBrTK1 = 0
		Call("SetControlValue", "HandBrake", 0, 0)
		Call("SetControlValue", "Fsp1_LM", 0, 0)
		FspBrTK1Timer = 10
	end
	if FspBrTK1Timer > 0 then
		FspBrTK1Timer = math.max(FspBrTK1Timer - time, 0)
		if FspBrTK1Timer <= 0 then
			Call("SetControlValue", "Fsp1_LM", 0, 0.5)
		end
	end
	if Fsp2_Anlegen == 1 and locobasics.speedKPH < 1 and FspBrTK2 ~= 1 then
		FspBrTK2 = 1
		Call("SendConsistMessage", WTB_FSPTK2_Control, 1, 1) -- value, direction (0 = front, 1 = behind)
	end
	if Fsp2_Loesen == 1 and FspBrTK2 ~= 0 then
		FspBrTK2 = 0
		Call("SendConsistMessage", WTB_FSPTK2_Control, 0, 1)
	end
	if FspBrTK2Timer > 0 then
		FspBrTK2Timer = math.max(FspBrTK2Timer - time, 0)
		if FspBrTK2Timer <= 0 then
			Call("SetControlValue", "Fsp2_LM", 0, 0.5)
		end
	end
	
	local Rollo_links = math.floor(Call("GetControlValue", "Rollo_links", 0)*4)+1
	local Rollo_rechts = math.floor(Call("GetControlValue", "Rollo_rechts", 0)*4)+1
	if Rollo_links ~= RolloL then
		Call("ActivateNode", "sunblend_L-A", Rollo_links == 1 and 1 or 0)
		Call("ActivateNode", "sunblend_L-B", Rollo_links == 2 and 1 or 0)
		Call("ActivateNode", "sunblend_L-C", Rollo_links == 3 and 1 or 0)
		Call("ActivateNode", "sunblend_L-D", Rollo_links >= 4 and 1 or 0)
		RolloL = Rollo_links
	end
	if Rollo_rechts ~= RolloR then
		Call("ActivateNode", "sunblend_R-A", Rollo_rechts == 1 and 1 or 0)
		Call("ActivateNode", "sunblend_R-B", Rollo_rechts == 2 and 1 or 0)
		Call("ActivateNode", "sunblend_R-C", Rollo_rechts == 3 and 1 or 0)
		Call("ActivateNode", "sunblend_R-D", Rollo_rechts >= 4 and 1 or 0)
		RolloR = Rollo_rechts
	end
	
	--- Traktionssperre ---
	RischaState = Call("GetControlValue", "Reverser", 0)
	if math.abs(RischaState) == 1 and Reverser == 0 then
		Reverser = 1
		SprachausgabeAdd("Zugbeeinflussung", 2, true)
		--Sprachausgabewerte.Stoerung = 3
	elseif math.abs(RischaState) < 0.5 and Reverser ~= 0 then
		Reverser = 0
		--FspBrTK1 = 1
		--Call("SetControlValue", "HandBrake", 0, 1)
	end
	
	if math.abs(RischaState) < 0.1 and DisplayAusTimer < 3 and DisplayAus == 0 then
		DisplayAusTimer = DisplayAusTimer + time
		if DisplayAusTimer >= 3 then
			Call("Childs_MittleresDisplay:ActivateNode", "displaysAus", 1)
			DisplayAus = 1
		end
	end
	if math.abs(RischaState) > 0.1 and DisplayAus == 1 then
		DisplayAus = 0
		DisplayAusTimer = 0
		Call("Childs_MittleresDisplay:ActivateNode", "displaysAus", 0)
	end
	
	if HauptschalterState == 0 or Reverser ~= 1 or TBS.Tuersperre ~= 0 or FspBrTK1 == 1 or FspBrTK2 == 1 or ((TraktionSoll ~= 0 or TraktionIst ~= 0) and (FML_State1 ~= 1 or FML_State2 ~= 1)) or FbrvLocked == 1 then
		Traktionssperre = 1
	elseif HauptschalterState == 1 and Zwangsbremsung == 0 and Reverser == 1 and TBS.Tuersperre == 0 and FahrschalterGesperrt and FbrvLocked == 0 and Traktionssperre ~= 0 then
		Traktionssperre = 0
	end
	if Zwangsbremsung == 1 and Traktionssperre == 0 then
		Traktionssperre = 2
	elseif Zwangsbremsung == 0 and Traktionssperre == 2 then
		Traktionssperre = 1
	end
	--if SpeedDecreasing == 1 and LZBactive == 1 then TraktionSollSoll = math.min(TraktionSollSoll, 0) end
	
	--- Traktionssteuerung ---
	local factor = 4
	if Traktionssperre == 0 and ((FahrschalterGesperrt and TraktionIst <= 0) or not FahrschalterGesperrt) then -- and Zwangsbremsung == 0
		if TraktionSollSoll > TraktionSoll then
			TraktionSoll = math.min(TraktionSoll + time/3, TraktionSollSoll)
		elseif TraktionSollSoll < TraktionSoll then
			TraktionSoll = math.max(TraktionSoll - time/3, TraktionSollSoll)
		end
		if TraktionSoll > TraktionIst then
			TraktionIst = math.min(TraktionIst + math.min(locobasics.speedKPH/4+0.3,1)/Zugkraftfaktor()*time/4*math.min((TraktionSoll-TraktionIst)*6+0.05, 1), TraktionSoll)
		elseif TraktionSoll < TraktionIst then
			TraktionIst = math.max(TraktionIst - time/4/Zugkraftfaktor()*math.min((TraktionIst-TraktionSoll)*6+0.05, 1), TraktionSoll)
		end
	elseif Traktionssperre == 1 and (TraktionIst ~= 0 or TraktionSoll ~= 0) then
		if TraktionIst > 0 then
			TraktionIst = math.max(TraktionIst - time*2, 0)
		elseif TraktionIst < 0 then
			TraktionIst = math.min(TraktionIst + time*2, 0)
		end
		factor = 0.5
		TraktionSoll = 0
	elseif Traktionssperre == 2 then -- Zwangsbremsung
		if TraktionSoll > 0 then
			TraktionSoll = 0
		end
		if TraktionSollSoll == -1 then
			TraktionSoll = -1
		end
		if TraktionSollSoll > TraktionSoll then
			TraktionSoll = math.min(TraktionSoll + time/3, TraktionSollSoll)
		elseif TraktionSollSoll < TraktionSoll then
			TraktionSoll = math.max(TraktionSoll - time/3, TraktionSollSoll)
		end
		if TraktionIst > 0 then
			TraktionIst = math.max(TraktionIst - time*2, 0)
			factor = 0.5
		end
		if TraktionIst > TraktionSoll then
			TraktionIst = math.max(TraktionIst - time/4/Zugkraftfaktor(), TraktionSoll)
		elseif TraktionIst < TraktionSoll then
			TraktionIst = math.min(TraktionIst + time/4/Zugkraftfaktor(), TraktionSoll)
		end
	elseif Traktionssperre == 3 then -- Bremsung mit Fbrv
		if TraktionSoll > 0 then
			TraktionSoll = 0
		else
			if TraktionSollSoll > TraktionSoll then
				TraktionSoll = math.min(TraktionSoll + time/3, TraktionSollSoll)
			elseif TraktionSollSoll < TraktionSoll then
				TraktionSoll = math.max(TraktionSoll - time/3, TraktionSollSoll)
			end
		end
		if TraktionSoll > TraktionIst then
			TraktionIst = math.min(TraktionIst + time/4/Zugkraftfaktor()*math.min((TraktionSoll-TraktionIst)*6+0.05, 1), TraktionSoll)
		elseif TraktionSoll < TraktionIst then
			TraktionIst = math.max(TraktionIst - time/4/Zugkraftfaktor()*math.min((TraktionIst-TraktionSoll)*6+0.05, 1), TraktionSoll)
		end
	elseif FahrschalterGesperrt and (TraktionIst > 0 or TraktionSoll > 0) then
		TraktionIst = math.max(TraktionIst - time*2, 0)
		factor = 0.5
		TraktionSoll = 0
	end
	if TraktionIst >= 0 then
		local copyMod = 1/math.max((locobasics.speedKPH/tractionRandomValue),1)
		Call("SetControlValue", "CombinedThrottleBrake", 0, TraktionIst*Zugkraftfaktor()*copyMod)
	else
		if Zuglaenge > 400 then
			Call("SetControlValue", "CombinedThrottleBrake", 0, TraktionIst*Zugkraftfaktor())
		else
			Call("SetControlValue", "CombinedThrottleBrake", 0, TraktionIst*Zugkraftfaktor()/2)
		end
	end
	if (TraktionIst > 0 and TraktionSoll < 0) or (TraktionIst < 0 and TraktionSoll > 0) then TraktionSoll = 0 end

	--- Display Anzeigen ---
	if locobasics.simulationTime > lastDisplayTime+0.25 then
		Call("SetControlValue", "TraktionIst", 0, math.max(TraktionIst*Zugkraftfaktor(), 0))
		Call("SetControlValue", "TraktionIstTk2", 0, math.max(TraktionIstTk2[math.mod(lastDelayI, 6)]*Zugkraftfaktor(), 0)+math.min(TraktionIst*Zugkraftfaktor(),0))
		Call("SetControlValue", "BremskraftIst", 0, 1-math.max(-TraktionIst*Zugkraftfaktor(),0))
		lastDisplayTime = locobasics.simulationTime
	end
	if locobasics.simulationTime > lastDelayTime+0.1 then
		TraktionIstTk2[lastDelayI] = TraktionIst
		lastDelayI = lastDelayI + 1
		if lastDelayI > 5 then
			lastDelayI = 1
		end
		lastDelayTime = locobasics.simulationTime
	end
	
	--- Fahrschalter entsperren ---
	local FahrschalterKnopf = Call ("GetControlValue", "FahrschalterKnopf", 0)
	if FahrschalterKnopf > 0.9 and FahrschalterGesperrt then
		FahrschalterGesperrt = false
	elseif Fahrschalter < -0.06 and FahrschalterKnopf == 0 and not FahrschalterGesperrt then
		FahrschalterGesperrt = true
	end
	-- Widerstand der Nullstellung des Fahrschalters
	if FahrschalterSperrtimerAdd then
		FahrschalterSperrtimer = FahrschalterSperrtimer + time
		FahrschalterSperrtimerAdd = false
		if FahrschalterSperrtimer > 0.6 then
			FahrschalterGesperrt2 = true
		else
			FahrschalterGesperrt2 = false
		end
	end
	if (FahrschalterSperrtimer > 0 or FahrschalterGesperrt2) and Fahrschalter > 0.01 then
		FahrschalterSperrtimer = 0
		FahrschalterGesperrt2 = false
	end

	--- Stromabnehmer / Hauptschalter ---
	
	local StaSchalter = Call ( "GetControlValue", "StaSchalter",0) 
	local PantographControl = Call ( "GetControlValue", "PantographControl",0)
	local HSSchalter = Call ( "GetControlValue", "Hauptschalter",0) 	
	HauptschalterState = Call ("GetControlValue","HauptschalterState",0)
	
	if StaSchalter == 1 and PantographControl == 0 then
		Call("SetControlValue", "PantographControl", 0, 1)
		Meldung("alert", "Stromabnehmer HOCH", 4)
	elseif StaSchalter == 0 and PantographControl == 1 then
		if HauptschalterState == 1 then
			Call("SetControlValue", "HauptschalterState", 0, 0)
			Meldung("alert", "Hauptschalter AUS", 4)
		end
		Call("SetControlValue", "PantographControl", 0, 0)
		Meldung("alert", "Stromabnehmer TIEF", 4)
	end
	
	if PantographControl == 1 then
		if PantoZeit <= 0 then
			PantoZeit = Call("AddTime", "pantograph", time/2)
		end
	else
		if PantoZeit >= 0 then
			PantoZeit = Call("AddTime", "pantograph", -time)
		end
	end
	
	if PantoZeit > 0 and Primaerspannung == 0 then
		Call("SetControlValue", "Primaerspannung", 0, 15.5)
		Primaerspannung = 15
	elseif PantoZeit <= 0 and Primaerspannung ~= 0 then 
		Call("SetControlValue", "Primaerspannung", 0, 8)
		Primaerspannung = 0
	end
		
	if HSSchalter == -1 and HauptschalterState == 0 and Primaerspannung == 15 then
		Meldung("alert", "Hauptschalter EIN", 4)
		Call("SetControlValue", "HauptschalterState", 0, 1)
	elseif HSSchalter == 1 and HauptschalterState == 1 then
		Meldung("alert", "Hauptschalter AUS", 4)
		Call("SetControlValue", "HauptschalterState", 0, 0)
	end

	--HLL Balken--
	local Bremszylinder = Call("GetControlValue", "TrainBrakeCylinderPressureBAR", 0)
	HLL = Call("GetControlValue", "BrakePipePressureBAR", 0)
	if Instrumentenbeleuchtung == 0 then
		Call("SetControlValue", "HLL_Nadel_gelb", 0, HLL)
		Call("SetControlValue", "HLL_Nadel_gelb2", 0, 10.33)
	else
		Call("SetControlValue", "HLL_Nadel_gelb", 0, 10.33)
		Call("SetControlValue", "HLL_Nadel_gelb2", 0, HLL)
	end
	if HLL > 2 and Sprachausgabewerte.Stoerung > 0 then Sprachausgabewerte.Stoerung = 0 end
		
	if Bremszylinder > 0.05 then 
		if Delay_Bremse_1 < 1 then
			Delay_Bremse_1 = math.min(Delay_Bremse_1+math.random()*time*2,1)
		end
		if Delay_Bremse_2 < 1 then
			Delay_Bremse_2 = math.min(Delay_Bremse_2+math.random()*time*2,1)
		end
		if Delay_Bremse_3 < 1 then
			Delay_Bremse_3 = math.min(Delay_Bremse_3+math.random()*time*2,1)
		end
		if Delay_Bremse_4 < 1 then
			Delay_Bremse_4 = math.min(Delay_Bremse_4+math.random()*time*2,1)
		end
		Call("SetControlValue", "Bremse_Dial_01", 0, Delay_Bremse_1)
		Call("SetControlValue", "Bremse_Dial_02", 0, Delay_Bremse_2)
		Call("SetControlValue", "Bremse_Dial_03", 0, Delay_Bremse_3)
		Call("SetControlValue", "Bremse_Dial_04", 0, Delay_Bremse_4)
	elseif Bremszylinder <= 0.05 then 
		if Delay_Bremse_1 > 0 then
			Delay_Bremse_1 = math.max(Delay_Bremse_1-math.random()*time/1.2,0)
		end
		if Delay_Bremse_2 > 0 then
			Delay_Bremse_2 = math.max(Delay_Bremse_2-math.random()*time,0)
		end
		if Delay_Bremse_3 > 0 then
			Delay_Bremse_3 = math.max(Delay_Bremse_3-math.random()*time/1.3,0)
		end
		if Delay_Bremse_4 > 0 then
			Delay_Bremse_4 = math.max(Delay_Bremse_4-math.random()*time/1.1,0)
		end
		Call("SetControlValue", "Bremse_Dial_01", 0, Delay_Bremse_1)
		Call("SetControlValue", "Bremse_Dial_02", 0, Delay_Bremse_2)
		Call("SetControlValue", "Bremse_Dial_03", 0, Delay_Bremse_3)
		Call("SetControlValue", "Bremse_Dial_04", 0, Delay_Bremse_4)
	end

	--- Spitzenlicht ---
	-- Headlights: 	0 = aus, 1 = vorne & hinten rot, 2 = Abblenden, 3 = UIC Spitzenlicht, 4 = Fernlicht
	
	local Licht = Call("GetControlValue", "Licht", 0)
	local Fernlicht = Call("GetControlValue", "Fernlicht", 0)
	if math.abs(Licht) > 0.5 then
		if Reverser == 1 then
			if Fernlicht < -0.5 then -- Abblenden
				Call("SetControlValue", "Headlights", 0, 2)
			elseif Fernlicht >= -0.5 and Fernlicht <= 0.5 then -- UIC Spitzenlicht
				Call("SetControlValue", "Headlights", 0, 3)
			elseif Fernlicht > 0.5 then -- Fernlicht
				Call("SetControlValue", "Headlights", 0, 4)
			end
		elseif Reverser == -1 then
			Call("SetControlValue", "Headlights", 0, 2)
		elseif Reverser == 0 then
			Call("SetControlValue", "Headlights", 0, 1)
		end
	else
		Call("SetControlValue", "Headlights", 0, 0)
	end
	if math.abs(RischaState) > 0.2 and math.abs(Licht) > 0.5 and Instrumentenbeleuchtung ~= 1 then
		Instrumentenbeleuchtung = 1
		Call("SetControlValue", "Instrumentenlicht", 0, 1)
		--Call("Manometerlicht:Activate", 1)
	elseif (math.abs(RischaState) < 0.1 or math.abs(Licht) < 0.5) and Instrumentenbeleuchtung ~= 0 then
		Instrumentenbeleuchtung = 0
		Call("SetControlValue", "Instrumentenlicht", 0, 0)
		--Call("Manometerlicht:Activate", 0)
	end

	
	--- Cablicht ---
	local CablichtCV = math.floor(Call("GetControlValue", "Cablight", 0)+0.5)
	if CablichtCV ~= Cablight then
		Call("Fahrplanleuchte:Activate", CablichtCV == 1 and 1 or 0)
		Call("CabLight:Activate", CablichtCV == -1 and 1 or 0)
		Cablight = CablichtCV
	end
	--[[if CablichtCV > 0.25 and CablichtCV < 0.75 and Cablicht ~= 0.5 then -- Segmentbeleuchtung und Fahrplanleuchte
		Call("CabLicht:Activate", 0)
		Call("CabLichtKlein:Activate", 1)
		Call("SetControlValue", "Instrumentenbeleuchtung", 0, 0)
		Cablicht = 0.5
	elseif CablichtCV >= 0.75 and Cablicht ~= 1 then -- Fahrplanleuchte
		Call("CabLicht:Activate", 0)
		Call("CabLichtKlein:Activate", 1)
		Call("SetControlValue", "Instrumentenbeleuchtung", 0, 1)
		Cablicht = 1
	elseif CablichtCV < -0.25 and CablichtCV > -0.75 and Cablicht ~= -0.5 then -- Segmentbeleuchtung
		Call("CabLicht:Activate", 0)
		Call("CabLichtKlein:Activate", 0)
		Call("SetControlValue", "Instrumentenbeleuchtung", 0, 1)
		Cablicht = -0.5
	elseif CablichtCV <= -0.75 and Cablicht ~= -1 then -- Führerraumbeleuchtung
		Call("CabLicht:Activate", 1)
		Call("CabLichtKlein:Activate", 0)
		Call("SetControlValue", "Instrumentenbeleuchtung", 0, 0)
		Cablicht = -1
	elseif CablichtCV <= 0.25 and CablichtCV >= -0.25 and Cablicht ~= 0 then -- Alles aus
		Call("CabLicht:Activate", 0)
		Call("CabLichtKlein:Activate", 0)
		Call("SetControlValue", "Instrumentenbeleuchtung", 0, 0)
		Cablicht = 0
	end]]
	
	local sandstreuer = math.floor(math.abs(Call("GetControlValue", "Sandstreuer", 0))+0.5)
	if sandstreuer ~= Sander then
		Call("SetControlValue", "Sander", 0, sandstreuer)
		Sander = sandstreuer
	end
	
--------------------------------------------------------------------------------------
------------  Scheibenwischer  -------------------------------------------------------
--------------------------------------------------------------------------------------
	local Scheibenwischerschalter = Call("GetControlValue", "Wipers", 0)
	
	if Scheibenwischerschalter >= 0.5 and Scheibenwischerschalter < 1.5 and Scheibenwischer.Intervalldauer ~= 0 then
		Scheibenwischer.Intervalldauer = 0
	elseif Scheibenwischerschalter >= 1.5 then
		local Wiperspeed = Call("GetControlValue", "Wiperspeed", 0)
		Scheibenwischer.Intervalldauer = 10-8*Wiperspeed
	end
	
	if Scheibenwischer.Intervalldauer > 0 and Scheibenwischer.Intervallzeit < Scheibenwischer.Intervalldauer then
		Scheibenwischer.Intervallzeit = Scheibenwischer.Intervallzeit + time
	else
		Scheibenwischer.Intervallzeit = 0
		if Scheibenwischer.State == 0 then Scheibenwischer.State = 1 end
	end
		
	if Scheibenwischerschalter >= 0.5 then
		local damping = math.min(math.max(1-Scheibenwischer.Anim, 0)*12+0.15, 1)*math.min(math.max(Scheibenwischer.Anim, 0)*12+0.15, 1)
		if Scheibenwischer.State == 1 then
			Scheibenwischer.Anim = math.min(Scheibenwischer.Anim + 1.1*time*damping, 1)
			
			if Scheibenwischer.Anim >= 1 then Scheibenwischer.State = -1 end
			Call("SetTime", "wiper", Scheibenwischer.Anim*10)
			Call("SetControlValue", "WiperAnim", 0, Scheibenwischer.Anim)
		end
		if Scheibenwischer.State == -1 then
			Scheibenwischer.Anim = math.max(Scheibenwischer.Anim - 1.1*time*damping, 0)
			
			if Scheibenwischer.Anim <= 0 then
				if Scheibenwischer.Intervalldauer > 0 and Scheibenwischer.Intervallzeit < Scheibenwischer.Intervalldauer then
					Scheibenwischer.State = 0
				else
					Scheibenwischer.State = 1
				end
			end
			Call("SetTime", "wiper", Scheibenwischer.Anim*10)
			Call("SetControlValue", "WiperAnim", 0, Scheibenwischer.Anim)
		end
	end
	
	if Scheibenwischerschalter < 0.5 and Scheibenwischer.Anim > 0 then
		local damping = math.min(math.max(1-Scheibenwischer.Anim, 0)*12+0.15, 1)*math.min(math.max(Scheibenwischer.Anim, 0)*12+0.15, 1)
		if Scheibenwischer.State == 1 then
			Scheibenwischer.Anim = math.min(Scheibenwischer.Anim + 1.1*time*damping, 1)
			if Scheibenwischer.Anim >= 1 then Scheibenwischer.State = -1 end
		else
			Scheibenwischer.Anim = math.max(Scheibenwischer.Anim - 1.1*time*damping, 0)
			if Scheibenwischer.Anim <= 0 then Scheibenwischer.State = 1 end
		end
		Call("SetTime", "wiper", Scheibenwischer.Anim*10)
		Call("SetControlValue", "WiperAnim", 0, Scheibenwischer.Anim)
	end

------------------------------------------------------------------------------------
------------ TBS -------------------------------------------------------------------
------------------------------------------------------------------------------------
	TBS.TuersteuerWahl = Call("GetControlValue", "TuersteuerWahl",0)
	local Tuerfreigabe = Call("GetControlValue", "TBS",0)
	TBS.Schliessen = Call("GetControlValue", "TBS_Schliessen",0)
	if TBS.Schliessen > 0.5 and (TBS.TuerSchliessvorgang == 1 or TBS.Tuersperre == 0) then
		TBS.Tuerschalter = 2
		Call("SetControlTargetValue", "TBS", 0, TBS.Tuerschalter)
	end

	if TBS.TuersteuerWahl == 1 and TBS.Ein_Message == 0 then
		TBS.Ein_Message = 1
		Meldung("alert", "Tuersteuerung EIN\nDoor Control ON", 4)
	elseif TBS.TuersteuerWahl <= 0.5 and TBS.Ein_Message == 1 then
		TBS.Ein_Message = 0
		Meldung("alert", "Tuersteuerung AUS\nDoor Control OFF", 4)
	end
	--if locobasics.speedKPH < 5 then
		if TBS.State.Left == true and TBS.Tuersperre == 0 then
			TBS.Tuersperre = 1
			TBS.Tuerstatus = 1
			TBS.TuerstatusDisplay = 1
			Call("SetControlValue", "Tuersteuer_ML", 0, TBS.Tuerstatus)
			Call("SetControlValue", "Tuersteuer_ML_Display", 0, TBS.TuerstatusDisplay)
			TBS.Tuerschalter = 1
		elseif TBS.State.Right == true and TBS.Tuersperre == 0 then
			TBS.Tuersperre = 1
			TBS.Tuerstatus = 1	
			TBS.TuerstatusDisplay = 1	
			Call("SetControlValue","Tuersteuer_ML", 0, TBS.Tuerstatus)
			Call("SetControlValue", "Tuersteuer_ML_Display", 0, TBS.TuerstatusDisplay)
			TBS.Tuerschalter = 3
		end
		if (TBS.State.Left == true or TBS.State.Right == true) and TBS.Tuersperre == 1 and (TBS.Tuerstatus ~= 1 or TBS.TuerstatusDisplay ~= 1) then
			TBS.Tuerstatus = 1
			TBS.TuerstatusDisplay = 1
			Call("SetControlValue","Tuersteuer_ML", 0, TBS.Tuerstatus)
			Call("SetControlValue", "Tuersteuer_ML_Display", 0, TBS.TuerstatusDisplay)
		end
		if TBS.State.Left == false and TBS.State.Right == false and TBS.Tuersperre == 1 and TBS.TuerSchliessvorgang == 0 then
			TBS.TuerSchliessvorgang = 1
			if TBS.TuersteuerWahl == 0 then
				TBS.Tuerschalter = 2
				Call("SetControlTargetValue", "TBS", 0, 2)
			end
		end
		if TBS.State.Left == false and TBS.State.Right == false and TBS.Tuersperre == 1 and TBS.TuerSchliessvorgang == 1 then -- and Tuerfreigabe == 2
			TBS.TuersperreTimer = TBS.TuersperreTimer + time
			--TBS.Tuerstatus = 1
			TBS.Tuerstatus = 1-math.mod(math.floor(TBS.TuersperreTimer), 2)
			TBS.TuerstatusDisplay = 3-math.mod(math.floor(TBS.TuersperreTimer), 2)
			if TBS.TuersperreTimer > 8.5 then
				TBS.Tuerstatus = 0
				TBS.TuerstatusDisplay = 0
				if Tuerfreigabe == 2 then
					TBS.Tuersperre = 0
					TBS.TuersperreTimer = 0
					TBS.TuerSchliessvorgang = 0
				end
			end
			Call("SetControlValue","Tuersteuer_ML", 0, TBS.Tuerstatus)
			Call("SetControlValue","Tuersteuer_ML_Display", 0, TBS.TuerstatusDisplay)
		end
	--end
	if locobasics.speedKPH > 5 and TBS.TuerstatusDisplay ~= 0.5 then
		Call("SetControlValue", "Tuersteuer_ML_Display", 0, 0.5)
		TBS.TuerstatusDisplay = 0
	end
	
	if TBS.State.LeftTimeout < 1 then
		TBS.State.LeftTimeout = TBS.State.LeftTimeout + time
		if TBS.State.LeftTimeout >= 1 then
			TBS.State.Left = false
		end
	end
	
	if TBS.State.RightTimeout < 1 then
		TBS.State.RightTimeout = TBS.State.RightTimeout + time
		if TBS.State.RightTimeout >= 1 then
			TBS.State.Right = false
		end
	end
	
	local EBula_EinAus = Call("GetControlValue", "EBula_EinAus", 0)
	local EBula_Kontrast = Call("GetControlValue", "EBula_Kontrast", 0)
	local EBula_Vor = Call("GetControlValue", "EBula_Vor", 0)
	local EBula_Zurueck = Call("GetControlValue", "EBula_Zurueck", 0)
	local EBula_Rauf = Call("GetControlValue", "EBula_Rauf", 0)
	local EBula_Runter = Call("GetControlValue", "EBula_Runter", 0)
	
	if EBula_EinAus == 1 and not EBuLa.Button_Pressed then
		EBuLa.TurnedOn = not EBuLa.TurnedOn
		if EBuLa.TurnedOn then
			SetEBuLaScreen()
		else
			Call("EBuLa:SetText", "", 0)
			Call("EBuLa:SetText", "", 1)
		end
		EBuLa.Button_Pressed = true
	end
	
	if EBuLa.Button_Pressed and EBula_EinAus == 0 and EBula_Kontrast == 0 and EBula_Vor == 0 and EBula_Zurueck == 0 and EBula_Rauf == 0 and EBula_Runter == 0 then
		EBuLa.Button_Pressed = false
	end
	
	if EBuLa.TurnedOn then
		if EBula_Kontrast == 1 and not EBuLa.Button_Pressed then
			EBuLa.Daytime = not EBuLa.Daytime
			EBuLa.Button_Pressed = true
			SetEBuLaScreen()
		end
		if EBula_Vor == 1 and not EBuLa.Button_Pressed then
			EBuLa.CurrentPage = math.min(EBuLa.CurrentPage + 1, 14)
			EBuLa.Button_Pressed = true
			SetEBuLaScreen()
		end
		if EBula_Zurueck == 1 and not EBuLa.Button_Pressed then
			EBuLa.CurrentPage = math.max(EBuLa.CurrentPage - 1, 0)
			EBuLa.Button_Pressed = true
			SetEBuLaScreen()
		end
		if EBula_Rauf == 1 and not EBuLa.Button_Pressed then
			EBuLa.CurrentSet = math.min(EBuLa.CurrentSet + 1, 4)
			EBuLa.CurrentPage = 0
			EBuLa.Button_Pressed = true
			SetEBuLaScreen()
		end
		if EBula_Runter == 1 and not EBuLa.Button_Pressed then
			EBuLa.CurrentSet = math.max(EBuLa.CurrentSet - 1, 1)
			EBuLa.CurrentPage = 0
			EBuLa.Button_Pressed = true
			SetEBuLaScreen()
		end
	end
	Sprachausgabe(time)
	
	SIFA:update(time)
	PZB:update(time)
	LZB:update(time)
end

function OnControlValueChange(name, index, value)
	locobasics:onControlValueChange(name, index, value)
	Call("*:SetControlValue", name, index, value)
	if name == "VirtualThrottle" then
		if FahrschalterGesperrt and value > -0.1 and value < 0.05 then
			Call("*:SetControlValue", name, index, -0.1)
		elseif FahrschalterGesperrt and value >= 0.05 then -- Maus
			FahrschalterGesperrt = false
		elseif not FahrschalterGesperrt2 and value < 0 and value > -0.1 then
			FahrschalterSperrtimerAdd = true
			Call("*:SetControlValue", name, index, 0)
		elseif not FahrschalterGesperrt2 and value <= -0.1 then -- Maus
			FahrschalterGesperrt2 = true
		end
	end
	if TBS.State.Left or TBS.State.Right then
		Call("SetControlValue","TBS", 0, TBS.Tuerschalter)
	end
	if FspBrTK1 == 1 then
		Call("SetControlValue", "HandBrake", 0, 1)
	else
		Call("SetControlValue", "HandBrake", 0, 0)
	end
	--Call("*:SetControlValue", name, index, value )
end

function OnConsistMessage(message, arg, direction )
	Call("*:SendConsistMessage", message, arg, direction)
	if message == WTBUICNUM and TK == 2 then
		local laufNummer = tonumber(string.sub(arg,1,2))
		local Nr = string.sub(arg,4)
		if laufNummer == 14 then
			if Nr == "0518" then Nr = "0203" end
			local Ordnungsnummer = tonumber(string.sub(Nr,2,3))
			local Pruefziffer = tonumber(string.sub(Nr,-1))-1
			if Pruefziffer < 0 then Pruefziffer = Pruefziffer + 10 end
			Call("SetRVNumber", tostring(5000+Ordnungsnummer*10+Pruefziffer))
		end
	end
	if ((message == WTBTBSL and direction == 0) or (message == WTBTBSR and direction == 1)) and (TBS.State.Left == false or TBS.State.LeftTimeout > 0) then
		TBS.State.Left = true
		TBS.State.LeftTimeout = 0
	end
	if ((message == WTBTBSR and direction == 0) or (message == WTBTBSL and direction == 1)) and (TBS.State.Right == false or TBS.State.RightTimeout > 0) then
		TBS.State.Right = true
		TBS.State.RightTimeout = 0
	end
	if message == WTBMGBREMSE and tonumber(arg) == 1 and locobasics.isEngineWithKey == 0 then
		MG_Bremse = 1
	elseif message == WTBMGBREMSE and tonumber(arg) == 0 and locobasics.isEngineWithKey == 0 then
		MG_Bremse = 0
	end
	if message == WTB_FSPTK2_Control and tonumber(arg) == 1 and locobasics.isEngineWithKey == 0 then
		FspBrTK1 = 1
		Call("SetControlValue", "HandBrake", 0, 1)
		Call("SendConsistMessage", WTB_FSPTK2_Status, 1, 1)
	elseif message == WTB_FSPTK2_Control and tonumber(arg) == 0 and locobasics.isEngineWithKey == 0 then
		FspBrTK1 = 0
		Call("SetControlValue", "HandBrake", 0, 0)
		Call("SendConsistMessage", WTB_FSPTK2_Status, 0, 1)
	end
	if message == WTB_FSPTK2_Status and tonumber(arg) == 1 and locobasics.isEngineWithKey == 1 then
		FspBrTK2 = 1
		Call("SetControlValue", "Fsp2_LM", 0, 1)
	elseif message == WTB_FSPTK2_Status and tonumber(arg) == 0 and locobasics.isEngineWithKey == 1 then
		FspBrTK2 = 0
		FspBrTK2Timer = 10
		Call("SetControlValue", "Fsp2_LM", 0, 0)
	end
end

function SprachausgabeAdd(name, quantity, replaceValue)
	if Sprachausgabewerte.Timer <= 0 then
		Sprachausgabewerte.Timer = 1.7
	end
	if Sprachausgabewerte[name] ~= nil then
		if replaceValue then
			Sprachausgabewerte[name] = quantity
		else
			Sprachausgabewerte[name] = Sprachausgabewerte[name] + quantity
		end
	end
end

function Sprachausgabe(time)
	if locobasics.simulationTime > 1 then
		if Sprachausgabewerte.Timer <= 0 then
			--[[if Notbremse == 1 then
				Sprachausgabewerte.Timer = 3
				Call("SprachausgabeSound:SetParameter", "NotbremseSprachausgabe", 1)
				return
			end]]
			if PZB.zwangsbremsung >= 0.5 or LZB.zwangsbremsung >= 0.5 then
				Sprachausgabewerte.Timer = 2
				Call("SprachausgabeSound:SetParameter", "Zwangsbremsung", 1)
				return
			end
			if Fbrv == 1 and Sprachausgabewerte.Zwangsbremsung < 3 then
				Sprachausgabewerte.Timer = 2
				Call("SprachausgabeSound:SetParameter", "Zwangsbremsung", 1)
				Sprachausgabewerte.Zwangsbremsung = Sprachausgabewerte.Zwangsbremsung + 1
				return
			end
			if PZB.wachsamState >= 1 or PZB.befehlState >= 1 then
				Sprachausgabewerte.Timer = 1.67
				Call("SprachausgabeSound:SetParameter", "Zugbeeinflussung", 1)
				return
			end
			if Sprachausgabewerte.Zugbeeinflussung >= 1 then
				Sprachausgabewerte.Timer = 1.67
				Call("SprachausgabeSound:SetParameter", "Zugbeeinflussung", 1)
				Sprachausgabewerte.Zugbeeinflussung = Sprachausgabewerte.Zugbeeinflussung - 1
				return
			end
			if (FspBrTK1 == 1 or FspBrTK2 == 1) and Fahrschalter >= 0 and Reverser == 1 then
				Sprachausgabewerte.Timer = 1.5
				Call("SprachausgabeSound:SetParameter", "Federspeicherbremse", 1)
				return
			end
			if SIFA.state == 2 then
				Sprachausgabewerte.Timer = 1
				Call("SprachausgabeSound:SetParameter", "SIFASprachausgabe", 1)
				return
			end
			if Sprachausgabewerte.AFB >= 1 then
				Sprachausgabewerte.Timer = 2
				Call("SprachausgabeSound:SetParameter", "AFBSprachausgabe", 1)
				Sprachausgabewerte.AFB = Sprachausgabewerte.AFB - 1
				return
			end
			if SIFA.zwangsbremsung == 1 then
				Sprachausgabewerte.Timer = 3
				Call("SprachausgabeSound:SetParameter", "SIFAZwbSprachausgabe", 1)
				return
			end
			if HLL < 2 and Sprachausgabewerte.Stoerung < 3 then
				Sprachausgabewerte.Timer = 1
				Call("SprachausgabeSound:SetParameter", "Stoerung", 1)
				Sprachausgabewerte.Stoerung = Sprachausgabewerte.Stoerung + 1
				return
			end
		else
			Sprachausgabewerte.Timer = math.max(Sprachausgabewerte.Timer - time, 0)
			--Call("SprachausgabeSound:SetParameter", "NotbremseSprachausgabe", 0)
			Call("SprachausgabeSound:SetParameter", "SIFAZwbSprachausgabe", 0)
			Call("SprachausgabeSound:SetParameter", "Zwangsbremsung", 0)
			Call("SprachausgabeSound:SetParameter", "SIFASprachausgabe", 0)
			Call("SprachausgabeSound:SetParameter", "Zugbeeinflussung", 0)
			Call("SprachausgabeSound:SetParameter", "Federspeicherbremse", 0)
			Call("SprachausgabeSound:SetParameter", "AFBSprachausgabe", 0)
			Call("SprachausgabeSound:SetParameter", "Stoerung", 0)
		end
	end
end

function SoundZugbeeinflussung()
	Sprachausgabewerte.Zugbeeinflussung = 1
end

function OnCustomSignalMessage(arg)
	PZB:signalMessage(arg)
	LZB:signalMessage(arg)
end

function Meldung(Meldungsart,Meldungsinhalt,Meldungszeit)
	if locobasics.simulationTime > 1 and locobasics.isEngineWithKey == 1 and locobasics.isPlayer == 1 then
		if Meldungsart == "alert" then
			SysCall("ScenarioManager:ShowAlertMessageExt", "ICE 1", Meldungsinhalt, Meldungszeit, 1)
		elseif Meldungsart == "center" then
			SysCall("ScenarioManager:ShowMessage", "ICE 1", Meldungsinhalt, Meldungszeit)
		end	
	end	
end

function OnCameraEnter(cabCam, carriageCam)
	if cabCam == 1 and carriageCam == 0 then
		SIFA.pause = false
	elseif cabCam == 0 and carriageCam == 1 then
		SIFA.pause = true
	end
end

function OnCameraLeave()
	SIFA.pause = true
end

function SetEBuLaScreen()
	local charNo = EBuLa.Sets[EBuLa.CurrentSet]+EBuLa.CurrentPage
	if charNo >= 58 and charNo <= 64 then
		charNo = charNo + 39
	elseif charNo >= 123 then
		charNo = charNo - 58
	end
	if EBuLa.Daytime then
		Call("EBuLa:SetText", string.char(charNo), 0)
		Call("EBuLa:SetText", "", 1)
	else
		Call("EBuLa:SetText", "", 1)
		Call("EBuLa:SetText", string.char(charNo), 1)
	end
end