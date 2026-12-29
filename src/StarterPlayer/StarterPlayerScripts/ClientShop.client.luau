-- Loo Mart shop window: tabs for Decor, Toilet, Door, Walls and Floor.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProximityPromptService = game:GetService("ProximityPromptService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Catalog = require(ReplicatedStorage:WaitForChild("Catalog"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local Items = ReplicatedStorage:WaitForChild("Items")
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

local gui = new("ScreenGui", { Name = "LooMartGui", ResetOnSpawn = false, DisplayOrder = 5 }, player:WaitForChild("PlayerGui"))
local win = new("Frame", { Size = UDim2.new(0.9, 0, 0.8, 0), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.53, 0), BackgroundColor3 = Color3.fromRGB(245,250,255), Visible = false }, gui)
round(win, 18); stroke(win, 4)
new("UISizeConstraint", { MaxSize = Vector2.new(760, 520) }, win)
new("TextLabel", { Size = UDim2.new(1, -80, 0, 46), Position = UDim2.fromOffset(16, 8), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, Text = "🧻 Loo Mart", TextColor3 = Color3.fromRGB(50,110,200) }, win)
local cashLbl = new("TextLabel", { Size = UDim2.fromOffset(160, 34), Position = UDim2.new(1, -230, 0, 14), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Right, Text = "", TextColor3 = Color3.fromRGB(40,150,60) }, win)
local close = new("TextButton", { Size = UDim2.fromOffset(46, 46), Position = UDim2.new(1, -56, 0, 8), BackgroundColor3 = Color3.fromRGB(235,80,70), Font = FONT, TextScaled = true, Text = "X", TextColor3 = Color3.new(1,1,1) }, win)
round(close, 12); stroke(close, 2)
close.Activated:Connect(function() win.Visible = false end)

local tabs = new("Frame", { Size = UDim2.new(1, -24, 0, 44), Position = UDim2.fromOffset(12, 60), BackgroundTransparency = 1 }, win)
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6) }, tabs)
local grid = new("ScrollingFrame", { Size = UDim2.new(1, -24, 1, -118), Position = UDim2.fromOffset(12, 110), BackgroundTransparency = 1, ScrollBarThickness = 8, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new() }, win)
new("UIGridLayout", { CellSize = UDim2.fromOffset(160, 190), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder }, grid)

local Store = require(ReplicatedStorage:WaitForChild("Store"))
local function hasPass(key) return player:GetAttribute("Pass_" .. key) == true end
-- opens the Robux store (ClientStore listens to this)
local function openStore(key)
	win.Visible = false
	local ev = player.PlayerGui:FindFirstChild("OpenStore")
	if ev then ev:Fire(key) end
end

local current = "Decor"
local data = nil
local NAMES = { Decor = "🪴 Decor", Toilet = "🚽 Toilets", Door = "🚪 Doors", Walls = "🧱 Walls", Floor = "🟫 Floors" }
local tabButtons = {}

local function placedCount(id)
	local slot = player:GetAttribute("PlotSlot")
	local plot = slot and workspace.Plots:FindFirstChild("Plot" .. slot)
	local folder = plot and plot:FindFirstChild("Decor")
	local n = 0
	if folder then for _, m in ipairs(folder:GetChildren()) do if m:GetAttribute("ItemId") == id then n += 1 end end end
	return n
end

local function isEquipped(item)
	if not data then return false end
	if item.cat == "Walls" or item.cat == "Floor" then return data.designs[item.cat] == item.id end
	local t = data.designs[item.cat]
	local any = false
	for _, v in pairs(t) do
		any = true
		if v ~= item.id then return false end
	end
	return any or item.id == Catalog.DEFAULTS[item.cat]
end

local function preview(card, item)
	if item.cat == "Decor" then
		local vp = new("ViewportFrame", { Size = UDim2.new(1, -12, 0, 96), Position = UDim2.fromOffset(6, 6), BackgroundColor3 = Color3.fromRGB(225,235,245), Ambient = Color3.fromRGB(200,200,200), LightDirection = Vector3.new(-1,-2,-1) }, card)
		round(vp, 10)
		local src = Items:FindFirstChild(item.model)
		if src then
			local m = src:Clone()
			m.Parent = vp
			local cf, size = m:GetBoundingBox()
			local r = math.max(size.X, size.Y, size.Z)
			local cam = new("Camera", { FieldOfView = 40 }, vp)
			cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(r * 0.9, r * 0.6, -r * 1.3), cf.Position)
			vp.CurrentCamera = cam
		end
	else
		local color = item.color or (item.scheme and item.scheme.porc) or Color3.new(1,1,1)
		local sw = new("Frame", { Size = UDim2.new(1, -12, 0, 96), Position = UDim2.fromOffset(6, 6), BackgroundColor3 = color }, card)
		round(sw, 10)
		if item.scheme then
			local seat = new("Frame", { Size = UDim2.fromScale(0.5, 0.35), Position = UDim2.fromScale(0.25, 0.32), BackgroundColor3 = item.scheme.seat }, sw)
			round(seat, 40)
			new("TextLabel", { Size = UDim2.fromScale(1, 0.3), Position = UDim2.fromScale(0, 0.02), BackgroundTransparency = 1, Font = FONT, TextScaled = true, Text = "🚽", TextColor3 = Color3.new(1,1,1) }, sw)
		end
	end
end

local function render()
	for _, ch in ipairs(grid:GetChildren()) do if ch:IsA("Frame") then ch:Destroy() end end
	for cat, b in pairs(tabButtons) do
		b.BackgroundColor3 = cat == current and Color3.fromRGB(70,140,220) or Color3.fromRGB(170,180,195)
	end
	if not data then return end
	cashLbl.Text = "💰 " .. Config.money(player:GetAttribute("Cash") or data.cash)
	local cash = player:GetAttribute("Cash") or data.cash
	for _, item in ipairs(Catalog.list) do
		if item.cat == current then
			local card = new("Frame", { BackgroundColor3 = Color3.new(1,1,1), LayoutOrder = item.order }, grid)
			round(card); stroke(card, 2)
			preview(card, item)
			new("TextLabel", { Size = UDim2.new(1, -12, 0, 26), Position = UDim2.fromOffset(6, 104), BackgroundTransparency = 1, Font = FONT, TextScaled = true, Text = item.name, TextColor3 = Color3.fromRGB(40,40,60) }, card)
			local sub = ""
			if item.cat == "Decor" then
				local owned = data.inventory[item.id] or 0
				sub = string.format("Owned %d (%d placed) • +%.2f⭐", owned, placedCount(item.id), item.stars or 0)
			end
			local subLabel = new("TextLabel", { Size = UDim2.new(1, -12, 0, 16), Position = UDim2.fromOffset(6, 130), BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextScaled = true, Text = sub, TextColor3 = Color3.fromRGB(110,110,120) }, card)
			if item.reward then subLabel.Text = "🎁 Flush " .. item.reward .. " reward" end
			local pass = item.pass and Store.PASS_BY_KEY[item.pass]
			local passOwned = item.pass and player:GetAttribute("Pass_" .. item.pass) == true
			if pass and item.cat ~= "Decor" then subLabel.Text = "💎 " .. pass.name end
			local ownedDesign = item.cat ~= "Decor" and Catalog.isOwned(item, data.owned, hasPass)
			local text, color, action
			if item.gift then
				text = passOwned and "VIP gift ✔" or "🔒 VIP Pass"
				color = passOwned and Color3.fromRGB(120,120,200) or Color3.fromRGB(150,150,160)
				if not passOwned then action = function() openStore("VIP") end end
			elseif pass and not passOwned then
				text = "🔒 " .. (item.cat == "Decor" and "Decor Pack" or "Toilet Pack")
				color = Color3.fromRGB(120,90,200)
				action = function() openStore(item.pass) end
			elseif item.reward and not ownedDesign then
				text = "🔒 Flush " .. item.reward
				color = Color3.fromRGB(150,150,160)
			elseif item.cat == "Decor" or not ownedDesign then
				text = Config.money(item.price)
				color = cash >= item.price and Color3.fromRGB(60,180,90) or Color3.fromRGB(150,150,150)
				action = function() Remotes.ShopBuy:FireServer(item.id) end
			elseif isEquipped(item) then
				text = "Equipped ✔"
				color = Color3.fromRGB(120,120,200)
			else
				text = (item.cat == "Toilet" or item.cat == "Door") and "Equip all" or "Equip"
				color = Color3.fromRGB(240,150,50)
				action = function() Remotes.Equip:FireServer(item.id) end
			end
			local btn = new("TextButton", { Size = UDim2.new(1, -12, 0, 36), Position = UDim2.new(0, 6, 1, -42), BackgroundColor3 = color, Font = FONT, TextScaled = true, Text = text, TextColor3 = Color3.new(1,1,1) }, card)
			round(btn, 10); stroke(btn, 2)
			if action then btn.Activated:Connect(action) end
		end
	end
end

for _, cat in ipairs(Catalog.CATEGORIES) do
	local b = new("TextButton", { Size = UDim2.fromOffset(130, 44), BackgroundColor3 = Color3.fromRGB(170,180,195), Font = FONT, TextScaled = true, Text = NAMES[cat], TextColor3 = Color3.new(1,1,1) }, tabs)
	round(b, 10); stroke(b, 2)
	new("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }, b)
	tabButtons[cat] = b
	b.Activated:Connect(function() current = cat; render() end)
end

local function open()
	-- close the upgrade board so the two menus never overlap
	local hud = player.PlayerGui:FindFirstChild("ToiletHUD")
	local b = hud and hud:FindFirstChild("Board")
	if b then b.Visible = false end
	data = Remotes.GetData:InvokeServer()
	render()
	win.Visible = true
end

-- close the shop automatically once you walk or teleport away from the Loo Mart
task.spawn(function()
	local mart = workspace:WaitForChild("World"):WaitForChild("LooMart")
	while true do
		task.wait(0.5)
		local char = player.Character
		if win.Visible and char and char.PrimaryPart then
			if (char.PrimaryPart.Position - mart:GetPivot().Position).Magnitude > 45 then win.Visible = false end
		end
	end
end)

ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt.Name == "ShopPrompt" then open() end
end)
Remotes.ShopBuy.OnClientEvent:Connect(function(newData)
	if newData then data = newData end
	if win.Visible then render() end
end)
player:GetAttributeChangedSignal("Cash"):Connect(function()
	if win.Visible then render() end
end)
