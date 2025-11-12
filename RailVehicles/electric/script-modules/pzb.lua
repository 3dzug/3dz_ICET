PZB = {
	aktiv = 0,
	version = 1,
	leuchtmelder = {
		Zugart = 0,
		ZugartDunkel = 0,
		Beeinflussung = 0,
		BeeinflussungDunkel = 0,
		Befehl40 = 0,
		S = 0,
		G = 0
	},
	beeinflussung = {
		B1000Hz = {
			quittieren = 0,
			aktiv = 0,
			weg = 0,
			zeit = 0
		},
		B500Hz = {
			aktiv = 0,
			weg = 0
		},
		restriktiv = false,
		restriktivTimer = 0
	},
	ueberwachung = {
		pruefVmax = {165, 125, 105},
		pruef1000 = {85, 70, 55},
		pruef500 = {65, 50, 40},
		pruef500ende = {45, 35, 25},
		pruefZeit = {23, 29, 38},
		pruefRestriktiv = 45,
		pruefRestriktiv500 = 25
	},
	reasons = {
		["SPEED"] = 1,
		["500Hz"] = 2,
		["1000Hz"] = 3,
		["2000Hz"] = 4
	},
	wachsamTimer = 0,
	wachsamThreshold = 2.5,
	wachsamState = 0,
	freiState = 0,
	befehlState = 0,
	zugart = 1,
	zugartNames = {"O", "M", "U"},
	blinkTimer = 0,
	beeinflussungBlinkTime = 0,
	startProgramm = false,
	zwangsbremsung = 0,
	zwangsbremsungBefreit = 0,
	zwangsbremsungBefreitTimer = 0,
	soundPlayed = 0
}
PZB.__index = PZB

function PZB:init(version)
	if version == 0 then -- i60R, System PZB90
		self.version = 0
		self.wachsamThreshold = 4
	elseif version == 1 then -- PZB90, EBI Cab 500 (default)
		self.version = 1
		self.wachsamThreshold = 2.5
	end
	locobasics:addToList("pzbHS", "Stoerschalter_PZB")
	--locobasics:addToList("speedKPH", "SpeedometerKPH")
	locobasics:addToList("HLL", "BrakePipePressureBAR")
	locobasics:addToList("rischaState", "Reverser", true)
end

function PZB:onResume()
	if tsutils:getControlValue("Stoerschalter_PZB") == 1 then
		self.aktiv = 1
		self:reset()
	end
	if tsutils:getControlValue("LZB_LM_UE") == 1 then
		self.aktiv = 0.5
	end
end

function PZB:update(dt)
	--local pzbHS = tsutils:getControlValue("Stoerschalter_PZB")
	--if math.floor(pzbHS+0.5) ~= self.aktiv then
	if math.floor(locobasics.pzbHS+0.5) == 0 and self.aktiv == 0 and locobasics.simulationTime > 1 then
		if not LZB or LZB.running == 0 then
			self.aktiv = 1
			if locobasics.speedKPH < 10 then
				local b1000 = self:getUF(1000)
				b1000.aktiv = 1
				b1000.weg = 700
				self.beeinflussung.restriktiv = true
				self.startProgramm = true
			end
			tsutils:setControlValue("PZBactive", 1)
		else
			self.aktiv = 0.5
		end
		tsutils:message("PZB EIN\nPZB ON")
	elseif math.floor(locobasics.pzbHS+0.5) == 1 and self.aktiv ~= 0 and locobasics.simulationTime > 1 then
		self.aktiv = 0
		tsutils:message("PZB AUS\nPZB OFF")
		self:reset()
	end
	
	if self.aktiv == 1 then
		local simSpeed = locobasics.simSpeed
		local speedKPH = math.abs(simSpeed*3.6)
		local zugart = math.floor(tsutils:getControlValue("PZB_Zugart")+1.5)
		local WT = math.abs(tsutils:getControlValue("PZB_Wachsam"))
		local FT = math.abs(tsutils:getControlValue("PZB_Frei"))
		local BT = math.abs(tsutils:getControlValue("PZB_Befehl"))
		
		if zugart ~= self.zugart then
			self.zugart = zugart
			tsutils:message("PZB Zugart: "..self.zugartNames[self.zugart])
		end
		
		if self.startProgramm and speedKPH >= 5 then self.startProgramm = false end
		
		local b1000 = self:getUF(1000)
		local b500 = self:getUF(500)
		
		local bremskurve = self.ueberwachung.pruefVmax[self.zugart] + 4
		if b1000.aktiv == 1 then
			b1000.zeit = math.min(b1000.zeit + dt, self.ueberwachung.pruefZeit[self.zugart])
			if self.beeinflussung.restriktiv then
				bremskurve = self.ueberwachung.pruefRestriktiv
			else
				bremskurve = math.max(self.ueberwachung.pruefVmax[self.zugart]-(self.ueberwachung.pruefVmax[self.zugart]-self.ueberwachung.pruef1000[self.zugart])/self.ueberwachung.pruefZeit[self.zugart]*b1000.zeit, self.ueberwachung.pruef1000[self.zugart])
			end
		end
		if b1000.weg < 1250 then
			b1000.weg = b1000.weg + math.abs(simSpeed)*dt
			if b1000.weg >= 1250 then
				b1000.aktiv = 0
				b1000.zeit = 0 -- erst nach 1250m die Zeit zuruecksetzen
				if b500.aktiv == 0 then
					self.beeinflussung.restriktiv = false
				end
			end
		end
		if b500.aktiv == 1 then
			b500.weg = b500.weg + math.abs(simSpeed)*dt
			if b500.weg > 250 then
				b500.weg = 0
				b500.aktiv = 0
				if b1000.aktiv == 0 then
					self.beeinflussung.restriktiv = false
				end
			end
			if self.beeinflussung.restriktiv then
				if self.zugart == 1 then
					bremskurve = math.max(self.ueberwachung.pruefRestriktiv-(self.ueberwachung.pruefRestriktiv-self.ueberwachung.pruefRestriktiv500)/153*math.min(b500.weg, 153), self.ueberwachung.pruefRestriktiv500)
				else
					bremskurve = self.ueberwachung.pruefRestriktiv500
				end
			else
				bremskurve = math.max(self.ueberwachung.pruef500[self.zugart]-(self.ueberwachung.pruef500[self.zugart]-self.ueberwachung.pruef500ende[self.zugart])/153*math.min(b500.weg, 153), self.ueberwachung.pruef500ende[self.zugart])
			end
		end
		if speedKPH > bremskurve then
			self:Zwb(true, "SPEED")
		end
		if speedKPH > self.ueberwachung.pruefVmax[self.zugart] then
			self:Zwbb(true)
		elseif self.zwangsbremsung == 0.5 and speedKPH < self.ueberwachung.pruefVmax[self.zugart] then
			self:Zwbb(false)
		end
		if speedKPH < 10 and (b1000.aktiv == 1 or b500.aktiv == 1) and not self.beeinflussung.restriktiv then
			self.beeinflussung.restriktivTimer = self.beeinflussung.restriktivTimer + dt
			if self.beeinflussung.restriktivTimer >= 15 then
				self.beeinflussung.restriktiv = true
				self.beeinflussung.restriktivTimer = 0
			end
		elseif (speedKPH > 10 or (b1000.aktiv == 0 and b500.aktiv == 0)) and self.beeinflussung.restriktivTimer > 0 then
			self.beeinflussung.restriktivTimer = 0
		end
		if self.zwangsbremsungBefreit == 1 then
			if speedKPH < 1 then
				self.zwangsbremsungBefreit = 0
			end
			if self.zwangsbremsungBefreitTimer > 15 then
				self:Zwb(true, "500Hz")
				self.zwangsbremsungBefreit = 2
			else
				self.zwangsbremsungBefreitTimer = self.zwangsbremsungBefreitTimer + dt
			end
		end
		if FT > 0.5 then
			if self.zwangsbremsung == 1 and ((self.zwangsbremsungBefreit == 0 and speedKPH < 30) or (self.zwangsbremsungBefreit == 1 and speedKPH < 1)) and self.freiState == 0 then
				self:Zwb(false)
				self.freiState = 1
			end
			if b1000.aktiv == 1 and b1000.weg > 700 and b500.aktiv == 0 and self.zwangsbremsung == 0 and self.freiState == 0 and not self.startProgramm then
				b1000.aktiv = 0
				self.freiState = 1
				SoundZugbeeinflussung()
			end
		else
			self.freiState = 0
		end
		
		if WT > 0.5 and self.wachsamState == 0 then
			self.wachsamState = 1
		elseif WT <= 0.5 and self.wachsamState == 1 then
			self.wachsamState = 2
		end
		if b1000.quittieren == 1 then
			self.wachsamTimer = self.wachsamTimer + dt
			if self.wachsamTimer > self.wachsamThreshold or self.wachsamState == 2 then
				if self.wachsamTimer > self.wachsamThreshold then
					self:Zwb(true, "WT")
				end
				if b1000.aktiv == 1 then
					self.beeinflussungBlinkTime = 0.5
				end
				b1000.quittieren = 0
				b1000.aktiv = 1
				b1000.weg = 0
				b500.aktiv = 0
				b500.weg = 0
				self.wachsamTimer = 0
			end
		end
		if self.wachsamState == 2 then self.wachsamState = 0 end
		
		if BT > 0.5 and speedKPH <= 40 and self.befehlState == 0 then
			self.befehlState = 1
		elseif BT <= 0.5 and self.befehlState ~= 0 then
			self.befehlState = 0
		end
		if self.befehlState == 2 and speedKPH > 40 then
			self:Zwb(true, "SPEED")
			self.befehlState = 0
		end
		
		-- LEUCHTMELDER --
		
		if self.blinkTimer < 2 then
			self.blinkTimer = self.blinkTimer + dt
			if self.blinkTimer >= 2 then
				self.blinkTimer = 0
			end
		end
		if self.beeinflussungBlinkTime > 0 then
			self.beeinflussungBlinkTime = math.max(self.beeinflussungBlinkTime - dt, 0)
		end
		local blinkState = math.floor(self.blinkTimer)
		local blinkStateRev = 1 - blinkState
		
		if locobasics.rischaState == 1 then
			if speedKPH > self.ueberwachung.pruefVmax[self.zugart] then
				self:setLM("G", blinkState)
			else
				self:setLM("G", 0)
			end
			
			if self.zwangsbremsung == 1 or locobasics.HLL < 2 then
				if self.zwangsbremsung == 1 then
					self:setLM("S", 1)
				else
					self:setLM("S", 0)
				end
				--if self.version == 1 or self.zwangsbremsung == 0 then
					self:setLM("Beeinflussung", blinkState)
				--end
				--if self.version == 0 and self.zwangsbremsung == 1 then
					--self:setLM("Beeinflussung", 3*blinkState)
				--end
				self:setLM("BeeinflussungDunkel", blinkStateRev)
				
				self:setLM("Zugart", 0)
				self:setLM("ZugartDunkel", 0)
			else
				if self.befehlState == 2 then
					self:setLM("Befehl40", 1)
					if not self.beeinflussung.restriktiv and b1000.weg < 700 and self.beeinflussungBlinkTime == 0 then
						self:setLM("Beeinflussung", 1)
					end
					if self.beeinflussung.restriktiv and b1000.weg < 700 and self.beeinflussungBlinkTime == 0 then
						self:setLM("Beeinflussung", 2)
					end
					self:setLM("Zugart", self.zugart)
					self:setLM("ZugartDunkel", 0)
				else
					self:setLM("Befehl40", 0)
					self:setLM("S", 0)
					self:setLM("BeeinflussungDunkel", 0)
					if (b1000.aktiv == 0 and b500.aktiv == 0) or self.startProgramm then
						self:setLM("Beeinflussung", 0)
						self:setLM("Zugart", self.zugart)
						self:setLM("ZugartDunkel", 0)
					else
						if not self.beeinflussung.restriktiv then
							self:setLM("Zugart", blinkState*self.zugart)
							self:setLM("ZugartDunkel", blinkStateRev*self.zugart)
						else
							if self.version == 0 then
								self:setLM("Zugart", blinkState+1)
								self:setLM("ZugartDunkel", blinkStateRev+1)
							else
								self:setLM("Zugart", blinkState*self.zugart)
								self:setLM("ZugartDunkel", blinkStateRev*self.zugart)
							end
						end
						if b500.aktiv == 1 then
							self:setLM("Beeinflussung", 4)
						elseif b1000.aktiv == 1 then
							if not self.beeinflussung.restriktiv and b1000.weg < 700 and self.beeinflussungBlinkTime == 0 then
								self:setLM("Beeinflussung", 1)
							end
							if self.beeinflussung.restriktiv and b1000.weg < 700 and self.beeinflussungBlinkTime == 0 then
								self:setLM("Beeinflussung", 2)
							end
							if b1000.weg >= 700 or self.beeinflussungBlinkTime > 0 then
								self:setLM("Beeinflussung", 0)
							end
						end
					end
				end
			end
		elseif locobasics.rischaState == -1 then
			self:setLM("Beeinflussung", blinkState)
			self:setLM("BeeinflussungDunkel", blinkStateRev)
			self:setLM("Zugart", 0)
			self:setLM("ZugartDunkel", 0)
			self:setLM("Befehl40", 0)
			self:setLM("S", 0)
			self:setLM("G", 0)
		end
	end
end

function PZB:getUF(hz)
	if hz == 1000 then
		return self.beeinflussung.B1000Hz
	else
		return self.beeinflussung.B500Hz
	end
end

function PZB:reset()
	local b1000 = self:getUF(1000)
	b1000.aktiv = 0
	b1000.weg = 0
	b1000.zeit = 0
	self:getUF(500).aktiv = 0
	self:getUF(500).weg = 0
	for k,v in pairs(self.leuchtmelder) do
		self:setLM(k, 0)
	end
	self:Zwb(false)
	tsutils:setControlValue("PZBactive", 0)
end

function PZB:setLM(lm, value)
	if self.leuchtmelder[lm] ~= value then
		self.leuchtmelder[lm] = value
		--if self.version == 1 or (self.version == 0 and string.sub(lm, -6) ~= "Dunkel") then
			tsutils:setControlValue("PZB_LM_"..lm, value)
		--end
	end
end

function PZB:Zwb(logic, reason)
	if logic and self.zwangsbremsung == 0 then
		self.zwangsbremsung = 1
		if self.reasons[reason] ~= nil and self.version == 1 then
			tsutils:setControlValue("PZB_Anzeige", self.reasons[reason])
		end
	end
	if not logic and self.zwangsbremsung == 1 then
		self.zwangsbremsung = 0
		if self.version == 1 then
			tsutils:setControlValue("PZB_Anzeige", 0)
		end
	end
	tsutils:setControlValue("PZB_Zwangsbremsung", self.zwangsbremsung)
end

function PZB:Zwbb(logic)
	if logic and self.zwangsbremsung == 0 then
		self.zwangsbremsung = 0.5
		if self.reasons[reason] ~= nil and self.version == 1 then
			tsutils:setControlValue("PZB_Anzeige", self.reasons["SPEED"])
		end
	end
	if not logic and self.zwangsbremsung == 0.5 then
		self.zwangsbremsung = 0
		if self.version == 1 then
			tsutils:setControlValue("PZB_Anzeige", 0)
		end
	end
	tsutils:setControlValue("PZB_Zwangsbremsung", self.zwangsbremsung)
end

function PZB:signalMessage(arg)
	if (arg == "1000" or arg == "PZB1000") and locobasics.rischaState == 1 and self.aktiv == 1 then
		self.beeinflussung.B1000Hz.quittieren = 1
	end
	if (arg == "2000" or arg == "PZB2000" or arg == "PZB2000B" or arg == "PZB2000C" or arg == "PZB2000GPA") and locobasics.rischaState == 1 and self.aktiv == 1 then
		if self.befehlState == 1 then	
			self.befehlState = 2
		else
			self:Zwb(true, "2000Hz")
		end				
	end				
	if (arg == "500" or arg == "PZB500") and self.aktiv == 1 and self.beeinflussung.B500Hz.aktiv == 0 and locobasics.rischaState == 1 then
		if self.beeinflussung.B1000Hz.weg < 1250 and self.beeinflussung.B1000Hz.aktiv == 0 then -- falls sich aus der 1000Hz-Ueberwachung befreit wurde
			self:Zwb(true, "500Hz")
		end
		self.beeinflussung.B500Hz.aktiv = 1
		self.beeinflussung.B500Hz.weg = 0
	end
end

