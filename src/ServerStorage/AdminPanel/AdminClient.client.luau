-- Owner-only Admin Panel (client). The server only gives this to admins and re-checks every command.
-- Open with the 🛡 button or the F2 key.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Store = require(ReplicatedStorage:WaitForChild("Store"))
local Remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Admin")
local player = Players.LocalPlayer
local gui = script.Parent
local FONT, BODY = Enum.Font.FredokaOne, Enum.Font.GothamMedium

local C = {
	bg = Color3.fromRGB(28, 32, 48), panel = Color3.fromRGB(40, 46, 66), side = Color3.fromRGB(22, 25, 38),
	text = Color3.fromRGB(235, 238, 250), dim = Color3.fromRGB(150, 158, 185), accent = Color3.fromRGB(90, 140, 255),
	good = Color3.fromRGB(70, 185, 110), bad = Color3.fromRGB(225, 80, 80), warn = Color3.fromRGB(240, 170, 50), purple = Color3.fromRGB(150, 100, 230),
}

local function new(class, props, parent)
	local i = Instance.new(class)
	for k, v in pairs(props) do i[k] = v end
	i.Parent = parent
	return i
end
local function round(inst, r) new("UICorner", { CornerRadius = UDim.new(0, r or 10) }, inst) end
local function label(parent, text, size, pos, props)
	local l = new("TextLabel", { Size = size, Position = pos or UDim2.new(), BackgroundTransparency = 1, Font = BODY, TextScaled = true, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, Text = text, TextColor3 = C.text }, parent)
	if props then for k, v in pairs(props) do l[k] = v end end
	return l
end

------------------------------------------------------------------ window
local toggle = new("TextButton", { Name = "AdminToggle", Size = UDim2.fromOffset(150, 46), Position = UDim2.new(0, 12, 0.5, -86), BackgroundColor3 = C.bg, Font = FONT, TextScaled = true, Text = "🛡 Admin", TextColor3 = C.text }, gui)
round(toggle, 12)
new("UIStroke", { Thickness = 3, Color = C.accent, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, toggle)
new("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8) }, toggle)

local win = new("Frame", { Name = "Window", Size = UDim2.fromOffset(720, 470), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), BackgroundColor3 = C.bg, Visible = false }, gui)
round(win, 16)
new("UIStroke", { Thickness = 3, Color = C.accent }, win)
local scale = new("UIScale", {}, win)
local function fit()
	local vp = workspace.CurrentCamera.ViewportSize
	scale.Scale = math.clamp(math.min((vp.X - 20) / 720, (vp.Y - 60) / 470), 0.45, 1)
end
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
fit()

label(win, "🛡 Admin Panel", UDim2.new(0, 300, 0, 34), UDim2.fromOffset(16, 10), { Font = FONT })
local serverTag = label(win, "", UDim2.new(0, 300, 0, 20), UDim2.new(1, -370, 0, 18), { TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Right })
local close = new("TextButton", { Size = UDim2.fromOffset(40, 40), Position = UDim2.new(1, -52, 0, 8), BackgroundColor3 = C.bad, Font = FONT, TextScaled = true, Text = "X", TextColor3 = C.text }, win)
round(close, 10)

local side = new("Frame", { Name = "Side", Size = UDim2.new(0, 150, 1, -110), Position = UDim2.fromOffset(12, 56), BackgroundColor3 = C.side }, win)
round(side, 12)
new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, side)
new("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, side)
local content = new("Frame", { Size = UDim2.new(1, -186, 1, -110), Position = UDim2.fromOffset(174, 56), BackgroundColor3 = C.panel }, win)
round(content, 12)
local status = label(win, "Ready.", UDim2.new(1, -24, 0, 28), UDim2.new(0, 12, 1, -44), { TextColor3 = C.dim, Font = FONT })

local function setStatus(ok, msg)
	status.Text = (ok and "✅ " or "⚠️ ") .. tostring(msg or (ok and "Done." or "Failed."))
	status.TextColor3 = ok and C.good or C.warn
end

local function call(action, ...)
	local ok, a, b = pcall(function(...) return Remote:InvokeServer(action, ...) end, ...)
	if not ok then setStatus(false, "No answer from the server.") return nil end
	return a, b
end

-- a button that runs a command and shows the result
local function button(parent, text, color, size, onClick)
	local b = new("TextButton", { Size = size or UDim2.fromOffset(120, 36), BackgroundColor3 = color or C.accent, Font = FONT, TextScaled = true, Text = text, TextColor3 = C.text, AutoButtonColor = true }, parent)
	round(b, 8)
	new("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6), PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }, b)
	b.Activated:Connect(function() onClick(b) end)
	return b
end
-- a button you have to press twice (for dangerous things)
local function dangerButton(parent, text, size, onConfirm)
	local armed = false
	return button(parent, text, C.bad, size, function(b)
		if not armed then
			armed = true
			b.Text = "Sure? Tap again"
			task.delay(4, function() if armed then armed = false; b.Text = text end end)
		else
			armed = false
			b.Text = text
			onConfirm()
		end
	end)
end
local function row(parent, height, order)
	local f = new("Frame", { Size = UDim2.new(1, 0, 0, height or 36), BackgroundTransparency = 1, LayoutOrder = order or 0 }, parent)
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), VerticalAlignment = Enum.VerticalAlignment.Center }, f)
	return f
end
local function textbox(parent, placeholder, width, default)
	local t = new("TextBox", { Size = UDim2.fromOffset(width or 160, 36), BackgroundColor3 = C.side, Font = BODY, TextSize = 16, PlaceholderText = placeholder, PlaceholderColor3 = C.dim, Text = default or "", TextColor3 = C.text, ClearTextOnFocus = false }, parent)
	round(t, 8)
	return t
end
local function heading(parent, text, order)
	return label(parent, text, UDim2.new(1, 0, 0, 24), nil, { Font = FONT, TextColor3 = C.dim, LayoutOrder = order or 0 })
end
-- every tab is a scrolling page inside the content area
local function page()
	local s = new("ScrollingFrame", { Size = UDim2.new(1, -16, 1, -16), Position = UDim2.fromOffset(8, 8), BackgroundTransparency = 1, ScrollBarThickness = 6, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), Visible = false }, content)
	new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, s)
	return s
end

------------------------------------------------------------------ tabs
local pages, tabButtons, current = {}, {}, nil
local onShow = {}
local function show(name)
	current = name
	for n, p in pairs(pages) do p.Visible = n == name end
	for n, b in pairs(tabButtons) do b.BackgroundColor3 = n == name and C.accent or C.panel end
	if onShow[name] then task.spawn(onShow[name]) end
end
local TABS = { { "Overview", "📊 Overview" }, { "Players", "👥 Players" }, { "Events", "🎉 Events" }, { "Me", "🧭 Me" }, { "Bans", "🚫 Bans" }, { "Logs", "📋 Logs" } }
for i, t in ipairs(TABS) do
	pages[t[1]] = page()
	tabButtons[t[1]] = button(side, t[2], C.panel, UDim2.new(1, 0, 0, 44), function() show(t[1]) end)
	tabButtons[t[1]].LayoutOrder = i
	tabButtons[t[1]].Name = t[1] .. "Tab"
	tabButtons[t[1]].TextXAlignment = Enum.TextXAlignment.Left
end

------------------------------------------------------------------ Overview
local ov = pages.Overview
heading(ov, "Server", 1)
local serverText = label(ov, "Loading...", UDim2.new(1, 0, 0, 52), nil, { LayoutOrder = 2, TextColor3 = C.text })
heading(ov, "📢 Announcement to everyone", 3)
local annRow = row(ov, 40, 4)
local annBox = textbox(annRow, "Type a message...", 340)
button(annRow, "Send", C.good, UDim2.fromOffset(100, 36), function()
	setStatus(call("announce", annBox.Text))
	annBox.Text = ""
end)
heading(ov, "⚡ 2× cash for everyone in this server", 5)
local boostRow = row(ov, 40, 6)
for _, m in ipairs({ 15, 30, 60 }) do
	button(boostRow, m .. " min", C.warn, UDim2.fromOffset(100, 36), function() setStatus(call("boostAll", m)) end)
end
heading(ov, "⚠️ Restart this server (e.g. after publishing an update)", 7)
local sdRow = row(ov, 40, 8)
local sdBox = textbox(sdRow, "Message (optional)", 280)
dangerButton(sdRow, "Shut down", UDim2.fromOffset(150, 36), function() setStatus(call("shutdown", sdBox.Text)) end)

------------------------------------------------------------------ Players
local pl = pages.Players
local selected = nil -- userId
local playerData = {}
heading(pl, "Tap a player, then pick an action", 1)
local listRow = new("ScrollingFrame", { Size = UDim2.new(1, 0, 0, 44), BackgroundTransparency = 1, ScrollBarThickness = 4, AutomaticCanvasSize = Enum.AutomaticSize.X, CanvasSize = UDim2.new(), ScrollingDirection = Enum.ScrollingDirection.X, LayoutOrder = 2 }, pl)
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6) }, listRow)
local info = label(pl, "No player selected.", UDim2.new(1, 0, 0, 66), nil, { LayoutOrder = 3, TextColor3 = C.text })
heading(pl, "Give / take (use a minus number to take away)", 4)
local giveRow = row(pl, 40, 5)
local amountBox = textbox(giveRow, "Amount", 140, "1000000")
local function amount() return tonumber((amountBox.Text:gsub("[,%s$]", ""))) end
button(giveRow, "💰 Cash", C.good, UDim2.fromOffset(100, 36), function() if selected then setStatus(call("give", selected, "cash", amount())) end end)
button(giveRow, "🌟 Fame", C.purple, UDim2.fromOffset(100, 36), function() if selected then setStatus(call("give", selected, "fame", amount())) end end)
button(giveRow, "💠 Points", C.accent, UDim2.fromOffset(100, 36), function() if selected then setStatus(call("give", selected, "points", amount())) end end)
heading(pl, "Move", 6)
local moveRow = row(pl, 40, 7)
button(moveRow, "Go to them", C.accent, UDim2.fromOffset(120, 36), function() if selected then setStatus(call("teleportTo", selected)) end end)
button(moveRow, "Bring them", C.accent, UDim2.fromOffset(120, 36), function() if selected then setStatus(call("bring", selected)) end end)
button(moveRow, "Their toilet", C.accent, UDim2.fromOffset(120, 36), function() if selected then setStatus(call("goPlot", selected)) end end)
heading(pl, "Their toilet", 8)
local evRow = row(pl, 40, 9)
button(evRow, "🚨 Rush Hour", C.warn, UDim2.fromOffset(120, 36), function() if selected then setStatus(call("event", selected, "RushHour")) end end)
button(evRow, "✨ Clean all", C.good, UDim2.fromOffset(110, 36), function() if selected then setStatus(call("event", selected, "CleanAll")) end end)
button(evRow, "🌟 Golden", C.warn, UDim2.fromOffset(110, 36), function() if selected then setStatus(call("golden", selected)) end end)
local passRow = row(pl, 40, 10)
local passIndex = 1
local passBtn
passBtn = button(passRow, "Pass: " .. Store.PASSES[1].name, C.panel, UDim2.fromOffset(230, 36), function()
	passIndex = passIndex % #Store.PASSES + 1
	passBtn.Text = "Pass: " .. Store.PASSES[passIndex].name
end)
button(passRow, "Give pass (this server)", C.purple, UDim2.fromOffset(200, 36), function()
	if selected then setStatus(call("givePass", selected, Store.PASSES[passIndex].key)) end
end)
heading(pl, "Moderation", 11)
local modRow = row(pl, 40, 12)
local reasonBox = textbox(modRow, "Reason (optional)", 170)
button(modRow, "Kick", C.bad, UDim2.fromOffset(80, 36), function() if selected then setStatus(call("kick", selected, reasonBox.Text)) end end)
button(modRow, "Ban 1 day", C.bad, UDim2.fromOffset(100, 36), function() if selected then setStatus(call("ban", selected, 1440, reasonBox.Text)) end end)
dangerButton(modRow, "Ban forever", UDim2.fromOffset(120, 36), function() if selected then setStatus(call("ban", selected, -1, reasonBox.Text)) end end)
local resetRow = row(pl, 40, 13)
dangerButton(resetRow, "🗑 Reset their save", UDim2.fromOffset(200, 36), function() if selected then setStatus(call("reset", selected)) end end)

local function renderInfo()
	local d = selected and playerData[selected]
	if not d then info.Text = "No player selected." return end
	if d.loading then info.Text = d.display .. " (@" .. d.name .. ") is still loading..." return end
	info.Text = string.format("%s (@%s)   %s   ⭐ %.1f   👍 %d\n%s  •  Fame %s  •  🌀 %d flushes  •  💠 %d  •  %d served  •  Visitors: %s%s",
		d.display, d.name, Config.money(d.cash), d.rating, d.likes, d.stageName, Config.money(d.fame):sub(2), d.flushes, d.points, d.served, d.visitors, d.noSave and "  •  ⚠️ NOT SAVING" or "")
end

local function renderPlayers(list)
	playerData = {}
	for _, ch in ipairs(listRow:GetChildren()) do if ch:IsA("TextButton") then ch:Destroy() end end
	for _, d in ipairs(list) do
		playerData[d.userId] = d
		local b = button(listRow, d.display, d.userId == selected and C.accent or C.side, UDim2.fromOffset(130, 38), function()
			selected = d.userId
			renderPlayers(list)
		end)
		if d.userId == player.UserId then b.Text = d.display .. " (you)" end
	end
	if selected and not playerData[selected] then selected = nil end
	renderInfo()
end

local function refreshOverview()
	local data = call("overview")
	if type(data) ~= "table" then return end
	local s = data.server
	serverTag.Text = string.format("%s v%d • %s", s.studio and "STUDIO" or "LIVE", s.placeVersion, s.jobId)
	serverText.Text = string.format("Players %d / %d   •   Up %d:%02d:%02d   •   Server FPS %d", s.players, s.maxPlayers, s.uptime // 3600, (s.uptime // 60) % 60, s.uptime % 60, s.fps)
	if not selected then selected = player.UserId end
	renderPlayers(data.players)
end
onShow.Overview = refreshOverview
onShow.Players = refreshOverview

------------------------------------------------------------------ Events (whole server)
local ev = pages.Events
heading(ev, "Start on EVERY toilet in this server", 1)
local e1 = row(ev, 40, 2)
for _, e in ipairs({ { "RushHour", "🚨 Rush Hour" }, { "PipeBurst", "💦 Pipe Burst" }, { "Inspector", "📋 Inspector" } }) do
	button(e1, e[2], C.warn, UDim2.fromOffset(150, 36), function() setStatus(call("event", "all", e[1])) end)
end
local e2 = row(ev, 40, 3)
button(e2, "🏟 Halftime Rush", C.warn, UDim2.fromOffset(150, 36), function() setStatus(call("event", "all", "HalftimeRush")) end)
button(e2, "✨ Clean everything", C.good, UDim2.fromOffset(170, 36), function() setStatus(call("event", "all", "CleanAll")) end)
heading(ev, "Street events", 4)
local e3 = row(ev, 40, 5)
button(e3, "🌟 Golden Customer (best toilet)", C.warn, UDim2.fromOffset(280, 36), function() setStatus(call("golden", "best")) end)
label(ev, "Tip: to start something on one player's toilet, use the Players tab.", UDim2.new(1, 0, 0, 22), nil, { LayoutOrder = 6, TextColor3 = C.dim })

------------------------------------------------------------------ Me
local me = pages.Me
heading(me, "Walk speed", 1)
local sp = row(me, 40, 2)
for _, v in ipairs({ { 0, "Normal" }, { 32, "Fast" }, { 60, "Faster" }, { 100, "Zoom" } }) do
	button(sp, v[2], C.accent, UDim2.fromOffset(100, 36), function() setStatus(call("speed", v[1])) end)
end
heading(me, "Movement (only you can see/use this)", 3)
local mv = row(me, 40, 4)
local flying, noclip = false, false
local flyBtn, clipBtn
flyBtn = button(mv, "✈️ Fly: OFF", C.panel, UDim2.fromOffset(150, 36), function()
	flying = not flying
	flyBtn.Text = flying and "✈️ Fly: ON" or "✈️ Fly: OFF"
	flyBtn.BackgroundColor3 = flying and C.good or C.panel
end)
clipBtn = button(mv, "👻 Noclip: OFF", C.panel, UDim2.fromOffset(170, 36), function()
	noclip = not noclip
	clipBtn.Text = noclip and "👻 Noclip: ON" or "👻 Noclip: OFF"
	clipBtn.BackgroundColor3 = noclip and C.good or C.panel
end)
label(me, "Fly: move as normal; look up/down to climb. Space = up, Q = down.", UDim2.new(1, 0, 0, 20), nil, { LayoutOrder = 5, TextColor3 = C.dim })
heading(me, "Go to", 6)
local go = row(me, 40, 7)
button(go, "🛒 Loo Mart", C.accent, UDim2.fromOffset(130, 36), function() setStatus(call("goMart")) end)
button(go, "🏠 My toilet", C.accent, UDim2.fromOffset(130, 36), function() setStatus(call("goPlot", player.UserId)) end)
heading(me, "Quick gifts to yourself (testing)", 8)
local gift = row(me, 40, 9)
button(gift, "+$1M", C.good, UDim2.fromOffset(100, 36), function() setStatus(call("give", player.UserId, "cash", 1e6)) end)
button(gift, "+$1B", C.good, UDim2.fromOffset(100, 36), function() setStatus(call("give", player.UserId, "cash", 1e9)) end)
button(gift, "+10K fame", C.purple, UDim2.fromOffset(110, 36), function() setStatus(call("give", player.UserId, "fame", 10000)) end)
button(gift, "+50 💠", C.accent, UDim2.fromOffset(100, 36), function() setStatus(call("give", player.UserId, "points", 50)) end)

------------------------------------------------------------------ Bans
local bn = pages.Bans
heading(bn, "Ban or unban anyone (even if they're offline)", 1)
local b1 = row(bn, 40, 2)
local who = textbox(b1, "Username or user ID", 220)
local why = textbox(b1, "Reason (shown to them)", 240)
local b2 = row(bn, 40, 3)
for _, d in ipairs({ { 60, "1 hour" }, { 1440, "1 day" }, { 10080, "7 days" } }) do
	button(b2, "Ban " .. d[2], C.bad, UDim2.fromOffset(120, 36), function() setStatus(call("ban", who.Text, d[1], why.Text)) end)
end
dangerButton(b2, "Ban forever", UDim2.fromOffset(130, 36), function() setStatus(call("ban", who.Text, -1, why.Text)) end)
local b3 = row(bn, 40, 4)
button(b3, "Unban", C.good, UDim2.fromOffset(120, 36), function() setStatus(call("unban", who.Text)) end)
label(bn, "Bans work across all servers of the game. Admins can't be banned.", UDim2.new(1, 0, 0, 20), nil, { LayoutOrder = 5, TextColor3 = C.dim })

------------------------------------------------------------------ Logs
local lg = pages.Logs
local lgTop = row(lg, 40, 1)
button(lgTop, "🔄 Refresh", C.accent, UDim2.fromOffset(120, 36), function() onShow.Logs() end)
local actionsText = label(lg, "", UDim2.new(1, 0, 0, 0), nil, { LayoutOrder = 2, TextScaled = false, TextSize = 15, AutomaticSize = Enum.AutomaticSize.Y, TextYAlignment = Enum.TextYAlignment.Top })
onShow.Logs = function()
	local data = call("logs")
	if type(data) ~= "table" then return end
	local lines = { "ADMIN ACTIONS (this server)" }
	for _, a in ipairs(data.actions) do table.insert(lines, os.date("%H:%M", a.t) .. "  " .. a.who .. ": " .. a.what) end
	if #data.actions == 0 then table.insert(lines, "  (none yet)") end
	table.insert(lines, "")
	table.insert(lines, "ROBUX PURCHASES (this server)")
	for _, a in ipairs(data.purchases) do table.insert(lines, os.date("%H:%M", a.t) .. "  " .. a.who .. ": " .. a.what) end
	if #data.purchases == 0 then table.insert(lines, "  (none yet)") end
	actionsText.Text = table.concat(lines, "\n")
end

------------------------------------------------------------------ open / close
local function setOpen(open)
	win.Visible = open
	if open then show(current or "Overview") end
end
toggle.Activated:Connect(function() setOpen(not win.Visible) end)
close.Activated:Connect(function() setOpen(false) end)
UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == Enum.KeyCode.F2 then setOpen(not win.Visible) end
end)
-- keep the numbers fresh while the panel is open
task.spawn(function()
	while true do
		task.wait(3)
		if win.Visible and (current == "Overview" or current == "Players") then refreshOverview() end
	end
end)

------------------------------------------------------------------ fly + noclip (your own character only)
local flyVel, flyAlign, flyAtt
local function stopFly()
	for _, x in ipairs({ flyVel, flyAlign, flyAtt }) do if x then x:Destroy() end end
	flyVel, flyAlign, flyAtt = nil, nil, nil
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then hum.PlatformStand = false end
end
RunService.RenderStepped:Connect(function()
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (root and hum) then return end
	if flying then
		if not flyVel or flyVel.Parent ~= root then
			stopFly()
			flyAtt = new("Attachment", { Name = "AdminFlyAtt" }, root)
			flyVel = new("LinearVelocity", { Attachment0 = flyAtt, MaxForce = 1e6, RelativeTo = Enum.ActuatorRelativeTo.World, VectorVelocity = Vector3.zero }, root)
			flyAlign = new("AlignOrientation", { Attachment0 = flyAtt, Mode = Enum.OrientationAlignmentMode.OneAttachment, MaxTorque = 1e6, Responsiveness = 30 }, root)
		end
		hum.PlatformStand = true
		local cam = workspace.CurrentCamera
		local move = hum.MoveDirection
		local speed = math.max(60, hum.WalkSpeed * 2)
		local vel = move * speed + Vector3.new(0, cam.CFrame.LookVector.Y * speed * move.Magnitude, 0)
		if UserInputService:IsKeyDown(Enum.KeyCode.Space) then vel += Vector3.new(0, speed * 0.7, 0) end
		if UserInputService:IsKeyDown(Enum.KeyCode.Q) then vel -= Vector3.new(0, speed * 0.7, 0) end
		flyVel.VectorVelocity = vel
		local look = cam.CFrame.LookVector * Vector3.new(1, 0, 1)
		if look.Magnitude > 0.01 then flyAlign.CFrame = CFrame.lookAt(Vector3.zero, look) end
	elseif flyVel then
		stopFly()
	end
end)
RunService.Stepped:Connect(function()
	if not noclip then return end
	local char = player.Character
	if not char then return end
	for _, p in ipairs(char:GetDescendants()) do
		if p:IsA("BasePart") then p.CanCollide = false end
	end
end)
player.CharacterAdded:Connect(function()
	flyVel, flyAlign, flyAtt = nil, nil, nil
end)

show("Overview")
win.Visible = false
