-- ClientNet: receives effects from the server and sends requests to it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ClientNet = {}

local handlers: { [string]: (...any) -> () } = {}
local buffered: { [string]: { any } } = {}
local requestFunction: RemoteFunction? = nil

function ClientNet.start()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local effectEvent = remotes:WaitForChild("Effect") :: RemoteEvent
	requestFunction = remotes:WaitForChild("Request") :: RemoteFunction

	effectEvent.OnClientEvent:Connect(function(name: string, ...)
		local handler = handlers[name]
		if handler then
			task.spawn(handler, ...)
		else
			-- Nobody is listening yet: keep it until a handler shows up
			buffered[name] = buffered[name] or {}
			table.insert(buffered[name], table.pack(...))
		end
	end)
end

-- Listens for an effect the server sends with Net.effect(player, name, ...).
function ClientNet.on(name: string, handler: (...any) -> ())
	handlers[name] = handler
	local queue = buffered[name]
	if queue then
		buffered[name] = nil
		for _, args in queue do
			task.spawn(handler, table.unpack(args, 1, args.n))
		end
	end
end

-- Asks the server to do something. Returns (success, message).
function ClientNet.request(action: string, ...: any): (boolean, string?)
	local remote = requestFunction
	if not remote then
		return false, "Still loading, try again!"
	end
	local ok, success, message = pcall(remote.InvokeServer, remote, action, ...)
	if not ok then
		return false, "Couldn't reach the server. Try again!"
	end
	return success == true, message
end

return ClientNet
