-- The 💎 Store: Robux game passes and boosts. Also shows the 2x Cash boost timer.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Store = require(ReplicatedStorage:WaitForChild("Store"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local player = Players.LocalPlayer
local FONT = Enum.Font.FredokaOne

local function new(class, props, parent)
	local i = Instance.new(class)
	for k, v in pairs(props) do i[k] = v end
	i.Parent = parent
	return i
end
local function round(inst, r) new("UICorner", { CornerRadius = UDim.new(0, r or 12) }, inst) end
local function stroke(inst, t) new("UIStroke", { Thickness = t or 3, Color = Color3.fromRGB(30,30,40), ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, inst) end

local pg = player:WaitForChild("PlayerGui")
local hud = pg:WaitForChild("ToiletHUD")
local gui = new("ScreenGui", { Name = "StoreGui", ResetOnSpawn = false, DisplayOrder = 6 }, pg)
local openEvent = pg:FindFirstChild("OpenStore") or new("BindableEvent", { Name = "OpenStore" }, pg)

-- left side button, under Upgrades
local storeBtn = new("TextButton", { Name = "StoreButton", Size = UDim2.fromOffset(150, 56), Position = UDim2.new(0, 12, 0.5, 38), BackgroundColor3 = Color3.fromRGB(120,80,230), Font = FONT, TextScaled = true, Text = "💎 Store", TextColor3 = Color3.new(1,1,1) }, hud)
round(storeBtn, 14); stroke(storeBtn)
new("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8) }, storeBtn)

-- 2x boost timer chip
local boostChip = new("TextLabel", { Size = UDim2.fromOffset(150, 34), Position = UDim2.new(0, 12, 0.5, 102), BackgroundColor3 = Color3.fromRGB(255,220,70), Font = FONT, TextScaled = true, Text = "", TextColor3 = Color3.fromRGB(80,60,0), Visible = false }, hud)
round(boostChip, 10); stroke(boostChip, 2)
task.spawn(function()
	while true do
		local left = (player:GetAttribute("BoostUntil") or 0) - workspace:GetServerTimeNow()
		boostChip.Visible = left > 0
		if left > 0 then boostChip.Text = string.format("⚡ 2× %d:%02d", left // 60, left % 60) end
		task.wait(1)
	end
end)

------------------------------------------------------------------ window
local win = new("Frame", { Size = UDim2.new(0.9, 0, 0.82, 0), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.53, 0), BackgroundColor3 = Color3.fromRGB(245,240,255), Visible = false }, gui)
round(win, 18); stroke(win, 4)
new("UISizeConstraint", { MaxSize = Vector2.new(780, 540) }, win)
new("TextLabel", { Size = UDim2.new(1, -80, 0, 46), Position = UDim2.fromOffset(16, 8), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, Text = "💎 Store", TextColor3 = Color3.fromRGB(110,60,210) }, win)
local close = new("TextButton", { Size = UDim2.fromOffset(46, 46), Position = UDim2.new(1, -56, 0, 8), BackgroundColor3 = Color3.fromRGB(235,80,70), Font = FONT, TextScaled = true, Text = "X", TextColor3 = Color3.new(1,1,1) }, win)
round(close, 12); stroke(close, 2)
close.Activated:Connect(function() win.Visible = false end)

local tabs = new("Frame", { Size = UDim2.new(1, -24, 0, 44), Position = UDim2.fromOffset(12, 60), BackgroundTransparency = 1 }, win)
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8) }, tabs)
local grid = new("ScrollingFrame", { Size = UDim2.new(1, -24, 1, -118), Position = UDim2.fromOffset(12, 110), BackgroundTransparency = 1, ScrollBarThickness = 8, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new() }, win)
new("UIGridLayout", { CellSize = UDim2.fromOffset(176, 200), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder }, grid)

local current = "Passes"
local tabButtons = {}
local packCash = {}
local prices = {} -- real Robux prices, once loaded
local highlight = nil
local render -- defined below

local function priceOf(item, isPass: boolean): number
	if item.id == 0 then return item.robux end
	local key = (isPass and "p" or "d") .. item.id
	if prices[key] == nil then
		prices[key] = false
		task.spawn(function()
			local ok, info = pcall(function()
				return MarketplaceService:GetProductInfo(item.id, isPass and Enum.InfoType.GamePass or Enum.InfoType.Product)
			end)
			if ok and info and info.PriceInRobux then
				prices[key] = info.PriceInRobux
				if win.Visible then render() end
			end
		end)
	end
	return prices[key] or item.robux
end

local function buy(item, isPass: boolean)
	if item.id ~= 0 then
		if isPass then
			MarketplaceService:PromptGamePassPurchase(player, item.id)
		else
			MarketplaceService:PromptProductPurchase(player, item.id)
		end
	elseif RunService:IsStudio() then
		Remotes.Store:FireServer("test", item.key) -- free test purchase, Studio only
	end
end

render = function()
	for _, ch in ipairs(grid:GetChildren()) do if ch:IsA("Frame") then ch:Destroy() end end
	for name, b in pairs(tabButtons) do
		b.BackgroundColor3 = name == current and Color3.fromRGB(120,80,230) or Color3.fromRGB(175,170,195)
	end
	local isPass = current == "Passes"
	local list = isPass and Store.PASSES or Store.PRODUCTS
	for i, item in ipairs(list) do
		local owned = isPass and player:GetAttribute("Pass_" .. item.key) == true
		local card = new("Frame", { BackgroundColor3 = item.key == highlight and Color3.fromRGB(255,245,200) or Color3.new(1,1,1), LayoutOrder = i }, grid)
		round(card); stroke(card, item.key == highlight and 4 or 2)
		new("TextLabel", { Size = UDim2.new(1, -12, 0, 50), Position = UDim2.fromOffset(6, 4), BackgroundTransparency = 1, Font = FONT, TextScaled = true, Text = item.icon, TextColor3 = Color3.new(1,1,1) }, card)
		new("TextLabel", { Size = UDim2.new(1, -12, 0, 26), Position = UDim2.fromOffset(6, 56), BackgroundTransparency = 1, Font = FONT, TextScaled = true, Text = item.name, TextColor3 = Color3.fromRGB(40,40,60) }, card)
		local desc = item.desc
		if item.pays and packCash[item.key] then desc = "Get " .. Config.money(packCash[item.key]) .. " right now." end
		new("TextLabel", { Size = UDim2.new(1, -14, 0, 62), Position = UDim2.fromOffset(7, 84), BackgroundTransparency = 1, Font = Enum.Font.GothamMedium, TextScaled = true, TextWrapped = true, Text = desc, TextColor3 = Color3.fromRGB(100,100,115) }, card)
		local text, color
		if owned then
			text, color = "Owned ✔", Color3.fromRGB(120,120,200)
		elseif item.id == 0 and not RunService:IsStudio() then
			text, color = "Soon!", Color3.fromRGB(150,150,160)
		else
			text, color = " " .. priceOf(item, isPass), Color3.fromRGB(60,180,90)
		end
		local btn = new("TextButton", { Size = UDim2.new(1, -12, 0, 40), Position = UDim2.new(0, 6, 1, -46), BackgroundColor3 = color, Font = FONT, TextScaled = true, Text = text, TextColor3 = Color3.new(1,1,1) }, card)
		round(btn, 10); stroke(btn, 2)
		new("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }, btn)
		if not owned then btn.Activated:Connect(function() buy(item, isPass) end) end
	end
end

for _, t in ipairs({ { "Passes", "⭐ Passes" }, { "Boosts", "⚡ Boosts & Cash" } }) do
	local b = new("TextButton", { Size = UDim2.fromOffset(190, 44), BackgroundColor3 = Color3.fromRGB(175,170,195), Font = FONT, TextScaled = true, Text = t[2], TextColor3 = Color3.new(1,1,1) }, tabs)
	round(b, 10); stroke(b, 2)
	new("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }, b)
	tabButtons[t[1]] = b
	b.Activated:Connect(function() current = t[1]; render() end)
end

local function open(key)
	-- close the other menus so nothing overlaps
	local board = hud:FindFirstChild("Board")
	if board then board.Visible = false end
	highlight = key
	if key and Store.PRODUCT_BY_KEY[key] then current = "Boosts" elseif key then current = "Passes" end
	Remotes.Store:FireServer("info")
	render()
	win.Visible = true
end

storeBtn.Activated:Connect(function()
	if win.Visible then win.Visible = false else open(nil) end
end)
openEvent.Event:Connect(open)

Remotes.Store.OnClientEvent:Connect(function(kind, data)
	if kind == "info" then
		packCash = data or {}
		if win.Visible then render() end
	end
end)

-- refresh "Owned" buttons the moment a pass arrives
player.AttributeChanged:Connect(function(name)
	if string.sub(name, 1, 5) == "Pass_" and win.Visible then render() end
end)
