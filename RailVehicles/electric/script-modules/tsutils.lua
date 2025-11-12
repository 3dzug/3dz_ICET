tsutils = {name = "RWA Message System"}
tsutils.__index = tsutils

function tsutils:init(loconame)
	if type(loconame) == "string" then
		self.name = loconame
	end
end

function tsutils:call(func, ...)
	return Call(func, unpack(arg))
end
function tsutils:setControlValue(name, value)
	Call("SetControlValue", name, 0, value)
end
function tsutils:setControlTargetValue(name, value)
	Call("SetControlTargetValue", name, 0, value)
end
function tsutils:getControlValue(name)
	return Call("GetControlValue", name, 0)
end
function tsutils:sendConsistMessage(msg, arg, dir)
	Call("SendConsistMessage", msg, arg, dir)
end
function tsutils:setText(childName, value, primarySecondary)
	Call(string.format("%s:SetText", childName), value, primarySecondary)
end
function tsutils:message(msg, duration, typ)
	if not locobasics or (locobasics and locobasics.isEngineWithKey == 1) then
		if not typ or typ == "alert" then
			SysCall("ScenarioManager:ShowAlertMessageExt", self.name, msg, duration or 5, 1)
		elseif typ == "center" then
			SysCall("ScenarioManager:ShowMessage", self.name, msg, duration or 10)
		end
	end
end
