-- Visiting: the Visit menu (every toilet in the server), your Open / Friends / Closed setting,
-- and a small "You're visiting" bar with a Like button when you stand on someone else's plot.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProximityPromptService = game:GetService("ProximityPromptService")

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

local hud = player:WaitForChild("PlayerGui"):WaitForChild("ToiletHUD")
local visitBtn = hud:WaitForChild("Quick"):WaitForChild("Visit")

------------------------------------------------------------------ Visit menu
local gui = new("ScreenGui", { Name = "VisitGui", ResetOnSpawn = false, DisplayOrder = 4 }, player.PlayerGui)
local win = new("Frame", { Size = UDim2.fromOffset(520, 430), Position = UDim2.new(0.5, -260, 0.5, -205), BackgroundColor3 = Color3.fromRGB(255,240,246), Visible = false }, gui)
round(win, 18); stroke(win, 4)
new("UISizeConstraint", { MaxSize = Vector2.new(520, 430) }, win)
new("TextLabel", { Size = UDim2.new(1, -70, 0, 46), Position = UDim2.fromOffset(16, 8), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, Text = "👋 Visit a Toilet", TextColor3 = Color3.fromRGB(200,60,120) }, win)
local close = new("TextButton", { Size = UDim2.fromOffset(46, 46), Position = UDim2.new(1, -56, 0, 8), BackgroundColor3 = Color3.fromRGB(235,80,70), Font = FONT, TextScaled = true, Text = "X", TextColor3 = Color3.new(1,1,1) }, win)
round(close, 12); stroke(close, 2)
close.Activated:Connect(function() win.Visible = false end)

-- your own setting
local mineRow = new("Frame", { Size = UDim2.new(1, -24, 0, 50), Position = UDim2.fromOffset(12, 60), BackgroundColor3 = Color3.new(1,1,1) }, win)
round(mineRow); stroke(mineRow, 2)
new("TextLabel", { Size = UDim2.new(1, -200, 1, -12), Position = UDim2.fromOffset(12, 6), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, Text = "Your toilet is:", TextColor3 = Color3.fromRGB(60,60,80) }, mineRow)
local modeBtn = new("TextButton", { Size = UDim2.fromOffset(170, 38), Position = UDim2.new(1, -180, 0.5, -19), BackgroundColor3 = Color3.fromRGB(60,180,90), Font = FONT, TextScaled = true, Text = "Open to all", TextColor3 = Color3.new(1,1,1) }, mineRow)
round(modeBtn, 10); stroke(modeBtn, 2)
local MODES = { "Open", "Friends", "Closed" }
local MODE_TEXT = { Open = "🟢 Open to all", Friends = "🟡 Friends only", Closed = "🔴 Closed" }
local MODE_COLOR = { Open = Color3.fromRGB(60,180,90), Friends = Color3.fromRGB(230,170,40), Closed = Color3.fromRGB(210,70,70) }
local myMode = "Open"
modeBtn.Activated:Connect(function()
	local i = table.find(MODES, myMode) or 1
	Remotes.Visit:FireServer("mode", MODES[i % #MODES + 1])
end)

local list = new("ScrollingFrame", { Size = UDim2.new(1, -24, 1, -130), Position = UDim2.fromOffset(12, 120), BackgroundTransparency = 1, ScrollBarThickness = 8, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new() }, win)
new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, list)

local function render(entries, mine)
	myMode = mine or myMode
	modeBtn.Text = MODE_TEXT[myMode] or myMode
	modeBtn.BackgroundColor3 = MODE_COLOR[myMode] or MODE_COLOR.Open
	for _, ch in ipairs(list:GetChildren()) do if ch:IsA("Frame") or ch:IsA("TextLabel") then ch:Destroy() end end
	if #entries == 0 then
		new("TextLabel", { Size = UDim2.new(1, -12, 0, 60), BackgroundTransparency = 1, Font = Enum.Font.GothamMedium, TextScaled = true, TextWrapped = true, Text = "Nobody else is here yet. Invite your friends!", TextColor3 = Color3.fromRGB(120,120,130) }, list)
		return
	end
	for i, e in ipairs(entries) do
		local row = new("Frame", { Size = UDim2.new(1, -12, 0, 70), BackgroundColor3 = Color3.new(1,1,1), LayoutOrder = i }, list)
		round(row); stroke(row, 2)
		new("TextLabel", { Size = UDim2.new(1, -150, 0, 32), Position = UDim2.fromOffset(12, 6), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, Text = e.name .. "'s Toilet", TextColor3 = Color3.fromRGB(40,40,60) }, row)
		new("TextLabel", { Size = UDim2.new(1, -150, 0, 22), Position = UDim2.fromOffset(12, 40), BackgroundTransparency = 1, Font = Enum.Font.GothamMedium, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left,
			Text = string.format("%s  ⭐ %.1f  👍 %d%s", e.stage, e.rating, e.likes, e.flushes > 0 and ("  🌀" .. e.flushes) or ""), TextColor3 = Color3.fromRGB(110,110,120) }, row)
		local ok = e.allowed
		local btn = new("TextButton", { Size = UDim2.fromOffset(120, 50), Position = UDim2.new(1, -130, 0.5, -25), BackgroundColor3 = ok and Color3.fromRGB(230,90,140) or Color3.fromRGB(150,150,160),
			Font = FONT, TextScaled = true, Text = ok and "Visit ➡" or (e.mode == "Friends" and "Friends only" or "🔒 Closed"), TextColor3 = Color3.new(1,1,1), AutoButtonColor = ok }, row)
		round(btn, 12); stroke(btn, 2)
		new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }, btn)
		btn.Activated:Connect(function()
			if not ok then return end
			win.Visible = false
			Remotes.Visit:FireServer("go", e.userId)
		end)
	end
end

visitBtn.Activated:Connect(function()
	if win.Visible then win.Visible = false return end
	-- never stack menus
	local board = hud:FindFirstChild("Board")
	if board then board.Visible = false end
	Remotes.Visit:FireServer("list")
	win.Visible = true
end)

------------------------------------------------------------------ "You're visiting" bar
local bar = new("Frame", { Size = UDim2.fromOffset(440, 56), Position = UDim2.new(0.5, -220, 1, -186), BackgroundColor3 = Color3.fromRGB(255,240,246), Visible = false }, gui)
round(bar, 14); stroke(bar, 3)
local barText = new("TextLabel", { Size = UDim2.new(1, -250, 1, -12), Position = UDim2.fromOffset(12, 6), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, Text = "", TextColor3 = Color3.fromRGB(70,60,80) }, bar)
local likeBtn = new("TextButton", { Size = UDim2.fromOffset(110, 42), Position = UDim2.new(1, -234, 0.5, -21), BackgroundColor3 = Color3.fromRGB(240,180,40), Font = FONT, TextScaled = true, Text = "👍 Like", TextColor3 = Color3.new(1,1,1) }, bar)
round(likeBtn, 10); stroke(likeBtn, 2)
local homeBtn = new("TextButton", { Size = UDim2.fromOffset(110, 42), Position = UDim2.new(1, -118, 0.5, -21), BackgroundColor3 = Color3.fromRGB(240,150,50), Font = FONT, TextScaled = true, Text = "🏠 Home", TextColor3 = Color3.new(1,1,1) }, bar)
round(homeBtn, 10); stroke(homeBtn, 2)
for _, b in ipairs({ likeBtn, homeBtn }) do new("UIPadding", { PaddingTop = UDim.new(0, 5), PaddingBottom = UDim.new(0, 5) }, b) end

local visitingId = nil
local likedToday = {}
likeBtn.Activated:Connect(function()
	if visitingId then Remotes.Visit:FireServer("like", visitingId) end
end)
homeBtn.Activated:Connect(function() Remotes.Teleport:FireServer("home") end)

Remotes.Visit.OnClientEvent:Connect(function(kind, a, b)
	if kind == "list" then
		render(a or {}, b)
	elseif kind == "liked" then
		likedToday[a] = true
		if visitingId == a then likeBtn.Text = "👍 Liked!" end
	end
end)

-- which plot am I standing on? (checked a few times a second; cheap)
task.spawn(function()
	local plots = workspace:WaitForChild("Plots")
	while true do
		task.wait(0.4)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local found = nil
		if root then
			for _, slot in ipairs(plots:GetChildren()) do
				local pad = slot:FindFirstChild("Pad")
				local owner = slot:GetAttribute("OwnerId")
				if pad and owner and owner ~= player.UserId then
					local lp = pad.CFrame:PointToObjectSpace(root.Position)
					if math.abs(lp.X) <= 50 and math.abs(lp.Z) <= 50 then found = owner end
				end
			end
		end
		if found ~= visitingId then
			visitingId = found
			local owner = found and Players:GetPlayerByUserId(found)
			if owner then
				barText.Text = "Visiting " .. owner.DisplayName .. "'s toilet"
				likeBtn.Text = likedToday[found] and "👍 Liked!" or "👍 Like"
				bar.Visible = true
			else
				bar.Visible = false
			end
		end
	end
end)

------------------------------------------------------------------ hide "Use toilet" prompts in your own toilet (they're for visitors)
local function hideOwn(prompt: ProximityPrompt)
	if prompt.Name ~= "UsePrompt" then return end
	local slot = player:GetAttribute("PlotSlot")
	local mine = slot and workspace.Plots:FindFirstChild("Plot" .. slot)
	if mine and prompt:IsDescendantOf(mine) then
		prompt.Enabled = false -- local only; the server keeps it on for everyone else
	end
end
ProximityPromptService.PromptShown:Connect(function(prompt) hideOwn(prompt) end)
