-- TestCamera: only included in selftest.project.json (never in the real game).
-- After the self-test, flies the camera to a few spots so screenshots can check the look.

local Players = game:GetService("Players")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

task.wait(30)

-- Close any pop-ups so they don't cover the view
local popups = player:WaitForChild("PlayerGui"):FindFirstChild("Popups")
if popups then
	for _, child in popups:GetDescendants() do
		if child:IsA("Frame") and child.Parent and child.Parent.Name == "Root" then
			child:Destroy()
		end
	end
end

local baseName = player:GetAttribute("BaseName")
local base = baseName and workspace.Map.Bases:FindFirstChild(baseName)
local floor = base and base:FindFirstChild("Floor")
local baseCenter = if floor then floor.Position else Vector3.zero
local toConveyor = Vector3.new(0, 0, -math.sign(baseCenter.Z))

local views = {
	{ name = "overview", cframe = CFrame.lookAt(Vector3.new(0, 150, 210), Vector3.new(0, 0, 10)) },
	{ name = "conveyor", cframe = CFrame.lookAt(Vector3.new(-30, 16, 34), Vector3.new(0, 3, 0)) },
	{ name = "base", cframe = CFrame.lookAt(baseCenter + toConveyor * 40 + Vector3.new(0, 28, 0), baseCenter + Vector3.new(0, 2, 0)) },
}

camera.CameraType = Enum.CameraType.Scriptable
for index, view in views do
	camera.CFrame = view.cframe
	print(("[TestCamera] view %d %s"):format(index, view.name))
	task.wait(10)
end
camera.CameraType = Enum.CameraType.Custom

-- Open each menu window for a screenshot
local menuRoot = player.PlayerGui:WaitForChild("Menus"):WaitForChild("Root")
for _, panelName in { "ShopPanel", "IndexPanel", "RebirthPanel", "CodesPanel" } do
	local panel = menuRoot:FindFirstChild(panelName)
	if panel then
		panel.Visible = true
		print("[TestCamera] panel " .. panelName)
		task.wait(5)
		panel.Visible = false
	else
		warn("[TestCamera] missing panel " .. panelName)
	end
end
print("[TestCamera] done")
