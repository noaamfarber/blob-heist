-- Sounds: plays the UI/game sounds from Config.Sounds for this player only.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local Sounds = {}

local cache: { [string]: Sound } = {}

function Sounds.play(name: string?)
	if type(name) ~= "string" then
		return
	end
	local info = Config.Sounds[name]
	if not info then
		return
	end
	local sound = cache[name]
	if not sound then
		local newSound = Instance.new("Sound")
		newSound.Name = "Blob_" .. name
		newSound.SoundId = info.id
		newSound.Volume = info.volume
		newSound.PlaybackSpeed = info.speed
		newSound.Parent = SoundService
		cache[name] = newSound
		sound = newSound
	end
	SoundService:PlayLocalSound(sound :: Sound)
end

return Sounds
