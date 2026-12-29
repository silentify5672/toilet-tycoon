-- Daily reward calendar and the first-time tutorial hints.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Rewards = require(ReplicatedStorage:WaitForChild("Rewards"))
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
local function stroke(inst, t) return new("UIStroke", { Thickness = t or 3, Color = Color3.fromRGB(30,30,40), ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, inst) end

local pg = player:WaitForChild("PlayerGui")
local hud = pg:WaitForChild("ToiletHUD")
local gui = new("ScreenGui", { Name = "RewardsGui", ResetOnSpawn = false, DisplayOrder = 7 }, pg)

------------------------------------------------------------------ daily reward
local dailyBtn = new("TextButton", { Name = "DailyButton", Size = UDim2.fromOffset(56, 56), Position = UDim2.new(0, 168, 0.5, 38), BackgroundColor3 = Color3.fromRGB(255,170,60), Font = FONT, TextScaled = true, Text = "📅", TextColor3 = Color3.new(1,1,1) }, hud)
round(dailyBtn, 14); stroke(dailyBtn)
new("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8) }, dailyBtn)
local dot = new("Frame", { Size = UDim2.fromOffset(16, 16), Position = UDim2.new(1, -10, 0, -6), BackgroundColor3 = Color3.fromRGB(235,50,50), Visible = false }, dailyBtn)
round(dot, 8)

local win = new("Frame", { Size = UDim2.fromOffset(620, 300), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = Color3.fromRGB(255,248,230), Visible = false }, gui)
round(win, 18); stroke(win, 4)
new("UISizeConstraint", { MaxSize = Vector2.new(620, 300) }, win)
new("UIScale", { Name = "Fit" }, win)
new("TextLabel", { Size = UDim2.new(1, -80, 0, 46), Position = UDim2.fromOffset(16, 8), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, Text = "📅 Daily Reward", TextColor3 = Color3.fromRGB(210,120,20) }, win)
local close = new("TextButton", { Size = UDim2.fromOffset(46, 46), Position = UDim2.new(1, -56, 0, 8), BackgroundColor3 = Color3.fromRGB(235,80,70), Font = FONT, TextScaled = true, Text = "X", TextColor3 = Color3.new(1,1,1) }, win)
round(close, 12); stroke(close, 2)
close.Activated:Connect(function() win.Visible = false end)
local row = new("Frame", { Size = UDim2.new(1, -24, 0, 150), Position = UDim2.fromOffset(12, 62), BackgroundTransparency = 1 }, win)
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), HorizontalAlignment = Enum.HorizontalAlignment.Center }, row)
local claim = new("TextButton", { Size = UDim2.fromOffset(260, 56), Position = UDim2.new(0.5, -130, 1, -70), BackgroundColor3 = Color3.fromRGB(60,180,90), Font = FONT, TextScaled = true, Text = "Claim!", TextColor3 = Color3.new(1,1,1) }, win)
round(claim, 14); stroke(claim, 3)
new("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8) }, claim)

local state = nil
claim.Activated:Connect(function()
	if state and state.canClaim then Remotes.Daily:FireServer("claim") end
end)
local wantOpen = false
dailyBtn.Activated:Connect(function()
	if win.Visible then win.Visible = false return end
	wantOpen = true
	Remotes.Daily:FireServer("get")
end)

local function renderDaily(s, values)
	state = s
	for _, ch in ipairs(row:GetChildren()) do if ch:IsA("Frame") then ch:Destroy() end end
	for i, r in ipairs(Rewards.DAILY) do
		local isToday = i == s.day
		local done = i < s.day or (isToday and not s.canClaim)
		local tile = new("Frame", { Size = UDim2.fromOffset(78, 150), BackgroundColor3 = isToday and Color3.fromRGB(255,225,120) or (done and Color3.fromRGB(215,235,210) or Color3.new(1,1,1)), LayoutOrder = i }, row)
		round(tile, 10); stroke(tile, isToday and 4 or 2)
		new("TextLabel", { Size = UDim2.new(1, -8, 0, 24), Position = UDim2.fromOffset(4, 4), BackgroundTransparency = 1, Font = FONT, TextScaled = true, Text = "Day " .. i, TextColor3 = Color3.fromRGB(80,70,60) }, tile)
		new("TextLabel", { Size = UDim2.new(1, -8, 0, 44), Position = UDim2.fromOffset(4, 32), BackgroundTransparency = 1, Font = FONT, TextScaled = true, Text = done and "✅" or r.icon, TextColor3 = Color3.new(1,1,1) }, tile)
		new("TextLabel", { Size = UDim2.new(1, -8, 0, 60), Position = UDim2.fromOffset(4, 82), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextScaled = true, TextWrapped = true, Text = (values and values[i]) or r.text, TextColor3 = Color3.fromRGB(90,90,100) }, tile)
	end
	claim.Text = s.canClaim and ("Claim Day " .. s.day .. "!") or "Come back tomorrow!"
	claim.BackgroundColor3 = s.canClaim and Color3.fromRGB(60,180,90) or Color3.fromRGB(150,150,160)
	dot.Visible = s.canClaim
end

Remotes.Daily.OnClientEvent:Connect(function(s, values)
	if type(s) ~= "table" then return end
	renderDaily(s, values)
	-- pops up by itself when there's something to claim, or when you opened it
	if s.canClaim or wantOpen then win.Visible = true end
	wantOpen = false
end)

-- shrink the calendar on small screens
local function fit()
	local vx = workspace.CurrentCamera.ViewportSize.X
	win.Fit.Scale = math.clamp((vx - 20) / 640, 0.55, 1)
end
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
fit()

------------------------------------------------------------------ tutorial
local tip = new("Frame", { Size = UDim2.fromOffset(560, 74), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -170), BackgroundColor3 = Color3.fromRGB(40,90,160), Visible = false }, gui)
round(tip, 14); stroke(tip, 3)
new("UISizeConstraint", { MaxSize = Vector2.new(560, 74) }, tip)
local tipText = new("TextLabel", { Size = UDim2.new(1, -110, 1, -12), Position = UDim2.fromOffset(12, 6), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextScaled = true, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, Text = "", TextColor3 = Color3.new(1,1,1) }, tip)
local skip = new("TextButton", { Size = UDim2.fromOffset(84, 36), Position = UDim2.new(1, -94, 0.5, -18), BackgroundColor3 = Color3.fromRGB(90,130,190), Font = FONT, TextScaled = true, Text = "Skip", TextColor3 = Color3.new(1,1,1) }, tip)
round(skip, 10)
new("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }, skip)
skip.Activated:Connect(function() Remotes.Daily:FireServer("skipTutorial") end)

-- bouncing arrow over the thing to tap
local arrowPart = new("Part", { Name = "TutorialArrowAnchor", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 1, Size = Vector3.new(0.2, 0.2, 0.2) }, nil)
local arrow = new("BillboardGui", { Size = UDim2.fromOffset(60, 60), AlwaysOnTop = true, MaxDistance = 200 }, arrowPart)
local arrowLabel = new("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Font = FONT, TextScaled = true, Text = "⬇️", TextColor3 = Color3.new(1,1,1) }, arrow)
TweenService:Create(arrow, TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { StudsOffset = Vector3.new(0, 1.5, 0) }):Play()

local upgrades = nil
for _, b in ipairs(hud:GetChildren()) do if b:IsA("TextButton") and string.find(b.Text, "Upgrades") then upgrades = b end end
local pulse = upgrades and upgrades:FindFirstChildOfClass("UIStroke")
local pulseTween = nil

local function myBuilding()
	local slot = player:GetAttribute("PlotSlot")
	local plot = slot and workspace.Plots:FindFirstChild("Plot" .. slot)
	return plot and plot:FindFirstChild("Building")
end

local function setPulse(on: boolean)
	if not pulse then return end
	if pulseTween then pulseTween:Cancel(); pulseTween = nil end
	if on then
		pulse.Color = Color3.fromRGB(255,220,60)
		pulseTween = TweenService:Create(pulse, TweenInfo.new(0.45, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Thickness = 7 })
		pulseTween:Play()
	else
		pulse.Color = Color3.fromRGB(30,30,40)
		pulse.Thickness = 3
	end
end

local function refreshTutorial()
	local step = player:GetAttribute("Tutorial") or 99
	local s = Rewards.TUTORIAL[step]
	local boardOpen = hud:FindFirstChild("Board") and hud.Board.Visible
	tip.Visible = s ~= nil and not win.Visible and not boardOpen -- never on top of the calendar or the board
	arrowPart.Parent = nil
	setPulse(false)
	if not s then return end
	tipText.Text = s.text
	local b = myBuilding()
	local target = nil
	if s.target == "Till" then
		target = b and b:FindFirstChild("Till") and b.Till:FindFirstChild("Register")
	elseif s.target == "Upgrades" then
		target = b and b:FindFirstChild("UpgradeBoard")
		setPulse(true)
	end
	if target then
		arrowPart.Position = target.Position + Vector3.new(0, 4, 0)
		arrowPart.Parent = workspace
	end
end
player:GetAttributeChangedSignal("Tutorial"):Connect(refreshTutorial)
win:GetPropertyChangedSignal("Visible"):Connect(refreshTutorial)
task.spawn(function()
	local b = hud:WaitForChild("Board", 10)
	if b then b:GetPropertyChangedSignal("Visible"):Connect(refreshTutorial) end
end)
player:GetAttributeChangedSignal("PlotSlot"):Connect(function() task.wait(1); refreshTutorial() end)
task.delay(2, refreshTutorial)
