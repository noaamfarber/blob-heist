-- PromoCamera: only included in promo.project.json (never in the real game).
-- Hides all UI, the player's avatar and name, then poses the camera for store pictures.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

while not workspace:GetAttribute("PromoReady") do
	workspace:GetAttributeChangedSignal("PromoReady"):Wait()
end
task.wait(2)

-- No UI in the pictures
for _ = 1, 10 do
	if pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.All, false) then
		break
	end
	task.wait(0.5)
end
for _, gui in player:WaitForChild("PlayerGui"):GetChildren() do
	if gui:IsA("ScreenGui") then
		gui.Enabled = false
	end
end

-- No avatar or username in the pictures
local base = workspace.Map.Bases:FindFirstChild(player:GetAttribute("BaseName") or "")
local sign = base and base:FindFirstChild("Sign")
if sign then
	sign.SurfaceGui.Title.Text = "Blob Base"
end
local hideTags = false
RunService.RenderStepped:Connect(function()
	local character = player.Character
	if character then
		for _, descendant in character:GetDescendants() do
			if descendant:IsA("BasePart") or descendant:IsA("Decal") then
				descendant.LocalTransparencyModifier = 1
			elseif descendant:IsA("BillboardGui") then
				descendant.Enabled = false
			end
		end
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		end
	end
	for _, model in workspace.Map:GetDescendants() do
		if model:IsA("BillboardGui") and model.Name == "Tag" then
			model.Enabled = not hideTags
		end
	end
end)

-- Camera spots, relative to the player's base (local -Z points at the conveyor)
local floor = base and base:FindFirstChild("Floor")
local baseCFrame = if floor then floor.CFrame * CFrame.new(0, -0.5, 0) else CFrame.new()
local function at(x: number, y: number, z: number): Vector3
	return (baseCFrame * CFrame.new(x, y, z)).Position
end

local shots = {
	{ name = "icon", fov = 50, tags = false, cframe = CFrame.lookAt(at(-12, 5.5, -9), at(-12, 3.4, 6)) },
	{ name = "base", fov = 55, tags = true, cframe = CFrame.lookAt(at(0, 15, -31), at(0, 2, 7)) },
	{ name = "conveyor", fov = 50, tags = true, cframe = CFrame.lookAt(Vector3.new(-38, 9, 20), Vector3.new(4, 3, 0)) },
	{ name = "overview", fov = 50, tags = false, cframe = CFrame.lookAt(Vector3.new(0, 115, 170), Vector3.new(0, 0, 6)) },
}

camera.CameraType = Enum.CameraType.Scriptable
for _, shot in shots do
	hideTags = not shot.tags
	camera.FieldOfView = shot.fov
	camera.CFrame = shot.cframe
	task.wait(3)
	print("[Promo] shot " .. shot.name)
	task.wait(5)
end
print("[Promo] all shots done")
