-- Hud: cash, income boost, messages, event timers, thief alarms, the tutorial,
-- pop-ups (daily reward, welcome back) and rebirth confetti.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local ClientNet = require(script.Parent.ClientNet)
local Sounds = require(script.Parent.Sounds)
local UI = require(script.Parent.UI)

local player = Players.LocalPlayer
local Theme = UI.Theme

local Hud = {}

local TUTORIAL_TEXT = {
	[1] = "Walk to the conveyor and hold E on a blob to buy it!",
	[2] = "Nice! Blobs earn cash every second. Press the red LOCK button in your base!",
	[3] = "Thieves will try to steal your blobs. Bonk them with your Bat (press 1)!",
}

local function panel(props: { [string]: any }): Frame
	local merged = { BackgroundColor3 = Theme.Panel, BackgroundTransparency = 0.08 }
	for key, value in props do
		merged[key] = value
	end
	return UI.create("Frame", merged, { UI.corner(16), UI.stroke(Color3.new(1, 1, 1), 2, 0.85) })
end

--------------------------------------------------------------------------------
-- Cash display
--------------------------------------------------------------------------------
local function buildCash(root: Frame)
	local cashPanel = panel({
		Name = "Cash",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 8),
		Size = UDim2.fromOffset(290, 80),
		Parent = root,
	})
	local cashLabel = UI.label({ Position = UDim2.fromScale(0.05, 0.06), Size = UDim2.fromScale(0.9, 0.56), TextColor3 = Theme.Good, Text = "$0", Parent = cashPanel })
	local incomeLabel = UI.label({ Font = UI.BodyFont, Position = UDim2.fromScale(0.05, 0.62), Size = UDim2.fromScale(0.9, 0.3), TextColor3 = Theme.SubText, Text = "+$0/s", Parent = cashPanel })
	local cashScale = UI.create("UIScale", { Parent = cashPanel })

	local boostChip = UI.create("Frame", {
		Name = "Boost",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 94),
		Size = UDim2.fromOffset(200, 26),
		BackgroundColor3 = Theme.Purple,
		Visible = false,
		Parent = root,
	}, { UI.corner(13) })
	local boostLabel = UI.label({ Size = UDim2.fromScale(1, 1), Parent = boostChip })
	UI.create("UIPadding", { PaddingTop = UDim.new(0, 3), PaddingBottom = UDim.new(0, 3), Parent = boostLabel })

	local lastCash = player:GetAttribute("Cash") or 0
	local function updateCash()
		local cash = player:GetAttribute("Cash") or 0
		cashLabel.Text = Config.formatCash(cash)
		-- Pop when you get a chunk of cash (not on every normal income tick)
		local income = player:GetAttribute("Income") or 0
		if cash - lastCash > income + 0.5 then
			cashScale.Scale = 1.12
			UI.tween(cashScale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
		end
		lastCash = cash
	end
	local function updateIncome()
		incomeLabel.Text = "+" .. Config.formatCash(player:GetAttribute("Income") or 0) .. "/s"
		local multiplier = player:GetAttribute("Multiplier") or 1
		boostChip.Visible = multiplier > 1.001
		boostLabel.Text = Config.formatMultiplier(multiplier) .. " INCOME BOOST"
	end
	player:GetAttributeChangedSignal("Cash"):Connect(updateCash)
	player:GetAttributeChangedSignal("Income"):Connect(updateIncome)
	player:GetAttributeChangedSignal("Multiplier"):Connect(updateIncome)
	updateCash()
	updateIncome()
end

--------------------------------------------------------------------------------
-- Toast messages
--------------------------------------------------------------------------------
local function buildToasts(root: Frame)
	local notifyEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Notify") :: RemoteEvent
	local list = UI.create("Frame", {
		Name = "Toasts",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 128),
		Size = UDim2.fromOffset(560, 230),
		BackgroundTransparency = 1,
		Parent = root,
	}, {
		UI.create("UIListLayout", {
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 6),
		}),
	})

	local count = 0
	local function toast(text: string, color: Color3?, sound: string?)
		count += 1
		local frame = UI.create("Frame", {
			LayoutOrder = count,
			Size = UDim2.new(1, 0, 0, 34),
			BackgroundColor3 = Theme.Dark,
			BackgroundTransparency = 0.3,
			Parent = list,
		}, { UI.corner(10) })
		local label = UI.label({ Size = UDim2.fromScale(1, 1), Text = text, TextColor3 = color or Theme.Text, TextStrokeTransparency = 0.5, Parent = frame })
		UI.create("UITextSizeConstraint", { MaxTextSize = 22, Parent = label })
		UI.create("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 5), PaddingBottom = UDim.new(0, 5), Parent = label })
		Sounds.play(sound)

		-- Keep at most 5 on screen
		local frames = {}
		for _, child in list:GetChildren() do
			if child:IsA("Frame") then
				table.insert(frames, child)
			end
		end
		table.sort(frames, function(a, b)
			return a.LayoutOrder < b.LayoutOrder
		end)
		for i = 1, #frames - 5 do
			frames[i]:Destroy()
		end

		task.delay(4, function()
			if frame.Parent then
				UI.tween(frame, 0.4, { BackgroundTransparency = 1 })
				local fade = UI.tween(label, 0.4, { TextTransparency = 1, TextStrokeTransparency = 1 })
				fade.Completed:Wait()
				frame:Destroy()
			end
		end)
	end
	notifyEvent.OnClientEvent:Connect(toast)
end

--------------------------------------------------------------------------------
-- Event / luck timers (top, right of the cash)
--------------------------------------------------------------------------------
local function buildTimers(root: Frame)
	local eventPanel = panel({
		Name = "Event",
		Position = UDim2.new(0.5, 158, 0, 8),
		Size = UDim2.fromOffset(230, 80),
		Parent = root,
	})
	local eventTitle = UI.label({ Position = UDim2.fromOffset(12, 6), Size = UDim2.new(1, -24, 0, 26), Text = "", Parent = eventPanel })
	local eventDescription = UI.label({ Font = UI.BodyFont, Position = UDim2.fromOffset(12, 34), Size = UDim2.new(1, -24, 0, 18), TextColor3 = Theme.SubText, Parent = eventPanel })
	local eventTimer = UI.label({ Font = UI.BodyFont, Position = UDim2.fromOffset(12, 54), Size = UDim2.new(1, -24, 0, 18), TextColor3 = Theme.Text, Parent = eventPanel })

	local luckChip = UI.create("Frame", {
		Name = "Luck",
		Position = UDim2.new(0.5, 158, 0, 94),
		Size = UDim2.fromOffset(230, 26),
		BackgroundColor3 = Theme.Green,
		Visible = false,
		Parent = root,
	}, { UI.corner(13) })
	local luckLabel = UI.label({ Size = UDim2.fromScale(1, 1), Parent = luckChip })
	UI.create("UIPadding", { PaddingTop = UDim.new(0, 3), PaddingBottom = UDim.new(0, 3), Parent = luckLabel })

	task.spawn(function()
		while eventPanel.Parent do
			local now = workspace:GetServerTimeNow()
			local event = Config.EventById[workspace:GetAttribute("EventId") or ""]
			local endsAt = workspace:GetAttribute("EventEndsAt")
			local nextAt = workspace:GetAttribute("NextEventAt")
			if event and endsAt and endsAt > now then
				eventPanel.Visible = true
				eventTitle.Text = event.name
				eventTitle.TextColor3 = event.color
				eventDescription.Text = event.description
				eventTimer.Text = "Ends in " .. Config.formatTime(endsAt - now)
			elseif nextAt and nextAt > now then
				eventPanel.Visible = true
				eventTitle.Text = "NEXT EVENT"
				eventTitle.TextColor3 = Theme.SubText
				eventDescription.Text = "Luck, mutations, cash or chaos!"
				eventTimer.Text = "Starts in " .. Config.formatTime(nextAt - now)
			else
				eventPanel.Visible = false
			end

			local luckEndsAt = workspace:GetAttribute("LuckEndsAt")
			if luckEndsAt and luckEndsAt > now then
				luckChip.Visible = true
				luckLabel.Text = "2x SERVER LUCK  " .. Config.formatTime(luckEndsAt - now)
			else
				luckChip.Visible = false
			end
			task.wait(0.25)
		end
	end)
end

--------------------------------------------------------------------------------
-- Banners: carrying a blob, being robbed (with flashing red edges + beeps)
--------------------------------------------------------------------------------
local function buildBanners(root: Frame)
	local function banner(name: string, y: number, color: Color3): (Frame, TextLabel)
		local frame = UI.create("Frame", {
			Name = name,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, y),
			Size = UDim2.fromOffset(520, 46),
			BackgroundColor3 = color,
			Visible = false,
			Parent = root,
		}, { UI.corner(12), UI.stroke(Color3.new(0, 0, 0), 2, 0.6) })
		local label = UI.label({ Size = UDim2.fromScale(1, 1), TextStrokeTransparency = 0.5, Parent = frame })
		UI.create("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6), Parent = label })
		return frame, label
	end

	local carryFrame, carryLabel = banner("Carrying", -176, Color3.fromRGB(240, 140, 30))
	local robbedFrame, robbedLabel = banner("Robbed", -230, Color3.fromRGB(220, 40, 40))

	local function updateCarry()
		local carrying = player:GetAttribute("Carrying")
		carryFrame.Visible = carrying ~= nil
		if carrying then
			carryLabel.Text = "Carrying " .. Config.getBlobDisplayName(carrying) .. "! Follow the arrow home!"
		end
	end
	player:GetAttributeChangedSignal("Carrying"):Connect(updateCarry)
	updateCarry()

	-- Red flashing screen edges (its own ScreenGui so it covers the whole screen)
	local alarmGui = UI.create("ScreenGui", {
		Name = "Alarm",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 0,
		Enabled = false,
		Parent = player:WaitForChild("PlayerGui"),
	})
	local edges = {
		{ size = UDim2.new(1, 0, 0, 90), position = UDim2.fromScale(0, 0), anchor = Vector2.new(0, 0), rotation = 90 },
		{ size = UDim2.new(1, 0, 0, 90), position = UDim2.fromScale(0, 1), anchor = Vector2.new(0, 1), rotation = -90 },
		{ size = UDim2.new(0, 90, 1, 0), position = UDim2.fromScale(0, 0), anchor = Vector2.new(0, 0), rotation = 0 },
		{ size = UDim2.new(0, 90, 1, 0), position = UDim2.fromScale(1, 0), anchor = Vector2.new(1, 0), rotation = 180 },
	}
	for _, edge in edges do
		UI.create("Frame", {
			Size = edge.size,
			Position = edge.position,
			AnchorPoint = edge.anchor,
			BackgroundColor3 = Color3.fromRGB(255, 0, 0),
			BorderSizePixel = 0,
			Parent = alarmGui,
		}, {
			UI.create("UIGradient", {
				Rotation = edge.rotation,
				Transparency = NumberSequence.new(0.35, 1),
			}),
		})
	end

	local alarmToken = 0
	local function updateRobbed()
		local thiefName = player:GetAttribute("RobbedBy")
		robbedFrame.Visible = thiefName ~= nil
		alarmToken += 1
		local token = alarmToken
		if not thiefName then
			alarmGui.Enabled = false
			return
		end
		robbedLabel.Text = "THIEF! " .. tostring(thiefName) .. " is stealing your blob! Bonk them!"
		task.spawn(function()
			local on = true
			while token == alarmToken do
				alarmGui.Enabled = on
				if on then
					Sounds.play("Alarm")
				end
				on = not on
				task.wait(0.35)
			end
		end)
	end
	player:GetAttributeChangedSignal("RobbedBy"):Connect(updateRobbed)
	updateRobbed()
end

--------------------------------------------------------------------------------
-- Tutorial bar
--------------------------------------------------------------------------------
local function buildTutorial(root: Frame)
	local frame = UI.create("Frame", {
		Name = "Tutorial",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -110),
		Size = UDim2.fromOffset(620, 56),
		BackgroundColor3 = Theme.Blue,
		Visible = false,
		Parent = root,
	}, { UI.corner(14), UI.stroke(Color3.new(1, 1, 1), 3, 0.3) })
	local label = UI.label({ Size = UDim2.fromScale(1, 1), TextStrokeTransparency = 0.5, Parent = frame })
	UI.create("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14), PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8), Parent = label })
	local scale = UI.create("UIScale", { Parent = frame })

	local function update()
		local text = TUTORIAL_TEXT[player:GetAttribute("Tutorial") or 0]
		frame.Visible = text ~= nil
		if text and label.Text ~= text then
			label.Text = text
			scale.Scale = 0.8
			UI.tween(scale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
		end
	end
	player:GetAttributeChangedSignal("Tutorial"):Connect(update)
	update()
end

--------------------------------------------------------------------------------
-- Pop-ups and celebrations
--------------------------------------------------------------------------------
local function buildPopups()
	local _, root = UI.screen("Popups", 20)
	local queue: { { string } } = {}
	local showing = false

	local function showNext()
		if showing or #queue == 0 then
			return
		end
		showing = true
		local item = table.remove(queue, 1) :: { string }
		local frame = UI.create("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.45),
			Size = UDim2.fromOffset(420, 230),
			BackgroundColor3 = Theme.Panel,
			Parent = root,
		}, { UI.corner(20), UI.stroke(Theme.Gold, 3, 0.1) })
		local scale = UI.create("UIScale", { Scale = 0.6, Parent = frame })
		UI.label({ Position = UDim2.fromOffset(20, 16), Size = UDim2.new(1, -40, 0, 46), Text = item[1], TextColor3 = Theme.Gold, Parent = frame })
		UI.label({ Font = UI.BodyFont, Position = UDim2.fromOffset(24, 70), Size = UDim2.new(1, -48, 0, 70), Text = item[2], TextWrapped = true, TextColor3 = Theme.Text, Parent = frame })
		local ok = UI.button("AWESOME!", Theme.Green, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -18), Size = UDim2.fromOffset(200, 54), Parent = frame })
		UI.tween(scale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
		Sounds.play("Hype")
		ok.Activated:Connect(function()
			frame:Destroy()
			showing = false
			showNext()
		end)
	end

	ClientNet.on("Popup", function(title: string, body: string)
		table.insert(queue, { tostring(title), tostring(body) })
		showNext()
	end)

	ClientNet.on("Celebrate", function(text: string)
		Sounds.play("Rebirth")
		local big = UI.label({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.35),
			Size = UDim2.fromOffset(700, 120),
			Text = tostring(text),
			TextColor3 = Theme.Gold,
			TextStrokeTransparency = 0,
			Parent = root,
		})
		local scale = UI.create("UIScale", { Scale = 0.3, Parent = big })
		UI.tween(scale, 0.5, { Scale = 1 }, Enum.EasingStyle.Back)

		local colors = { Theme.Gold, Theme.Pink, Theme.Blue, Theme.Good, Theme.Purple }
		for _ = 1, 70 do
			local piece = UI.create("Frame", {
				Size = UDim2.fromOffset(math.random(8, 14), math.random(12, 22)),
				Position = UDim2.new(math.random(), 0, 0, -30),
				Rotation = math.random(0, 360),
				BackgroundColor3 = colors[math.random(1, #colors)],
				BorderSizePixel = 0,
				Parent = root,
			})
			local fall = math.random(18, 32) / 10
			UI.tween(piece, fall, {
				Position = UDim2.new(piece.Position.X.Scale + (math.random() - 0.5) * 0.2, 0, 1, 40),
				Rotation = piece.Rotation + math.random(180, 720),
			}, Enum.EasingStyle.Sine)
			task.delay(fall, function()
				piece:Destroy()
			end)
		end
		task.delay(2.5, function()
			UI.tween(big, 0.4, { TextTransparency = 1, TextStrokeTransparency = 1 })
			task.wait(0.4)
			big:Destroy()
		end)
	end)
end

function Hud.start()
	buildPopups() -- registers effect handlers first
	local _, root = UI.screen("HUD", 1)
	buildCash(root)
	buildToasts(root)
	buildTimers(root)
	buildBanners(root)
	buildTutorial(root)
end

return Hud
