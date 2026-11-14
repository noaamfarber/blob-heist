-- Net: all the RemoteEvents/RemoteFunctions, plus helpers to talk to players.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = {}

local remotes = ReplicatedStorage:FindFirstChild("Remotes")
if not remotes then
	remotes = Instance.new("Folder")
	remotes.Name = "Remotes"
	remotes.Parent = ReplicatedStorage
end

local function getRemote(className: string, name: string): Instance
	local remote = remotes:FindFirstChild(name)
	if not remote then
		remote = Instance.new(className)
		remote.Name = name
		remote.Parent = remotes
	end
	return remote
end

local notifyEvent = getRemote("RemoteEvent", "Notify") :: RemoteEvent
local effectEvent = getRemote("RemoteEvent", "Effect") :: RemoteEvent
local requestFunction = getRemote("RemoteFunction", "Request") :: RemoteFunction

Net.Colors = {
	Info = Color3.fromRGB(255, 255, 255),
	Good = Color3.fromRGB(110, 235, 120),
	Bad = Color3.fromRGB(255, 90, 90),
	Hype = Color3.fromRGB(255, 200, 50),
}

-- On-screen message. sound = a name from Config.Sounds (optional).
function Net.notify(player: Player, text: string, color: Color3?, sound: string?)
	notifyEvent:FireClient(player, text, color or Net.Colors.Info, sound)
end

function Net.notifyAll(text: string, color: Color3?, sound: string?)
	notifyEvent:FireAllClients(text, color or Net.Colors.Info, sound)
end

-- Client-side effects (popups, knockback, confetti...)
function Net.effect(player: Player, name: string, ...: any)
	effectEvent:FireClient(player, name, ...)
end

function Net.effectAll(name: string, ...: any)
	effectEvent:FireAllClients(name, ...)
end

-- Requests: the client asks the server to do something (rebirth, redeem a code...).
-- Handlers return (success: boolean, message: string?).
local handlers: { [string]: (Player, ...any) -> (boolean, string?) } = {}
local requestTimes: { [Player]: { number } } = {}

function Net.onRequest(action: string, handler: (Player, ...any) -> (boolean, string?))
	handlers[action] = handler
end

requestFunction.OnServerInvoke = function(player: Player, action: any, ...: any)
	if type(action) ~= "string" or not handlers[action] then
		return false, "Unknown action"
	end

	-- Rate limit: at most 8 requests every 2 seconds
	local now = os.clock()
	local times = requestTimes[player]
	if not times then
		times = {}
		requestTimes[player] = times
	end
	while times[1] and now - times[1] > 2 do
		table.remove(times, 1)
	end
	if #times >= 8 then
		return false, "Slow down!"
	end
	table.insert(times, now)

	local ok, success, message = pcall(handlers[action], player, ...)
	if not ok then
		warn("[Net] Request '" .. action .. "' failed:", success)
		return false, "Something went wrong. Try again!"
	end
	return success == true, message
end

Players.PlayerRemoving:Connect(function(player)
	requestTimes[player] = nil
end)

return Net
