-- UI: small helpers so every screen looks the same (colors, fonts, buttons, scaling).

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Sounds = require(script.Parent.Sounds)

local UI = {}

UI.Font = Enum.Font.FredokaOne
UI.BodyFont = Enum.Font.GothamBold

UI.Theme = {
	Panel = Color3.fromRGB(24, 26, 40),
	PanelLight = Color3.fromRGB(40, 44, 64),
	Dark = Color3.fromRGB(14, 15, 24),
	Text = Color3.fromRGB(255, 255, 255),
	SubText = Color3.fromRGB(190, 195, 215),
	Muted = Color3.fromRGB(110, 115, 135),
	Good = Color3.fromRGB(110, 235, 120),
	Bad = Color3.fromRGB(255, 90, 90),
	Gold = Color3.fromRGB(255, 195, 50),
	Blue = Color3.fromRGB(70, 150, 255),
	Purple = Color3.fromRGB(165, 95, 255),
	Pink = Color3.fromRGB(255, 100, 190),
	Green = Color3.fromRGB(60, 195, 100),
	Gray = Color3.fromRGB(105, 108, 125),
}

function UI.create(className: string, props: { [string]: any }?, children: { Instance }?): any
	local instance = Instance.new(className)
	if props then
		for key, value in props do
			if key ~= "Parent" then
				(instance :: any)[key] = value
			end
		end
	end
	if children then
		for _, child in children do
			child.Parent = instance
		end
	end
	if props and props.Parent then
		instance.Parent = props.Parent
	end
	return instance
end

function UI.corner(radius: number?): UICorner
	return UI.create("UICorner", { CornerRadius = UDim.new(0, radius or 12) })
end

function UI.stroke(color: Color3?, thickness: number?, transparency: number?): UIStroke
	return UI.create("UIStroke", {
		Color = color or Color3.new(1, 1, 1),
		Thickness = thickness or 2,
		Transparency = transparency or 0.8,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

function UI.padding(pixels: number): UIPadding
	local amount = UDim.new(0, pixels)
	return UI.create("UIPadding", { PaddingTop = amount, PaddingBottom = amount, PaddingLeft = amount, PaddingRight = amount })
end

function UI.label(props: { [string]: any }): TextLabel
	local merged = {
		BackgroundTransparency = 1,
		Font = UI.Font,
		TextColor3 = UI.Theme.Text,
		TextScaled = true,
		Text = "",
	}
	for key, value in props do
		merged[key] = value
	end
	return UI.create("TextLabel", merged)
end

function UI.tween(instance: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?): Tween
	local tween = TweenService:Create(instance, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal)
	tween:Play()
	return tween
end

local function buttonGradient(color: Color3): ColorSequence
	return ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.18), color:Lerp(Color3.new(0, 0, 0), 0.22))
end

-- Makes a button bounce when hovered/pressed and click when activated.
local function addButtonFeel(button: GuiButton)
	local scale = UI.create("UIScale", { Parent = button })
	button.MouseEnter:Connect(function()
		UI.tween(scale, 0.12, { Scale = 1.06 })
	end)
	button.MouseLeave:Connect(function()
		UI.tween(scale, 0.12, { Scale = 1 })
	end)
	button.MouseButton1Down:Connect(function()
		UI.tween(scale, 0.08, { Scale = 0.93 })
	end)
	button.MouseButton1Up:Connect(function()
		UI.tween(scale, 0.12, { Scale = 1.06 })
	end)
	button.Activated:Connect(function()
		Sounds.play("Click")
	end)
end

-- A colorful button with text. Use UI.setButton to change its text/color later.
function UI.button(text: string, color: Color3, props: { [string]: any }?): TextButton
	local merged: { [string]: any } = {
		AutoButtonColor = false,
		BackgroundColor3 = Color3.new(1, 1, 1),
		Text = "",
	}
	if props then
		for key, value in props do
			merged[key] = value
		end
	end
	local button = UI.create("TextButton", merged, {
		UI.corner(12),
		UI.create("UIGradient", { Name = "Fill", Color = buttonGradient(color), Rotation = 90 }),
		UI.create("UIStroke", { Name = "Edge", Color = color:Lerp(Color3.new(0, 0, 0), 0.45), Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
	})
	local label = UI.label({ Name = "Label", Size = UDim2.fromScale(1, 1), Text = text, TextStrokeTransparency = 0.6, Parent = button })
	UI.create("UITextSizeConstraint", { MaxTextSize = 26, Parent = label })
	UI.create("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4), Parent = label })
	addButtonFeel(button)
	return button
end

function UI.setButton(button: TextButton, text: string, color: Color3)
	local label = button:FindFirstChild("Label") :: TextLabel?
	local fill = button:FindFirstChild("Fill") :: UIGradient?
	local edge = button:FindFirstChild("Edge") :: UIStroke?
	if label then
		label.Text = text
	end
	if fill then
		fill.Color = buttonGradient(color)
	end
	if edge then
		edge.Color = color:Lerp(Color3.new(0, 0, 0), 0.45)
	end
end

-- A square menu button with a big icon and a caption underneath.
function UI.iconButton(icon: string, caption: string, color: Color3, props: { [string]: any }?): TextButton
	local button = UI.button("", color, props)
	UI.label({ Name = "Icon", Position = UDim2.fromScale(0, 0.06), Size = UDim2.fromScale(1, 0.55), Text = icon, Parent = button })
	UI.label({ Name = "Caption", Position = UDim2.fromScale(0.05, 0.62), Size = UDim2.fromScale(0.9, 0.3), Text = caption, TextStrokeTransparency = 0.5, Parent = button })
	return button
end

-- Creates a ScreenGui with a "Root" frame that scales with the screen size,
-- so the UI looks the same on phones, tablets and PCs (designed at 1280 x 760).
function UI.screen(name: string, displayOrder: number, ignoreInset: boolean?): (ScreenGui, Frame)
	local gui = UI.create("ScreenGui", {
		Name = name,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = displayOrder,
		IgnoreGuiInset = ignoreInset == true,
	})
	local root = UI.create("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = gui })
	local scale = UI.create("UIScale", { Parent = root })

	local function update()
		local camera = workspace.CurrentCamera
		local viewport = if camera then camera.ViewportSize else Vector2.new(1280, 760)
		local s = math.clamp(math.min(viewport.X / 1280, viewport.Y / 760), 0.55, 1.15)
		scale.Scale = s
		root.Size = UDim2.fromScale(1 / s, 1 / s)
	end
	update()
	local camera = workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(update)
	end

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return gui, root
end

return UI
