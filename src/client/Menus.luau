-- Menus: the buttons on the left (Shop, Index, Rebirth, Codes, Gift) and their windows.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local ClientNet = require(script.Parent.ClientNet)
local UI = require(script.Parent.UI)

local player = Players.LocalPlayer
local Theme = UI.Theme

local Menus = {}

local panels: { [string]: Frame } = {}
local refreshers: { [string]: () -> () } = {}

local function closeAll()
	for _, panel in panels do
		panel.Visible = false
	end
end

local function togglePanel(name: string)
	local panel = panels[name]
	if not panel then
		return
	end
	local open = not panel.Visible
	closeAll()
	if open then
		panel.Visible = true
		local refresh = refreshers[name]
		if refresh then
			refresh()
		end
		local scale = panel:FindFirstChild("PopScale") :: UIScale?
		if scale then
			scale.Scale = 0.85
			UI.tween(scale, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
		end
	end
end

-- A window with a title, a close button and a content area. Returns the content frame.
local function makePanel(root: Frame, name: string, title: string, color: Color3, height: number?): Frame
	local panel = UI.create("Frame", {
		Name = name .. "Panel",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(500, height or 430),
		BackgroundColor3 = Theme.Panel,
		Visible = false,
		Parent = root,
	}, {
		UI.corner(20),
		UI.stroke(color, 3, 0.2),
		UI.create("UIScale", { Name = "PopScale" }),
	})
	UI.label({ Name = "Title", Position = UDim2.fromOffset(22, 12), Size = UDim2.new(1, -100, 0, 40), Text = title, TextColor3 = color, TextXAlignment = Enum.TextXAlignment.Left, Parent = panel })
	UI.create("Frame", { Name = "Divider", Position = UDim2.fromOffset(20, 58), Size = UDim2.new(1, -40, 0, 3), BackgroundColor3 = color, BorderSizePixel = 0, Parent = panel }, { UI.corner(2) })
	local close = UI.button("X", Theme.Bad, { Name = "Close", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 12), Size = UDim2.fromOffset(42, 42), Parent = panel })
	close.Activated:Connect(closeAll)
	local content = UI.create("Frame", { Name = "Content", Position = UDim2.fromOffset(20, 72), Size = UDim2.new(1, -40, 1, -88), BackgroundTransparency = 1, Parent = panel })
	panels[name] = panel
	return content
end

local function scrollingList(parent: Instance, props: { [string]: any }?): ScrollingFrame
	local merged: { [string]: any } = {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 6,
		Parent = parent,
	}
	if props then
		for key, value in props do
			merged[key] = value
		end
	end
	return UI.create("ScrollingFrame", merged)
end

local function ownsPass(key: string): boolean
	local passes = player:GetAttribute("Passes") or ""
	return string.find("," .. passes .. ",", "," .. key .. ",", 1, true) ~= nil
end

--------------------------------------------------------------------------------
-- Shop
--------------------------------------------------------------------------------
local function buildShop(root: Frame)
	local content = makePanel(root, "Shop", "SHOP", Theme.Gold)
	local list = scrollingList(content)
	UI.create("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })

	local rows = {}
	local function addRow(order: number, title: string, description: string, color: Color3, isPass: boolean, key: string, id: number)
		local row = UI.create("Frame", { LayoutOrder = order, Size = UDim2.new(1, -10, 0, 72), BackgroundColor3 = Theme.PanelLight, Parent = list }, { UI.corner(12) })
		UI.label({ Position = UDim2.fromOffset(14, 8), Size = UDim2.new(1, -150, 0, 28), Text = title, TextColor3 = color, TextXAlignment = Enum.TextXAlignment.Left, Parent = row })
		UI.label({ Font = UI.BodyFont, Position = UDim2.fromOffset(14, 38), Size = UDim2.new(1, -150, 0, 22), Text = description, TextColor3 = Theme.SubText, TextXAlignment = Enum.TextXAlignment.Left, Parent = row })
		local button = UI.button("BUY", Theme.Green, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(112, 46), Parent = row })
		button.Activated:Connect(function()
			if id <= 0 then
				return
			end
			if isPass then
				if not ownsPass(key) then
					MarketplaceService:PromptGamePassPurchase(player, id)
				end
			else
				MarketplaceService:PromptProductPurchase(player, id)
			end
		end)
		table.insert(rows, { button = button, isPass = isPass, key = key, id = id })
	end

	for i, key in Config.GamePassOrder do
		local pass = Config.GamePasses[key]
		if pass then
			addRow(i, pass.label, pass.description, Theme.Blue, true, key, pass.id)
		end
	end
	for i, product in Config.Products do
		addRow(100 + i, product.label, product.description, Theme.Gold, false, product.key, product.id)
	end

	local function refresh()
		for _, row in rows do
			if row.id <= 0 then
				UI.setButton(row.button, "SOON", Theme.Gray)
			elseif row.isPass and ownsPass(row.key) then
				UI.setButton(row.button, "OWNED", Theme.Gray)
			else
				UI.setButton(row.button, "BUY", Theme.Green)
			end
		end
	end
	refreshers.Shop = refresh
	player:GetAttributeChangedSignal("Passes"):Connect(refresh)
	refresh()
end

--------------------------------------------------------------------------------
-- Index (collection book)
--------------------------------------------------------------------------------
local VARIANTS = { { name = nil, letter = "N", color = Color3.fromRGB(235, 235, 235) } }
for _, mutation in Config.Mutations do
	table.insert(VARIANTS, { name = mutation.name, letter = string.sub(mutation.name, 1, 1), color = mutation.color })
end

local function buildIndex(root: Frame)
	local content = makePanel(root, "Index", "INDEX", Theme.Blue, 460)
	local summary = UI.label({ Font = UI.BodyFont, Size = UDim2.new(1, 0, 0, 24), TextColor3 = Theme.SubText, TextXAlignment = Enum.TextXAlignment.Left, Parent = content })
	local grid = scrollingList(content, { Position = UDim2.fromOffset(0, 32), Size = UDim2.new(1, 0, 1, -32) })
	UI.create("UIGridLayout", { CellSize = UDim2.fromOffset(140, 112), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = grid })

	local cards = {}
	for i, blob in Config.Blobs do
		local rarity = Config.RarityByName[blob.rarity]
		local card = UI.create("Frame", { LayoutOrder = i, BackgroundColor3 = Theme.PanelLight, Parent = grid }, { UI.corner(12) })
		UI.create("Frame", { Size = UDim2.new(1, 0, 0, 6), BackgroundColor3 = rarity.color, BorderSizePixel = 0, Parent = card }, { UI.corner(3) })
		local name = UI.label({ Position = UDim2.fromOffset(8, 12), Size = UDim2.new(1, -16, 0, 26), Parent = card })
		UI.label({ Font = UI.BodyFont, Position = UDim2.fromOffset(8, 40), Size = UDim2.new(1, -16, 0, 16), Text = string.upper(blob.rarity), TextColor3 = rarity.color, Parent = card })
		local dots = UI.create("Frame", { Position = UDim2.new(0, 8, 1, -38), Size = UDim2.new(1, -16, 0, 28), BackgroundTransparency = 1, Parent = card }, {
			UI.create("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				Padding = UDim.new(0, 6),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
		})
		local dotList = {}
		for v, variant in VARIANTS do
			local dot = UI.create("Frame", { LayoutOrder = v, Size = UDim2.fromOffset(26, 26), Parent = dots }, { UI.corner(13) })
			local letter = UI.label({ Size = UDim2.fromScale(1, 1), Text = variant.letter, Parent = dot })
			UI.create("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4), Parent = letter })
			dotList[v] = { frame = dot, label = letter, variant = variant }
		end
		cards[i] = { blob = blob, name = name, dots = dotList }
	end

	local function refresh()
		local found: { [string]: boolean } = {}
		local count = 0
		for _, key in string.split(player:GetAttribute("Index") or "", ",") do
			if key ~= "" and not found[key] then
				found[key] = true
				count += 1
			end
		end
		for _, card in cards do
			local anyFound = false
			for _, dot in card.dots do
				local key = Config.makeBlobKey(card.blob.id, dot.variant.name)
				local has = found[key] == true
				anyFound = anyFound or has
				dot.frame.BackgroundColor3 = if has then dot.variant.color else Theme.Dark
				dot.label.TextColor3 = if has then Theme.Dark else Theme.Muted
			end
			card.name.Text = if anyFound then card.blob.id else "???"
			card.name.TextColor3 = if anyFound then Theme.Text else Theme.Muted
		end
		summary.Text = ("Discovered %d / %d   |   Income bonus +%d%%"):format(count, Config.IndexTotal, math.floor(count * Config.IndexBonusPerEntry * 100 + 0.5))
	end
	refreshers.Index = refresh
	player:GetAttributeChangedSignal("Index"):Connect(refresh)
	refresh()
end

--------------------------------------------------------------------------------
-- Rebirth
--------------------------------------------------------------------------------
local function buildRebirth(root: Frame)
	local content = makePanel(root, "Rebirth", "REBIRTH", Theme.Purple, 420)
	local countLabel = UI.label({ Size = UDim2.new(1, 0, 0, 34), Parent = content })
	local multiplierLabel = UI.label({ Font = UI.BodyFont, Position = UDim2.fromOffset(0, 44), Size = UDim2.new(1, 0, 0, 24), TextColor3 = Theme.Good, Parent = content })
	local costLabel = UI.label({ Font = UI.BodyFont, Position = UDim2.fromOffset(0, 74), Size = UDim2.new(1, 0, 0, 22), TextColor3 = Theme.SubText, Parent = content })
	local bar = UI.create("Frame", { Position = UDim2.fromOffset(0, 108), Size = UDim2.new(1, 0, 0, 32), BackgroundColor3 = Theme.Dark, Parent = content }, { UI.corner(16) })
	local fill = UI.create("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Theme.Purple, BorderSizePixel = 0, Parent = bar }, { UI.corner(16) })
	local barText = UI.label({ Size = UDim2.fromScale(1, 1), ZIndex = 2, TextStrokeTransparency = 0.4, Parent = bar })
	UI.create("UIPadding", { PaddingTop = UDim.new(0, 5), PaddingBottom = UDim.new(0, 5), Parent = barText })
	local note = UI.label({ Font = UI.BodyFont, Position = UDim2.fromOffset(0, 152), Size = UDim2.new(1, 0, 0, 48), TextWrapped = true, TextColor3 = Theme.SubText, Parent = content })
	local NOTE_TEXT = "Rebirthing resets your cash and blobs.\nYour pads, Index and gamepasses stay!"
	note.Text = NOTE_TEXT
	local button = UI.button("REBIRTH", Theme.Purple, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -6), Size = UDim2.fromOffset(250, 62), Parent = content })

	local function refresh()
		local rebirths = player:GetAttribute("Rebirths") or 0
		local cash = player:GetAttribute("Cash") or 0
		local cost = Config.getRebirthCost(rebirths)
		countLabel.Text = ("You have rebirthed %d time%s"):format(rebirths, if rebirths == 1 then "" else "s")
		multiplierLabel.Text = "Rebirth income bonus: " .. Config.formatMultiplier(Config.getRebirthMultiplier(rebirths)) .. "  ->  " .. Config.formatMultiplier(Config.getRebirthMultiplier(rebirths + 1))
		costLabel.Text = "Cost: " .. Config.formatCash(cost)
		fill.Size = UDim2.fromScale(math.clamp(cash / cost, 0, 1), 1)
		barText.Text = Config.formatCash(cash) .. " / " .. Config.formatCash(cost)
		UI.setButton(button, "REBIRTH", if cash >= cost then Theme.Purple else Theme.Gray)
	end
	refreshers.Rebirth = refresh
	local panel = panels.Rebirth
	player:GetAttributeChangedSignal("Cash"):Connect(function()
		if panel.Visible then
			refresh()
		end
	end)
	player:GetAttributeChangedSignal("Rebirths"):Connect(refresh)

	local busy = false
	button.Activated:Connect(function()
		if busy then
			return
		end
		busy = true
		local ok, message = ClientNet.request("Rebirth")
		busy = false
		if ok then
			closeAll()
		else
			note.Text = message or "You can't rebirth yet."
			note.TextColor3 = Theme.Bad
			task.delay(3, function()
				note.Text = NOTE_TEXT
				note.TextColor3 = Theme.SubText
			end)
		end
	end)
	refresh()
end

--------------------------------------------------------------------------------
-- Codes
--------------------------------------------------------------------------------
local function buildCodes(root: Frame)
	local content = makePanel(root, "Codes", "CODES", Theme.Green, 330)
	UI.label({ Font = UI.BodyFont, Size = UDim2.new(1, 0, 0, 24), Text = "Got a code? Type it in for free cash!", TextColor3 = Theme.SubText, Parent = content })
	local box = UI.create("TextBox", {
		Position = UDim2.fromOffset(0, 36),
		Size = UDim2.new(1, 0, 0, 56),
		BackgroundColor3 = Theme.Dark,
		Font = UI.Font,
		PlaceholderText = "Enter code...",
		PlaceholderColor3 = Theme.Muted,
		Text = "",
		TextColor3 = Theme.Text,
		TextScaled = true,
		ClearTextOnFocus = false,
		Parent = content,
	}, {
		UI.corner(12),
		UI.padding(10),
		UI.stroke(Theme.Green, 2, 0.4),
		UI.create("UITextSizeConstraint", { MaxTextSize = 28 }),
	})
	local result = UI.label({ Font = UI.BodyFont, Position = UDim2.fromOffset(0, 102), Size = UDim2.new(1, 0, 0, 26), Parent = content })
	local button = UI.button("REDEEM", Theme.Green, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -6), Size = UDim2.fromOffset(220, 58), Parent = content })

	local busy = false
	local function redeem()
		local code = box.Text
		if busy or code:gsub("%s", "") == "" then
			return
		end
		busy = true
		result.Text = "Checking..."
		result.TextColor3 = Theme.SubText
		local ok, message = ClientNet.request("RedeemCode", code)
		busy = false
		result.Text = message or (if ok then "Redeemed!" else "That didn't work.")
		result.TextColor3 = if ok then Theme.Good else Theme.Bad
		if ok then
			box.Text = ""
		end
	end
	button.Activated:Connect(redeem)
	box.FocusLost:Connect(function(enterPressed)
		if enterPressed then
			redeem()
		end
	end)
end

--------------------------------------------------------------------------------
-- Left-side buttons + free gift
--------------------------------------------------------------------------------
local function buildButtons(root: Frame)
	local column = UI.create("Frame", {
		Name = "MenuButtons",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 12, 0.55, 0),
		Size = UDim2.fromOffset(80, 400),
		BackgroundTransparency = 1,
		Parent = root,
	}, {
		UI.create("UIListLayout", {
			Padding = UDim.new(0, 8),
			SortOrder = Enum.SortOrder.LayoutOrder,
			VerticalAlignment = Enum.VerticalAlignment.Center,
		}),
	})

	local items = {
		{ panel = "Shop", icon = "🛒", caption = "SHOP", color = Theme.Gold },
		{ panel = "Index", icon = "📖", caption = "INDEX", color = Theme.Blue },
		{ panel = "Rebirth", icon = "🌀", caption = "REBIRTH", color = Theme.Purple },
		{ panel = "Codes", icon = "🎫", caption = "CODES", color = Theme.Green },
	}
	for i, item in items do
		local button = UI.iconButton(item.icon, item.caption, item.color, { LayoutOrder = i, Size = UDim2.fromOffset(76, 70), Parent = column })
		button.Activated:Connect(function()
			togglePanel(item.panel)
		end)
	end

	local gift = UI.iconButton("🎁", "GIFT", Theme.Pink, { LayoutOrder = 10, Size = UDim2.fromOffset(76, 70), Parent = column })
	local giftIcon = gift:FindFirstChild("Icon") :: TextLabel
	local giftCaption = gift:FindFirstChild("Caption") :: TextLabel
	local busy = false
	gift.Activated:Connect(function()
		local readyAt = player:GetAttribute("GiftReadyAt")
		if busy or not readyAt or workspace:GetServerTimeNow() < readyAt then
			return
		end
		busy = true
		ClientNet.request("ClaimGift")
		busy = false
	end)
	RunService.RenderStepped:Connect(function()
		local readyAt = player:GetAttribute("GiftReadyAt")
		local left = if readyAt then readyAt - workspace:GetServerTimeNow() else nil
		if left and left <= 0 then
			giftCaption.Text = "CLAIM!"
			giftIcon.Rotation = math.sin(os.clock() * 10) * 12
		else
			giftCaption.Text = if left then Config.formatTime(left) else "GIFT"
			giftIcon.Rotation = 0
		end
	end)
end

function Menus.start()
	local _, root = UI.screen("Menus", 5)
	buildShop(root)
	buildIndex(root)
	buildRebirth(root)
	buildCodes(root)
	buildButtons(root)
end

return Menus
