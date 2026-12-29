-- Toilet Tycoon server entry point: save data, plots, cash, prompts, shop, teleports and building.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Config)
local Catalog = require(ReplicatedStorage.Catalog)
local Plot = require(script.Parent.Modules.Plot)
local Remotes = ReplicatedStorage.Remotes

local profiles: { [Player]: any } = {}
local plots: { [Player]: any } = {}
-- shared with the Admin script (server only)
local Shared = require(script.Parent.Modules.Shared)
Shared.profiles = profiles
Shared.plots = plots
Shared.purchaseLog = {}
local function logPurchase(p: Player, what: string)
	table.insert(Shared.purchaseLog, 1, { t = os.time(), who = p.Name, what = what })
	while #Shared.purchaseLog > 50 do table.remove(Shared.purchaseLog) end
end

------------------------------------------------------------------ save data
local function newData()
	return {
		version = 1,
		cash = Config.START_CASH,
		plungerPoints = 0,
		flushes = 0,
		fame = 0, -- permanent
		perks = {},       -- perk id -> level (bought with Plunger Points)
		staffLevels = {}, -- worker id -> best training level (Loyal Staff perk)
		run = { stage = 1, stalls = { 1 }, tools = {}, workers = {}, earnedThisRun = 0 },
		inventory = {}, -- decor id -> count owned
		owned = {},     -- design id -> true
		designs = { Toilet = {}, Door = {}, Walls = Catalog.DEFAULTS.Walls, Floor = Catalog.DEFAULTS.Floor },
		decor = { placed = {} },
		styles = { unlocked = { "Shabby" }, current = "Shabby" },
		settings = { visitors = "Open", helpers = "Friends", performanceMode = false },
		stats = { customersServed = 0, likesReceived = 0, toiletsVisited = 0 },
		likesGiven = {}, -- owner userId -> day number (one like per toilet per day)
		receipts = {},   -- last Robux purchase IDs, so a purchase is never granted twice
		boostUntil = 0,  -- 2x Cash boost end time (os.time)
		daily = { last = 0, streak = 0 }, -- daily reward: last day claimed (UTC day number) and streak
		badges = {},     -- badge key -> true once awarded
		tutorial = 1,    -- tutorial step; past the last step = done
	}
end

-- Fill in any keys an older save is missing (only for dictionary-style tables)
local function reconcile(data, defaults)
	for k, v in pairs(defaults) do
		if data[k] == nil then
			data[k] = v
		elseif type(v) == "table" and type(data[k]) == "table" and #v == 0 then
			reconcile(data[k], v)
		end
	end
	return data
end

local store = nil
-- Studio playtests use their own save, so test cheats never touch real player progress
local STORE_NAME = RunService:IsStudio() and "ToiletData_studio" or "ToiletData_v1"
pcall(function() store = DataStoreService:GetDataStore(STORE_NAME) end)

local function keyFor(player: Player) return "u_" .. player.UserId end

local function load(player: Player)
	if store then
		for attempt = 1, 3 do
			local ok, res = pcall(function() return store:GetAsync(keyFor(player)) end)
			if ok then
				return reconcile(type(res) == "table" and res or newData(), newData()), true
			end
			warn("[Save] load failed (" .. attempt .. "): " .. tostring(res))
			if string.find(tostring(res), "Studio access") then break end -- retrying won't help in Studio
			task.wait(attempt)
		end
	end
	local d = newData()
	d._noSave = true -- never overwrite a real save with fresh data after a failed load
	return d, false
end

local function save(player: Player): boolean
	local d = profiles[player]
	if not d or d._noSave or not store then return false end
	local copy = {}
	for k, v in pairs(d) do if string.sub(k, 1, 1) ~= "_" then copy[k] = v end end
	for attempt = 1, 3 do
		local ok, err = pcall(function()
			store:UpdateAsync(keyFor(player), function() return copy end)
		end)
		if ok then return true end
		warn("[Save] save failed (" .. attempt .. "): " .. tostring(err))
		task.wait(attempt)
	end
	return false
end

------------------------------------------------------------------ economy
local Economy = {}

local function sync(player: Player)
	local d = profiles[player]
	if not d then return end
	player:SetAttribute("Cash", d.cash)
	player:SetAttribute("PlungerPoints", d.plungerPoints or 0)
	player:SetAttribute("Flushes", d.flushes or 0)
	player:SetAttribute("BoostUntil", d.boostUntil or 0)
	local ls = player:FindFirstChild("leaderstats")
	if ls then
		ls.Cash.Value = d.cash
		if ls:FindFirstChild("Flushes") then ls.Flushes.Value = d.flushes or 0 end
	end
end
Economy.sync = sync

function Economy.add(player: Player, amount: number)
	local d = profiles[player]
	if not d or amount <= 0 then return end
	d.cash += amount
	d.run.earnedThisRun += amount
	sync(player)
end

function Economy.spend(player: Player, amount: number): boolean
	local d = profiles[player]
	if not d or type(amount) ~= "number" or amount < 0 or d.cash < amount then return false end
	d.cash -= amount
	sync(player)
	return true
end

Shared.Economy = Economy
Shared.sync = sync
Shared.newData = newData
Shared.save = save

------------------------------------------------------------------ plots
local function freeSlot(): Model?
	local slots = workspace.Plots:GetChildren()
	table.sort(slots, function(a, b) return a:GetAttribute("Slot") < b:GetAttribute("Slot") end)
	for _, s in ipairs(slots) do
		if not s:GetAttribute("OwnerId") then return s end
	end
	return nil
end

-- Load the area first (StreamingEnabled) so the player never lands on floor that isn't there yet
local function teleport(player: Player, cf: CFrame)
	pcall(function() player:RequestStreamAroundAsync(cf.Position, 5) end)
	local char = player.Character
	if char then char:PivotTo(cf) end
end

local function sendHome(player: Player)
	local plot = plots[player]
	if plot then teleport(player, plot:frontCFrame()) end
end
Shared.teleport = teleport
Shared.sendHome = sendHome

-- After a flush: throw the old toilet away and build a fresh one from the reset save data
function Economy.rebuild(player: Player, gained: number, rewards: { string })
	local old = plots[player]
	if not old or not profiles[player] then return end
	local slot = old.slot
	old:destroy()
	if not player.Parent then return end
	plots[player] = Plot.new(slot, player, profiles[player], Economy)
	sync(player)
	sendHome(player)
	if Economy.badge then
		Economy.badge(player, "Flush1")
		if (profiles[player].flushes or 0) >= 5 then Economy.badge(player, "Flush5") end
	end
	Remotes.Event:FireClient(player, "🌀 FLUSHED!", string.format("+%d 💠 Plunger Points! Spend them on perks in Upgrades.", gained), 7)
	if #rewards > 0 then
		task.delay(3, function()
			if player.Parent then Remotes.Notify:FireClient(player, "🎁 Flush reward: " .. table.concat(rewards, ", ") .. "! Equip it at the Loo Mart.") end
		end)
	end
end

local function onPlayerAdded(player: Player)
	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	local cash = Instance.new("NumberValue")
	cash.Name = "Cash"
	cash.Parent = ls
	local fl = Instance.new("IntValue")
	fl.Name = "Flushes"
	fl.Parent = ls
	ls.Parent = player
	player:SetAttribute("Paper", 0)

	local data, loaded = load(player)
	if not player.Parent then return end -- left while loading
	profiles[player] = data
	sync(player)

	local slot = freeSlot()
	if not slot then
		player:Kick("This server is full. Please join another one!")
		return
	end
	slot:SetAttribute("OwnerId", player.UserId)
	plots[player] = Plot.new(slot, player, data, Economy)
	player:SetAttribute("PlotSlot", slot:GetAttribute("Slot"))

	player.CharacterAdded:Connect(function()
		task.wait(0.2)
		sendHome(player)
	end)
	if player.Character then sendHome(player) end
	if not loaded then
		task.delay(3, function()
			local msg = RunService:IsStudio() and "Saving is off: turn on 'Enable Studio Access to API Services' in Game Settings > Security." or "Couldn't load your save. Progress this session won't be saved. Please rejoin!"
			Remotes.Notify:FireClient(player, msg)
		end)
	end
end

local function onPlayerRemoving(player: Player)
	save(player)
	local plot = plots[player]
	if plot then
		plot.slot:SetAttribute("OwnerId", nil)
		plot:destroy()
	end
	plots[player] = nil
	profiles[player] = nil
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)
for _, p in ipairs(Players:GetPlayers()) do task.spawn(onPlayerAdded, p) end

-- autosave every 60 s, and save everyone when the server shuts down
task.spawn(function()
	while true do
		task.wait(60)
		for player in pairs(profiles) do task.spawn(save, player) end
	end
end)
game:BindToClose(function()
	local pending = 0
	for player in pairs(profiles) do
		pending += 1
		task.spawn(function() save(player); pending -= 1 end)
	end
	local t0 = os.clock()
	while pending > 0 and os.clock() - t0 < 25 do task.wait(0.2) end
end)

------------------------------------------------------------------ prompts
ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, player: Player)
	for _, plot in pairs(plots) do
		if plot.building and prompt:IsDescendantOf(plot.building) then
			plot:onPrompt(player, prompt)
			return
		end
	end
end)

------------------------------------------------------------------ RemoteGuard: rate limit + type checks
local lastCalls: { [Player]: { number } } = {}
local function allowed(player: Player, perSecond: number?): boolean
	local now = os.clock()
	local list = lastCalls[player] or {}
	lastCalls[player] = list
	for i = #list, 1, -1 do
		if now - list[i] > 1 then table.remove(list, i) end
	end
	if #list >= (perSecond or 8) then return false end
	table.insert(list, now)
	return true
end
Players.PlayerRemoving:Connect(function(p) lastCalls[p] = nil end)

local function isId(v) return type(v) == "string" and #v > 0 and #v <= 40 end

-- Server -> client remotes: drain anything a client fires at them so it can't pile up in a queue
for _, name in ipairs({ "Popup", "Notify", "Sound", "Event", "FlushFx" }) do
	Remotes[name].OnServerEvent:Connect(function() end)
end
local function isNum(v) return type(v) == "number" and v == v and math.abs(v) < 1e6 end

Remotes.Buy.OnServerEvent:Connect(function(player: Player, id)
	if not isId(id) or not allowed(player) then return end
	local plot = plots[player]
	if plot then plot:buy(player, id) end
end)

Remotes.Board.OnServerEvent:Connect(function(player: Player)
	if not allowed(player) then return end
	local plot = plots[player]
	if plot then plot:sendBoard() end
end)

------------------------------------------------------------------ teleports (Shop / Home)
local lastTeleport: { [Player]: number } = {}
Remotes.Teleport.OnServerEvent:Connect(function(player: Player, where)
	if where ~= "shop" and where ~= "home" then return end
	local now = os.clock()
	if now - (lastTeleport[player] or 0) < 3 then return end
	lastTeleport[player] = now
	local char = player.Character
	if not char then return end
	if where == "shop" then
		teleport(player, workspace.World.LooMart.Arrival.CFrame)
	else
		sendHome(player)
	end
end)
Players.PlayerRemoving:Connect(function(p) lastTeleport[p] = nil end)

------------------------------------------------------------------ Loo Mart shop
local function shopData(player: Player)
	local d = profiles[player]
	local plot = plots[player]
	if not d or not plot then return nil end
	return {
		cash = d.cash,
		inventory = d.inventory,
		owned = d.owned,
		designs = d.designs,
		placed = #d.decor.placed,
		limit = plot:decorLimit(),
		stage = d.run.stage,
	}
end

Remotes.GetData.OnServerInvoke = function(player: Player)
	if not allowed(player, 6) then return nil end
	return shopData(player)
end

Remotes.ShopBuy.OnServerEvent:Connect(function(player: Player, id)
	if not isId(id) or not allowed(player) then return end
	local d = profiles[player]
	local item = Catalog.byId[id]
	if not d or not item or item.price <= 0 or item.gift then return end
	if item.pass and player:GetAttribute("Pass_" .. item.pass) ~= true then
		Remotes.Notify:FireClient(player, "This needs a pack from the 💎 Store first!")
		return
	end
	if item.cat == "Decor" then
		if (d.inventory[id] or 0) >= 99 then return end
		if not Economy.spend(player, item.price) then
			Remotes.Notify:FireClient(player, "Not enough cash yet!")
			return
		end
		d.inventory[id] = (d.inventory[id] or 0) + 1
		Remotes.Notify:FireClient(player, "Bought " .. item.name .. "! Place it with 🔨 Build.")
	else
		if d.owned[id] then return end
		if not Economy.spend(player, item.price) then
			Remotes.Notify:FireClient(player, "Not enough cash yet!")
			return
		end
		d.owned[id] = true
		Remotes.Notify:FireClient(player, "Bought " .. item.name .. "! Tap Equip to use it.")
	end
	Remotes.ShopBuy:FireClient(player, shopData(player))
end)

Remotes.Equip.OnServerEvent:Connect(function(player: Player, id)
	if not isId(id) or not allowed(player) then return end
	local plot = plots[player]
	if not plot then return end
	plot:equip(id)
	Remotes.ShopBuy:FireClient(player, shopData(player))
end)

------------------------------------------------------------------ Studio-only test helper (never exists in a live server)
if RunService:IsStudio() then
	local give = Instance.new("BindableFunction")
	give.Name = "DebugGiveCash"
	give.OnInvoke = function(player: Player, amount: number, fame: number?)
		Economy.add(player, amount)
		if fame and profiles[player] then profiles[player].fame += fame end
		return profiles[player] and profiles[player].cash
	end
	give.Parent = game:GetService("ServerStorage")
	local ev = Instance.new("BindableFunction")
	ev.Name = "DebugEvent"
	ev.OnInvoke = function(player: Player, kind: string)
		local plot = plots[player]
		return plot and plot:debugEvent(kind)
	end
	ev.Parent = game:GetService("ServerStorage")
	local buy = Instance.new("BindableFunction")
	buy.Name = "DebugBuy"
	buy.OnInvoke = function(player: Player, id: string)
		local plot = plots[player]
		if plot then plot:buy(player, id) end
		return profiles[player] and profiles[player].cash
	end
	buy.Parent = game:GetService("ServerStorage")
	local pts = Instance.new("BindableFunction")
	pts.Name = "DebugPoints"
	pts.OnInvoke = function(player: Player, n: number)
		local d = profiles[player]
		if not d then return nil end
		d.plungerPoints = (d.plungerPoints or 0) + n
		sync(player)
		return d.plungerPoints
	end
	pts.Parent = game:GetService("ServerStorage")
end

------------------------------------------------------------------ visiting
-- Players never bump into each other, so nobody can block a door, queue or stall
local PhysicsService = game:GetService("PhysicsService")
pcall(function() PhysicsService:RegisterCollisionGroup("Players") end)
PhysicsService:CollisionGroupSetCollidable("Players", "Players", false)
local function groupCharacter(char: Model)
	local function set(d) if d:IsA("BasePart") then d.CollisionGroup = "Players" end end
	for _, d in ipairs(char:GetDescendants()) do set(d) end
	char.DescendantAdded:Connect(set)
end
local function hookCollisions(p: Player)
	p.CharacterAdded:Connect(groupCharacter)
	if p.Character then groupCharacter(p.Character) end
end
Players.PlayerAdded:Connect(hookCollisions)
for _, p in ipairs(Players:GetPlayers()) do hookCollisions(p) end

local friendCache = {}
local function isFriend(p: Player, ownerId: number): boolean
	local key = p.UserId .. ":" .. ownerId
	local c = friendCache[key]
	if c and os.clock() - c.t < 120 then return c.v end
	local ok, v = pcall(function() return p:IsFriendsWith(ownerId) end)
	v = ok and v == true
	friendCache[key] = { v = v, t = os.clock() }
	return v
end
Players.PlayerRemoving:Connect(function(p)
	for k in pairs(friendCache) do
		if string.find(k, tostring(p.UserId), 1, true) then friendCache[k] = nil end
	end
end)

-- May this player walk into owner's toilet? (owner chooses Open / Friends / Closed)
local function canVisit(p: Player, owner: Player): boolean
	if p == owner then return true end
	local d = profiles[owner]
	local mode = d and d.settings and d.settings.visitors or "Open"
	if mode == "Open" then return true end
	if mode == "Friends" then return isFriend(p, owner.UserId) end
	return false
end
Economy.canVisit = canVisit

local function visitList(viewer: Player)
	local list = {}
	for owner, plot in pairs(plots) do
		local d = profiles[owner]
		if owner ~= viewer and owner.Parent and d and plot.alive then
			table.insert(list, {
				userId = owner.UserId, name = owner.DisplayName, stage = Config.STAGES[d.run.stage].name,
				rating = owner:GetAttribute("Rating") or Config.START_RATING, likes = d.stats.likesReceived or 0,
				flushes = d.flushes or 0, mode = d.settings.visitors or "Open", allowed = canVisit(viewer, owner),
			})
		end
	end
	table.sort(list, function(a, b) return a.likes > b.likes end)
	local mine = profiles[viewer] and profiles[viewer].settings.visitors or "Open"
	return list, mine
end

local function onWhosePlot(p: Player): Player?
	local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
	if not root then return nil end
	for owner, plot in pairs(plots) do
		local lp = plot.cf:PointToObjectSpace(root.Position)
		if math.abs(lp.X) <= 50 and math.abs(lp.Z) <= 50 then return owner end
	end
	return nil
end

Remotes.Visit.OnServerEvent:Connect(function(player: Player, action, arg)
	if type(action) ~= "string" or not allowed(player, 4) then return end
	local d = profiles[player]
	if not d then return end
	if action == "list" then
		Remotes.Visit:FireClient(player, "list", visitList(player))
	elseif action == "mode" then
		if arg ~= "Open" and arg ~= "Friends" and arg ~= "Closed" then return end
		d.settings.visitors = arg
		local text = { Open = "Your toilet is open to everyone.", Friends = "Only friends can come in now.", Closed = "Your toilet is closed to visitors." }
		Remotes.Notify:FireClient(player, text[arg])
		Remotes.Visit:FireClient(player, "list", visitList(player))
	elseif action == "go" or action == "like" then
		if type(arg) ~= "number" then return end
		local owner = Players:GetPlayerByUserId(arg)
		local plot = owner and plots[owner]
		local od = owner and profiles[owner]
		if not plot or not od or owner == player then return end
		if action == "go" then
			if not canVisit(player, owner) then
				Remotes.Notify:FireClient(player, owner.DisplayName .. "'s toilet is closed to visitors right now.")
				return
			end
			local now = os.clock()
			if now - (lastTeleport[player] or 0) < 3 then return end
			lastTeleport[player] = now
			teleport(player, plot:frontCFrame())
			d.stats.toiletsVisited = (d.stats.toiletsVisited or 0) + 1
			if Economy.badge then Economy.badge(player, "Visitor") end
			Remotes.Notify:FireClient(player, "👋 Welcome to " .. owner.DisplayName .. "'s toilet! Use a free stall, or leave a 👍 like.")
		else
			if onWhosePlot(player) ~= owner then
				Remotes.Notify:FireClient(player, "Visit their toilet first, then leave a like!")
				return
			end
			local day = math.floor(os.time() / 86400)
			d.likesGiven = d.likesGiven or {}
			local key = tostring(owner.UserId)
			if d.likesGiven[key] == day then
				Remotes.Notify:FireClient(player, "You already liked this toilet today. Come back tomorrow!")
				return
			end
			for k, v in pairs(d.likesGiven) do if type(v) ~= "number" or v < day then d.likesGiven[k] = nil end end
			d.likesGiven[key] = day
			od.stats.likesReceived = (od.stats.likesReceived or 0) + 1
			plot:updateSign()
			plot:popup(plot.cf.Position + Vector3.new(0, 14, -32), "👍 +1 LIKE!", "gold")
			Remotes.Notify:FireClient(player, "👍 You liked " .. owner.DisplayName .. "'s toilet!")
			Remotes.Notify:FireClient(owner, "👍 " .. player.DisplayName .. " liked your toilet!")
			if Economy.badge then Economy.badge(owner, "Liked") end
			Remotes.Visit:FireClient(player, "liked", owner.UserId)
		end
	end
end)

-- Keep people out of toilets that are closed to them (checked twice a second)
task.spawn(function()
	local warned = {}
	while true do
		task.wait(0.5)
		for owner, plot in pairs(plots) do
			if plot.alive and profiles[owner] and (profiles[owner].settings.visitors or "Open") ~= "Open" then
				for _, p in ipairs(Players:GetPlayers()) do
					local root = p ~= owner and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
					if root then
						local lp = plot.cf:PointToObjectSpace(root.Position)
						local inside = math.abs(lp.X) <= 47 and lp.Z >= -32 and lp.Z <= 23 and lp.Y > -5 and lp.Y < 40
						if inside and not canVisit(p, owner) then
							teleport(p, plot:frontCFrame())
							local key = p.UserId .. ":" .. owner.UserId
							if os.clock() - (warned[key] or 0) > 5 then
								warned[key] = os.clock()
								Remotes.Notify:FireClient(p, owner.DisplayName .. "'s toilet is closed to visitors right now.")
							end
						end
					end
				end
			end
		end
	end
end)

------------------------------------------------------------------ Golden Customer (street event for the whole server)
local TweenService = game:GetService("TweenService")
local CollectionService = game:GetService("CollectionService")
local goldenRunning = false

local function bestToilet(): Player?
	local best, bestRating = nil, -1
	for owner, plot in pairs(plots) do
		if plot.alive and owner.Parent then
			local r = plot:rating() + math.random() * 0.01 -- tiny random tie-break
			if r > bestRating then best, bestRating = owner, r end
		end
	end
	return best
end

local function runGolden(target: Player?)
	if goldenRunning or next(plots) == nil then return false end
	goldenRunning = true
	local e = Config.GOLDEN
	local m = game:GetService("ServerStorage").Templates.Customer:Clone()
	m.Name = "GoldenCustomer"
	local head = m:FindFirstChild("Head")
	if head and head:FindFirstChild("Mood") then head.Mood:Destroy() end
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 1 then
			d.Color = Color3.fromRGB(255, 205, 50)
			d.Material = Enum.Material.SmoothPlastic
			d.Reflectance = 0.35
		end
	end
	local glow = Instance.new("ParticleEmitter")
	glow.Color = ColorSequence.new(Color3.fromRGB(255, 230, 120))
	glow.LightEmission = 1
	glow.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) })
	glow.Lifetime = NumberRange.new(0.8, 1.2)
	glow.Rate = 14
	glow.Speed = NumberRange.new(1, 3)
	glow.SpreadAngle = Vector2.new(180, 180)
	glow.Parent = m.Torso
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 220, 120)
	light.Range = 14
	light.Parent = m.Torso
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(220, 34)
	bb.StudsOffset = Vector3.new(0, 3, 0)
	bb.MaxDistance = 250
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.Text = "✨ GOLDEN CUSTOMER ✨"
	t.TextColor3 = Color3.fromRGB(255, 215, 60)
	t.TextStrokeTransparency = 0.2
	t.Parent = bb
	bb.Parent = m.Head
	m:SetAttribute("Mode", "Normal")
	m:SetAttribute("Desp", -1)
	m:SetAttribute("Moving", false)
	CollectionService:AddTag(m, "Customer")
	local folder = workspace:FindFirstChild("StreetNPCs") or Instance.new("Folder")
	folder.Name = "StreetNPCs"
	folder.Parent = workspace
	local start = Vector3.new(360, 3, 0)
	m.Root.CFrame = CFrame.lookAt(start, start - Vector3.new(1, 0, 0))
	m.Parent = folder

	local function walk(to: Vector3)
		if not m.Parent then return end
		local from = m.Root.Position
		local goal = Vector3.new(to.X, 3, to.Z)
		local dist = (goal - from).Magnitude
		if dist < 0.1 then return end
		m.Root.CFrame = CFrame.lookAt(from, Vector3.new(goal.X, from.Y, goal.Z))
		m:SetAttribute("Moving", true)
		local tw = TweenService:Create(m.Root, TweenInfo.new(dist / e.speed, Enum.EasingStyle.Linear), { CFrame = CFrame.lookAt(goal, goal + (goal - from).Unit * Vector3.new(1, 0, 1)) })
		tw:Play()
		tw.Completed:Wait()
		m:SetAttribute("Moving", false)
	end

	local ok, err = pcall(function()
		if target then
			Remotes.Event:FireAllClients("✨ GOLDEN CUSTOMER!", target.DisplayName .. " called the Golden Customer to their toilet!", 10)
		else
			Remotes.Event:FireAllClients("✨ GOLDEN CUSTOMER!", "Walking down the street to the BEST-rated toilet. Get your stars up!", 16)
		end
		walk(Vector3.new(0, 0, 0))
		task.wait(1)
		local winner = (target and plots[target] and target) or bestToilet()
		local plot = winner and plots[winner]
		if not plot then return end
		if not target then
			Remotes.Event:FireAllClients("✨ GOLDEN CUSTOMER", winner.DisplayName .. "'s toilet has the best rating! Heading there now...", 8)
		end
		local gate = plot.pts.Gate
		walk(Vector3.new(gate.X, 0, 0))
		walk(gate)
		-- the owner might have left while the customer was walking
		if plots[winner] == plot and plot.alive then
			plot:goldenVisit()
			Remotes.Notify:FireAllClients("✨ The Golden Customer chose " .. winner.DisplayName .. "'s toilet!")
		end
		task.wait(2)
	end)
	if not ok then warn("[Golden] " .. tostring(err)) end
	m:Destroy()
	goldenRunning = false
	return ok
end

task.spawn(function()
	task.wait(Config.GOLDEN.firstAfter)
	while true do
		runGolden()
		task.wait(math.random(Config.GOLDEN.gapMin, Config.GOLDEN.gapMax))
	end
end)

Shared.runGolden = runGolden
Shared.isGoldenRunning = function() return goldenRunning end

if RunService:IsStudio() then
	local g = Instance.new("BindableFunction")
	g.Name = "DebugGolden"
	g.OnInvoke = function() task.spawn(runGolden) return true end
	g.Parent = game:GetService("ServerStorage")
end

------------------------------------------------------------------ Robux store
local MarketplaceService = game:GetService("MarketplaceService")
local Store = require(ReplicatedStorage.Store)

local function hasPass(p: Player, key: string): boolean
	return p:GetAttribute("Pass_" .. key) == true
end

local function addVipTag(p: Player)
	local char = p.Character
	local head = char and char:FindFirstChild("Head")
	if not head or not hasPass(p, "VIP") or head:FindFirstChild("VipPassTag") then return end
	local bb = Instance.new("BillboardGui")
	bb.Name = "VipPassTag"
	bb.Size = UDim2.fromOffset(90, 26)
	bb.StudsOffset = Vector3.new(0, 2.4, 0)
	bb.MaxDistance = 80
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.Text = "👑 VIP"
	t.TextColor3 = Color3.fromRGB(255, 215, 60)
	t.TextStrokeTransparency = 0.2
	t.Parent = bb
	bb.Parent = head
end

-- Turn a pass on for this player (on join, or the moment it's bought)
local function givePass(p: Player, key: string)
	if not Store.PASS_BY_KEY[key] or hasPass(p, key) then return end
	p:SetAttribute("Pass_" .. key, true)
	local d = profiles[p]
	if key == "VIP" and d then
		if (d.inventory.goldstatue or 0) < 1 then d.inventory.goldstatue = 1 end
		addVipTag(p)
	end
	local plot = plots[p]
	if plot then
		plot:applyTools()
		for _, till in pairs(plot.tills) do plot:updateTill(till) end
		plot:applyAllDesigns()
	end
end

Shared.givePass = givePass

local function loadPasses(p: Player)
	local t0 = os.clock()
	while p.Parent and not profiles[p] and os.clock() - t0 < 30 do task.wait(0.5) end
	if not profiles[p] then return end
	for _, pass in ipairs(Store.PASSES) do
		if pass.id ~= 0 then
			local ok, owns = pcall(function() return MarketplaceService:UserOwnsGamePassAsync(p.UserId, pass.id) end)
			if ok and owns then givePass(p, pass.key) end
		end
	end
end

local function hookStore(p: Player)
	p.CharacterAdded:Connect(function() task.wait(0.5); addVipTag(p) end)
	task.spawn(loadPasses, p)
end
Players.PlayerAdded:Connect(hookStore)
for _, p in ipairs(Players:GetPlayers()) do hookStore(p) end

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(p: Player, passId: number, bought: boolean)
	local pass = Store.PASS_BY_ID[passId]
	if bought and pass then
		logPurchase(p, "pass: " .. pass.name)
		givePass(p, pass.key)
		Remotes.Notify:FireClient(p, "🎉 Thanks! " .. pass.name .. " is now active.")
	end
end)

local function packCash(p: Player, product): number
	local d, plot = profiles[p], plots[p]
	if not d or not plot then return 0 end
	return math.floor(Config.STAGES[d.run.stage].basePay * product.pays * plot:flushMultiplier() + 0.5)
end

-- Hand out one developer product. Returns false if it can't be given right now.
local function grantProduct(p: Player, key: string): boolean
	local d, plot = profiles[p], plots[p]
	if not d or not plot then return false end
	local product = Store.PRODUCT_BY_KEY[key]
	if not product then return false end
	if product.pays then
		local amount = packCash(p, product)
		d.cash += amount -- not counted as run earnings (no bonus Plunger Points from buying cash)
		sync(p)
		Remotes.Notify:FireClient(p, string.format("%s +%s! Thank you!", product.icon, Config.money(amount)))
		plot:sound("Cash", plot.cf.Position)
	elseif key == "Boost2x" then
		d.boostUntil = math.max(d.boostUntil or 0, os.time()) + Store.BOOST_SECONDS
		p:SetAttribute("BoostUntil", d.boostUntil)
		Remotes.Notify:FireClient(p, "⚡ 2× Cash for 30 minutes! Thank you!")
	elseif key == "RushHour" then
		plot:buyRushHour()
	elseif key == "CleanAll" then
		plot:cleanAll()
	elseif key == "Golden" then
		task.spawn(function()
			while goldenRunning do task.wait(1) end
			if p.Parent then runGolden(p) end
		end)
		Remotes.Notify:FireClient(p, "🌟 The Golden Customer is on the way to your toilet!")
	elseif key == "Tip" then
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		local at = root and root.Position or plot.cf.Position
		for i = 1, 12 do
			task.delay(i * 0.08, function()
				Remotes.Popup:FireAllClients(at + Vector3.new(math.random(-6, 6), math.random(3, 9), math.random(-6, 6)), "🧻", "white")
			end)
		end
		Remotes.Notify:FireClient(p, "🧻 Thank you so much! You're a legend.")
	end
	return true
end

MarketplaceService.ProcessReceipt = function(info)
	local p = Players:GetPlayerByUserId(info.PlayerId)
	local d = p and profiles[p]
	if not d or not plots[p] then return Enum.ProductPurchaseDecision.NotProcessedYet end
	d.receipts = d.receipts or {}
	if table.find(d.receipts, info.PurchaseId) then return Enum.ProductPurchaseDecision.PurchaseGranted end
	local product = Store.PRODUCT_BY_ID[info.ProductId]
	if not product then
		warn("[Store] unknown product " .. tostring(info.ProductId))
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if not grantProduct(p, product.key) then return Enum.ProductPurchaseDecision.NotProcessedYet end
	table.insert(d.receipts, info.PurchaseId)
	while #d.receipts > 30 do table.remove(d.receipts, 1) end
	logPurchase(p, product.name .. " (R$" .. tostring(info.CurrencySpent) .. ")")
	-- save straight away so the purchase can't be lost if the server closes
	if not d._noSave and not save(p) then return Enum.ProductPurchaseDecision.NotProcessedYet end
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

Remotes.Store.OnServerEvent:Connect(function(p: Player, action, key)
	if type(action) ~= "string" or not allowed(p, 4) then return end
	if action == "info" then
		local packs = {}
		for _, pr in ipairs(Store.PRODUCTS) do
			if pr.pays then packs[pr.key] = packCash(p, pr) end
		end
		Remotes.Store:FireClient(p, "info", packs)
	elseif action == "test" and RunService:IsStudio() and type(key) == "string" then
		-- Studio only: try items that have no real ID yet, for free
		local pass, product = Store.PASS_BY_KEY[key], Store.PRODUCT_BY_KEY[key]
		if pass and pass.id == 0 then
			givePass(p, key)
			Remotes.Notify:FireClient(p, "[Studio test] " .. pass.name .. " given.")
		elseif product and product.id == 0 then
			grantProduct(p, key)
		end
	end
end)

------------------------------------------------------------------ badges, daily rewards, tutorial
local BadgeService = game:GetService("BadgeService")
local Rewards = require(ReplicatedStorage.Rewards)
local Catalog2 = Catalog

function Economy.badge(p: Player, key: string)
	local d = profiles[p]
	local b = Rewards.BADGE_BY_KEY[key]
	if not d or not b then return end
	d.badges = d.badges or {}
	if d.badges[key] then return end
	d.badges[key] = true
	if b.id ~= 0 then
		task.spawn(function()
			local ok, has = pcall(function() return BadgeService:UserHasBadgeAsync(p.UserId, b.id) end)
			if ok and not has then pcall(function() BadgeService:AwardBadge(p.UserId, b.id) end) end
		end)
	elseif RunService:IsStudio() then
		Remotes.Notify:FireClient(p, "[Studio test] Badge: " .. b.name)
	end
end

local function today(): number return math.floor(os.time() / 86400) end

local function dailyState(p: Player)
	local d = profiles[p]
	if not d then return nil end
	d.daily = d.daily or { last = 0, streak = 0 }
	local t = today()
	local canClaim = d.daily.last < t
	-- the streak carries on only if you claimed yesterday
	local nextDay = (d.daily.last == t - 1 or d.daily.last == t) and (d.daily.streak % #Rewards.DAILY) + 1 or 1
	if not canClaim then nextDay = ((d.daily.streak - 1) % #Rewards.DAILY) + 1 end
	return { canClaim = canClaim, day = nextDay }
end

local function sendDaily(p: Player)
	local s = dailyState(p)
	if not s then return end
	local plot = plots[p]
	local d = profiles[p]
	-- show what each cash day is worth at the player's size
	local values = {}
	for i, r in ipairs(Rewards.DAILY) do
		if r.pays and plot and not (r.kind == "points" and (d.flushes or 0) > 0) then values[i] = Config.money(math.floor(Config.STAGES[d.run.stage].basePay * r.pays * plot:flushMultiplier())) end
	end
	p:SetAttribute("DailyReady", s.canClaim)
	Remotes.Daily:FireClient(p, s, values)
end

local function claimDaily(p: Player)
	local d, plot = profiles[p], plots[p]
	local s = dailyState(p)
	if not d or not plot or not s or not s.canClaim then return end
	local r = Rewards.DAILY[s.day]
	d.daily.last = today()
	d.daily.streak = s.day
	local msg
	local basePay = Config.STAGES[d.run.stage].basePay * plot:flushMultiplier()
	if r.kind == "points" and (d.flushes or 0) > 0 then
		d.plungerPoints = (d.plungerPoints or 0) + r.points
		msg = string.format("+%d 💠 Plunger Points", r.points)
	elseif r.kind == "cash" or r.kind == "points" then
		local amount = math.floor(basePay * r.pays + 0.5)
		d.cash += amount
		msg = "+" .. Config.money(amount)
	elseif r.kind == "boost" then
		d.boostUntil = math.max(d.boostUntil or 0, os.time()) + r.minutes * 60
		msg = string.format("⚡ 2× cash for %d minutes", r.minutes)
	elseif r.kind == "decor" then
		local id = Rewards.DAILY_DECOR[math.random(#Rewards.DAILY_DECOR)]
		d.inventory[id] = (d.inventory[id] or 0) + 1
		msg = "a free " .. (Catalog2.byId[id] and Catalog2.byId[id].name or id) .. "! Place it with 🔨 Build"
	end
	sync(p)
	Remotes.Notify:FireClient(p, string.format("📅 Day %d reward: %s", s.day, msg))
	plot:sound("LevelUp", plot.cf.Position)
	sendDaily(p)
end

-- tutorial: Plot reports what the player just did, and we move them along
function Economy.tutorial(p: Player, event: string)
	local d = profiles[p]
	if not d or (d.tutorial or 99) > #Rewards.TUTORIAL then return end
	local step = d.tutorial
	local advance = (step == 1 and event == "paid") or (step == 2 and event == "stall2") or (step == 3 and event == "stall3")
	if advance then
		d.tutorial = step + 1
		p:SetAttribute("Tutorial", d.tutorial)
		if d.tutorial == #Rewards.TUTORIAL then
			task.delay(12, function()
				if profiles[p] == d and d.tutorial == #Rewards.TUTORIAL then
					d.tutorial = #Rewards.TUTORIAL + 1
					p:SetAttribute("Tutorial", d.tutorial)
				end
			end)
		end
	end
end

Remotes.Daily.OnServerEvent:Connect(function(p: Player, action)
	if not allowed(p, 3) then return end
	if action == "get" then sendDaily(p)
	elseif action == "claim" then claimDaily(p)
	elseif action == "skipTutorial" then
		local d = profiles[p]
		if d then d.tutorial = #Rewards.TUTORIAL + 1; p:SetAttribute("Tutorial", d.tutorial) end
	end
end)

-- on join (once the save has loaded): welcome badge, tutorial step, daily reward popup
local function onReady(p: Player)
	local t0 = os.clock()
	while p.Parent and not (profiles[p] and plots[p]) and os.clock() - t0 < 30 do task.wait(0.5) end
	local d = profiles[p]
	if not d or not p.Parent then return end
	Economy.badge(p, "Welcome")
	-- older saves: skip the tutorial if they're clearly not new
	if d.tutorial == 1 and (d.run.stage > 1 or #d.run.stalls > 1 or (d.flushes or 0) > 0) then d.tutorial = #Rewards.TUTORIAL + 1 end
	p:SetAttribute("Tutorial", d.tutorial)
	task.wait(4)
	if p.Parent then sendDaily(p) end
end
Players.PlayerAdded:Connect(function(p) task.spawn(onReady, p) end)
for _, p in ipairs(Players:GetPlayers()) do task.spawn(onReady, p) end

------------------------------------------------------------------ Build mode
Remotes.Place.OnServerEvent:Connect(function(player: Player, id, x, y, z, r)
	if not isId(id) or not isNum(x) or not isNum(y) or not isNum(z) or not isNum(r) or not allowed(player, 5) then return end
	local plot = plots[player]
	if plot and plot:placeDecor(id, x, y, z, r) then
		Remotes.ShopBuy:FireClient(player, shopData(player))
	end
end)

Remotes.RemoveDecor.OnServerEvent:Connect(function(player: Player, uid)
	if not isId(uid) or not allowed(player, 5) then return end
	local plot = plots[player]
	if plot then
		plot:removeDecor(uid)
		Remotes.ShopBuy:FireClient(player, shopData(player))
	end
end)

Remotes.Design.OnServerEvent:Connect(function(player: Player, kind, stallIndex)
	if (kind ~= "Toilet" and kind ~= "Door") or not isNum(stallIndex) or not allowed(player, 5) then return end
	local plot = plots[player]
	if plot then plot:cycleDesign(kind, math.floor(stallIndex)) end
end)
