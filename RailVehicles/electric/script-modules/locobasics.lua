locobasics = {
	tickCount = 5,
	tickTime = 0,
	
	simSpeed = 0,
	isPlayer = 0,
	isEngineWithKey = 0,
	
	updateTickTableCV = {},
	updateTickTableCall = {},
	ocvcTableCV = {}
}
locobasics.__index = locobasics

function locobasics:init(tickTableCV, tickTableCall, ocvcTable)
	if type(tickTableCV) == "table" then
		self.updateTickTableCV = tickTableCV
		for k,v in pairs(tickTableCV) do
			self[k] = 0
		end
	end
	if type(tickTableCall) == "table" then
		self.updateTickTableCall = tickTableCall
		for k,v in pairs(tickTableCall) do
			self[k] = 0
		end
	end
	if type(ocvcTable) == "table" then
		self.ocvcTableCV = ocvcTable
		for k,v in pairs(ocvcTable) do
			self[k] = tsutils:getControlValue(v)
		end
	end
end

function locobasics:addToList(k,v,listenToChange)
	if self[k] == nil then
		if listenToChange then
			self.ocvcTableCV[k] = v
			self[k] = tsutils:getControlValue(v)
		else
			self[k] = 0
			self.updateTickTableCV[k] = v
		end
	end
end

function locobasics:update(dt)
	if self.tickCount < 5 then
		self.tickCount = self.tickCount + 1
		self.tickTime = self.tickTime + dt
	else
		self:updateTick(self.tickTime) -- update every 5th frame
		self.tickTime = 0
		self.tickCount = 0
	end
end

function locobasics:updateTick(dt)
	self.simSpeed = tsutils:call("GetSpeed")
	self.isPlayer = tsutils:call("GetIsPlayer")
	self.isEngineWithKey = tsutils:call("GetIsEngineWithKey")
	for k,v in pairs(self.updateTickTableCall) do
		self[k] = tsutils:call(v)
	end
	for k,v in pairs(self.updateTickTableCV) do
		self[k] = tsutils:getControlValue(v)
	end
end

function locobasics:onControlValueChange(name, index, value)
	for k,v in pairs(self.ocvcTableCV) do
		if name == v then
			self[k] = value
			break
		end
	end
end
