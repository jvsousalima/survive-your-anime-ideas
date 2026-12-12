--!strict
-- Trove.luau
-- Lifecycle & resource cleanup manager

local RunService = game:GetService("RunService")

local FN_MARKER = newproxy()
local THREAD_MARKER = newproxy()

local Trove = {}
Trove.__index = Trove

export type Trove = typeof(setmetatable({} :: {
	_objects: { { any } },
	_cleaning: boolean,
}, Trove))

local function getCleanupMethod(object: any, explicitMethod: any?): any
	local t = typeof(object)
	if t == "function" then
		return FN_MARKER
	elseif t == "thread" then
		return THREAD_MARKER
	end
	if explicitMethod ~= nil then
		return explicitMethod
	end
	if t == "Instance" then
		return "Destroy"
	elseif t == "RBXScriptConnection" then
		return "Disconnect"
	elseif t == "table" then
		if type(object.Destroy) == "function" then
			return "Destroy"
		elseif type(object.Disconnect) == "function" then
			return "Disconnect"
		elseif type(object.Clean) == "function" then
			return "Clean"
		end
	end
	error("Trove cannot track object: " .. tostring(object), 3)
end

function Trove.new(): Trove
	local self = setmetatable({
		_objects = {},
		_cleaning = false,
	}, Trove)
	return self
end

function Trove:Extend(): Trove
	assert(not self._cleaning, "Cannot extend Trove while cleaning")
	return self:Construct(Trove)
end

function Trove:Clone(instance: Instance): Instance
	assert(not self._cleaning, "Cannot clone during Trove cleanup")
	return self:Add(instance:Clone())
end

function Trove:Construct(classOrFn: any, ...: any): any
	assert(not self._cleaning, "Cannot construct during Trove cleanup")
	local obj
	if type(classOrFn) == "table" then
		obj = classOrFn.new(...)
	else
		obj = classOrFn(...)
	end
	return self:Add(obj)
end

function Trove:Connect(signal: RBXScriptSignal | any, fn: (...any) -> ()): RBXScriptConnection
	assert(not self._cleaning, "Cannot connect during Trove cleanup")
	return self:Add(signal:Connect(fn))
end

function Trove:BindToRenderStep(name: string, priority: number, fn: (number) -> ())
	assert(not self._cleaning, "Cannot BindToRenderStep during Trove cleanup")
	RunService:BindToRenderStep(name, priority, fn)
	self:Add(function()
		pcall(function()
			RunService:UnbindFromRenderStep(name)
		end)
	end)
end

function Trove:Add(object: any, cleanupMethod: string?): any
	assert(not self._cleaning, "Cannot add object during Trove cleanup")
	local method = getCleanupMethod(object, cleanupMethod)
	table.insert(self._objects, { object, method })
	return object
end

function Trove:_cleanupObject(object: any, method: any)
	if method == FN_MARKER then
		pcall(object)
	elseif method == THREAD_MARKER then
		pcall(task.cancel, object)
	else
		local ok = pcall(function()
			object[method](object)
		end)
		if not ok and typeof(object) == "Instance" then
			pcall(function()
				object:Destroy()
			end)
		end
	end
end

function Trove:Remove(object: any): boolean
	if self._cleaning then
		return false
	end
	for i = #self._objects, 1, -1 do
		local entry = self._objects[i]
		if entry[1] == object then
			table.remove(self._objects, i)
			self:_cleanupObject(entry[1], entry[2])
			return true
		end
	end
	return false
end

function Trove:Clean()
	if self._cleaning then
		return
	end
	self._cleaning = true
	for i = #self._objects, 1, -1 do
		local entry = self._objects[i]
		self:_cleanupObject(entry[1], entry[2])
	end
	table.clear(self._objects)
	self._cleaning = false
end

function Trove:AttachToInstance(instance: Instance)
	assert(not self._cleaning, "Cannot attach during Trove cleanup")
	assert(instance:IsDescendantOf(game), "Instance is not in DataModel")
	return self:Connect(instance.Destroying, function()
		self:Destroy()
	end)
end

function Trove:Destroy()
	self:Clean()
end

return Trove
