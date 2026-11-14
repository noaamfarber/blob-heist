-- Prompts: the server puts Sell/Steal/Lock/Unlock prompts on everything.
-- Here we hide the ones that don't apply to you: you can only sell, lock and unlock
-- your own stuff, and only steal from other people.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local player = Players.LocalPlayer

local Prompts = {}

function Prompts.start()
	local basesFolder = workspace:WaitForChild("Map"):WaitForChild("Bases")

	local function refresh(prompt: Instance)
		if not prompt:IsA("ProximityPrompt") then
			return
		end
		local kind = prompt:GetAttribute("Kind")
		if kind == "Buy" then
			prompt.Enabled = true
			return
		end
		local base = basesFolder:FindFirstChild(prompt:GetAttribute("BaseName") or "")
		if not base then
			prompt.Enabled = false
			return
		end
		local ownerId = base:GetAttribute("OwnerUserId") or 0
		local isMine = ownerId == player.UserId
		if kind == "Sell" or kind == "Lock" then
			prompt.Enabled = isMine
		elseif kind == "Unlock" then
			prompt.Enabled = isMine and prompt:GetAttribute("Unlockable") == true
		elseif kind == "Steal" then
			prompt.Enabled = ownerId ~= 0
				and not isMine
				and not base:GetAttribute("Locked")
				and player:GetAttribute("Carrying") == nil
		end
	end

	local function refreshAll()
		for _, prompt in CollectionService:GetTagged("GamePrompt") do
			refresh(prompt)
		end
	end

	local function track(prompt: Instance)
		refresh(prompt)
		prompt.AttributeChanged:Connect(function()
			refresh(prompt)
		end)
	end

	for _, prompt in CollectionService:GetTagged("GamePrompt") do
		track(prompt)
	end
	CollectionService:GetInstanceAddedSignal("GamePrompt"):Connect(track)

	local function watchBase(base: Instance)
		base.AttributeChanged:Connect(refreshAll)
	end
	for _, base in basesFolder:GetChildren() do
		watchBase(base)
	end
	basesFolder.ChildAdded:Connect(watchBase)
	player:GetAttributeChangedSignal("Carrying"):Connect(refreshAll)
end

return Prompts
