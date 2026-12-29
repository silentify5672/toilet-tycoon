-- Owner-only admin panel (server side).
-- Only the game's owner (and anyone added to EXTRA_ADMINS) ever receives the panel, and EVERY request
-- is checked again here, so nobody else can use these commands even with an exploit.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")

local Config = require(ReplicatedStorage.Config)
local Shared = require(script.Parent.Modules.Shared)
local Plot = require(script.Parent.Modules.Plot)
local Remotes = ReplicatedStorage.Remotes

local EXTRA_ADMINS = {
	[5125453911] = true, -- silentify56721 (owner)
}

local function isAdmin(p: Player): boolean
	if typeof(p) ~= "Instance" or not p:IsA("Player") then return false end
	if EXTRA_ADMINS[p.UserId] then return true end
	if game.CreatorType == Enum.CreatorType.User then return p.UserId == game.CreatorId end
	local ok, rank = pcall(function() return p:GetRankInGroup(game.CreatorId) end)
	return ok and rank == 255
end

------------------------------------------------------------------ log
local actionLog = {}
local function log(admin: Player, text: string)
	table.insert(actionLog, 1, { t = os.time(), who = admin.Name, what = text })
	while #actionLog > 60 do table.remove(actionLog) end
	print("[Admin] " .. admin.Name .. ": " .. text)
end

------------------------------------------------------------------ server stats
local startedAt = os.clock()
local fps = 60
do
	local frames, t0 = 0, os.clock()
	RunService.Heartbeat:Connect(function()
		frames += 1
		local now = os.clock()
		if now - t0 >= 2 then fps = frames / (now - t0); frames, t0 = 0, now end
	end)
end

------------------------------------------------------------------ helpers
local function filterFor(admin: Player, text: string, target: Player?): string?
	if type(text) ~= "string" then return nil end
	text = string.sub(text, 1, 200)
	if #text == 0 then return "" end
	local ok, res = pcall(function()
		local f = TextService:FilterStringAsync(text, admin.UserId)
		if target then return f:GetNonChatStringForUserAsync(target.UserId) end
		return f:GetNonChatStringForBroadcastAsync()
	end)
	return ok and res or nil
end

local function playerById(id): Player?
	if type(id) ~= "number" then return nil end
	return Players:GetPlayerByUserId(id)
end

local function num(v, lo, hi): number?
	if type(v) ~= "number" or v ~= v then return nil end
	return math.clamp(v, lo, hi)
end

local function playerInfo(p: Player)
	local d = Shared.profiles[p]
	local plot = Shared.plots[p]
	if not d then return { userId = p.UserId, name = p.Name, display = p.DisplayName, loading = true } end
	return {
		userId = p.UserId, name = p.Name, display = p.DisplayName,
		cash = d.cash, fame = math.floor(d.fame), stage = d.run.stage, stageName = Config.STAGES[d.run.stage].name,
		flushes = d.flushes or 0, points = d.plungerPoints or 0, rating = plot and math.floor(plot:rating() * 10 + 0.5) / 10 or 0,
		likes = d.stats.likesReceived or 0, served = d.stats.customersServed or 0, noSave = d._noSave == true,
		visitors = d.settings.visitors or "Open", slot = p:GetAttribute("PlotSlot"),
	}
end

local function serverInfo()
	return {
		players = #Players:GetPlayers(), maxPlayers = Players.MaxPlayers, uptime = math.floor(os.clock() - startedAt),
		fps = math.floor(fps + 0.5), studio = RunService:IsStudio(), placeVersion = game.PlaceVersion, jobId = string.sub(game.JobId, 1, 8),
	}
end

-- start one event on one toilet
local EVENTS = { RushHour = true, PipeBurst = true, Inspector = true, HalftimeRush = true }
local function eventOn(p: Player, kind: string): boolean
	local plot = Shared.plots[p]
	if not plot or not plot.alive then return false end
	if kind == "CleanAll" then plot:cleanAll() return true end
	if kind == "RushHour" then plot:buyRushHour() return true end
	if not EVENTS[kind] or plot.event then return false end
	return plot:startEvent(kind) == true
end

-- wipe a player's progress and rebuild their toilet (Robux receipts are kept)
local function resetPlayer(p: Player)
	local old = Shared.profiles[p]
	local oldPlot = Shared.plots[p]
	if not old or not oldPlot then return false end
	local d = Shared.newData()
	d.receipts = old.receipts or {}
	d._noSave = old._noSave
	Shared.profiles[p] = d
	local slot = oldPlot.slot
	oldPlot:destroy()
	Shared.plots[p] = Plot.new(slot, p, d, Shared.Economy)
	Shared.sync(p)
	Shared.sendHome(p)
	return true
end

------------------------------------------------------------------ requests
local lastCall = {}
local handlers = {}

handlers.overview = function(admin)
	local list = {}
	for _, p in ipairs(Players:GetPlayers()) do table.insert(list, playerInfo(p)) end
	table.sort(list, function(a, b) return a.name:lower() < b.name:lower() end)
	return { server = serverInfo(), players = list }
end

handlers.logs = function(admin)
	return { actions = actionLog, purchases = Shared.purchaseLog or {} }
end

handlers.give = function(admin, userId, kind, amount)
	local p = playerById(userId)
	local d = p and Shared.profiles[p]
	amount = num(amount, -1e15, 1e15)
	if not d or not amount then return false, "Player or amount not valid." end
	local plot = Shared.plots[p]
	if kind == "cash" then
		d.cash = math.max(0, d.cash + amount)
	elseif kind == "fame" then
		local before = Config.fameLevel(d.fame)
		d.fame = math.max(0, d.fame + amount)
		local after = Config.fameLevel(d.fame)
		if plot and after > before then plot:fameUp(after) end
		if plot then plot:applyStyle() end
	elseif kind == "points" then
		d.plungerPoints = math.max(0, (d.plungerPoints or 0) + math.floor(amount))
	else
		return false, "Unknown kind."
	end
	Shared.sync(p)
	if plot then plot:pushStats() end
	log(admin, string.format("gave %s %s %s", p.Name, tostring(amount), kind))
	if p ~= admin then Remotes.Notify:FireClient(p, string.format("🎁 An admin gave you %s %s!", kind == "cash" and Config.money(amount) or tostring(amount), kind == "cash" and "" or kind)) end
	return true, "Done!"
end

handlers.teleportTo = function(admin, userId)
	local p = playerById(userId)
	local root = p and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
	if not root or not admin.Character then return false, "They have no character right now." end
	Shared.teleport(admin, root.CFrame * CFrame.new(0, 0, 4))
	return true, "Teleported to " .. p.DisplayName
end

handlers.bring = function(admin, userId)
	local p = playerById(userId)
	local me = admin.Character and admin.Character:FindFirstChild("HumanoidRootPart")
	if not p or not p.Character or not me then return false, "Can't bring them right now." end
	Shared.teleport(p, me.CFrame * CFrame.new(0, 0, -4))
	log(admin, "brought " .. p.Name)
	return true, "Brought " .. p.DisplayName
end

handlers.goPlot = function(admin, userId)
	local p = playerById(userId)
	local plot = p and Shared.plots[p]
	if not plot then return false, "No toilet found." end
	Shared.teleport(admin, plot:frontCFrame())
	return true, "Went to " .. p.DisplayName .. "'s toilet"
end

handlers.goMart = function(admin)
	Shared.teleport(admin, workspace.World.LooMart.Arrival.CFrame)
	return true, "Went to the Loo Mart"
end

handlers.kick = function(admin, userId, reason)
	local p = playerById(userId)
	if not p then return false, "Player not found." end
	if p == admin then return false, "You can't kick yourself." end
	local msg = filterFor(admin, reason or "", p) or ""
	log(admin, "kicked " .. p.Name .. (msg ~= "" and (" (" .. msg .. ")") or ""))
	p:Kick("You were removed by an admin." .. (msg ~= "" and (" Reason: " .. msg) or ""))
	return true, "Kicked " .. p.Name
end

local function resolveUserId(target): number?
	if type(target) == "number" then return target end
	if type(target) ~= "string" then return nil end
	if tonumber(target) then return tonumber(target) end
	local ok, id = pcall(function() return Players:GetUserIdFromNameAsync(target) end)
	return ok and id or nil
end

handlers.ban = function(admin, target, minutes, reason)
	local id = resolveUserId(target)
	if not id then return false, "Couldn't find that player." end
	if id == admin.UserId or EXTRA_ADMINS[id] then return false, "You can't ban an admin." end
	minutes = num(minutes, -1, 525600) or -1
	local duration = minutes <= 0 and -1 or math.floor(minutes * 60)
	local msg = filterFor(admin, reason or "", nil) or ""
	local ok, err = pcall(function()
		Players:BanAsync({
			UserIds = { id }, ApplyToUniverse = true, Duration = duration,
			DisplayReason = msg ~= "" and msg or "You were banned from Toilet Tycoon.",
			PrivateReason = "Banned by " .. admin.Name .. ": " .. tostring(reason), ExcludeAltAccounts = false,
		})
	end)
	if not ok then return false, "Ban failed: " .. tostring(err) end
	log(admin, string.format("banned %d for %s", id, duration < 0 and "forever" or (minutes .. " min")))
	return true, "Banned " .. tostring(target)
end

handlers.unban = function(admin, target)
	local id = resolveUserId(target)
	if not id then return false, "Couldn't find that player." end
	local ok, err = pcall(function() Players:UnbanAsync({ UserIds = { id }, ApplyToUniverse = true }) end)
	if not ok then return false, "Unban failed: " .. tostring(err) end
	log(admin, "unbanned " .. id)
	return true, "Unbanned " .. tostring(target)
end

handlers.reset = function(admin, userId)
	local p = playerById(userId)
	if not p then return false, "Player not found." end
	if not resetPlayer(p) then return false, "Couldn't reset right now." end
	log(admin, "reset the save of " .. p.Name)
	if p ~= admin then Remotes.Notify:FireClient(p, "An admin reset your toilet.") end
	return true, "Reset " .. p.DisplayName .. "'s save"
end

handlers.event = function(admin, userId, kind)
	if type(kind) ~= "string" then return false, "No event chosen." end
	local targets = userId == "all" and Players:GetPlayers() or { playerById(userId) }
	local n = 0
	for _, p in ipairs(targets) do if p and eventOn(p, kind) then n += 1 end end
	log(admin, string.format("started %s on %s (%d toilets)", kind, userId == "all" and "everyone" or tostring(userId), n))
	return n > 0, n > 0 and ("Started on " .. n .. " toilet" .. (n == 1 and "" or "s")) or "Nothing started (an event may already be running)."
end

handlers.golden = function(admin, userId)
	local target = userId ~= "best" and playerById(userId) or nil
	task.spawn(function()
		while Shared.isGoldenRunning() do task.wait(1) end
		Shared.runGolden(target)
	end)
	log(admin, "sent the Golden Customer" .. (target and (" to " .. target.Name) or ""))
	return true, Shared.isGoldenRunning() and "Queued: one is already walking." or "The Golden Customer is on the way!"
end

handlers.announce = function(admin, text)
	local msg = filterFor(admin, text, nil)
	if not msg or msg == "" then return false, "Type a message first." end
	Remotes.Event:FireAllClients("📢 Announcement", msg, 10)
	log(admin, "announced: " .. msg)
	return true, "Sent!"
end

handlers.boostAll = function(admin, minutes)
	minutes = num(minutes, 1, 240)
	if not minutes then return false, "Bad time." end
	for _, p in ipairs(Players:GetPlayers()) do
		local d = Shared.profiles[p]
		if d then
			d.boostUntil = math.max(d.boostUntil or 0, os.time()) + math.floor(minutes * 60)
			Shared.sync(p)
		end
	end
	Remotes.Event:FireAllClients("⚡ 2× CASH FOR EVERYONE!", string.format("A gift from the owner: double cash for %d minutes!", minutes), 8)
	log(admin, "gave everyone 2x cash for " .. minutes .. " min")
	return true, "Everyone has 2× cash!"
end

handlers.speed = function(admin, value)
	value = num(value, 0, 150) or 0
	admin:SetAttribute("AdminSpeed", value > 0 and value or nil)
	local hum = admin.Character and admin.Character:FindFirstChildOfClass("Humanoid")
	if hum and value == 0 then hum.WalkSpeed = 16 end
	return true, value > 0 and ("Speed " .. value) or "Normal speed"
end

handlers.givePass = function(admin, userId, key)
	local p = playerById(userId)
	if not p or type(key) ~= "string" or not Shared.givePass then return false, "Not valid." end
	Shared.givePass(p, key)
	log(admin, "gave pass " .. key .. " to " .. p.Name .. " (this server only)")
	return true, "Given until they leave."
end

handlers.shutdown = function(admin, reason)
	local msg = filterFor(admin, reason or "", nil) or ""
	log(admin, "shut down the server")
	Remotes.Event:FireAllClients("⚠️ Server restarting", msg ~= "" and msg or "The toilet is closing for an update. Please rejoin in a minute!", 6)
	task.delay(6, function()
		for _, p in ipairs(Players:GetPlayers()) do
			p:Kick("Server closed for an update. Your progress was saved. Please rejoin!")
		end
	end)
	return true, "Closing in 6 seconds..."
end

Remotes.Admin.OnServerInvoke = function(player: Player, action, ...)
	if not isAdmin(player) then
		warn("[Admin] blocked admin request from " .. player.Name)
		return false, "Not allowed."
	end
	local now = os.clock()
	if now - (lastCall[player] or 0) < 0.15 then return false, "Slow down a little." end
	lastCall[player] = now
	local h = type(action) == "string" and handlers[action]
	if not h then return false, "Unknown command." end
	local ok, a, b = pcall(h, player, ...)
	if not ok then
		warn("[Admin] " .. tostring(action) .. " failed: " .. tostring(a))
		return false, "Something went wrong."
	end
	return a, b
end

------------------------------------------------------------------ hand the panel to admins only
local function givePanel(p: Player)
	if not isAdmin(p) then return end
	local pg = p:WaitForChild("PlayerGui", 30)
	if not pg or pg:FindFirstChild("AdminPanel") then return end
	local gui = ServerStorage:FindFirstChild("AdminPanel")
	if gui then gui:Clone().Parent = pg end
end
Players.PlayerAdded:Connect(givePanel)
for _, p in ipairs(Players:GetPlayers()) do task.spawn(givePanel, p) end
Players.PlayerRemoving:Connect(function(p) lastCall[p] = nil end)
