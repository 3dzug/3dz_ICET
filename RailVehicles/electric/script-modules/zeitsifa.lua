SIFA = {
	aktiv = 0,
	schalter = 0,
	timer = 0,
	state = 0,
	zwangsbremsung = 0,
	pedalState = 0,
	pause = false
}
SIFA.__index = SIFA

function SIFA:init()
	locobasics:addToList("sifaHS", "Stoerschalter_SIFA")
	locobasics:addToList("speedKPH", "SpeedometerKPH")
end

function SIFA:update(dt)
	if locobasics.sifaHS >= 0.5 and self.schalter ~= 1 and locobasics.simulationTime > 1 then
		self.schalter = 1
		self.aktiv = 1 - self.aktiv
		if self.aktiv == 1 then
			tsutils:message("SIFA EIN\nSIFA ON")
			tsutils:setControlValue("SIFAactive", 1)
		else
			tsutils:message("SIFA AUS\nSIFA OFF")
			tsutils:setControlValue("SIFAactive", 0)
			self:setState(0)
		end
	end
	if locobasics.sifaHS < 0.5 and self.schalter ~= 0 and locobasics.simulationTime > 1 then
		self.schalter = 0
	end
	
    if self.aktiv == 1 then
		if (locobasics.speedKPH > 1 or self.pedalState == 2) and not self.pause then
			self.timer = self.timer + dt
		elseif locobasics.speedKPH < 1 and self.timer > 0 and self.zwangsbremsung == 0 then
			self.timer = 0
			self:setState(0)
		end
		if self.pedalState == 0 then	
			if self.timer > 25 and self.timer <= 27 then
				self:setState(1)
			elseif self.timer > 27 and self.timer <= 30 then
				self:setState(2)
			elseif self.timer > 30 then
				self:setState(3)
				self.zwangsbremsung = 1
			end
		elseif self.pedalState == 2 then
			if self.timer > 2 and self.timer <= 5 then
				self:setState(2)
			elseif self.timer > 5 then
				self:setState(3)
				self.zwangsbremsung = 1
			end
		end
		local SifaReset = tsutils:getControlValue("SifaReset")
		if SifaReset > 0.5 and self.pedalState == 0 then
			self.pedalState = 1
		elseif SifaReset > 0.501 and self.pedalState == 1 then
			self.pedalState = 2
		elseif SifaReset < 0.5 and self.pedalState == 2 then
			self.pedalState = 1
		elseif SifaReset < 0.499 and self.pedalState == 1 then
			self.pedalState = 0
		end
		
		if (self.pedalState == 1) or (PZB and PZB.zwangsbremsung == 1) then --or FahrschalterKnopf == 1
			self:setState(0)
			self.timer = 0
			if self.zwangsbremsung == 1 then
				self.zwangsbremsung = 0
			end	
		end
	end
end

function SIFA:setState(newState)
	if self.state ~= newState then
		self.state = newState
		tsutils:setControlValue("SifaState", self.state)
	end
end
