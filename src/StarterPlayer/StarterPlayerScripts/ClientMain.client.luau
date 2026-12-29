-- Toilet Tycoon client: HUD, upgrade board, popups, customer animation, flicker.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local CollectionService = game:GetService("CollectionService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local player = Players.LocalPlayer

local FONT = Enum.Font.FredokaOne
local COLORS = {
	white = Color3.fromRGB(255,255,255), gold = Color3.fromRGB(255,215,60), red = Color3.fromRGB(255,80,70),
	orange = Color3.fromRGB(255,160,60), green = Color3.fromRGB(110,235,110), blue = Color3.fromRGB(110,190,255),
}

local function new(class, props, parent)
	local i = Instance.new(class)
	for k, v in pairs(props) do i[k] = v end
	i.Parent = parent
	return i
end
local function round(inst, r) new("UICorner", { CornerRadius = UDim.new(0, r or 12) }, inst) end
local function stroke(inst, t) new("UIStroke", { Thickness = t or 3, Color = Color3.fromRGB(30,30,40), ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, inst) end

------------------------------------------------------------------ HUD
local board -- the upgrade board frame (made further down; the quick buttons close it)
local gui = new("ScreenGui", { Name = "ToiletHUD", ResetOnSpawn = false, IgnoreGuiInset = false }, player:WaitForChild("PlayerGui"))

local top = new("Frame", { Size = UDim2.fromOffset(500, 56), Position = UDim2.new(0.5, -250, 0, 8), BackgroundColor3 = Color3.fromRGB(255,250,235) }, gui)
new("UIScale", { Name = "PhoneScale" }, top)
round(top, 16); stroke(top)
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 14) }, top)
local function stat(width, color)
	return new("TextLabel", { Size = UDim2.fromOffset(width, 44), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextColor3 = color, Text = "" }, top)
end
local cashLabel = stat(150, Color3.fromRGB(40,150,60))
local ratingLabel = stat(100, Color3.fromRGB(220,150,20))
local fameLabel = stat(200, Color3.fromRGB(150,80,200))
local pointsLabel = stat(90, Color3.fromRGB(70,120,200))
pointsLabel.Visible = false

local paperTag = new("TextLabel", { Size = UDim2.fromOffset(190, 36), Position = UDim2.new(0.5, -95, 0, 70), BackgroundColor3 = Color3.fromRGB(255,255,255), Font = FONT, TextScaled = true, Text = "🧻 Carrying paper", TextColor3 = Color3.fromRGB(60,60,80), Visible = false }, gui)
round(paperTag); stroke(paperTag, 2)

local upgradesBtn = new("TextButton", { Size = UDim2.fromOffset(150, 56), Position = UDim2.new(0, 12, 0.5, -28), BackgroundColor3 = Color3.fromRGB(60,180,90), Font = FONT, TextScaled = true, Text = "⬆ Upgrades", TextColor3 = Color3.new(1,1,1) }, gui)
round(upgradesBtn, 14); stroke(upgradesBtn)
upgradesBtn.Activated:Connect(function() Remotes.Board:FireServer() end)

-- Top-right quick buttons: Shop (teleport to the Loo Mart), Home, Build
local quick = new("Frame", { Name = "Quick", Size = UDim2.fromOffset(402, 52), Position = UDim2.new(1, -414, 0, 10), BackgroundTransparency = 1 }, gui)
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right, Padding = UDim.new(0, 8) }, quick)
local function quickBtn(name, text, color)
	local b = new("TextButton", { Name = name, Size = UDim2.fromOffset(94, 52), BackgroundColor3 = color, Font = FONT, TextScaled = true, Text = text, TextColor3 = Color3.new(1,1,1) }, quick)
	round(b, 14); stroke(b)
	new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }, b)
	return b
end
quickBtn("Shop", "🛒 Shop", Color3.fromRGB(70,140,220)).Activated:Connect(function()
	board.Visible = false
	Remotes.Teleport:FireServer("shop")
end)
quickBtn("Home", "🏠 Home", Color3.fromRGB(240,150,50)).Activated:Connect(function()
	board.Visible = false
	Remotes.Teleport:FireServer("home")
end)
quickBtn("Build", "🔨 Build", Color3.fromRGB(150,90,200)) -- ClientBuild handles this button
quickBtn("Visit", "👋 Visit", Color3.fromRGB(230,90,140)) -- ClientVisit handles this button

-- small screens (phones): shrink the top bar, and drop the quick buttons under it if they'd overlap
top.AnchorPoint = Vector2.new(0.5, 0)
local function fitScreen()
	local vx = workspace.CurrentCamera.ViewportSize.X
	local scale = vx < 1100 and math.clamp((vx - 340) / 620, 0.55, 1) or 1
	top.PhoneScale.Scale = scale
	local topRight = vx / 2 + top.Size.X.Offset * scale / 2
	local clash = topRight + 10 > vx - 414
	quick.Position = clash and UDim2.new(1, -414, 0, 72) or UDim2.new(1, -414, 0, 10)
end

local function refreshHUD()
	cashLabel.Text = "💰 " .. Config.money(player:GetAttribute("Cash") or 0)
	ratingLabel.Text = string.format("⭐ %.1f", player:GetAttribute("Rating") or Config.START_RATING)
	local lvl = Config.FAME_LEVELS[player:GetAttribute("FameLevel") or 1]
	fameLabel.Text = "🌟 " .. Config.money(player:GetAttribute("Fame") or 0):sub(2) .. " " .. (lvl and lvl.name or "")
	paperTag.Visible = (player:GetAttribute("Paper") or 0) > 0
	-- Plunger Points only show up once you've flushed
	local flushed = (player:GetAttribute("Flushes") or 0) > 0 or (player:GetAttribute("PlungerPoints") or 0) > 0
	pointsLabel.Visible = flushed
	pointsLabel.Text = "💠 " .. tostring(player:GetAttribute("PlungerPoints") or 0)
	local w = flushed and 604 or 500
	top.Size = UDim2.fromOffset(w, 56)
	top.Position = UDim2.new(0.5, 0, 0, 8)
	fitScreen()
end
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fitScreen)
task.defer(fitScreen)
player.AttributeChanged:Connect(refreshHUD)
refreshHUD()

------------------------------------------------------------------ toast
local toast = new("TextLabel", { Size = UDim2.fromOffset(460, 44), Position = UDim2.new(0.5, -230, 1, -120), BackgroundColor3 = Color3.fromRGB(40,40,55), BackgroundTransparency = 0.15, Font = FONT, TextScaled = true, TextColor3 = Color3.new(1,1,1), Visible = false }, gui)
round(toast)
new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }, toast)
local toastId = 0
Remotes.Notify.OnClientEvent:Connect(function(text)
	toastId += 1
	local id = toastId
	toast.Text = text
	toast.Visible = true
	task.delay(2.5, function() if toastId == id then toast.Visible = false end end)
end)

------------------------------------------------------------------ rush event banner
local banner = new("Frame", { Name = "EventBanner", Size = UDim2.fromOffset(520, 86), Position = UDim2.new(0.5, -260, 0, 116), BackgroundColor3 = Color3.fromRGB(255, 90, 70), Visible = false }, gui)
round(banner, 16); stroke(banner, 3)
local bTitle = new("TextLabel", { Size = UDim2.new(1, -20, 0, 38), Position = UDim2.fromOffset(10, 4), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextColor3 = Color3.new(1,1,1), Text = "" }, banner)
local bText = new("TextLabel", { Size = UDim2.new(1, -20, 0, 26), Position = UDim2.fromOffset(10, 42), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextScaled = true, TextColor3 = Color3.fromRGB(255, 245, 220), Text = "" }, banner)
local bBarBg = new("Frame", { Size = UDim2.new(1, -20, 0, 8), Position = UDim2.new(0, 10, 1, -14), BackgroundColor3 = Color3.fromRGB(120, 30, 20), BorderSizePixel = 0 }, banner)
round(bBarBg, 4)
local bBar = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(255, 230, 120), BorderSizePixel = 0 }, bBarBg)
round(bBar, 4)
local bannerId = 0
Remotes.Event.OnClientEvent:Connect(function(title: string, text: string, duration: number)
	bannerId += 1
	local id = bannerId
	bTitle.Text = title
	bText.Text = text
	banner.Visible = true
	bBar.Size = UDim2.fromScale(1, 1)
	TweenService:Create(bBar, TweenInfo.new(duration, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(0, 1) }):Play()
	-- sit lower when the quick buttons have dropped under the top bar (narrow screens)
	local y = quick.Position.Y.Offset > 40 and 134 or 116
	banner.Position = UDim2.new(0.5, -260, 0, y - 26)
	TweenService:Create(banner, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Position = UDim2.new(0.5, -260, 0, y) }):Play()
	task.delay(duration, function() if bannerId == id then banner.Visible = false end end)
end)

------------------------------------------------------------------ upgrade board
board = new("Frame", { Name = "Board", Size = UDim2.fromOffset(520, 460), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), BackgroundColor3 = Color3.fromRGB(255,250,235), Visible = false }, gui)
round(board, 18); stroke(board, 4)
local boardScale = new("UIScale", {}, board)
-- shrink the board to fit small screens (phones)
local function fitBoard()
	local vp = workspace.CurrentCamera.ViewportSize
	boardScale.Scale = math.clamp(math.min((vp.X - 20) / 520, (vp.Y - 90) / 460), 0.5, 1)
end
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fitBoard)
fitBoard()
new("TextLabel", { Size = UDim2.new(1, -70, 0, 50), Position = UDim2.fromOffset(16, 8), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, Text = "⬆ Upgrade Board", TextColor3 = Color3.fromRGB(40,90,60) }, board)
local closeBtn = new("TextButton", { Size = UDim2.fromOffset(46, 46), Position = UDim2.new(1, -56, 0, 10), BackgroundColor3 = Color3.fromRGB(235,80,70), Font = FONT, TextScaled = true, Text = "X", TextColor3 = Color3.new(1,1,1) }, board)
round(closeBtn, 12); stroke(closeBtn, 2)
closeBtn.Activated:Connect(function() board.Visible = false end)
-- tabs: Build / Staff / Tools / Perks / Styles
local tabBar = new("Frame", { Size = UDim2.new(1, -24, 0, 40), Position = UDim2.fromOffset(12, 62), BackgroundTransparency = 1 }, board)
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, tabBar)
local TABS = { { "Build", "🏗 Build" }, { "Staff", "👷 Staff" }, { "Tools", "🛠 Tools" }, { "Perks", "💠 Perks" }, { "Styles", "🎨 Styles" } }
local tabButtons = {}
local currentTab = "Build"
local renderBoard -- defined below
local lastItems = nil
for i, t in ipairs(TABS) do
	local b = new("TextButton", { Name = t[1], Size = UDim2.new(0.2, -5, 1, 0), BackgroundColor3 = Color3.fromRGB(170,180,170), Font = FONT, TextScaled = true, Text = t[2], TextColor3 = Color3.new(1,1,1), LayoutOrder = i }, tabBar)
	round(b, 10); stroke(b, 2)
	new("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6), PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4) }, b)
	-- red dot when something on this tab can be bought right now
	local dot = new("Frame", { Name = "Dot", Size = UDim2.fromOffset(14, 14), Position = UDim2.new(1, -8, 0, -6), BackgroundColor3 = Color3.fromRGB(235,50,50), Visible = false }, b)
	round(dot, 7)
	tabButtons[t[1]] = b
	b.Activated:Connect(function()
		currentTab = t[1]
		if lastItems then renderBoard(lastItems, true) end
	end)
end
local list = new("ScrollingFrame", { Size = UDim2.new(1, -24, 1, -122), Position = UDim2.fromOffset(12, 110), BackgroundTransparency = 1, ScrollBarThickness = 8, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new() }, board)
new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, list)
local emptyNote = new("TextLabel", { Size = UDim2.new(1, -24, 0, 60), Position = UDim2.fromOffset(12, 130), BackgroundTransparency = 1, Font = Enum.Font.GothamMedium, TextScaled = true, TextWrapped = true, Text = "", TextColor3 = Color3.fromRGB(130,130,140), Visible = false }, board)

-- "Are you sure?" box for flushing
local confirm = new("Frame", { Name = "FlushConfirm", Size = UDim2.fromOffset(420, 210), Position = UDim2.new(0.5, -210, 0.5, -105), BackgroundColor3 = Color3.fromRGB(225,240,255), Visible = false, ZIndex = 10 }, gui)
round(confirm, 18); stroke(confirm, 4)
new("TextLabel", { Size = UDim2.new(1, -24, 0, 44), Position = UDim2.fromOffset(12, 10), BackgroundTransparency = 1, Font = FONT, TextScaled = true, Text = "🌀 Flush your toilet?", TextColor3 = Color3.fromRGB(40,80,160), ZIndex = 10 }, confirm)
local confirmText = new("TextLabel", { Size = UDim2.new(1, -24, 0, 70), Position = UDim2.fromOffset(12, 58), BackgroundTransparency = 1, Font = Enum.Font.GothamMedium, TextScaled = true, TextWrapped = true, Text = "", TextColor3 = Color3.fromRGB(60,60,80), ZIndex = 10 }, confirm)
local yesBtn = new("TextButton", { Size = UDim2.fromOffset(180, 54), Position = UDim2.new(0, 20, 1, -68), BackgroundColor3 = Color3.fromRGB(60,140,230), Font = FONT, TextScaled = true, Text = "FLUSH IT! 🌀", TextColor3 = Color3.new(1,1,1), ZIndex = 10 }, confirm)
round(yesBtn, 12); stroke(yesBtn, 2)
local noBtn = new("TextButton", { Size = UDim2.fromOffset(180, 54), Position = UDim2.new(1, -200, 1, -68), BackgroundColor3 = Color3.fromRGB(150,150,160), Font = FONT, TextScaled = true, Text = "Not yet", TextColor3 = Color3.new(1,1,1), ZIndex = 10 }, confirm)
round(noBtn, 12); stroke(noBtn, 2)
noBtn.Activated:Connect(function() confirm.Visible = false end)
yesBtn.Activated:Connect(function()
	confirm.Visible = false
	Remotes.Buy:FireServer("flush:now")
end)

local EMPTY = {
	Build = "Everything here is bought! 🎉",
	Staff = "Workers unlock when you open the Extension.",
	Tools = "Your tools are maxed out! 🛠",
	Perks = "Flush your toilet to earn 💠 Plunger Points and unlock perks.",
	Styles = "",
}
renderBoard = function(items, resetScroll: boolean?)
	for _, ch in ipairs(list:GetChildren()) do if ch:IsA("Frame") then ch:Destroy() end end
	local cash = player:GetAttribute("Cash") or 0
	local points = player:GetAttribute("PlungerPoints") or 0
	-- tab colours and "something to buy" dots
	local ready, shown = {}, 0
	for _, it in ipairs(items) do
		local usePoints = it.currency == "points"
		if it.state == "buy" and it.cost and (usePoints and points or cash) >= it.cost and not it.button then ready[it.tab or "Build"] = true end
	end
	for name, b in pairs(tabButtons) do
		b.BackgroundColor3 = name == currentTab and Color3.fromRGB(60,160,90) or Color3.fromRGB(170,180,170)
		b.Dot.Visible = ready[name] == true and name ~= currentTab
	end
	if resetScroll then list.CanvasPosition = Vector2.zero end
	for i, it in ipairs(items) do
		if (it.tab or "Build") ~= currentTab then continue end
		shown += 1
		local row = new("Frame", { Size = UDim2.new(1, -12, 0, 74), BackgroundColor3 = Color3.fromRGB(255,255,255), LayoutOrder = i }, list)
		round(row); stroke(row, 2)
		new("TextLabel", { Size = UDim2.new(1, -150, 0, 34), Position = UDim2.fromOffset(12, 6), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, Text = it.title, TextColor3 = Color3.fromRGB(40,40,60) }, row)
		new("TextLabel", { Size = UDim2.new(1, -150, 0, 24), Position = UDim2.fromOffset(12, 42), BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, Text = it.desc, TextColor3 = Color3.fromRGB(110,110,120) }, row)
		local usePoints = it.currency == "points"
		local canBuy = it.state == "buy" and (usePoints and points or cash) >= it.cost
		local text, color
		if it.state == "owned" then
			text = it.button or "✔"
			color = Color3.fromRGB(120,120,200)
		elseif it.state == "buy" and it.button then
			text = it.button
			color = Color3.fromRGB(240,150,50)
		elseif it.state == "buy" and it.id == "flush:now" then
			text = "FLUSH! 🌀"
			color = Color3.fromRGB(60,140,230)
		elseif it.state == "buy" then
			text = usePoints and ("💠 " .. it.cost) or Config.money(it.cost)
			color = canBuy and (usePoints and Color3.fromRGB(70,120,220) or Color3.fromRGB(60,180,90)) or Color3.fromRGB(150,150,150)
		elseif it.state == "soon" then
			text = "Soon!"
			color = Color3.fromRGB(120,120,200)
		else
			text = "🔒"
			color = Color3.fromRGB(150,150,150)
		end
		local btn = new("TextButton", { Size = UDim2.fromOffset(120, 54), Position = UDim2.new(1, -130, 0.5, -27), BackgroundColor3 = color, Font = FONT, TextScaled = true, Text = text, TextColor3 = Color3.new(1,1,1), AutoButtonColor = canBuy }, row)
		round(btn, 12); stroke(btn, 2)
		btn.Activated:Connect(function()
			if it.state ~= "buy" then return end
			if it.id == "flush:now" then
				confirmText.Text = it.desc .. " You keep fame, Loo Mart items and perks."
				confirm.Visible = true
			else
				Remotes.Buy:FireServer(it.id)
			end
		end)
	end
	emptyNote.Text = EMPTY[currentTab] or ""
	emptyNote.Visible = shown == 0
end

Remotes.Board.OnClientEvent:Connect(function(items)
	if items == nil then -- server closes the board (e.g. during an expansion show)
		board.Visible = false
		return
	end
	local wasOpen = board.Visible
	lastItems = items
	-- opening the board fresh: start on Build (or wherever there's something to buy)
	if not wasOpen then currentTab = "Build" end
	renderBoard(items, not wasOpen)
	board.Visible = true
end)
-- keep button colours right as cash / points change
player:GetAttributeChangedSignal("Cash"):Connect(function()
	if board.Visible and lastItems then renderBoard(lastItems) end
end)
player:GetAttributeChangedSignal("PlungerPoints"):Connect(function()
	if board.Visible and lastItems then renderBoard(lastItems) end
end)

------------------------------------------------------------------ the big flush: spin a toilet down the drain (local only)
Remotes.FlushFx.OnClientEvent:Connect(function(building, decor, center: Vector3)
	local cam = workspace.CurrentCamera
	if not center or (cam.CFrame.Position - center).Magnitude > 350 then return end
	confirm.Visible = false
	local parts = {}
	local pivot = CFrame.new(center)
	for _, holder in ipairs({ building, decor }) do
		if typeof(holder) == "Instance" then
			for _, d in ipairs(holder:GetDescendants()) do
				if d:IsA("BasePart") then table.insert(parts, { d, pivot:ToObjectSpace(d.CFrame) }) end
			end
		end
	end
	-- a blue whirlpool under the toilet
	local pool = new("Part", { Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.4, 4, 4),
		CFrame = pivot * CFrame.new(0, 0.3, 0) * CFrame.Angles(0, 0, math.pi / 2), Color = Color3.fromRGB(70,150,240), Material = Enum.Material.SmoothPlastic, Transparency = 0.35 }, workspace)
	TweenService:Create(pool, TweenInfo.new(1.2, Enum.EasingStyle.Quad), { Size = Vector3.new(0.4, 70, 70) }):Play()
	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local t = math.min((os.clock() - t0) / 3.2, 1)
		local ease = t * t
		local spin = CFrame.Angles(0, ease * math.pi * 6, 0)
		local sink = CFrame.new(0, -ease * 40, 0)
		local squeeze = 1 - ease * 0.85
		for _, p in ipairs(parts) do
			local part, rel = p[1], p[2]
			if part.Parent then
				local pos = rel.Position
				local pulled = CFrame.new(pos.X * squeeze, pos.Y, pos.Z * squeeze) * rel.Rotation
				part.CFrame = pivot * sink * spin * pulled
			end
		end
		pool.CFrame = pivot * CFrame.new(0, 0.3, 0) * CFrame.Angles(0, -ease * 20, math.pi / 2)
		if t >= 1 then
			conn:Disconnect()
			TweenService:Create(pool, TweenInfo.new(0.8), { Transparency = 1, Size = Vector3.new(0.4, 4, 4) }):Play()
			task.delay(0.9, function() pool:Destroy() end)
		end
	end)
end)

------------------------------------------------------------------ Rainbow walls (flush 3 reward)
task.spawn(function()
	while true do
		task.wait(0.12)
		local walls = CollectionService:GetTagged("RainbowWall")
		if #walls > 0 then
			local camPos = workspace.CurrentCamera.CFrame.Position
			local h = (os.clock() * 0.08) % 1
			for _, w in ipairs(walls) do
				if w:IsA("BasePart") and (w.Position - camPos).Magnitude < 250 then
					w.Color = Color3.fromHSV((h + (w.Position.X + w.Position.Z) * 0.006) % 1, 0.45, 1)
				end
			end
		end
	end
end)

------------------------------------------------------------------ sound effects (played locally, only if close enough to hear)
local Sounds = ReplicatedStorage:WaitForChild("Sounds")
Remotes.Sound.OnClientEvent:Connect(function(name: string, pos: Vector3)
	local src = Sounds:FindFirstChild(name)
	local char = player.Character
	if not src or not (char and char.PrimaryPart) then return end
	if (char.PrimaryPart.Position - pos).Magnitude > 120 then return end
	local anchor = new("Part", { Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 1, Size = Vector3.new(0.2,0.2,0.2), Position = pos }, workspace)
	local s = src:Clone()
	s.Parent = anchor
	s.PlaybackSpeed = 0.95 + math.random() * 0.1 -- tiny variation so repeats don't sound robotic
	s:Play()
	task.delay(math.max(s.TimeLength, 1) + 0.5, function() anchor:Destroy() end)
end)

------------------------------------------------------------------ floating popups
Remotes.Popup.OnClientEvent:Connect(function(pos: Vector3, text: string, colorName: string)
	local char = player.Character
	if char and char.PrimaryPart and (char.PrimaryPart.Position - pos).Magnitude > 150 then return end
	local anchor = new("Part", { Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 1, Size = Vector3.new(0.2,0.2,0.2), Position = pos }, workspace)
	local bb = new("BillboardGui", { Size = UDim2.fromOffset(240, 50), AlwaysOnTop = true, MaxDistance = 120 }, anchor)
	local label = new("TextLabel", { Size = UDim2.fromScale(1,1), BackgroundTransparency = 1, Font = FONT, TextScaled = true, Text = text, TextColor3 = COLORS[colorName] or COLORS.white, TextStrokeTransparency = 0.2 }, bb)
	TweenService:Create(bb, TweenInfo.new(1.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { StudsOffset = Vector3.new(0, 4, 0) }):Play()
	TweenService:Create(label, TweenInfo.new(1.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	task.delay(1.5, function() anchor:Destroy() end)
end)

------------------------------------------------------------------ customer animation (client only, cheap for the server)
local rigs = setmetatable({}, { __mode = "k" })
local function getRig(m: Model)
	local r = rigs[m]
	if r then return r end
	local torso = m:FindFirstChild("Torso")
	if not torso then return nil end
	r = { weld = torso:FindFirstChild("Weld"), motors = {}, base = {}, phase = math.random() * 10 }
	for _, n in ipairs({ "LeftHip", "RightHip", "LeftShoulder", "RightShoulder" }) do
		local mo = torso:FindFirstChild(n)
		if not mo then return nil end
		r.motors[n] = mo
		r.base[n] = mo.C0
	end
	rigs[m] = r
	return r
end

local function moodIcon(desp, mode)
	if mode == "Run" then return "😱" end
	if desp >= 0.9 then return "‼️" end
	if desp >= 0.7 then return "💦" end
	if desp >= 0.4 then return "😬" end
	return ""
end

local ANIM_RANGE = 150 -- only animate people you can actually see up close (big saving on phones)
RunService.RenderStepped:Connect(function()
	local now = os.clock()
	local camPos = workspace.CurrentCamera.CFrame.Position
	for _, m in ipairs(CollectionService:GetTagged("Customer")) do
		local root = m.PrimaryPart
		local r = root and (root.Position - camPos).Magnitude <= ANIM_RANGE and getRig(m)
		if r then
			local t = now + r.phase
			local moving = m:GetAttribute("Moving")
			local desp = m:GetAttribute("Desp") or 0
			local mode = m:GetAttribute("Mode")
			local leg, arm, armRaise, bob, spin = 0, 0, 0, 0, 0
			local legL, legR, armL, armR = nil, nil, nil, nil -- per-limb overrides
			if mode == "Sit" then
				-- seated: legs point forward, arms rest on the knees; a few idle habits
				local habit = math.floor(r.phase * 10) % 3
				local kid = (m:GetAttribute("Kind") == "Kid")
				legL, legR = math.pi / 2, math.pi / 2
				armL, armR = 0.45, 0.45
				if kid or habit == 2 then
					-- swinging legs
					legL = math.pi / 2 - 0.15 + math.sin(t * 5) * 0.25
					legR = math.pi / 2 - 0.15 - math.sin(t * 5) * 0.25
				elseif habit == 1 then
					-- checking their phone
					armL = 1.25 + math.sin(t * 1.3) * 0.05
					armR = 1.25 + math.sin(t * 1.3) * 0.05
				else
					-- hands on knees, tapping fingers / small rocking
					bob = math.sin(t * 1.6) * 0.04
				end
			elseif mode == "Work" then
				-- workers scrubbing / plunging / mopping
				armL = 1.0 + math.sin(t * 14) * 0.45
				armR = 1.0 - math.sin(t * 14) * 0.45
				bob = math.abs(math.sin(t * 14)) * 0.15
			elseif mode == "Flush" then
				-- reach for the flush handle
				armR = 1.35 + math.abs(math.sin(t * 9)) * 0.25
				armL = 0.1
			elseif mode == "Wash" then
				-- rubbing hands at the sink
				armL = 1.25 + math.sin(t * 16) * 0.12
				armR = 1.25 - math.sin(t * 16) * 0.12
			elseif m:GetAttribute("Paying") and not moving then
				-- holding out money at the till
				armR = 1.2 + math.sin(t * 3) * 0.08
			end
			if legL then
				-- (overrides set above)
			elseif mode == "Run" then
				leg = math.sin(t * 20) * 1.0
				armRaise = math.pi * 0.85
				arm = math.sin(t * 20) * 0.4
			elseif mode == "Slip" then
				spin = t * 14
				armRaise = math.pi * 0.6
			elseif moving then
				leg = math.sin(t * 11) * 0.6
				arm = -leg * 0.8
			elseif desp >= 0.7 then
				-- the desperate dance
				leg = math.sin(t * 16) * 0.7
				bob = math.abs(math.sin(t * 16)) * 0.5
				armRaise = 0.6 + math.sin(t * 8) * 0.3
			elseif desp >= 0.4 then
				leg = math.max(0, math.sin(t * 9)) * 0.35 -- foot tapping
			end
			r.motors.LeftHip.C0 = r.base.LeftHip * CFrame.Angles(legL or leg, 0, 0)
			r.motors.RightHip.C0 = r.base.RightHip * CFrame.Angles(legR or -leg, 0, 0)
			r.motors.LeftShoulder.C0 = r.base.LeftShoulder * CFrame.Angles(armL or (arm + armRaise), 0, 0)
			r.motors.RightShoulder.C0 = r.base.RightShoulder * CFrame.Angles(armR or (-arm + armRaise), 0, 0)
			if r.weld then r.weld.C0 = CFrame.new(0, bob, 0) * CFrame.Angles(0, spin, 0) end

			local head = m:FindFirstChild("Head")
			local mood = head and head:FindFirstChild("Mood")
			if mood then
				if desp < 0 and mode ~= "Run" then
					mood.Enabled = false
				else
					mood.Enabled = true
					local d = math.clamp(desp, 0, 1)
					mood.BarBg.Visible = mode ~= "Run" and desp >= 0
					mood.BarBg.Bar.Size = UDim2.new(d, 0, 1, 0)
					mood.BarBg.Bar.BackgroundColor3 = Color3.fromRGB(90, 220, 90):Lerp(Color3.fromRGB(240, 60, 50), d)
					mood.Icon.Text = moodIcon(d, mode)
				end
			end
		end
	end
end)

------------------------------------------------------------------ point the camera at your toilet after spawning
local function faceHome()
	task.wait(0.6)
	local slot = player:GetAttribute("PlotSlot")
	local plot = slot and workspace.Plots:FindFirstChild("Plot" .. slot)
	local char = player.Character
	if not (plot and char and char.PrimaryPart) then return end
	local cam = workspace.CurrentCamera
	local pos = char.PrimaryPart.Position
	local look = char.PrimaryPart.CFrame.LookVector
	cam.CFrame = CFrame.lookAt(pos - look * 16 + Vector3.new(0, 9, 0), pos + look * 10)
end
player.CharacterAdded:Connect(faceHome)
if player.Character then task.spawn(faceHome) end

------------------------------------------------------------------ flickering shed bulbs
local bulbs = setmetatable({}, { __mode = "k" })
local function watch(d)
	if d:IsA("BasePart") and d:GetAttribute("Flicker") then bulbs[d] = true end
end
for _, d in ipairs(workspace:WaitForChild("Plots"):GetDescendants()) do watch(d) end
workspace.Plots.DescendantAdded:Connect(watch)
task.spawn(function()
	while true do
		task.wait(0.15)
		for d in pairs(bulbs) do
			if d.Parent and math.random() < 0.08 then
				local light = d:FindFirstChildOfClass("PointLight")
				d.Material = Enum.Material.SmoothPlastic
				if light then light.Enabled = false end
				task.delay(0.08 + math.random() * 0.15, function()
					d.Material = Enum.Material.Neon
					if light then light.Enabled = true end
				end)
			end
		end
	end
end)
