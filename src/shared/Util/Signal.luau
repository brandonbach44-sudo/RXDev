--!strict
-- A minimal signal: connect handlers, fire values to them. Handlers run in order, without yielding
-- the caller (each runs in its own thread).

export type Connection = { Disconnect: (self: Connection) -> () }
export type Signal<T...> = {
	Connect: (self: Signal<T...>, handler: (T...) -> ()) -> Connection,
	Fire: (self: Signal<T...>, T...) -> (),
}

local Signal = {}

function Signal.new<T...>(): Signal<T...>
	local handlers: { (T...) -> () } = {}
	local signal = {}

	function signal.Connect(_self, handler: (T...) -> ()): Connection
		table.insert(handlers, handler)
		local connection = {}
		function connection.Disconnect(_c)
			local i = table.find(handlers, handler)
			if i then
				table.remove(handlers, i)
			end
		end
		return connection :: any
	end

	function signal.Fire(_self, ...: T...)
		for _, handler in table.clone(handlers) do
			task.spawn(handler, ...)
		end
	end

	return signal :: any
end

return Signal
