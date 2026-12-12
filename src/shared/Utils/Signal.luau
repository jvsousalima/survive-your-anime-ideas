--!strict
-- Signal.luau
-- Lightweight synchronous typed Signal

local Signal = {}
Signal.__index = Signal

export type Connection = {
	Disconnect: (self: Connection) -> (),
	Connected: boolean,
}

export type Signal<T...> = {
	Connect: (self: Signal<T...>, fn: (T...) -> ()) -> Connection,
	Once: (self: Signal<T...>, fn: (T...) -> ()) -> Connection,
	Fire: (self: Signal<T...>, T...) -> (),
	Wait: (self: Signal<T...>) -> T...,
	Destroy: (self: Signal<T...>) -> (),
}

function Signal.new<T...>(): Signal<T...>
	local self = setmetatable({
		_listeners = {} :: { { fn: (T...) -> (), connected: boolean } },
	}, Signal)
	return (self :: any) :: Signal<T...>
end

function Signal:Connect(fn: (...any) -> ()): Connection
	local entry = { fn = fn, connected = true }
	table.insert(self._listeners, entry)
	local conn = {
		Connected = true,
		Disconnect = function(c: any)
			if not entry.connected then
				return
			end
			entry.connected = false
			c.Connected = false
			local idx = table.find(self._listeners, entry)
			if idx then
				table.remove(self._listeners, idx)
			end
		end,
	}
	return conn
end

function Signal:Once(fn: (...any) -> ()): Connection
	local conn: Connection
	conn = self:Connect(function(...: any)
		conn:Disconnect()
		fn(...)
	end)
	return conn
end

function Signal:Fire(...: any)
	local snapshot = table.clone(self._listeners)
	for _, entry in snapshot do
		if entry.connected then
			task.spawn(entry.fn, ...)
		end
	end
end

function Signal:Wait(): ...any
	local thread = coroutine.running()
	local conn: Connection
	conn = self:Connect(function(...: any)
		conn:Disconnect()
		task.spawn(thread, ...)
	end)
	return coroutine.yield()
end

function Signal:Destroy()
	for _, entry in self._listeners do
		entry.connected = false
	end
	table.clear(self._listeners)
end

return Signal
