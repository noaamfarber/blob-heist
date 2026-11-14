-- EventService: runs a random server-wide event every few minutes (luck, mutations, cash, rush).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local ConveyorService = require(script.Parent.ConveyorService)
local Net = require(script.Parent.Net)

local EventService = {}

local current: any = nil -- the running event (from Config.Events), or nil
local currentToken = 0
local lastEventId: string? = nil

function EventService.getActiveId(): string?
	return if current then current.id else nil
end

function EventService.getLuck(): number
	return if current and current.id == "LuckSurge" then Config.EventLuckMultiplier else 1
end

function EventService.getMutationBoost(): number
	return if current and current.id == "GoldenHour" then Config.EventMutationBoost else 1
end

function EventService.getCashMultiplier(): number
	return if current and current.id == "CashFrenzy" then Config.EventCashMultiplier else 1
end

function EventService.stop()
	if not current then
		return
	end
	local ended = current
	current = nil
	workspace:SetAttribute("EventId", nil)
	workspace:SetAttribute("EventEndsAt", nil)
	if ended.id == "BlobRush" then
		ConveyorService.setRush(false)
	end
	Net.notifyAll(ended.name .. " is over!", Net.Colors.Info)
end

function EventService.start(eventId: string): boolean
	local event = Config.EventById[eventId]
	if not event then
		return false
	end
	EventService.stop()
	current = event
	lastEventId = event.id
	currentToken += 1
	local token = currentToken

	workspace:SetAttribute("EventId", event.id)
	workspace:SetAttribute("EventEndsAt", workspace:GetServerTimeNow() + event.duration)
	if event.id == "BlobRush" then
		ConveyorService.setRush(true)
	end
	Net.notifyAll(event.name .. "!  " .. event.description, event.color, "Hype")

	task.delay(event.duration, function()
		if currentToken == token then
			EventService.stop()
		end
	end)
	return true
end

function EventService.startSchedule()
	task.spawn(function()
		workspace:SetAttribute("NextEventAt", workspace:GetServerTimeNow() + Config.FirstEventDelay)
		task.wait(Config.FirstEventDelay)
		while true do
			local choices = {}
			for _, event in Config.Events do
				if event.id ~= lastEventId then
					table.insert(choices, event)
				end
			end
			if #choices == 0 then
				choices = Config.Events
			end
			EventService.start(choices[math.random(1, #choices)].id)
			workspace:SetAttribute("NextEventAt", workspace:GetServerTimeNow() + Config.EventInterval)
			task.wait(Config.EventInterval)
		end
	end)
end

return EventService
