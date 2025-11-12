LZB = {
	aktiv = 0,
	running = 0,
	einschaltWeg = 0,
	LM_UE = 0,
	LM_Ende = 0,
	LM_B = 0,
	schnarre = 0,
	LM_G_timer = 0,
	overspeed = 0,
	
	ende = 0,
	endeQuittiert = 0,
	endeTimer = 0,
	endeWeg = 0,
	
	zwangsbremsung = 0,
	nadel = 0,
	speedAFB = 0,
	nullstellungszwangAFB = 0,
	
	currentSpeedLimit = 0,
	signalType = 0,
	signalState = 0,
	signalDistance = 0,
	signalAspect = 0,
	nextSpeedLimitType = 0,
	nextSpeedLimitSpeed = 0,
	nextSpeedLimitDistance = 0,
	
	lastTargetSpeed = 0,
	currentTargetSpeed = 0,
	currentTargetDistance = 0,
	
	targetDecel = 0.7,
	strictCurve = false,
	strictDecel = 0.9,
	
	maxAllowedSpeed = 250,
	childName = "Numbers_LZB",
	befehlState = 0,
	befehlTimer = 0,
	lzbNadelSmoothing = false,
	nadel = 0
}
LZB.__index = LZB

function LZB:init(maxAllowedSpeed, targetDecel, smoothing)
	locobasics:addToList("lzbHS", "Stoerschalter_LZB")
	locobasics:addToList("speedKPH", "SpeedometerKPH")
	if maxAllowedSpeed then
		self.maxAllowedSpeed = maxAllowedSpeed
	end
	if targetDecel then
		self.targetDecel = targetDecel
	end
	if smoothing ~= nil then
		self.lzbNadelSmoothing = smoothing
	end
	Call("Childs_MittleresDisplay:ActivateNode","LZBBesch", 0)
	tsutils:setText(self.childName, "", 0)
	tsutils:setText(self.childName, "", 1)
end

function LZB:onResume()
	if tsutils:getControlValue("Stoerschalter_LZB") == 1 then
		self.aktiv = 1
	end
	if tsutils:getControlValue("LZB_LM_UE") == 1 then
		self.running = 0.5
	end
end

function LZB:update(dt)
	if math.floor(locobasics.lzbHS+0.5) == 0 and self.aktiv ~= 1 and locobasics.simulationTime > 1 then
		self.aktiv = 1
		self:setLM("LM_B", 1)
		tsutils:message("LZB EIN\nLZB ON")
	elseif math.floor(locobasics.lzbHS+0.5) == 1 and self.aktiv ~= 0 and locobasics.simulationTime > 1 then
		self.aktiv = 0
		self:turnOff()
		self:setLM("LM_B", 0)
		tsutils:message("LZB AUS\nLZB OFF")
	end
	
	
	if self.running == 0.5 then
		if self.einschaltWeg > 0 then
			self.einschaltWeg = math.max(self.einschaltWeg - math.abs(locobasics.simSpeed)*dt, 0)
		else
			self.running = 1
			self:setLM("LM_UE", 1)
			Call("Childs_MittleresDisplay:ActivateNode","LZBBesch", 1)
			tsutils:setControlValue("LZBactive", 1)
			tsutils:message("LZB UEBERWACHUNG EIN\nLZB SUPERVISION ON")
			self:SoundLZB()
			PZB.aktiv = 0.5 -- PZB -> standby
			PZB:reset()
		end
    elseif self.running == 1 then
		self.currentSpeedLimit = tsutils:call("GetCurrentSpeedLimit")
		
		local signalFound = false
		self.signalType, self.signalState, self.signalDistance, self.signalAspect = tsutils:call("GetNextRestrictiveSignal", 0, 0, 4000+math.max(locobasics.simSpeed-50,0)*50)
		if self.signalType ~= -1 and (self.signalType == 0 or self.signalState == 2 or self.signalAspect == 3) then
			signalFound = true
			self.currentTargetSpeed = 0
			self.currentTargetDistance = self.signalDistance
		else
			self.currentTargetSpeed = self.currentSpeedLimit
			self.currentTargetDistance = 0
		end
		
		local done = false
		local startDist = 0
		local maxDistToLook = 9900
		
		repeat
			self.nextSpeedLimitType, self.nextSpeedLimitSpeed, self.nextSpeedLimitDistance = tsutils:call("GetNextSpeedLimit", 0, startDist, maxDistToLook)
			if self.nextSpeedLimitType == -1 then -- keine weitere Geschwindigkeitsaenderung
				done = true
			else
				if signalFound and self.nextSpeedLimitDistance >= self.signalDistance then -- wenn hinter gefundenem Signal, stoppen
					done = true
				else
					if self.nextSpeedLimitSpeed < self.currentSpeedLimit then
						if self.nextSpeedLimitDistance > self.currentTargetDistance then
							local speed = self:calculateCurve(self.nextSpeedLimitSpeed, self.nextSpeedLimitDistance-self.currentTargetDistance)
							
							if speed < self.currentTargetSpeed or self.currentTargetSpeed == self.currentSpeedLimit then
								self.currentTargetSpeed = self.nextSpeedLimitSpeed
								self.currentTargetDistance = self.nextSpeedLimitDistance
							end
						else
							local speed = self:calculateCurve(self.currentTargetSpeed, self.currentTargetDistance-self.nextSpeedLimitDistance)
							
							if speed > self.nextSpeedLimitSpeed or self.currentTargetSpeed == self.currentSpeedLimit then
								self.currentTargetSpeed = self.nextSpeedLimitSpeed
								self.currentTargetDistance = self.nextSpeedLimitDistance
							end
						end
					else
						if self.currentTargetSpeed >= self.currentSpeedLimit then
							self.currentTargetDistance = self.nextSpeedLimitDistance
						end
					end
				end
				startDist = math.max(math.ceil(self.nextSpeedLimitDistance), startDist) + 5
			end
		until done or startDist >= (maxDistToLook-500)
	
		if self.currentTargetDistance == 0 then
			self.currentTargetDistance = 9900
		end
		
		if self.currentTargetSpeed ~= self.lastTargetSpeed then
			self.lastTargetSpeed = self.currentTargetSpeed
			self:SoundLZB()
		end
		
		local CurrentVsoll = math.min(self:calculateCurve(self.currentTargetSpeed, self.currentTargetDistance), self.maxAllowedSpeed)
		if self.ende == 1 and self.strictCurve then
			CurrentVsoll = math.min(self:calculateCurve(0, self.endeWeg - 50), self.maxAllowedSpeed)
			self.currentTargetSpeed = 0
			self.currentTargetDistance = self.endeWeg - 50
		end
		self.speedAFB = math.min(math.max(CurrentVsoll - 4, self.currentTargetSpeed)*3.6, self.currentSpeedLimit*3.6, self.maxAllowedSpeed) -- km/h
		local LM_G_speed = math.max(CurrentVsoll - 8, self.currentTargetSpeed)*3.6 -- km/h
		
		if locobasics.speedKPH < 1 or self.befehlState == 1 then
			local BT = math.abs(tsutils:getControlValue("PZB_Befehl"))
			if BT == 1 then
				if self.befehlState == 0 then
					self.befehlTimer = self.befehlTimer + dt
					if self.befehlTimer >= 3 then
						self.befehlState = 1
						self.befehlTimer = 0
						PZB:setLM("Befehl40", 1)
					end
				elseif self.befehlState == 1 then
					CurrentVsoll = 40/3.6
					self.speedAFB = 40
					LM_G_speed = 40
					if locobasics.speedKPH > 40 then
						self.zwangsbremsung = 1
						tsutils:setControlValue("PZB_Zwangsbremsung", 1)
						self.befehlState = 0
						PZB:setLM("Befehl40", 0)
					end
				end
			else
				if self.befehlState ~= 0 or self.befehlTimer > 0 then
					self.befehlState = 0
					self.befehlTimer = 0
					PZB:setLM("Befehl40", 0)
				end
			end
		end
		
		if locobasics.speedKPH > math.min(CurrentVsoll*3.6, self.currentSpeedLimit*3.6)+5 and self.overspeed ~= 1 then
			self.overspeed = 1
		elseif locobasics.speedKPH <= math.min(CurrentVsoll*3.6, self.currentSpeedLimit*3.6)+0.5 and self.overspeed ~= 0 then
			self.overspeed = 0
		end
		
		if locobasics.speedKPH > math.min(CurrentVsoll*3.6, self.currentSpeedLimit*3.6)+10 and self.zwangsbremsung == 0 then
			self.zwangsbremsung = 0.5
			tsutils:setControlValue("PZB_Zwangsbremsung", 1)
		elseif locobasics.speedKPH <= math.min(CurrentVsoll*3.6, self.currentSpeedLimit*3.6)+1 and self.zwangsbremsung == 0.5 then
			self.zwangsbremsung = 0
			tsutils:setControlValue("PZB_Zwangsbremsung", 0)
		end
		if self.zwangsbremsung == 1 and locobasics.speedKPH < 1 then
			local FT = math.abs(tsutils:getControlValue("PZB_Frei"))
			if FT == 1 then
				self.zwangsbremsung = 0
				tsutils:setControlValue("PZB_Zwangsbremsung", 0)
			end
		end
		
		PZB:setLM("S", math.ceil(self.zwangsbremsung))
		
		if self.overspeed == 1 then
			if self.LM_G_timer < 1 then
				self.LM_G_timer = self.LM_G_timer + dt
			else
				self.LM_G_timer = dt
				PZB:setLM("G", 1-PZB.leuchtmelder.G)
				if PZB.leuchtmelder.G == 1 then
					self:SoundLZB()
				end
			end
		elseif locobasics.speedKPH > LM_G_speed and locobasics.speedKPH > (self.currentTargetSpeed*3.6+1) then
			if PZB.leuchtmelder.G ~= 1 then
				self:SoundLZB()
			end
			PZB:setLM("G", 1)
			self.LM_G_timer = 0
		elseif locobasics.simSpeed <= (CurrentVsoll+0.3) then
			PZB:setLM("G", 0)
			self.LM_G_timer = 0
		end
		
		if self.ende == 1 then
			self.endeTimer = self.endeTimer + dt
			if self.endeQuittiert == 0 then
				self:setLM("LM_Ende", math.mod(math.floor(self.endeTimer), 2))
				if math.abs(tsutils:getControlValue("PZB_Frei")) == 1 then
					self.endeQuittiert = 1
					self:setLM("LM_Ende", 1)
					self.strictCurve = false
				end
			end
			if self.endeTimer > 10 and self.endeQuittiert == 0 then
				if not self.strictCurve then
					self.strictCurve = true
					self.strictDecel = math.max(locobasics.simSpeed^2/(2*self.endeWeg-50), 0.1)
				end
				if math.mod(math.floor(self.endeTimer), 2) == 1 then
					self:SoundLZB()
				end
			end
			self.endeWeg = math.max(self.endeWeg - math.abs(locobasics.simSpeed)*dt, 0)
			if self.endeWeg <= 0 then
				self:turnOff()
				self.nullstellungszwangAFB = 1
				return
			end
		end
		
		local nadelSoll = math.min(CurrentVsoll*3.6, self.currentSpeedLimit*3.6, self.maxAllowedSpeed)
		if self.lzbNadelSmoothing then
			local damping = math.min(math.abs(math.abs(nadelSoll)-math.abs(self.nadel))/10+0.05, 1);
			if self.nadel < nadelSoll then
				self.nadel = math.min(self.nadel + 50*damping*dt, nadelSoll)
			elseif self.nadel > nadelSoll then
				self.nadel = math.max(self.nadel - 50*damping*dt, nadelSoll)
			end
		else
			self.nadel = nadelSoll
		end
		
		tsutils:setControlValue("LZB_Nadel", self.nadel)
		if self.befehlState == 1 then
			tsutils:setControlValue("LZB_Entfernung", 4000)
			tsutils:setText(self.childName, "", 0)
			tsutils:setText(self.childName, "", 1)
		else
			if self.ende == 0 then
				if self.currentTargetDistance >= 4000 then
					tsutils:setText(self.childName, string.format("%d", math.max(math.min(math.floor(self.currentTargetDistance/100)*100,9900),0)), 0)
					tsutils:setControlValue("LZB_Entfernung", 0)
				else
					tsutils:setText(self.childName, "", 0)
					tsutils:setControlValue("LZB_Entfernung", 4000-math.min(self.currentTargetDistance, 4000))
				end
			else
				tsutils:setText(self.childName, "", 0)
				tsutils:setControlValue("LZB_Entfernung", 4000-math.min(self.endeWeg, 4000))
			end
			tsutils:setText(self.childName, string.format("%03d", math.min(math.max(self.currentTargetSpeed*3.6,0), self.maxAllowedSpeed)), 1)
		end
	elseif self.running < 1 and self.nadel > 0 then
		if self.lzbNadelSmoothing then
			self.nadel = math.max(self.nadel - 50*dt, 0)
		else
			self.nadel = 0
		end
		tsutils:setControlValue("LZB_Nadel", self.nadel)
	end
	if self.schnarre > 0 then
		self.schnarre = math.max(self.schnarre - dt, 0)
		if self.schnarre <= 0 then
			tsutils:setControlValue("LZB_Schnarre", 0)
		end
	end
end


function LZB:signalMessage(arg)
	if arg == "LZBSTART" and self.aktiv == 1 and self.running == 0 then
		self.einschaltWeg = tsutils:call("GetConsistLength")
		self.running = 0.5
	elseif arg == "LZBEND" and self.aktiv == 1 and self.running == 1 and self.ende ~= 1 then
		self.ende = 1
		local stype, srest, sdist = tsutils:call("GetNextSpeedLimit", 0, 900, 1800) -- suche nach Signalbeschraenkung in den nächsten 1800m fuer LZB Ende
		if stype == 3 then -- nur Signalbeschraenkungen verwenden
			self.endeWeg = sdist - 50
		else
			self.endeWeg = 1700
		end
		SprachausgabeAdd("Zugbeeinflussung", 2, true)
	elseif arg == "LZBENDNOW" and self.aktiv == 1 and self.running == 1 and self.ende == 1 then
		self:turnOff()
	end
end

function LZB:turnOff()
	if self.running == 1 then
		tsutils:message("LZB UEBERWACHUNG AUS\nLZB SUPERVISION OFF")
	end
	Call("Childs_MittleresDisplay:ActivateNode","LZBBesch", 0)
	tsutils:setControlValue("LZBactive", 0)
	self.ende = 0
	self.endeTimer = 0
	self.endeQuittiert = 0
	self.endeWeg = 0
	self:setLM("LM_Ende", 0)
	self:setLM("LM_UE", 0)
	self.running = 0
	self.strictCurve = false
	self.zwangsbremsung = 0
	tsutils:setText(self.childName, "", 0)
	tsutils:setText(self.childName, "", 1)
	tsutils:setControlValue("LZB_Entfernung", 0)
	if PZB.aktiv == 0.5 then
		PZB.aktiv = 1
	end
end

function LZB:setLM(lm, value)
	if self[lm] ~= value then
		self[lm] = value
		tsutils:setControlValue("LZB_"..lm, value)
	end
end

function LZB:SoundLZB()
	if self.schnarre == 0 then
		self.schnarre = 1
		tsutils:setControlValue("LZB_Schnarre", 1)
	end
end

function LZB:calculateCurve(nextSpeed, distance)
	if not self.strictCurve then
		return math.sqrt(math.max(nextSpeed^2 + 2*self.targetDecel*math.max(distance-nextSpeed-20,0),0))
	else
		return math.sqrt(math.max(nextSpeed^2 + 2*self.strictDecel*math.max(distance-nextSpeed-20,0),0))
	end
end
