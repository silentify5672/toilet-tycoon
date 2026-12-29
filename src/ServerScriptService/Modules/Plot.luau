-- One player's toilet: building + expansions (two floors), stalls, sinks, tills, customers,
-- problems, workers, tools, fame, rush events, designs and decor. The server decides everything.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")
local CollectionService = game:GetService("CollectionService")

local Config = require(ReplicatedStorage.Config)
local Catalog = require(ReplicatedStorage.Catalog)
local Looks = require(script.Parent.CustomerLooks)
local Remotes = ReplicatedStorage.Remotes
local Templates = ServerStorage.Templates
local Items = ReplicatedStorage.Items

local STATE_STYLE = {
	Free     = { Color3.fromRGB(90,220,90),   "" },
	Reserved = { Color3.fromRGB(90,220,90),   "" },
	InUse    = { Color3.fromRGB(255,170,40),  "🚽" },
	Clogged  = { Color3.fromRGB(235,60,60),   "💩" },
	Dirty    = { Color3.fromRGB(235,60,60),   "🧽" },
	Burst    = { Color3.fromRGB(60,150,255),  "💦" },
	Boarded  = { Color3.fromRGB(120,120,120), "" },
}
local TOILET_ROLES = {
	porc = { "Pedestal", "PedestalFoot", "Bowl", "BowlFront", "Tank" },
	shade = { "Rim", "TankLid", "Flange" },
	seat = { "Seat", "Lid" },
	metal = { "HingeL", "HingeR", "FlushButton", "Lever", "LeverKnob", "Pipe", "Valve" },
}
local EXPANSIONS = { [2] = "Extension", [3] = "SecondWing", [4] = "Upstairs", [5] = "VIPLounge", [6] = "MegaComplex" }
local NAV_NAMES = { StairBottom = true, StairTop = true, Landing = true, UpperDoor = true, UpperInside = true,
	VipWait1 = true, VipWait2 = true, VipHall = true, GardenA = true, GardenB = true, GardenC = true,
	GardenPayOut1 = true, GardenPayOut2 = true }
local GARDEN_Z = -10 -- plot-local z: anything behind the building's back wall is the garden
local WORKER_DEFS = {}
for _, w in ipairs(Config.WORKERS) do WORKER_DEFS[w.id] = w end
local NEW_CUSTOMERS = {
	[2] = "Shoppers with bags",
	[3] = "Sports fans",
	[4] = "Travellers, tourists and celebrities",
	[5] = "Knights and THE KING",
	[6] = "Astronauts and aliens",
}
local TILL_CASHIER = { Till = "Cashier", Till3 = "Cashier3" } -- the Second Cashier helps at the main "Till" kiosk
local EXPAND_NOTE = {
	[5] = "VIPs now arrive! They only use the VIP stalls and pay 5x.",
	[6] = "The Garden Loos are open out back. Hire a Garden Cashier for the kiosk!",
}

local Plot = {}
Plot.__index = Plot

local function ground(marker: BasePart): Vector3
	return marker.Position - Vector3.new(0, 0.5, 0)
end

function Plot.new(slot: Model, player: Player, data, economy)
	local self = setmetatable({}, Plot)
	self.slot = slot
	self.player = player
	self.data = data
	self.economy = economy
	self.alive = true
	self.queue = {}
	self.overflow = {}
	self.vips = {}
	self.vipAcc = 0
	self.restockAcc = 0
	self.spawnAcc = 1 -- the first customer arrives straight away
	self.ratings = { Config.START_RATING }
	self.avgRating = Config.START_RATING
	self.decorBonus = 0
	self.stalls = {}
	self.sinks = {}
	self.tills = {}
	self.workers = {}
	self.event = nil
	self.nextEventAt = os.clock() + Config.EVENTS.firstAfter + math.random(0, 60)
	self.inspectorBoostUntil = 0

	local pad = slot:FindFirstChild("Pad") :: BasePart
	self.pad = pad
	self.cf = pad.CFrame * CFrame.new(0, pad.Size.Y / 2, 0)

	local sale = slot:FindFirstChild("SaleSign")
	if sale then
		sale.Transparency = 1
		sale.SurfaceGui.Enabled = false
	end

	local shed = Templates.Shed:Clone()
	shed:PivotTo(self.cf)
	shed.Name = "Building"
	shed:SetAttribute("OwnerId", player.UserId)
	shed.Parent = slot
	self.building = shed

	self.npcFolder = Instance.new("Folder")
	self.npcFolder.Name = "NPCs"
	self.npcFolder.Parent = shed
	self.decorFolder = Instance.new("Folder")
	self.decorFolder.Name = "Decor"
	self.decorFolder.Parent = slot

	self.pts = {}
	for _, p in ipairs(shed.Points:GetChildren()) do self.pts[p.Name] = ground(p) end

	self:collectParts(shed)
	for s = 2, data.run.stage do self:addExpansion(s, false) end

	self:applyAllDesigns()
	self:applyTools()
	for _, d in ipairs(data.decor.placed) do self:spawnDecor(d) end
	self:recalcDecor()
	self:refreshCashiers()
	self:refreshWorkers()
	self:updateSign()
	self:pushStats()

	task.spawn(function()
		local last = os.clock()
		while self.alive do
			task.wait(0.2)
			if not self.alive then break end -- the plot may have been removed while we waited
			local now = os.clock()
			local ok, err = pcall(self.tick, self, now - last)
			if not ok then warn("[Plot] tick error: " .. tostring(err)) end
			last = now
		end
	end)
	return self
end

-- 1 = ground floor, 2 = upstairs
function Plot:floorOf(pos: Vector3): number
	return (pos.Y - self.cf.Y) > 6 and 2 or 1
end

-- Where you are: 0 = out front (queue, pay kiosk), 1 = ground floor inside,
-- 2 = upstairs (incl. VIP Lounge), 3 = garden behind the building
local FRONT_Z = -31 -- plot-local z of the building's front wall
function Plot:areaOf(pos: Vector3): number
	if self:floorOf(pos) == 2 then return 2 end
	local z = self.cf:PointToObjectSpace(pos).Z
	if z > GARDEN_Z then return 3 end
	if z < FRONT_Z then return 0 end
	return 1
end

-- Robux game pass owned? (Main sets Pass_<key> attributes on the player)
function Plot:hasPass(key: string): boolean
	return typeof(self.player) == "Instance" and self.player:GetAttribute("Pass_" .. key) == true
end

-- badges and tutorial progress live in Main
function Plot:award(key: string)
	if self.economy.badge then self.economy.badge(self.player, key) end
end
function Plot:tut(event: string)
	if self.economy.tutorial then self.economy.tutorial(self.player, event) end
end

function Plot:perk(id: string): number
	return (self.data.perks and self.data.perks[id]) or 0
end

-- Seconds a customer spends on this toilet (Quick Feet makes it shorter)
function Plot:useTime(tier): number
	return tier.useTime * (1 - 0.05 * self:perk("QuickFeet"))
end

-- Register stalls, sinks, tills and walk markers found in a building piece
function Plot:collectParts(piece: Instance)
	local stage = Config.STAGES[self.data.run.stage]
	for _, m in ipairs(piece:GetDescendants()) do
		if m:IsA("Model") and m:GetAttribute("Index") and m.Name:match("^Stall%d+$") then
			local i = m:GetAttribute("Index")
			if i <= stage.lastStall and not self.stalls[i] then
				local tier = self.data.run.stalls[i]
				local st = {
					index = i, model = m, owned = tier ~= nil, tier = tier or 1,
					state = tier and "Free" or "Boarded", paper = Config.PAPER_PER_ROLL, plungeTaps = 0,
					front = ground(m.Front), seatMarker = ground(m.Seat), vip = m:GetAttribute("VIP") == true,
				}
				st.floor = self:floorOf(st.front)
				st.area = self:areaOf(st.front)
				local out = ((st.front - st.seatMarker) * Vector3.new(1, 0, 1))
				st.approach = st.front + (out.Magnitude > 0 and out.Unit or Vector3.new()) * 3.5
				-- visitors (other players) can pop in and use a free stall
				if not m.Front:FindFirstChild("UsePrompt") then
					local pp = Instance.new("ProximityPrompt")
					pp.Name = "UsePrompt"
					pp.ActionText = "Use toilet"
					pp.ObjectText = "Visitor"
					pp.KeyboardKeyCode = Enum.KeyCode.F
					pp.HoldDuration = 0.3
					pp.MaxActivationDistance = 8
					pp.RequiresLineOfSight = false
					pp.Enabled = false
					pp.Parent = m.Front
				end
				self:addPipeBurstBits(st)
				self.stalls[i] = st
				self:updateStall(st)
			end
		elseif m:IsA("Model") and m.Name:match("^Sink%d+$") then
			local sink = { model = m, front = ground(m.Front), puddleSpot = ground(m.PuddleSpot), soapPart = m.Soap, soap = Config.SOAP_PER_REFILL, vip = m:GetAttribute("VIP") == true }
			sink.floor = self:floorOf(sink.front)
			sink.area = self:areaOf(sink.front)
			table.insert(self.sinks, sink)
			self:updateSoap(sink)
		elseif m:IsA("Model") and TILL_CASHIER[m.Name] then
			local till = {
				name = m.Name, model = m, queue = {}, timer = 0,
				spots = { ground(m.T1), ground(m.T2), ground(m.T3) },
				cashierSpot = ground(m.CashierSpot),
				cashierId = TILL_CASHIER[m.Name],
			}
			till.floor = self:floorOf(till.spots[1])
			till.area = self:areaOf(till.spots[1])
			self.tills[m.Name] = till
			self:updateTill(till)
		elseif m:IsA("BasePart") and NAV_NAMES[m.Name] then
			self.pts[m.Name] = ground(m)
		end
	end
end

function Plot:frontCFrame(): CFrame
	return self.cf * CFrame.new(0, 3, -42) * CFrame.Angles(0, math.pi, 0)
end

-- Permanent multiplier from flushing
function Plot:flushMultiplier(): number
	local f = self.data.flushes or 0
	return 1 + 0.5 * math.min(f, 10) + 0.25 * math.max(0, f - 10)
end

-- Robux cash boosts: the 2× Cash pass and the 30-minute 2× boost (they stack)
function Plot:cashBoost(): number
	local b = self:hasPass("DoubleCash") and 2 or 1
	if (self.data.boostUntil or 0) > os.time() then b *= 2 end
	return b
end

-- Everything customers and events pay is multiplied by this
function Plot:multiplier(): number
	return self:flushMultiplier() * self:cashBoost()
end

function Plot:rating(): number
	local boost = os.clock() < self.inspectorBoostUntil and Config.EVENTS.Inspector.ratingBoost or 0
	return math.min(5, self.avgRating + self.decorBonus + boost)
end

------------------------------------------------------------------ expansions
local function fadeIn(model: Instance, duration: number)
	local parts = {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 1 then
			table.insert(parts, { d, d.Transparency, d.CFrame })
			d.Transparency = 1
			d.CFrame = d.CFrame + Vector3.new(0, 6, 0)
		end
	end
	for i, p in ipairs(parts) do
		task.delay((i / #parts) * duration, function()
			if p[1].Parent then
				TweenService:Create(p[1], TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Transparency = p[2], CFrame = p[3] }):Play()
			end
		end)
	end
end

function Plot:wreckingBall(target: BasePart)
	local ball = Instance.new("Part")
	ball.Shape = Enum.PartType.Ball
	ball.Size = Vector3.new(6, 6, 6)
	ball.Color = Color3.fromRGB(50, 50, 55)
	ball.Material = Enum.Material.Metal
	ball.Anchored = true
	ball.CanCollide = false
	local hit = target.Position
	ball.Position = hit + Vector3.new(0, 24, 0) + self.cf.RightVector * 30
	ball.Parent = self.building
	local tw = TweenService:Create(ball, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = hit + self.cf.RightVector * 2 })
	tw:Play()
	tw.Completed:Wait()
	self:popup(hit + Vector3.new(0, 8, 0), "💥 CRASH!", "orange")
	self:sound("Crash", hit)
	for _ = 1, 6 do
		local dust = Instance.new("Part")
		dust.Shape = Enum.PartType.Ball
		dust.Size = Vector3.new(3, 3, 3)
		dust.Color = Color3.fromRGB(220, 205, 170)
		dust.Anchored = true
		dust.CanCollide = false
		dust.Transparency = 0.2
		dust.Position = hit + Vector3.new(math.random(-4, 4), math.random(0, 8), math.random(-6, 6))
		dust.Parent = self.building
		TweenService:Create(dust, TweenInfo.new(1.2), { Size = Vector3.new(9, 9, 9), Transparency = 1 }):Play()
		task.delay(1.3, function() dust:Destroy() end)
	end
	TweenService:Create(ball, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = ball.Position + Vector3.new(0, 30, 0) }):Play()
	task.delay(0.9, function() ball:Destroy() end)
end

function Plot:scaffolding(piece: Model)
	local cf, size = piece:GetBoundingBox()
	local made = {}
	local function bar(sz: Vector3, at: CFrame)
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.Size = sz
		p.CFrame = at
		p.Color = Color3.fromRGB(205, 205, 210)
		p.Material = Enum.Material.Metal
		p.Parent = self.building
		table.insert(made, p)
	end
	local floorY = -size.Y / 2
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			bar(Vector3.new(0.5, size.Y + 3, 0.5), cf * CFrame.new(sx * (size.X / 2 + 1), floorY + (size.Y + 3) / 2, sz * (size.Z / 2 + 1)))
		end
	end
	for _, frac in ipairs({ 0.33, 0.66, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			bar(Vector3.new(size.X + 2.5, 0.35, 1.2), cf * CFrame.new(0, floorY + size.Y * frac, sz * (size.Z / 2 + 1)))
		end
	end
	return made
end

function Plot:addExpansion(stageIndex: number, animate: boolean)
	local name = EXPANSIONS[stageIndex]
	if not name or self.building:FindFirstChild(name) then return end
	local piece = Templates[name]:Clone()
	piece:PivotTo(self.cf)
	local removed = {}
	for _, d in ipairs(self.building:GetDescendants()) do
		local at = d:GetAttribute("RemovedAtStage")
		if at and at <= stageIndex and (d:IsA("BasePart") or d:IsA("Model")) then table.insert(removed, d) end
	end
	for i = #self.sinks, 1, -1 do
		local s = self.sinks[i]
		for _, r in ipairs(removed) do
			if s.model == r or s.model:IsDescendantOf(r) then
				if s.puddle then s.puddle:Destroy() end
				table.remove(self.sinks, i)
				break
			end
		end
	end
	if animate then
		local saved = {}
		for _, d in ipairs(piece:GetDescendants()) do
			if d:IsA("BasePart") then saved[d] = d.Transparency; d.Transparency = 1 end
		end
		piece.Parent = self.building
		if stageIndex == 2 then
			local wall = self.building:FindFirstChild("WallRight")
			if wall then self:wreckingBall(wall) end
		else
			local poles = self:scaffolding(piece)
			local center = piece:GetBoundingBox().Position
			self:popup(center + Vector3.new(0, 12, 0), "🔨 *BANG BANG BANG*", "orange")
			self:sound("Hammer", center)
			task.wait(1.4)
			task.delay(2.6, function() for _, p in ipairs(poles) do p:Destroy() end end)
		end
		for _, d in ipairs(removed) do
			local parts = d:IsA("BasePart") and { d } or {}
			if d:IsA("Model") then
				for _, x in ipairs(d:GetDescendants()) do if x:IsA("BasePart") then table.insert(parts, x) end end
			end
			for _, p in ipairs(parts) do
				p.Anchored = false
				p.CanCollide = false
				local away = (p.Position - self.cf.Position) * Vector3.new(1, 0, 1)
				p.AssemblyLinearVelocity = (away.Magnitude > 0 and away.Unit or Vector3.new(1, 0, 0)) * 22 + Vector3.new(0, 15, 0)
			end
			task.delay(1.5, function() d:Destroy() end)
		end
		for d, t in pairs(saved) do d.Transparency = t end
		fadeIn(piece, 1.6)
		task.wait(2)
	else
		for _, d in ipairs(removed) do d:Destroy() end
		piece.Parent = self.building
	end
	self:collectParts(piece)
	self:applyAllDesigns()
	self:applyTools()
end

------------------------------------------------------------------ visuals and sound
function Plot:popup(pos: Vector3, text: string, color: string?)
	Remotes.Popup:FireAllClients(pos, text, color or "white")
end

function Plot:sound(name: string, pos: Vector3)
	Remotes.Sound:FireAllClients(name, pos)
end

function Plot:updateStall(st)
	if not self.alive or not st.model.Parent then return end
	local m = st.model
	local style = STATE_STYLE[st.state] or STATE_STYLE.Free
	m.StatusLight.Color = style[1]
	local icon = style[2]
	if st.owned and (st.state == "Free" or st.state == "Reserved" or st.state == "InUse") and st.paper <= 0 then icon = "🧻" end
	m.StatusLight.StatusGui.Icon.Text = icon
	for _, p in ipairs(m.Planks:GetDescendants()) do
		if p:IsA("BasePart") then
			p.Transparency = st.owned and 1 or 0
			p.CanCollide = not st.owned
			local sg = p:FindFirstChildOfClass("SurfaceGui")
			if sg then sg.Enabled = not st.owned end
		end
	end
	local door = m.Door
	local closed = st.doorClosed or st.state == "Boarded"
	door.CFrame = self.cf * (closed and door:GetAttribute("ClosedCF") or door:GetAttribute("OpenCF"))
	local bowl = m.Toilet.Bowl
	bowl.PlungePrompt.Enabled = st.state == "Clogged"
	bowl.PlungePrompt.ObjectText = string.format("Clogged! (%d/%d)", st.plungeTaps, self:plungeTaps())
	m.ScrubSpot.ScrubPrompt.Enabled = st.state == "Dirty"
	m.PaperRoll.PaperPrompt.Enabled = st.owned and st.paper <= 4
	m.PaperRoll.Transparency = st.paper <= 0 and 0.85 or 0
	m.PaperRoll.PaperPrompt.ObjectText = string.format("Paper left: %d", math.max(st.paper, 0))
	local fix = m.Toilet.Tank:FindFirstChild("FixPipePrompt")
	if fix then fix.Enabled = st.state == "Burst" end
	local use = m.Front:FindFirstChild("UsePrompt")
	if use then use.Enabled = st.owned and st.state == "Free" and not st.vip end
	local spray = m.Toilet.Pipe:FindFirstChild("Spray")
	if spray then spray.Enabled = st.state == "Burst" end
	local comfy = st.tier >= 2
	for _, d in ipairs(m.Toilet.Duck:GetChildren()) do d.Transparency = comfy and 0 or 1 end
	-- Golden Throne: a crown and sparkles on the tank
	local crown = m.Toilet:FindFirstChild("Crown")
	if st.tier >= 5 and not crown then
		local tank = m.Toilet.Tank
		crown = Instance.new("Part")
		crown.Name = "Crown"
		crown.Shape = Enum.PartType.Cylinder
		crown.Size = Vector3.new(0.7, 1.3, 1.3)
		crown.CFrame = CFrame.new(tank.Position + Vector3.new(0, tank.Size.Y / 2 + 0.4, 0)) * CFrame.Angles(0, 0, math.pi / 2)
		crown.Color = Color3.fromRGB(255, 205, 50)
		crown.Material = Enum.Material.SmoothPlastic
		crown.Reflectance = 0.3
		crown.Anchored = true
		crown.CanCollide = false
		local sp = Instance.new("ParticleEmitter")
		sp.Name = "Sparkle"
		sp.Color = ColorSequence.new(Color3.fromRGB(255, 230, 120))
		sp.LightEmission = 1
		sp.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 0) })
		sp.Lifetime = NumberRange.new(0.6, 1)
		sp.Rate = 6
		sp.Speed = NumberRange.new(1, 2)
		sp.SpreadAngle = Vector2.new(180, 180)
		sp.Parent = crown
		crown.Parent = m.Toilet
	elseif st.tier < 5 and crown then
		crown:Destroy()
	end
end

function Plot:updateSoap(sink)
	if not self.alive or not sink.soapPart.Parent then return end
	local soap = sink.soapPart
	soap.SoapPrompt.Enabled = sink.soap <= 5
	soap.Color = sink.soap > 0 and Color3.fromRGB(255,150,190) or Color3.fromRGB(150,150,150)
	soap.SoapPrompt.ObjectText = string.format("Soap left: %d", sink.soap)
end

function Plot:updateSign()
	if not self.alive or not self.building.Parent then return end
	local label = self.building.PlotSign.SurfaceGui.Label
	local flushes = self.data.flushes or 0
	local title = Config.title(flushes)
	local likes = self.data.stats and self.data.stats.likesReceived or 0
	label.Text = string.format("%s's Toilet\n⭐ %.1f%s%s%s", self.player.DisplayName, self:rating(),
		likes > 0 and ("  👍" .. likes) or "", flushes > 0 and ("  🌀" .. flushes) or "", title and ("\n" .. title) or "")
	local waiting = #self.overflow
	self.building.WaitingSign.SurfaceGui.Label.Text = waiting > 0 and string.format("+%d waiting!", waiting) or ""
end

function Plot:pushStats()
	if not self.alive or not self.player.Parent then return end
	self.player:SetAttribute("Rating", math.floor(self:rating() * 10 + 0.5) / 10)
	self.player:SetAttribute("Fame", math.floor(self.data.fame))
	self.player:SetAttribute("Waiting", #self.queue + #self.overflow)
	self.player:SetAttribute("Stage", self.data.run.stage)
	self.player:SetAttribute("FameLevel", Config.fameLevel(self.data.fame))
end

------------------------------------------------------------------ tools (player speed-ups)
function Plot:toolTier(id: string)
	local tool = Config.TOOL_BY_ID[id]
	local n = math.clamp(self.data.run.tools[id] or 1, 1, #tool.tiers)
	return tool.tiers[n], n
end

function Plot:plungeTaps(): number
	if self:hasPass("GoldenPlunger") then return 1 end
	return math.max(1, (self:toolTier("Plunger")).taps - self:perk("StrongArms"))
end

-- Push tool stats into every prompt this toilet owns
function Plot:applyTools()
	local plunger = self:toolTier("Plunger")
	local scrub = self:toolTier("Scrubber")
	local mop = self:toolTier("Mop")
	local paper = self:toolTier("Paper")
	for _, st in pairs(self.stalls) do
		local m = st.model
		m.Toilet.Bowl.PlungePrompt.MaxActivationDistance = self:hasPass("GoldenPlunger") and math.max(plunger.range, 20) or plunger.range
		m.ScrubSpot.ScrubPrompt.HoldDuration = scrub.hold
		m.ScrubSpot.ScrubPrompt.MaxActivationDistance = scrub.range
		m.PaperRoll.PaperPrompt.MaxActivationDistance = paper.range
		self:updateStall(st)
	end
	for _, s in ipairs(self.sinks) do
		if s.puddle then
			s.puddle.MopPrompt.HoldDuration = mop.hold
			s.puddle.MopPrompt.MaxActivationDistance = mop.range
		end
	end
end

------------------------------------------------------------------ designs
function Plot:applyToiletDesign(st)
	local id = self.data.designs.Toilet[tostring(st.index)] or Catalog.DEFAULTS.Toilet
	local item = Catalog.byId[id] or Catalog.byId[Catalog.DEFAULTS.Toilet]
	local s = item.scheme
	for role, names in pairs(TOILET_ROLES) do
		for _, n in ipairs(names) do
			local p = st.model.Toilet:FindFirstChild(n)
			if p then
				p.Color = s[role]
				p.Material = (role ~= "metal" and s.mat) or Enum.Material.SmoothPlastic
				p.Reflectance = s.reflect or 0
			end
		end
	end
end

function Plot:applyDoorDesign(st)
	local id = self.data.designs.Door[tostring(st.index)] or Catalog.DEFAULTS.Door
	local item = Catalog.byId[id] or Catalog.byId[Catalog.DEFAULTS.Door]
	st.model.Door.Color = item.color
	st.model.Door.Material = item.mat or Enum.Material.SmoothPlastic
end

function Plot:applyPaint()
	local walls = Catalog.byId[self.data.designs.Walls] or Catalog.byId[Catalog.DEFAULTS.Walls]
	local floor = Catalog.byId[self.data.designs.Floor] or Catalog.byId[Catalog.DEFAULTS.Floor]
	for _, d in ipairs(self.building:GetDescendants()) do
		if d:IsA("BasePart") then
			local kind = d:GetAttribute("Paint")
			local item = (kind == "Walls" and walls) or (kind == "Floor" and floor) or nil
			if item then
				d.Color = item.color
				d.Material = item.mat or Enum.Material.SmoothPlastic
				-- the Rainbow walls reward is animated by each client
				if item.rainbow then CollectionService:AddTag(d, "RainbowWall") else CollectionService:RemoveTag(d, "RainbowWall") end
			end
		end
	end
end

function Plot:applyAllDesigns()
	for _, st in pairs(self.stalls) do
		self:applyToiletDesign(st)
		self:applyDoorDesign(st)
	end
	self:applyPaint()
	self:applyStyle()
end

------------------------------------------------------------------ renovation styles
local STYLE_CORNERS = { Vector3.new(-44, 0, -45), Vector3.new(45, 0, -45) }   -- front corners of the plot
local STYLE_BANNERS = { Vector3.new(-8, 10.1, -31.12), Vector3.new(8, 10.1, -31.12) } -- on the shed's front wall, clear of the Upgrade board

function Plot:styleUnlocked(style): boolean
	return Config.fameLevel(self.data.fame) >= style.fame
end

function Plot:applyStyle()
	if not self.alive or not self.building.Parent then return end
	local style = Catalog.STYLE_BY_ID[self.data.styles and self.data.styles.current or ""] or Catalog.STYLES[1]
	for _, d in ipairs(self.building:GetDescendants()) do
		if d:IsA("BasePart") and string.match(d.Name, "^Trim") then
			d.Color = style.trim.color
			d.Material = style.trim.mat or Enum.Material.SmoothPlastic
			d.Reflectance = style.trim.reflect or 0
		end
	end
	local sign = self.building:FindFirstChild("Sign")
	local gui = sign and sign:FindFirstChildOfClass("SurfaceGui")
	local label = gui and gui:FindFirstChildOfClass("TextLabel")
	if sign then sign.Color = style.sign.bg end
	if label then
		label.Text = style.sign.text
		label.TextColor3 = style.sign.fg
		label.Font = style.sign.font
	end
	local path = self.building:FindFirstChild("Path")
	if path then
		path.Color = style.path.color
		path.Material = style.path.mat or Enum.Material.SmoothPlastic
	end
	-- signature props: two corner pieces by the street and two banners by the door
	local old = self.building:FindFirstChild("Style")
	if old then old:Destroy() end
	local src = ServerStorage:FindFirstChild("StyleProps") and ServerStorage.StyleProps:FindFirstChild(style.id)
	if not src then return end
	local folder = Instance.new("Folder")
	folder.Name = "Style"
	for _, pos in ipairs(STYLE_CORNERS) do
		local m = src.Corner:Clone()
		m:PivotTo(self.cf * CFrame.new(pos))
		m.Parent = folder
	end
	for _, pos in ipairs(STYLE_BANNERS) do
		local m = src.Banner:Clone()
		m:PivotTo(self.cf * CFrame.new(pos))
		m.Parent = folder
	end
	folder.Parent = self.building
end

------------------------------------------------------------------ walking
function Plot:walkTo(c, groundPos: Vector3, speed: number?): boolean
	if not self.alive or not c.model.Parent then return false end
	local root = c.model.Root
	c.moveId += 1
	local id = c.moveId
	if c.tween then c.tween:Cancel() end
	local from = root.Position
	local target = groundPos + Vector3.new(0, c.hip, 0)
	local flat = Vector3.new(target.X, from.Y, target.Z)
	local dist = (target - from).Magnitude
	if dist < 0.1 then return true end
	local facing = (flat - from).Magnitude > 0.05 and CFrame.lookAt(from, flat) or root.CFrame
	root.CFrame = facing
	local goal = CFrame.lookAt(target, target + facing.LookVector)
	local tw = TweenService:Create(root, TweenInfo.new(dist / (speed or Config.WALK_SPEED * c.speed), Enum.EasingStyle.Linear), { CFrame = goal })
	c.tween = tw
	c.model:SetAttribute("Moving", true)
	tw:Play()
	tw.Completed:Wait()
	-- interrupted by a new walk, or the customer/plot was removed while walking
	if c.moveId ~= id or not self.alive or not c.model.Parent or not c.model:FindFirstChild("Root") then return false end
	c.model:SetAttribute("Moving", false)
	return true
end

function Plot:walkPath(c, points, speed: number?): boolean
	for _, p in ipairs(points) do
		if not self:walkTo(c, p, speed) then return false end
	end
	return true
end

function Plot:stairsUp() return { self.pts.StairBottom, self.pts.StairTop, self.pts.Landing, self.pts.UpperDoor, self.pts.UpperInside } end
function Plot:stairsDown() return { self.pts.UpperInside, self.pts.UpperDoor, self.pts.Landing, self.pts.StairTop, self.pts.StairBottom } end

-- Outdoor path round the right side of the building into the garden (and back)
function Plot:gardenIn() return { self.pts.FrontWay, self.pts.GardenA, self.pts.GardenB, self.pts.GardenC } end
function Plot:gardenOut() return { self.pts.GardenC, self.pts.GardenB, self.pts.GardenA, self.pts.FrontWay } end

-- Waypoints to get from one area to another. Every trip goes via the front yard (area 0).
function Plot:routeBetween(here: number, there: number)
	local path = {}
	if here == there then return path end
	local function add(list) for _, p in ipairs(list) do table.insert(path, p) end end
	-- 1) out to the front yard
	if here == 1 then
		add({ self.pts.Inside, self.pts.ExitDoor })
	elseif here == 2 and self.pts.StairBottom then
		add(self:stairsDown())
	elseif here == 3 and self.pts.GardenA then
		add(self:gardenOut())
	end
	-- 2) from the front yard into where we're going
	if there == 1 then
		add({ self.pts.Door, self.pts.Inside })
	elseif there == 2 and self.pts.StairBottom then
		add(self:stairsUp())
	elseif there == 3 and self.pts.GardenA then
		add(self:gardenIn())
	elseif there == 0 then
		table.insert(path, self.pts.FrontWay)
	end
	return path
end

-- Walk anywhere on the plot, taking the stairs / garden path when the target is in another area
function Plot:walkRoute(c, target: Vector3, speed: number?): boolean
	local here = self:areaOf(c.model.Root.Position - Vector3.new(0, c.hip, 0))
	local path = self:routeBetween(here, self:areaOf(target))
	table.insert(path, target)
	return self:walkPath(c, path, speed)
end

function Plot:tweenRoot(c, goal: CFrame, t: number)
	if not self.alive or not c.model.Parent then return end
	local tw = TweenService:Create(c.model.Root, TweenInfo.new(t, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { CFrame = goal })
	c.tween = tw
	tw:Play()
	tw.Completed:Wait()
end

------------------------------------------------------------------ customers
function Plot:spawnCustomer(desp: number)
	local model = Templates.Customer:Clone()
	local speed, scale, kind, info = Looks.dress(model, Config.fameLevel(self.data.fame))
	local hip = 3 * scale
	local gate = self.pts.Gate
	model.Root.CFrame = CFrame.lookAt(gate + Vector3.new(0, hip, 0), self.pts.Q1 + Vector3.new(0, hip, 0))
	model:SetAttribute("Desp", desp)
	model:SetAttribute("Moving", false)
	model:SetAttribute("Mode", "Normal")
	CollectionService:AddTag(model, "Customer")
	model.Parent = self.npcFolder
	speed *= 1 + 0.05 * self:perk("QuickFeet")
	local c = { model = model, desp = desp, slot = nil, atSlot = false, inQueue = true, moveId = 0, speed = speed, hip = hip, scale = scale,
		kind = kind, payMult = info.pay, despTime = info.desp or Config.DESPERATION_TIME.Regular }
	if info.special then
		Remotes.Notify:FireClient(self.player, info.special)
		self:popup(gate + Vector3.new(0, 7, 0), info.special, "gold")
		self:sound("LevelUp", gate)
	end
	table.insert(self.queue, c)
	self:refreshQueue()
	return c
end

-- VIP customers: walk straight up to the VIP Lounge sofa and wait for a VIP stall
function Plot:spawnVip()
	local slot = nil
	for i = 1, Config.VIP.maxWaiting do
		local taken = false
		for _, v in ipairs(self.vips) do if v.vipSlot == i then taken = true end end
		if not taken and self.pts["VipWait" .. i] then slot = i break end
	end
	if not slot then return nil end
	local model = Templates.Customer:Clone()
	local speed, scale, kind = Looks.dress(model, Config.fameLevel(self.data.fame))
	local hip = 3 * scale
	-- purple and gold VIP sash + a VIP tag
	local torso = model.Torso
	local sash = Instance.new("Part")
	sash.Name = "Sash"
	sash.Size = Vector3.new(torso.Size.X * 0.22, torso.Size.Y * 1.25, torso.Size.Z * 1.1)
	sash.Color = Color3.fromRGB(130, 40, 160)
	sash.Material = Enum.Material.Fabric
	sash.CanCollide = false
	sash.CanQuery = false
	sash.Massless = true
	sash.CFrame = torso.CFrame * CFrame.Angles(0, 0, math.rad(38))
	local w = Instance.new("Weld"); w.Part0 = torso; w.Part1 = sash; w.C0 = CFrame.Angles(0, 0, math.rad(38)); w.Parent = sash
	sash.Parent = model
	local bb = Instance.new("BillboardGui")
	bb.Name = "VipTag"
	bb.Size = UDim2.fromOffset(60, 22)
	bb.StudsOffset = Vector3.new(0, 2.6 * scale, 0)
	bb.MaxDistance = 70
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.Text = "👑 VIP"
	t.TextColor3 = Color3.fromRGB(255, 215, 60)
	t.TextStrokeTransparency = 0.3
	t.Parent = bb
	bb.Parent = model.Head
	local gate = self.pts.Gate
	model.Root.CFrame = CFrame.lookAt(gate + Vector3.new(0, hip, 0), self.pts.StairBottom + Vector3.new(0, hip, 0))
	model:SetAttribute("Desp", -1)
	model:SetAttribute("Moving", false)
	model:SetAttribute("Mode", "Normal")
	model:SetAttribute("VIP", true)
	CollectionService:AddTag(model, "Customer")
	model.Parent = self.npcFolder
	local c = { model = model, desp = 0, moveId = 0, speed = speed * (1 + 0.05 * self:perk("QuickFeet")), hip = hip, scale = scale,
		kind = kind, vip = true, vipSlot = slot, waiting = false, payMult = Config.VIP.pay, despTime = Config.VIP.desp }
	table.insert(self.vips, c)
	task.spawn(function()
		local path = self:stairsUp()
		table.insert(path, self.pts.VipHall)
		table.insert(path, self.pts["VipWait" .. slot])
		if self:walkPath(c, path) and table.find(self.vips, c) then
			c.waiting = true
			model:SetAttribute("Desp", 0)
			local p = model.Root.Position
			local hall = self.pts.VipHall
			model.Root.CFrame = CFrame.lookAt(p, Vector3.new(hall.X - 10, p.Y, hall.Z + 4))
		end
	end)
	return c
end

function Plot:vipRunAway(c)
	local i = table.find(self.vips, c)
	if i then table.remove(self.vips, i) end
	c.model:SetAttribute("Mode", "Run")
	self:recordStars(1)
	self:popup(c.model.Root.Position + Vector3.new(0, 4, 0), "😤 VIP STORMED OFF!", "red")
	self:sound("Scream", c.model.Root.Position)
	task.spawn(function()
		local path = { self.pts.VipHall }
		for _, p in ipairs(self:stairsDown()) do table.insert(path, p) end
		table.insert(path, self.pts.FrontWay) -- clear of the stair railing
		table.insert(path, self.pts.ExitWay)
		table.insert(path, self.pts.Exit)
		self:walkPath(c, path, Config.RUN_SPEED)
		self:despawn(c)
	end)
end

function Plot:refreshQueue()
	for i, c in ipairs(self.queue) do
		if c.slot ~= i then
			c.slot = i
			c.atSlot = false
			task.spawn(function()
				if self:walkTo(c, self.pts["Q" .. i]) and c.slot == i and c.inQueue then
					c.atSlot = true
					if c.model.Parent then
						local p = c.model.Root.Position
						c.model.Root.CFrame = CFrame.lookAt(p, Vector3.new(self.pts.Door.X, p.Y, self.pts.Door.Z))
					end
				end
			end)
		end
	end
end

function Plot:removeFromQueue(c)
	local i = table.find(self.queue, c)
	if i then table.remove(self.queue, i) end
	c.inQueue = false
	self:refreshQueue()
end

function Plot:despawn(c)
	if c.tween then c.tween:Cancel() end
	c.model:Destroy()
end

function Plot:recordStars(stars: number)
	table.insert(self.ratings, stars)
	if #self.ratings > Config.STAR_WINDOW then table.remove(self.ratings, 1) end
	local sum = 0
	for _, s in ipairs(self.ratings) do sum += s end
	self.avgRating = sum / #self.ratings
	if stars >= 3 then
		local before = Config.fameLevel(self.data.fame)
		self.data.fame += (stars - 2) * (1 + 0.1 * self:perk("FamousName")) * (self:hasPass("VIP") and 1.1 or 1)
		local after = Config.fameLevel(self.data.fame)
		if after > before then self:fameUp(after) end
	end
	self:updateSign()
	self:pushStats()
end

function Plot:runAway(c)
	self:removeFromQueue(c)
	c.model:SetAttribute("Mode", "Run")
	self:recordStars(1)
	self:popup(c.model.Root.Position + Vector3.new(0, 4, 0), "😱 RAN OUT!", "red")
	self:sound("Scream", c.model.Root.Position)
	task.spawn(function()
		-- round the pay kiosk, not through it
		self:walkPath(c, { self.pts.FrontWay, self.pts.ExitWay, self.pts.Exit }, Config.RUN_SPEED)
		self:despawn(c)
	end)
end

-- A random free stall, so every part of a big toilet stays busy.
-- Regular customers never take VIP stalls; VIPs only take VIP stalls.
function Plot:freeStall(vip: boolean?)
	local free = {}
	for i = 1, #self.stalls do
		local st = self.stalls[i]
		if st and st.owned and st.state == "Free" and st.vip == (vip == true) then table.insert(free, st) end
	end
	if #free == 0 then return nil end
	return free[math.random(#free)]
end

-- Nearest sink in the same area (the gold VIP sink is for VIPs only)
function Plot:nearestSink(pos: Vector3, area: number, vip: boolean?)
	local best, bestD = nil, math.huge
	for _, s in ipairs(self.sinks) do
		if not s.vip or vip then
			local d = (s.front - pos).Magnitude + (s.area == area and 0 or 1000) + (s.vip and not vip and 5000 or 0)
			if d < bestD then best, bestD = s, d end
		end
	end
	return best
end

function Plot:tillFor(area: number)
	local best = self.tills.Till
	for _, t in pairs(self.tills) do
		if t.area == area then best = t end
	end
	return best
end

-- The full visit: walk in (upstairs if needed), sit, flush, wash, pay, leave
function Plot:useStall(c, st)
	st.state = "Reserved"
	self:updateStall(st)
	local entered = c.desp
	c.model:SetAttribute("Desp", -1)
	local path
	if c.vip then
		path = {} -- already waiting in the VIP Lounge
	elseif st.area == 2 then
		path = self:stairsUp()
	elseif st.area == 3 then
		path = self:gardenIn()
	else
		path = { self.pts.Door, self.pts.Inside }
	end
	table.insert(path, st.approach)
	table.insert(path, st.front)
	table.insert(path, st.seatMarker)
	if not self:walkPath(c, path) then
		if st.state == "Reserved" then st.state = "Free"; self:updateStall(st) end
		return
	end
	local tier = Config.TIERS[st.tier]
	st.state = "InUse"
	st.doorClosed = true
	self:updateStall(st)
	-- stop quietly if the plot or this customer is removed part-way through the visit
	local function gone() return not self.alive or not c.model.Parent or not st.model.Parent end
	if gone() then return end

	-- turn to face the door, then sit so the hips rest on the seat
	local seat = st.model.Toilet.Seat
	local seatTop = seat.Position.Y + seat.Size.X / 2
	local outward = ((st.front - st.seatMarker) * Vector3.new(1, 0, 1)).Unit
	local sitPos = Vector3.new(seat.Position.X, seatTop + 1.3 * c.scale, seat.Position.Z) - outward * 0.2
	local standPos = Vector3.new(seat.Position.X, st.seatMarker.Y + c.hip, seat.Position.Z) + outward * 0.9
	self:tweenRoot(c, CFrame.lookAt(c.model.Root.Position, c.model.Root.Position + outward), 0.35)
	if gone() then return end
	self:tweenRoot(c, CFrame.lookAt(standPos, standPos + outward), 0.25)
	if gone() then return end
	c.model:SetAttribute("Mode", "Sit")
	self:tweenRoot(c, CFrame.lookAt(sitPos, sitPos + outward), 0.4)

	-- a brand-new player's very first customer is quick, so the tutorial gets going straight away
	local firstTime = typeof(self.player) == "Instance" and self.player:GetAttribute("Tutorial") == 1
	task.wait(firstTime and 3 or math.max(0.5, self:useTime(tier) - 1.8))
	if gone() then return end

	c.model:SetAttribute("Mode", "Normal")
	self:tweenRoot(c, CFrame.lookAt(standPos, standPos + outward), 0.35)
	if gone() then return end
	self:tweenRoot(c, CFrame.lookAt(standPos, standPos - outward), 0.3)
	if gone() then return end
	c.model:SetAttribute("Mode", "Flush")
	task.wait(0.35)
	if gone() then return end
	self:popup(st.model.Toilet.Bowl.Position + Vector3.new(0, 4, 0), "FLUSH!", "blue")
	self:sound("Flush", st.model.Toilet.Bowl.Position)
	task.wait(0.35)
	if gone() then return end
	c.model:SetAttribute("Mode", "Normal")
	self:tweenRoot(c, CFrame.lookAt(standPos, standPos + outward), 0.3)
	if gone() then return end
	if st.paper <= 0 then c.unhappy = true else st.paper -= 1 end
	local clog = math.random() < tier.clogChance
	local dirty = not clog and math.random() < Config.DIRTY_CHANCE * (tier.dirtMult or 1)
	st.plungeTaps = 0
	st.doorClosed = false
	if st.state == "InUse" then
		st.state = clog and "Clogged" or (dirty and "Dirty" or "Free")
	end
	self:updateStall(st)
	if c.unhappy then self:popup(c.model.Root.Position + Vector3.new(0, 4, 0), "No paper?! 😤", "orange") end

	-- wash hands at the nearest sink in this area
	local sink = self:nearestSink(st.front, st.area, c.vip)
	if not sink or not self:walkPath(c, { st.front, st.approach, sink.front }) then return end
	if sink.puddle and math.random() < Config.SLIP_CHANCE then
		c.slipped = true
		c.model:SetAttribute("Mode", "Slip")
		self:popup(c.model.Root.Position + Vector3.new(0, 4, 0), "WHOOPS!", "orange")
		self:sound("Slip", c.model.Root.Position)
		task.wait(1.2)
		if gone() then return end
		c.model:SetAttribute("Mode", "Normal")
	end
	c.model:SetAttribute("Mode", "Wash")
	task.wait(Config.WASH_TIME[math.min(self.data.run.stage, #Config.WASH_TIME)])
	if gone() then return end
	c.model:SetAttribute("Mode", "Normal")
	if sink.soap <= 0 then
		c.unhappy = true
		self:popup(c.model.Root.Position + Vector3.new(0, 4, 0), "No soap! 🤢", "orange")
	else
		sink.soap -= 1
	end
	self:updateSoap(sink)
	if not sink.puddle and math.random() < Config.PUDDLE_CHANCE then self:spawnPuddle(sink) end

	-- pay: the garden has its own kiosk, everyone else pays at the kiosk out front
	local till = self:tillFor(st.area)
	if till.area ~= st.area then
		if not self:walkPath(c, self:routeBetween(st.area, till.area)) then return end
	end
	c.entered = entered
	c.tier = tier
	c.paid = false
	c.till = till
	table.insert(till.queue, c)
	self:refreshTill(till)
	while not c.paid and self.alive do task.wait(0.2) end
	if not self.alive then return end
	-- leave the kiosk out of the far end of its lane (never through the desk), then off down the street
	local out
	if till.area == 3 then
		out = { self.pts.GardenPayOut1, self.pts.GardenPayOut2, self.pts.GardenC, self.pts.GardenB, self.pts.GardenA }
	else
		out = { self.pts.PayOut1, self.pts.PayOut2 }
	end
	table.insert(out, self.pts.Exit)
	self:walkPath(c, out)
	self:despawn(c)
end

------------------------------------------------------------------ tills / payment counters
function Plot:refreshTill(till)
	for i, c in ipairs(till.queue) do
		local spot = till.spots[math.min(i, 3)]
		if c.tillSlot ~= i then
			c.tillSlot = i
			c.atTill = false
			task.spawn(function()
				if self:walkTo(c, spot) and c.tillSlot == i and not c.paid then
					if i == 1 then
						c.atTill = true
						c.tillSince = os.clock()
						local p = c.model.Root.Position
						local reg = till.model.Register.Position
						c.model.Root.CFrame = CFrame.lookAt(p, Vector3.new(reg.X, p.Y, reg.Z))
						c.model:SetAttribute("Desp", 0)
						c.model:SetAttribute("Paying", true)
					end
					self:updateTill(till)
				end
			end)
		end
	end
	self:updateTill(till)
end

function Plot:updateTill(till)
	if not self.alive or not till.model.Parent then return end
	local head = till.queue[1]
	local prompt = till.model.Register.TillPrompt
	prompt.Enabled = head ~= nil and head.atTill == true and not self:hasCashier(till) and not self:hasPass("AutoTill")
	prompt.ObjectText = head and string.format("%d waiting to pay", #till.queue) or "Till"
end

function Plot:collectPayment(c, honest: boolean)
	if c.paid or not self.alive then return end
	c.paid = true
	local till = c.till
	local i = table.find(till.queue, c)
	if i then table.remove(till.queue, i) end
	c.model:SetAttribute("Paying", false)
	c.model:SetAttribute("Desp", -1)

	local stars, tip = Config.moodFromMeter(c.entered)
	if c.unhappy then stars = math.min(stars, 3); tip = math.min(tip, 1) end
	if c.slipped then stars = math.max(1, stars - 1); tip = math.min(tip, 1) end
	if honest then stars = math.min(stars, 3); tip = math.min(tip, 1) end
	local stage = Config.STAGES[self.data.run.stage]
	local amount = stage.basePay * c.tier.payMult * (c.payMult or 1) * tip * self:multiplier()
	amount *= 1 + 0.1 * self:perk("BigTipper")
	local lucky = math.random() < 0.04 * self:perk("LuckyFlush")
	if lucky then amount *= 10 end
	if self.event and self.event.kind == "RushHour" then amount *= Config.EVENTS.RushHour.pay end
	amount *= (1 - self:wageRate())
	amount = math.max(1, math.floor(amount + 0.5))
	self.economy.add(self.player, amount)
	self.data.stats.customersServed += 1
	self:tut("paid")
	self:recordStars(stars)
	local where = till.model.Register.Position + Vector3.new(0, 3, 0)
	if lucky then
		self:popup(where + Vector3.new(0, 2, 0), "🍀 LUCKY x10!", "green")
	end
	if honest then
		self:popup(where, "+" .. Config.money(amount) .. " (honesty jar)", "white")
	else
		self:popup(where, "+" .. Config.money(amount) .. "  " .. string.rep("⭐", stars), "gold")
	end
	self:sound("Cash", where)
	self:refreshTill(till)
end

function Plot:hasCashier(till): boolean
	if till == nil then return false end
	local w = self.data.run.workers
	return w[till.cashierId] ~= nil or (till.name == "Till" and w.Cashier2 ~= nil)
end

-- seconds per payment at this till (two cashiers at the front kiosk work twice as fast)
function Plot:tillTime(till): number
	local t = Config.CASHIERS[till.cashierId].def.time
	local w = self.data.run.workers
	if till.name == "Till" and w.Cashier and w.Cashier2 then t /= 2 end
	return t
end

function Plot:refreshCashiers()
	for name, info in pairs(Config.CASHIERS) do
		local till = self.tills[info.till]
		if till and self.data.run.workers[name] and not self.building:FindFirstChild(name) then
			local m = Templates.Customer:Clone()
			m.Name = name
			m.Torso.Color = Color3.fromRGB(220, 60, 60)
			for _, n in ipairs({ "Head", "LeftArm", "RightArm" }) do m[n].Color = Color3.fromRGB(241, 194, 150) end
			m.Head.Mood:Destroy()
			local cap = Instance.new("Part")
			cap.Name = "Visor"
			cap.Size = Vector3.new(1.45, 0.3, 1.45)
			cap.Color = Color3.fromRGB(220, 60, 60)
			cap.CanCollide = false
			cap.Massless = true
			cap.CFrame = m.Head.CFrame * CFrame.new(0, 0.7, 0)
			local w = Instance.new("Weld"); w.Part0 = m.Head; w.Part1 = cap; w.C0 = CFrame.new(0, 0.7, 0); w.Parent = cap
			cap.Parent = m
			local spot = till.cashierSpot + Vector3.new(0, 3, 0)
			if name == "Cashier2" then spot += self.cf:VectorToWorldSpace(Vector3.new(0, 0, 2.6)) end -- stands beside the first cashier
			local reg = till.model.Register.Position
			m.Root.CFrame = CFrame.lookAt(spot, Vector3.new(reg.X - 4, spot.Y, reg.Z))
			m:SetAttribute("Mode", "Normal")
			m:SetAttribute("Desp", -1)
			CollectionService:AddTag(m, "Customer")
			m.Parent = self.building
			self:popup(spot + Vector3.new(0, 4, 0), "Cashier hired! 💵", "green")
		end
	end
	for _, till in pairs(self.tills) do self:updateTill(till) end
end

------------------------------------------------------------------ puddles
function Plot:spawnPuddle(sink)
	if not self.alive then return end
	local mop = self:toolTier("Mop")
	local p = Instance.new("Part")
	p.Name = "Puddle"
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(0.1, 4, 4)
	p.CFrame = CFrame.new(sink.puddleSpot + Vector3.new(0, 0.45, 0)) * CFrame.Angles(0, 0, math.rad(90))
	p.Color = Color3.fromRGB(120, 190, 240)
	p.Material = Enum.Material.Glass
	p.Transparency = 0.3
	p.Anchored = true
	p.CanCollide = false
	local pp = Instance.new("ProximityPrompt")
	pp.Name = "MopPrompt"
	pp.ActionText = "Mop"
	pp.ObjectText = "Wet floor"
	pp.HoldDuration = mop.hold
	pp.MaxActivationDistance = mop.range
	pp.RequiresLineOfSight = false
	pp.Parent = p
	p.Parent = self.building
	sink.puddle = p
end

------------------------------------------------------------------ rush events
function Plot:addPipeBurstBits(st)
	local tank = st.model.Toilet.Tank
	if not tank:FindFirstChild("FixPipePrompt") then
		local pp = Instance.new("ProximityPrompt")
		pp.Name = "FixPipePrompt"
		pp.ActionText = "Fix pipe"
		pp.ObjectText = "Burst pipe!"
		pp.HoldDuration = 1.5
		pp.MaxActivationDistance = 12
		pp.RequiresLineOfSight = false
		pp.Enabled = false
		pp.Parent = tank
	end
	local pipe = st.model.Toilet.Pipe
	if not pipe:FindFirstChild("Spray") then
		local pe = Instance.new("ParticleEmitter")
		pe.Name = "Spray"
		pe.Color = ColorSequence.new(Color3.fromRGB(150, 210, 255))
		pe.Size = NumberSequence.new(0.4, 0.1)
		pe.Speed = NumberRange.new(12, 18)
		pe.SpreadAngle = Vector2.new(25, 25)
		pe.Acceleration = Vector3.new(0, -30, 0)
		pe.Lifetime = NumberRange.new(0.6, 0.9)
		pe.Rate = 60
		pe.EmissionDirection = Enum.NormalId.Top
		pe.Enabled = false
		pe.Parent = pipe
	end
end

function Plot:banner(title: string, text: string, duration: number)
	Remotes.Event:FireClient(self.player, title, text, duration)
end

-- Seconds until the next event (Rush Lover makes them come sooner)
function Plot:eventGap(): number
	return math.random(Config.EVENTS.gapMin, Config.EVENTS.gapMax) * (1 - 0.1 * self:perk("RushLover"))
end

function Plot:pickEvent(): string?
	local lvl = Config.fameLevel(self.data.fame)
	local options, total = {}, 0
	for _, kind in ipairs({ "RushHour", "PipeBurst", "Inspector", "HalftimeRush" }) do
		local e = Config.EVENTS[kind]
		if lvl >= e.minFame then
			table.insert(options, kind)
			total += e.weight
		end
	end
	local r = math.random() * total
	for _, kind in ipairs(options) do
		r -= Config.EVENTS[kind].weight
		if r <= 0 then return kind end
	end
	return options[1]
end

function Plot:startEvent(kind: string)
	if self.event or not self.alive then return false end
	local now = os.clock()
	local basePay = Config.STAGES[self.data.run.stage].basePay * self:multiplier() * (1 + 0.25 * self:perk("RushLover"))
	if kind == "RushHour" then
		local e = Config.EVENTS.RushHour
		self.event = { kind = kind, endsAt = now + e.duration }
		self:banner("🚨 RUSH HOUR!", "Twice the customers, twice the pay for 60 seconds!", e.duration)
		self:sound("LevelUp", self.cf.Position)
	elseif kind == "PipeBurst" then
		local choices = {}
		for _, st in pairs(self.stalls) do
			if st.owned and st.state == "Free" then table.insert(choices, st) end
		end
		if #choices == 0 then return false end
		local st = choices[math.random(#choices)]
		st.state = "Burst"
		self:updateStall(st)
		local e = Config.EVENTS.PipeBurst
		self.event = { kind = kind, stall = st, bonusUntil = now + e.bonusWindow, bonus = math.floor(basePay * e.bonusPays) }
		self:banner("💦 PIPE BURST!", string.format("Stall %d is spraying water! Fix it within %ds for a %s bonus!", st.index, e.bonusWindow, Config.money(self.event.bonus)), e.bonusWindow)
		self:sound("Crash", st.model.Toilet.Pipe.Position)
	elseif kind == "Inspector" then
		local e = Config.EVENTS.Inspector
		local m = Templates.Customer:Clone()
		Looks.dressWorker(m, "Inspector")
		m.Name = "Inspector"
		m.Torso.Color = Color3.fromRGB(60, 60, 75)
		m.LeftLeg.Color = Color3.fromRGB(60, 60, 75)
		m.RightLeg.Color = Color3.fromRGB(60, 60, 75)
		m.Head.Mood:Destroy()
		local clip = Instance.new("Part")
		clip.Name = "Clipboard"
		clip.Size = Vector3.new(0.15, 1.2, 0.9)
		clip.Color = Color3.fromRGB(180, 130, 80)
		clip.CanCollide = false
		clip.Massless = true
		clip.CFrame = m.RightArm.CFrame * CFrame.new(0, -1.1, -0.4)
		local w = Instance.new("Weld"); w.Part0 = m.RightArm; w.Part1 = clip; w.C0 = CFrame.new(0, -1.1, -0.4); w.Parent = clip
		clip.Parent = m
		local gate = self.pts.Gate
		m.Root.CFrame = CFrame.lookAt(gate + Vector3.new(0, 3, 0), self.pts.Door + Vector3.new(0, 3, 0))
		m:SetAttribute("Mode", "Normal")
		m:SetAttribute("Desp", -1)
		CollectionService:AddTag(m, "Customer")
		m.Parent = self.npcFolder
		local c = { model = m, moveId = 0, hip = 3, speed = 0.8, scale = 1 }
		self.event = { kind = kind, npc = c, bonus = math.floor(basePay * e.bonusPays) }
		self:banner("📋 INSPECTOR VISIT!", string.format("Keep everything clean for %ds: no clogs, no dirt, no puddles, paper and soap stocked!", e.inspectTime), e.inspectTime + 6)
		task.spawn(function()
			self:walkPath(c, { self.pts.Door, self.pts.Inside })
			if not self.alive then return end
			self:popup(m.Root.Position + Vector3.new(0, 4, 0), "📋 Hmm...", "white")
			m:SetAttribute("Mode", "Work")
			task.wait(e.inspectTime)
			if not self.alive then return end
			m:SetAttribute("Mode", "Normal")
			local problems = 0
			for _, st in pairs(self.stalls) do
				if st.owned and (st.state == "Clogged" or st.state == "Dirty" or st.state == "Burst" or st.paper <= 0) then problems += 1 end
			end
			for _, s in ipairs(self.sinks) do
				if s.puddle or s.soap <= 0 then problems += 1 end
			end
			local pos = m.Root.Position + Vector3.new(0, 5, 0)
			if problems == 0 then
				self.economy.add(self.player, self.event.bonus)
				self.inspectorBoostUntil = os.clock() + e.boostTime
				self:popup(pos, "🏆 PASSED! +" .. Config.money(self.event.bonus), "gold")
				self:banner("🏆 INSPECTION PASSED!", string.format("+%s and +%.1f⭐ for 10 minutes!", Config.money(self.event.bonus), e.ratingBoost), 5)
				self:sound("LevelUp", pos)
			else
				self:popup(pos, string.format("❌ FAILED: %d problems!", problems), "red")
				self:banner("❌ Inspection failed", string.format("The inspector found %d problems. Next time!", problems), 5)
			end
			self:walkPath(c, { self.pts.Door, self.pts.FrontWay, self.pts.ExitWay, self.pts.Exit })
			self:despawn(c)
			self.event = nil
			self.nextEventAt = os.clock() + math.random(Config.EVENTS.gapMin, Config.EVENTS.gapMax)
		end)
	elseif kind == "HalftimeRush" then
		local e = Config.EVENTS.HalftimeRush
		for _ = 1, e.crowd do
			if #self.overflow < Config.MAX_OVERFLOW + e.crowd then table.insert(self.overflow, { desp = 0 }) end
		end
		self.event = { kind = kind, ranOut = 0, startedRanOut = self.ranOutCount or 0, endsAt = now + 90, bonus = math.floor(basePay * e.rewardPays) }
		self:banner("🏟 HALFTIME RUSH!", string.format("%d fans just arrived! Serve them all with nobody running out for a %s bonus!", e.crowd, Config.money(self.event.bonus)), 90)
		self:popup(self.pts.Gate + Vector3.new(0, 8, 0), "📣 HERE COME THE FANS!", "gold")
		self:sound("LevelUp", self.pts.Gate)
	else
		return false
	end
	return true
end

function Plot:updateEvent()
	local now = os.clock()
	local ev = self.event
	if not ev and (self.pendingRush or 0) > 0 then
		self.pendingRush -= 1
		self:startEvent("RushHour")
		return
	end
	if not ev then
		if now >= self.nextEventAt then
			local kind = self:pickEvent()
			if not (kind and self:startEvent(kind)) then
				self.nextEventAt = now + 30
			end
		end
		return
	end
	local function finish()
		self.event = nil
		self.nextEventAt = now + math.random(Config.EVENTS.gapMin, Config.EVENTS.gapMax)
	end
	if ev.kind == "RushHour" and now >= ev.endsAt then
		self:banner("Rush Hour over!", "Phew. Back to normal.", 3)
		finish()
	elseif ev.kind == "HalftimeRush" then
		local ran = (self.ranOutCount or 0) - ev.startedRanOut
		if #self.overflow == 0 and #self.queue == 0 then
			if ran == 0 then
				self.economy.add(self.player, ev.bonus)
				self:banner("🏟 ALL FANS SERVED!", "Nobody ran out! +" .. Config.money(ev.bonus), 5)
				self:sound("LevelUp", self.cf.Position)
			else
				self:banner("Halftime over", string.format("%d fans ran out. No bonus this time!", ran), 5)
			end
			finish()
		elseif now >= ev.endsAt then
			self:banner("Halftime over", "Some fans are still waiting... no bonus this time!", 5)
			finish()
		end
	elseif ev.kind == "PipeBurst" and ev.stall.state ~= "Burst" then
		finish()
	end
end

-- Robux product: every problem in the toilet fixed at once
function Plot:cleanAll()
	if not self.alive then return end
	for _, st in pairs(self.stalls) do
		if st.owned then
			if st.state == "Clogged" or st.state == "Dirty" or st.state == "Burst" then st.state = "Free" end
			st.plungeTaps = 0
			st.paper = Config.PAPER_PER_ROLL
			self:updateStall(st)
		end
	end
	for _, s in ipairs(self.sinks) do
		s.soap = Config.SOAP_PER_REFILL
		if s.puddle then s.puddle:Destroy(); s.puddle = nil end
		self:updateSoap(s)
	end
	self:popup(self.cf.Position + Vector3.new(0, 16, -22), "✨ SPARKLING CLEAN! ✨", "green")
	self:sound("LevelUp", self.cf.Position)
end

-- Robux product: start a Rush Hour now (or as soon as the current event ends)
function Plot:buyRushHour()
	if not self.alive then return end
	if self.event then
		self.pendingRush = (self.pendingRush or 0) + 1
		Remotes.Notify:FireClient(self.player, "🚨 Rush Hour starts as soon as this event ends!")
	else
		self:startEvent("RushHour")
	end
end

-- The Golden Customer (street event run by Main) picked this toilet
function Plot:goldenVisit()
	if not self.alive then return end
	local e = Config.GOLDEN
	local amount = math.floor(Config.STAGES[self.data.run.stage].basePay * e.rewardPays * self:multiplier() * (1 + 0.25 * self:perk("RushLover")) + 0.5)
	self.economy.add(self.player, amount)
	local before = Config.fameLevel(self.data.fame)
	self.data.fame += e.fame
	local after = Config.fameLevel(self.data.fame)
	if after > before then self:fameUp(after) end
	local pos = self.pts.Gate + Vector3.new(0, 7, 0)
	self:popup(pos, "✨ GOLDEN CUSTOMER! +" .. Config.money(amount), "gold")
	self:sound("LevelUp", pos)
	self:award("Golden")
	self:banner("✨ THE GOLDEN CUSTOMER CHOSE YOU!", string.format("Best toilet on the street! +%s and +%d fame", Config.money(amount), e.fame), 6)
	self:pushStats()
	return amount
end

-- Studio test helper (only reachable through a Studio-only BindableFunction)
function Plot:debugEvent(kind: string)
	local what, n = string.match(kind, "^(%a+):?(%d*)$")
	n = tonumber(n)
	if what == "clog" or what == "dirty" then
		local st = self.stalls[n]
		if st and st.owned and st.state == "Free" then
			st.state = what == "clog" and "Clogged" or "Dirty"
			self:updateStall(st)
			return true
		end
		return false
	elseif what == "nopaper" then
		local st = self.stalls[n]
		if st then st.paper = 0; self:updateStall(st) return true end
		return false
	elseif what == "vip" then
		return self:spawnVip() ~= nil
	elseif what == "puddles" then
		for _, s in ipairs(self.sinks) do if not s.puddle then self:spawnPuddle(s) end end
		return true
	elseif what == "state" then
		local out = {}
		for i = 1, #self.stalls do
			local st = self.stalls[i]
			table.insert(out, string.format("%d:%s:%s:p%d:f%d", i, st.owned and "own" or "-", st.state, st.paper, st.area) .. (st.vip and "V" or ""))
		end
		local sinks = {}
		for _, s in ipairs(self.sinks) do table.insert(sinks, s.model.Name .. "(a" .. s.area .. ",soap" .. s.soap .. (s.puddle and ",PUDDLE" or "") .. ")") end
		local tills = {}
		for name, t in pairs(self.tills) do table.insert(tills, name .. "(a" .. t.area .. ",q" .. #t.queue .. ",cashier=" .. tostring(self:hasCashier(t)) .. ")") end
		return table.concat(out, " ") .. "\nsinks: " .. table.concat(sinks, " ") .. "\ntills: " .. table.concat(tills, " ") .. "\nevent: " .. tostring(self.event and self.event.kind) .. " queue=" .. #self.queue .. " overflow=" .. #self.overflow .. " vips=" .. #self.vips .. " pts=" .. tostring(self.data.plungerPoints) .. " flushes=" .. tostring(self.data.flushes)
	elseif what == "json" then
		local ok, res = pcall(function() return game:GetService("HttpService"):JSONEncode(self.data) end)
		return ok and ("save data OK, " .. #res .. " bytes") or ("save data NOT serialisable: " .. tostring(res))
	end
	if self.event then return false end
	return self:startEvent(kind)
end

------------------------------------------------------------------ main loop
-- Seconds to walk from the queue to this stall plus sit-down/flush time (cached)
function Plot:stallWalk(st): number
	if st.walkTime then return st.walkTime end
	local path
	if st.vip then
		path = { self.pts.VipWait1 or st.approach }
	elseif st.area == 2 then
		path = { self.pts.Q1 }
		for _, p in ipairs(self:stairsUp()) do table.insert(path, p) end
	elseif st.area == 3 then
		path = { self.pts.Q1 }
		for _, p in ipairs(self:gardenIn()) do table.insert(path, p) end
	else
		path = { self.pts.Q1, self.pts.Door, self.pts.Inside }
	end
	table.insert(path, st.approach)
	table.insert(path, st.front)
	local dist = 0
	for i = 2, #path do
		if not (path[i] and path[i - 1]) then return 3 end -- nav not loaded yet; try again next time
		dist += (path[i] - path[i - 1]).Magnitude
	end
	st.walkTime = dist / Config.WALK_SPEED + 2.5
	return st.walkTime
end

function Plot:tick(dt: number)
	if self.flushing then return end
	local rate, vipRate = 0, 0
	for _, st in pairs(self.stalls) do
		if st.owned then
			-- a visit = walking there + sitting + standing up and flushing, so far stalls get fewer people per minute
			local r = Config.BUSY / (self:useTime(Config.TIERS[st.tier]) + self:stallWalk(st))
			if st.vip then vipRate += r else rate += r end
		end
	end
	rate *= Config.starFactor(self:rating())

	-- VIP Lounge: its own trickle of VIPs who wait on the sofa upstairs
	vipRate *= Config.starFactor(self:rating()) * (1 + 0.2 * self:perk("VIPMagnet"))
	self.vipAcc += vipRate * dt
	while self.vipAcc >= 1 do
		self.vipAcc -= 1
		self:spawnVip()
	end
	for i = #self.vips, 1, -1 do
		local c = self.vips[i]
		if c.waiting then
			c.desp += dt / c.despTime
			c.model:SetAttribute("Desp", c.desp)
			if c.desp >= 1 then self:vipRunAway(c) end
		end
	end
	for _, c in ipairs(self.vips) do
		if c.waiting then
			local st = self:freeStall(true)
			if not st then break end
			table.remove(self.vips, table.find(self.vips, c))
			c.waiting = false
			task.spawn(self.useStall, self, c, st)
			break -- one per tick keeps the list safe to walk
		end
	end

	-- Auto Restock perk
	local restock = self:perk("AutoRestock")
	if restock > 0 then
		self.restockAcc += dt
		if self.restockAcc >= Config.RESTOCK_EVERY[math.min(restock, #Config.RESTOCK_EVERY)] then
			self.restockAcc = 0
			for _, st in pairs(self.stalls) do
				if st.owned and st.paper < Config.PAPER_PER_ROLL then st.paper = Config.PAPER_PER_ROLL; self:updateStall(st) end
			end
			for _, s in ipairs(self.sinks) do
				if s.soap < Config.SOAP_PER_REFILL then s.soap = Config.SOAP_PER_REFILL; self:updateSoap(s) end
			end
		end
	end
	if self.event and self.event.kind == "RushHour" then rate *= Config.EVENTS.RushHour.rate end
	self.spawnAcc += rate * dt
	while self.spawnAcc >= 1 do
		self.spawnAcc -= 1
		if #self.queue < Config.MAX_QUEUE_SHOWN and #self.overflow == 0 then
			self:spawnCustomer(0)
		elseif #self.overflow < Config.MAX_OVERFLOW then
			table.insert(self.overflow, { desp = 0 })
		end
	end

	local calm = self.data.run.stage >= 3 and Config.LOUNGE_CALM or 1
	local inc = dt / Config.DESPERATION_TIME.Regular * calm
	for i = #self.queue, 1, -1 do
		local c = self.queue[i]
		c.desp += dt / c.despTime * calm
		c.model:SetAttribute("Desp", c.desp)
		if c.desp >= 1 then
			self.ranOutCount = (self.ranOutCount or 0) + 1
			self:runAway(c)
		end
	end
	for i = #self.overflow, 1, -1 do
		local o = self.overflow[i]
		o.desp += inc
		if o.desp >= 1 then
			table.remove(self.overflow, i)
			self.ranOutCount = (self.ranOutCount or 0) + 1
			self:recordStars(1)
			self:popup(self.pts.Gate + Vector3.new(0, 6, 0), "😱 Someone gave up!", "red")
		end
	end
	while #self.queue < Config.MAX_QUEUE_SHOWN and #self.overflow > 0 do
		local o = table.remove(self.overflow, 1)
		self:spawnCustomer(o.desp)
	end

	local head = self.queue[1]
	if head and head.atSlot then
		local st = self:freeStall()
		if st then
			self:removeFromQueue(head)
			task.spawn(self.useStall, self, head, st)
		end
	end

	for _, w in pairs(self.workers) do
		if not w.busy then
			local job, target = self:findJob(w)
			if job then
				w.busy = true
				task.spawn(self.doJob, self, w, job, target)
			end
		end
	end

	-- tills: cashier or honesty jar
	for _, till in pairs(self.tills) do
		local payer = till.queue[1]
		if payer and payer.atTill and not payer.paid then
			local waited = os.clock() - (payer.tillSince or os.clock())
			payer.model:SetAttribute("Desp", math.clamp(waited / Config.TILL_PATIENCE, 0, 1))
			if self:hasCashier(till) or self:hasPass("AutoTill") then
				till.timer += dt
				if till.timer >= self:tillTime(till) then
					till.timer = 0
					self:collectPayment(payer, false)
				end
			elseif waited >= Config.TILL_PATIENCE then
				self:collectPayment(payer, true)
			end
		else
			till.timer = 0
		end
	end

	self:updateEvent()
	self:updateSneakers()
	self:updateSign()
	self:pushStats()
end

-- Sneakers only work on your own plot
function Plot:updateSneakers()
	local char = self.player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char.PrimaryPart
	if not (hum and root) then return end
	local lp = self.cf:PointToObjectSpace(root.Position)
	local onPlot = math.abs(lp.X) <= 50 and math.abs(lp.Z) <= 50
	local want = onPlot and (self:toolTier("Sneakers")).speed or 16
	if self:hasPass("SuperSneakers") then want += 4 end
	-- "Relieved!" buff from using someone else's toilet
	if (self.player:GetAttribute("RelievedUntil") or 0) > workspace:GetServerTimeNow() then want = math.floor(want * Config.VISIT.buff + 0.5) end
	-- admin speed (set by the Admin panel, owner only)
	local adminSpeed = self.player:GetAttribute("AdminSpeed")
	if type(adminSpeed) == "number" and adminSpeed > 0 then want = adminSpeed end
	if hum.WalkSpeed ~= want then hum.WalkSpeed = want end
end

------------------------------------------------------------------ player actions
function Plot:isOwner(player: Player): boolean
	return player == self.player
end

function Plot:findStall(inst: Instance)
	for _, st in pairs(self.stalls) do
		if inst:IsDescendantOf(st.model) then return st end
	end
	return nil
end

function Plot:findSink(inst: Instance)
	for _, s in ipairs(self.sinks) do
		if inst:IsDescendantOf(s.model) then return s end
		if s.puddle and inst:IsDescendantOf(s.puddle) then return s end
	end
	return nil
end

function Plot:findTill(inst: Instance)
	for _, t in pairs(self.tills) do
		if inst:IsDescendantOf(t.model) then return t end
	end
	return nil
end

-- A visitor (another player) uses a free stall: sit, flush, feel relieved. The owner gets a small tip from the game.
function Plot:visitorUse(player: Player, st)
	if player == self.player then
		Remotes.Notify:FireClient(player, "That one's for your customers and visitors! 😄")
		return
	end
	if not st or not st.owned or st.state ~= "Free" or st.vip or player:GetAttribute("InStall") then return end
	if self.economy.canVisit and not self.economy.canVisit(player, self.player) then return end
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (hrp and hum) or hum.Health <= 0 or (hrp.Position - st.front).Magnitude > 14 then return end
	self.visitorUses = self.visitorUses or {}
	local last = self.visitorUses[player.UserId]
	if last and os.clock() - last < Config.VISIT.useCooldown then
		Remotes.Notify:FireClient(player, string.format("You just went! Come back in %d s.", math.ceil(Config.VISIT.useCooldown - (os.clock() - last))))
		return
	end
	self.visitorUses[player.UserId] = os.clock()
	st.state = "InUse"
	st.doorClosed = true
	self:updateStall(st)
	player:SetAttribute("InStall", true)
	local outward = ((st.front - st.seatMarker) * Vector3.new(1, 0, 1)).Unit
	local ok = pcall(function()
		local seat = st.model.Toilet.Seat
		local sitPos = Vector3.new(seat.Position.X, seat.Position.Y + seat.Size.X / 2 + hum.HipHeight * 0.55 + 0.6, seat.Position.Z) - outward * 0.3
		hrp.Anchored = true
		char:PivotTo(CFrame.lookAt(sitPos, sitPos + outward))
		hum.Sit = true
		task.wait(Config.VISIT.useTime)
		if self.alive and st.model.Parent then
			self:popup(st.model.Toilet.Bowl.Position + Vector3.new(0, 4, 0), "FLUSH!", "blue")
			self:sound("Flush", st.model.Toilet.Bowl.Position)
		end
	end)
	-- always set the player free again, whatever happened
	if hum.Parent then hum.Sit = false end
	if hrp.Parent then
		hrp.Anchored = false
		if self.alive then
			local out = st.front + Vector3.new(0, 3, 0)
			char:PivotTo(CFrame.lookAt(out, out + outward))
		end
	end
	player:SetAttribute("InStall", nil)
	if self.alive and st.model.Parent then
		st.doorClosed = false
		if st.state == "InUse" then st.state = "Free" end
		self:updateStall(st)
	end
	if ok and self.alive and player.Parent then
		player:SetAttribute("RelievedUntil", workspace:GetServerTimeNow() + Config.VISIT.buffTime)
		Remotes.Notify:FireClient(player, string.format("😌 Relieved! +10%% walking speed for %d s.", Config.VISIT.buffTime))
		local tip = math.floor(Config.STAGES[self.data.run.stage].basePay * Config.VISIT.ownerBonusPays * self:multiplier() + 0.5)
		self.economy.add(self.player, tip)
		Remotes.Notify:FireClient(self.player, string.format("👋 %s used your toilet! +%s", player.DisplayName, Config.money(tip)))
		self:popup(st.front + Vector3.new(0, 6, 0), "😌 Relieved!", "green")
	end
end

function Plot:onPrompt(player: Player, prompt: ProximityPrompt)
	if prompt.Name == "UsePrompt" then
		self:visitorUse(player, self:findStall(prompt))
		return
	end
	if not self:isOwner(player) then
		Remotes.Notify:FireClient(player, "This isn't your toilet!")
		return
	end
	local name = prompt.Name
	if name == "PlungePrompt" then
		local st = self:findStall(prompt)
		if not st or st.state ~= "Clogged" then return end
		st.plungeTaps += 1
		self:sound("Plunger", prompt.Parent.Position)
		if st.plungeTaps >= self:plungeTaps() then
			st.plungeTaps = 0
			st.state = "Free"
			self:popup(prompt.Parent.Position + Vector3.new(0, 4, 0), "UNCLOGGED! 👍", "green")
		else
			self:popup(prompt.Parent.Position + Vector3.new(0, 3, 0), "*SPLORCH*", "white")
		end
		self:updateStall(st)
	elseif name == "ScrubPrompt" then
		local st = self:findStall(prompt)
		if not st or st.state ~= "Dirty" then return end
		st.state = "Free"
		self:updateStall(st)
		self:popup(prompt.Parent.Position + Vector3.new(0, 4, 0), "Sparkling! ✨", "green")
	elseif name == "PaperPrompt" then
		local st = self:findStall(prompt)
		if not st then return end
		if (player:GetAttribute("Paper") or 0) <= 0 then
			Remotes.Notify:FireClient(player, "Grab paper from a paper crate first! 🧻")
			return
		end
		player:SetAttribute("Paper", player:GetAttribute("Paper") - 1)
		st.paper = Config.PAPER_PER_ROLL
		self:updateStall(st)
		self:popup(prompt.Parent.Position + Vector3.new(0, 3, 0), "Restocked! 🧻", "green")
	elseif name == "TakePaperPrompt" then
		local carry = (self:toolTier("Paper")).carry
		player:SetAttribute("Paper", carry)
		Remotes.Notify:FireClient(player, string.format("Carrying %d roll%s of paper 🧻", carry, carry == 1 and "" or "s"))
	elseif name == "SoapPrompt" then
		local sink = self:findSink(prompt)
		if not sink then return end
		sink.soap = Config.SOAP_PER_REFILL
		self:updateSoap(sink)
		self:popup(prompt.Parent.Position + Vector3.new(0, 3, 0), "Soap refilled! 🧼", "green")
	elseif name == "MopPrompt" then
		local sink = self:findSink(prompt)
		if sink and sink.puddle then
			self:popup(sink.puddle.Position + Vector3.new(0, 3, 0), "Mopped! 🧹", "green")
			sink.puddle:Destroy()
			sink.puddle = nil
		end
	elseif name == "FixPipePrompt" then
		local st = self:findStall(prompt)
		if not st or st.state ~= "Burst" then return end
		st.state = "Free"
		self:updateStall(st)
		local ev = self.event
		local pos = st.model.Toilet.Tank.Position + Vector3.new(0, 4, 0)
		if ev and ev.kind == "PipeBurst" and ev.stall == st and os.clock() <= ev.bonusUntil then
			self.economy.add(self.player, ev.bonus)
			self:popup(pos, "🔧 FIXED IN TIME! +" .. Config.money(ev.bonus), "gold")
			self:banner("🔧 Pipe fixed!", "Fast work! +" .. Config.money(ev.bonus), 4)
			self:sound("LevelUp", pos)
		else
			self:popup(pos, "🔧 Pipe fixed", "green")
		end
	elseif name == "TillPrompt" then
		local till = self:findTill(prompt)
		local c = till and till.queue[1]
		if c and c.atTill then self:collectPayment(c, false) end
	elseif name == "BoardPrompt" then
		self:sendBoard()
	end
end

------------------------------------------------------------------ upgrade board
function Plot:allStageStallsOwned(): boolean
	local stage = Config.STAGES[self.data.run.stage]
	for n = stage.firstStall, stage.lastStall do
		if not (self.stalls[n] and self.stalls[n].owned) then return false end
	end
	return true
end

function Plot:hireCost(def): number
	return self:perk("LoyalStaff") >= 1 and math.floor(def.cost / 2) or def.cost
end

-- Flushing is allowed once every stall of the last expansion is fixed
function Plot:canFlush(): boolean
	return self.data.run.stage >= #Config.STAGES and self:allStageStallsOwned()
end

function Plot:flushPoints(): number
	local f = Config.FLUSH
	local bonus = math.min(f.maxEarnedBonus, math.floor((self.data.run.earnedThisRun or 0) / f.earnedPerPoint))
	return f.basePoints + f.pointsPerFlush * (self.data.flushes or 0) + bonus
end

function Plot:boardItems()
	local items = {}
	local stageIdx = self.data.run.stage
	local stage = Config.STAGES[stageIdx]
	-- 0) Flush (rebirth) once you reach the end, shown as a goal from the VIP Lounge on
	if stageIdx >= 5 then
		local ready = self:canFlush()
		local nextMult = 1 + 0.5 * math.min((self.data.flushes or 0) + 1, 10) + 0.25 * math.max(0, (self.data.flushes or 0) + 1 - 10)
		table.insert(items, {
			id = "flush:now",
			title = "🌀 FLUSH! (Rebirth #" .. ((self.data.flushes or 0) + 1) .. ")",
			desc = ready and string.format("Start again from The Shed for +%d 💠 points and x%.2g cash forever.", self:flushPoints(), nextMult)
				or "Open the Mega Complex and fix all 20 stalls to flush.",
			cost = 0,
			state = ready and "buy" or "locked",
		})
	end
	-- 1) stalls to fix in this stage
	for n = stage.firstStall, stage.lastStall do
		local st = self.stalls[n]
		if st and not st.owned then
			local prevOwned = n == 1 or (self.stalls[n - 1] and self.stalls[n - 1].owned)
			table.insert(items, { id = "stall:" .. n, title = "Fix Stall " .. n, desc = "Rip off the planks. More stalls = more customers.", cost = Config.stallCost(n), state = prevOwned and "buy" or "locked" })
		end
	end
	-- 2) cashiers (not needed with the Auto-Collect Tills pass)
	local autoTill = self:hasPass("AutoTill")
	if not self.data.run.workers.Cashier and not autoTill then
		local ready = stageIdx >= 2 or self:allStageStallsOwned()
		table.insert(items, { id = "worker:Cashier", title = "Hire a Cashier 💵", desc = ready and "Takes payments at the till for you (3% wages)." or "Fix all 3 stalls first.", cost = Config.CASHIER.cost, state = ready and "buy" or "locked" })
	end
	if stageIdx >= 4 and self.data.run.workers.Cashier and not self.data.run.workers.Cashier2 and not autoTill then
		table.insert(items, { id = "worker:Cashier2", title = "Hire a Second Cashier 💵", desc = "Works the pay kiosk with your first cashier: payments twice as fast (3% wages).", cost = Config.CASHIER2.cost, state = "buy" })
	end
	if self.tills.Till3 and not self.data.run.workers.Cashier3 and not autoTill then
		table.insert(items, { id = "worker:Cashier3", title = "Hire a Garden Cashier 💵", desc = "Runs the garden kiosk out back (3% wages).", cost = Config.CASHIER3.cost, state = "buy" })
	end
	-- 3) workers
	for _, def in ipairs(Config.WORKERS) do
		local info = self.data.run.workers[def.id]
		if not info then
			local unlocked = stageIdx >= def.stage
			local free = self:workerCount() < self:workerSlots()
			local desc
			if not unlocked then
				desc = "Unlocks at " .. Config.STAGES[def.stage].name .. "."
			elseif not free then
				desc = string.format("Worker slots full (%d/%d). Expand for more!", self:workerCount(), self:workerSlots())
			else
				desc = string.format("Does: %s. Wage %d%% of income.", table.concat(def.jobs, ", "), def.wage * 100)
			end
			table.insert(items, { id = "hire:" .. def.id, title = "Hire " .. def.name .. " 👷", desc = desc, cost = self:hireCost(def), state = (unlocked and free) and "buy" or "locked" })
		elseif info.level < Config.WORKER_MAX_LEVEL then
			local nextLvl = info.level + 1
			local desc = nextLvl == 3 and ("+10% speed and learns: " .. table.concat(def.jobs3, ", ")) or "+10% speed"
			if nextLvl == Config.WORKER_MAX_LEVEL then desc ..= " (max level: gold uniform!)" end
			table.insert(items, { id = "train:" .. def.id, title = string.format("Train %s (Lv %d → %d)", def.name, info.level, nextLvl), desc = desc, cost = Config.workerLevelCost(def.cost, info.level), state = "buy" })
		end
	end
	-- 4) tools
	for _, tool in ipairs(Config.TOOLS) do
		local cur, n = self:toolTier(tool.id)
		local nextT = tool.tiers[n + 1]
		if nextT then
			local what = {}
			if nextT.taps then table.insert(what, nextT.taps .. " tap" .. (nextT.taps == 1 and "" or "s") .. " to unclog") end
			if nextT.hold then table.insert(what, string.format("%.1fs hold", nextT.hold)) end
			if nextT.carry then table.insert(what, "carry " .. nextT.carry .. " rolls") end
			if nextT.speed then table.insert(what, "walk speed " .. nextT.speed .. " on your plot") end
			if nextT.range and nextT.range > (cur.range or 10) then table.insert(what, "works from " .. nextT.range .. " studs") end
			table.insert(items, { id = "tool:" .. tool.id, title = "🛠 " .. nextT.name, desc = "Upgrade your " .. cur.name .. ": " .. table.concat(what, ", "), cost = nextT.cost, state = "buy" })
		end
	end
	-- 4b) perks (Plunger Points), once you've flushed at least once
	local flushes = self.data.flushes or 0
	if flushes > 0 then
		for _, p in ipairs(Config.PERKS) do
			local lvl = self:perk(p.id)
			if lvl < p.max then
				local open = flushes >= p.unlock
				table.insert(items, {
					id = "perk:" .. p.id,
					title = string.format("%s %s (Lv %d → %d)", p.icon, p.name, lvl, lvl + 1),
					desc = open and p.desc or ("Unlocks after flush " .. p.unlock .. "."),
					cost = p.cost,
					currency = "points",
					state = open and "buy" or "locked",
				})
			end
		end
	end
	-- 4c) renovation styles (free to switch once unlocked)
	local current = self.data.styles and self.data.styles.current or "Shabby"
	for _, s in ipairs(Catalog.STYLES) do
		local open = self:styleUnlocked(s)
		table.insert(items, {
			id = "style:" .. s.id,
			title = s.icon .. " Style: " .. s.name,
			desc = open and "Changes the outside: trim, sign, path, banners and corner props. Free to switch."
				or ("Unlocks at " .. Config.FAME_LEVELS[s.fame].name .. " fame."),
			cost = 0,
			button = (s.id == current and "In use ✔") or (open and "Use") or nil,
			state = (s.id == current and "owned") or (open and "buy") or "locked",
		})
	end
	-- 5) next expansion
	local nextStage = Config.STAGES[stageIdx + 1]
	if nextStage then
		local built = stageIdx + 1 <= Config.BUILT_STAGES
		local ready = self:allStageStallsOwned()
		table.insert(items, {
			id = "stage:" .. (stageIdx + 1),
			title = "Expand: " .. nextStage.name .. " 🏗",
			desc = not built and "Coming in the next build!" or (ready and string.format("Room for %d more stalls. Customers pay %s each.", nextStage.lastStall - nextStage.firstStall + 1, Config.money(nextStage.basePay)) or "Fix every stall first."),
			cost = nextStage.cost,
			state = (not built and "soon") or (ready and "buy") or "locked",
		})
	end
	-- 6) toilet upgrades
	for n = 1, #self.stalls do
		local st = self.stalls[n]
		if st and st.owned then
			local nextTier = Config.TIERS[st.tier + 1]
			if nextTier then
				table.insert(items, { id = "tier:" .. st.index, title = string.format("Stall %d: %s toilet", st.index, nextTier.name), desc = string.format("%ds per customer (now %ds), pays x%.2g", nextTier.useTime, Config.TIERS[st.tier].useTime, nextTier.payMult), cost = nextTier.cost, state = nextTier.needsStage <= stageIdx and "buy" or "locked" })
			end
		end
	end
	-- if there are Plunger Points to spend, pull the perks up to the top (under Flush) so players see them
	local points = self.data.plungerPoints or 0
	local canSpend = false
	for _, it in ipairs(items) do
		if it.currency == "points" and it.state == "buy" and points >= it.cost then canSpend = true end
	end
	if canSpend then
		local perks, rest = {}, {}
		for _, it in ipairs(items) do
			if it.currency == "points" then table.insert(perks, it) else table.insert(rest, it) end
		end
		local sorted = {}
		local at = (rest[1] and rest[1].id == "flush:now") and 1 or 0
		for i = 1, at do table.insert(sorted, rest[i]) end
		for _, it in ipairs(perks) do table.insert(sorted, it) end
		for i = at + 1, #rest do table.insert(sorted, rest[i]) end
		items = sorted
	end
	-- which tab of the board each item lives on
	local TAB = { stall = "Build", stage = "Build", tier = "Build", flush = "Build", worker = "Staff", hire = "Staff", train = "Staff", tool = "Tools", perk = "Perks", style = "Styles" }
	for _, it in ipairs(items) do it.tab = TAB[string.match(it.id, "^(%a+):")] or "Build" end
	return items
end

function Plot:sendBoard()
	Remotes.Board:FireClient(self.player, self:boardItems())
end

function Plot:buy(player: Player, id: string)
	if not self:isOwner(player) then return end
	local kind, arg = string.match(id, "^(%a+):(%w+)$")
	if not kind then return end
	local stageIdx = self.data.run.stage
	if kind == "stall" then
		local n = tonumber(arg)
		local st = n and self.stalls[n]
		local stage = Config.STAGES[stageIdx]
		if not st or st.owned or n < stage.firstStall or n > stage.lastStall then return end
		if n > 1 and not (self.stalls[n - 1] and self.stalls[n - 1].owned) then return end
		if not self.economy.spend(player, Config.stallCost(n)) then return self:broke() end
		st.owned = true
		st.tier = 1
		st.state = "Free"
		self.data.run.stalls[n] = 1
		self:updateStall(st)
		self:popup(st.model.StatusLight.Position + Vector3.new(0, 3, 0), "STALL " .. n .. " OPEN! 🎉", "gold")
		self:award("FirstFix")
		if n == 2 then self:tut("stall2") elseif n == 3 then self:tut("stall3") end
		self:sound("Pop", st.model.StatusLight.Position)
	elseif kind == "tier" then
		local n = tonumber(arg)
		local st = n and self.stalls[n]
		if not st or not st.owned then return end
		local nextTier = Config.TIERS[st.tier + 1]
		if not nextTier or nextTier.needsStage > stageIdx then return end
		if not self.economy.spend(player, nextTier.cost) then return self:broke() end
		st.tier += 1
		self.data.run.stalls[n] = st.tier
		self:updateStall(st)
		self:popup(st.model.Toilet.Bowl.Position + Vector3.new(0, 4, 0), nextTier.name .. "! ✨", "gold")
		self:sound("Pop", st.model.Toilet.Bowl.Position)
	elseif kind == "worker" and Config.CASHIERS[arg] then
		local info = Config.CASHIERS[arg]
		if self.data.run.workers[arg] then return end
		if arg == "Cashier" and not (stageIdx >= 2 or self:allStageStallsOwned()) then return end
		if arg == "Cashier2" and (stageIdx < 4 or not self.data.run.workers.Cashier) then return end
		if not self.tills[info.till] then return end
		if not self.economy.spend(player, info.def.cost) then return self:broke() end
		self.data.run.workers[arg] = { level = 1 }
		self:refreshCashiers()
		self:award("Cashier")
	elseif kind == "hire" then
		local def = WORKER_DEFS[arg]
		if not def or self.data.run.workers[arg] then return end
		if stageIdx < def.stage or self:workerCount() >= self:workerSlots() then return end
		if not self.economy.spend(player, self:hireCost(def)) then return self:broke() end
		-- Loyal Staff Lv2: workers remember their training from before the flush
		local kept = self:perk("LoyalStaff") >= 2 and self.data.staffLevels and self.data.staffLevels[arg] or 1
		self.data.run.workers[arg] = { level = math.clamp(kept, 1, Config.WORKER_MAX_LEVEL) }
		self:refreshWorkers()
		self:award("Worker")
		self:popup(self:staffSpot() + Vector3.new(0, 6, 0), def.name .. " hired! 👷", "green")
		self:sound("LevelUp", self:staffSpot())
	elseif kind == "train" then
		local def = WORKER_DEFS[arg]
		local info = self.data.run.workers[arg]
		if not def or not info or info.level >= Config.WORKER_MAX_LEVEL then return end
		if not self.economy.spend(player, Config.workerLevelCost(def.cost, info.level)) then return self:broke() end
		info.level += 1
		self:refreshWorkers()
		local w = self.workers[arg]
		if w then self:popup(w.model.Root.Position + Vector3.new(0, 4, 0), def.name .. " Lv " .. info.level .. "! 💪", "gold") end
	elseif kind == "tool" then
		local tool = Config.TOOL_BY_ID[arg]
		if not tool then return end
		local _, n = self:toolTier(arg)
		local nextT = tool.tiers[n + 1]
		if not nextT then return end
		if not self.economy.spend(player, nextT.cost) then return self:broke() end
		self.data.run.tools[arg] = n + 1
		self:applyTools()
		Remotes.Notify:FireClient(player, "🛠 New tool: " .. nextT.name .. "!")
		self:sound("LevelUp", self.cf.Position)
	elseif kind == "stage" then
		local n = tonumber(arg)
		if n ~= stageIdx + 1 or n > Config.BUILT_STAGES or not self:allStageStallsOwned() then return end
		if self.expanding then return end
		if not self.economy.spend(player, Config.STAGES[n].cost) then return self:broke() end
		self.expanding = true
		self.data.run.stage = n
		Remotes.Board:FireClient(player, nil)
		self:popup(self.cf.Position + Vector3.new(10, 18, -20), "🏗 EXPANDING! 🏗", "gold")
		self:addExpansion(n, true)
		self.expanding = false
		self:popup(self.cf.Position + Vector3.new(0, 18, -20), Config.STAGES[n].name:upper() .. " OPEN! 🎉", "gold")
		if n >= 3 then self:award("Stage" .. n) end
		self:sound("LevelUp", self.cf.Position)
		Remotes.Notify:FireClient(player, EXPAND_NOTE[n] or string.format("%s open! Customers now pay %s each. Fix the new stalls on the board.", Config.STAGES[n].name, Config.money(Config.STAGES[n].basePay)))
		self:pushStats()
		return
	elseif kind == "perk" then
		local p = Config.PERK_BY_ID[arg]
		if not p then return end
		local lvl = self:perk(arg)
		if (self.data.flushes or 0) < p.unlock or lvl >= p.max then return end
		if (self.data.plungerPoints or 0) < p.cost then
			Remotes.Notify:FireClient(player, "Not enough Plunger Points! Flush again to earn more 💠")
			return
		end
		self.data.plungerPoints -= p.cost
		self.data.perks[arg] = lvl + 1
		self.economy.sync(player)
		self:applyTools()
		Remotes.Notify:FireClient(player, string.format("%s %s is now level %d!", p.icon, p.name, lvl + 1))
		self:sound("LevelUp", self.cf.Position)
	elseif kind == "style" then
		local s = Catalog.STYLE_BY_ID[arg]
		if not s or not self:styleUnlocked(s) then return end
		self.data.styles = self.data.styles or {}
		if self.data.styles.current == arg then return end
		self.data.styles.current = arg
		self:applyStyle()
		self:popup(self.cf.Position + Vector3.new(0, 16, -32), s.icon .. " " .. s.name:upper() .. " STYLE!", "gold")
		self:sound("Pop", self.cf.Position)
	elseif kind == "flush" and arg == "now" then
		self:flush()
		return
	else
		return
	end
	self:sendBoard()
end

function Plot:broke()
	Remotes.Notify:FireClient(self.player, "Not enough cash yet!")
end

------------------------------------------------------------------ fame
function Plot:fameUp(level: number)
	local f = Config.FAME_LEVELS[level]
	if level >= 5 then self:award("Legendary") end
	local pos = self.cf.Position + Vector3.new(0, 18, -20)
	self:popup(pos, "🌟 FAME UP: " .. f.name:upper() .. "!", "gold")
	self:sound("LevelUp", pos)
	local newStyle = nil
	for _, s in ipairs(Catalog.STYLES) do if s.fame == level then newStyle = s end end
	Remotes.Notify:FireClient(self.player, string.format("🌟 Your toilet is now %s! New customers: %s.%s", f.name, NEW_CUSTOMERS[level] or "more of them",
		newStyle and (" New style: " .. newStyle.name .. "!") or ""))
end

------------------------------------------------------------------ workers
function Plot:wageRate(): number
	local r = 0
	for id, c in pairs(Config.CASHIERS) do
		if self.data.run.workers[id] then r += c.def.wage end
	end
	for id in pairs(self.data.run.workers) do
		local def = WORKER_DEFS[id]
		if def then r += def.wage end
	end
	return r
end

function Plot:workerCount(): number
	local n = 0
	for id in pairs(self.data.run.workers) do
		if WORKER_DEFS[id] then n += 1 end
	end
	return n
end

function Plot:workerSlots(): number
	return (Config.WORKER_SLOTS[self.data.run.stage] or 0) + (self:hasPass("ExtraWorker") and 1 or 0)
end

function Plot:staffSpot(): Vector3
	for _, name in ipairs({ "SecondWing", "Extension" }) do
		local piece = self.building:FindFirstChild(name)
		local spot = piece and piece:FindFirstChild("StaffSpot")
		if spot then return ground(spot) end
	end
	return self.pts.Inside
end

function Plot:refreshWorkers()
	for id, info in pairs(self.data.run.workers) do
		local def = WORKER_DEFS[id]
		if def then
			local w = self.workers[id]
			if not w then
				local m = Templates.Customer:Clone()
				local scale = Looks.dressWorker(m, id)
				m.Name = id
				local hip = 3 * scale
				local spot = self:staffSpot()
				m.Root.CFrame = CFrame.lookAt(spot + Vector3.new(0, hip, 0), self.pts.Inside + Vector3.new(0, hip, 0))
				m:SetAttribute("Mode", "Normal")
				m:SetAttribute("Desp", -1)
				m:SetAttribute("Moving", false)
				local bb = Instance.new("BillboardGui")
				bb.Name = "NameTag"
				bb.Size = UDim2.fromOffset(150, 26)
				bb.StudsOffset = Vector3.new(0, 1.5, 0)
				bb.MaxDistance = 60
				local t = Instance.new("TextLabel")
				t.Name = "Text"
				t.Size = UDim2.fromScale(1, 1)
				t.BackgroundTransparency = 1
				t.Font = Enum.Font.FredokaOne
				t.TextScaled = true
				t.TextColor3 = Color3.new(1, 1, 1)
				t.TextStrokeTransparency = 0.3
				t.Parent = bb
				bb.Parent = m.Head
				CollectionService:AddTag(m, "Customer")
				m.Parent = self.npcFolder
				w = { def = def, model = m, busy = false, moveId = 0, hip = hip, speed = 1, scale = scale }
				self.workers[id] = w
			end
			w.model.Head.NameTag.Text.Text = string.format("%s  Lv%d", def.name, info.level)
			if info.level >= Config.WORKER_MAX_LEVEL then
				w.model.Torso.Color = Color3.fromRGB(255, 205, 60)
			end
		end
	end
end

function Plot:nearestCrate(from: Vector3, area: number): Vector3?
	local best, bestD = nil, math.huge
	for _, d in ipairs(self.building:GetDescendants()) do
		if d:IsA("BasePart") and d.Name == "PaperCrate" then
			local dist = (d.Position - from).Magnitude + (self:areaOf(d.Position - Vector3.new(0, 1, 0)) == area and 0 or 1000)
			if dist < bestD then best, bestD = d, dist end
		end
	end
	if not best then return nil end
	local crateArea = self:areaOf(best.Position - Vector3.new(0, 1, 0))
	local inside = (crateArea == 2 and self.pts.UpperInside) or (crateArea == 3 and self.pts.GardenC) or self.pts.Inside
	local floorPos = Vector3.new(best.Position.X, inside.Y, best.Position.Z)
	local toHall = (inside - floorPos)
	return floorPos + (toHall.Magnitude > 0 and toHall.Unit or Vector3.new()) * 2.4
end

function Plot:findJob(w)
	local info = self.data.run.workers[w.def.id]
	if not info then return nil end
	local can = {}
	for _, j in ipairs(w.def.jobs) do can[j] = true end
	if info.level >= 3 then for _, j in ipairs(w.def.jobs3) do can[j] = true end end
	for _, job in ipairs(Config.WORKER_PRIORITY) do
		if can[job] then
			if job == "Plunge" or job == "Scrub" then
				local want = job == "Plunge" and "Clogged" or "Dirty"
				for i = 1, #self.stalls do
					local st = self.stalls[i]
					if st and st.state == want and not st.reserved then return job, st end
				end
			elseif job == "Paper" then
				for i = 1, #self.stalls do
					local st = self.stalls[i]
					if st and st.owned and st.paper <= 4 and not st.paperReserved then return job, st end
				end
			elseif job == "Soap" then
				for _, s in ipairs(self.sinks) do
					if s.soap <= 5 and not s.soapReserved then return job, s end
				end
			elseif job == "Mop" then
				for _, s in ipairs(self.sinks) do
					if s.puddle and not s.mopReserved then return job, s end
				end
			end
		end
	end
	return nil
end

function Plot:doJob(w, job: string, target)
	w.busy = true
	local info = self.data.run.workers[w.def.id]
	local boost = Config.workerBoost(info and info.level or 1)
	local speed = Config.WORKER_SPEED * boost
	local ok = true
	if job == "Plunge" or job == "Scrub" then
		target.reserved = true
		ok = self:walkRoute(w, target.front, speed) and self:walkTo(w, target.front:Lerp(target.seatMarker, 0.6), speed)
	elseif job == "Paper" then
		target.paperReserved = true
		local crate = self:nearestCrate(w.model.Root.Position, target.area)
		if crate then
			ok = self:walkRoute(w, crate, speed)
			if ok then task.wait(0.4) end
		end
		ok = ok and self:walkRoute(w, target.front, speed)
	elseif job == "Soap" then
		target.soapReserved = true
		ok = self:walkRoute(w, target.front, speed)
	elseif job == "Mop" then
		target.mopReserved = true
		ok = self:walkRoute(w, target.puddleSpot, speed)
	end
	if ok and self.alive and w.model.Parent then
		w.model:SetAttribute("Mode", "Work")
		task.wait(Config.WORKER_JOB_TIME[job] / boost)
		if self.alive and w.model.Parent then
			w.model:SetAttribute("Mode", "Normal")
			local pos = w.model.Root.Position + Vector3.new(0, 4, 0)
			if job == "Plunge" and target.state == "Clogged" then
				target.state = "Free"
				target.plungeTaps = 0
				self:updateStall(target)
				self:popup(pos, "Unclogged! 👍", "green")
				self:sound("Plunger", pos)
			elseif job == "Scrub" and target.state == "Dirty" then
				target.state = "Free"
				self:updateStall(target)
				self:popup(pos, "Sparkling! ✨", "green")
			elseif job == "Paper" then
				target.paper = Config.PAPER_PER_ROLL
				self:updateStall(target)
				self:popup(pos, "Restocked! 🧻", "green")
			elseif job == "Soap" then
				target.soap = Config.SOAP_PER_REFILL
				self:updateSoap(target)
				self:popup(pos, "Soap refilled! 🧼", "green")
			elseif job == "Mop" and target.puddle then
				target.puddle:Destroy()
				target.puddle = nil
				self:popup(pos, "Mopped! 🧹", "green")
			end
		end
	end
	target.reserved = nil
	target.paperReserved = nil
	target.soapReserved = nil
	target.mopReserved = nil
	w.busy = false
	if self.alive and w.model.Parent and not self:findJob(w) then
		self:walkRoute(w, self:staffSpot(), speed * 0.8)
	end
end

------------------------------------------------------------------ designs & decor (Loo Mart items)
function Plot:cycleDesign(kind: string, stallIndex: number)
	local st = self.stalls[stallIndex]
	if not st or (kind ~= "Toilet" and kind ~= "Door") then return end
	local owned = {}
	for _, it in ipairs(Catalog.list) do
		if it.cat == kind and Catalog.isOwned(it, self.data.owned, function(k) return self:hasPass(k) end) then table.insert(owned, it.id) end
	end
	local cur = self.data.designs[kind][tostring(stallIndex)] or Catalog.DEFAULTS[kind]
	local i = table.find(owned, cur) or 0
	local nextId = owned[(i % #owned) + 1]
	self.data.designs[kind][tostring(stallIndex)] = nextId
	if kind == "Toilet" then self:applyToiletDesign(st) else self:applyDoorDesign(st) end
	local pos = kind == "Toilet" and st.model.Toilet.Bowl.Position or st.model.Door.Position
	self:popup(pos + Vector3.new(0, 4, 0), Catalog.byId[nextId].name, "white")
end

function Plot:equip(id: string)
	local item = Catalog.byId[id]
	if not item or item.cat == "Decor" then return end
	if not Catalog.isOwned(item, self.data.owned, function(k) return self:hasPass(k) end) then return end
	if item.cat == "Toilet" or item.cat == "Door" then
		for n = 1, Config.STAGES[#Config.STAGES].lastStall do
			self.data.designs[item.cat][tostring(n)] = id
		end
	else
		self.data.designs[item.cat] = id
	end
	self:applyAllDesigns()
end

function Plot:decorLimit(): number
	return (Catalog.DECOR_LIMIT[self.data.run.stage] or 20) + (self:hasPass("BiggerBuild") and 30 or 0)
end

function Plot:spawnDecor(d)
	local item = Catalog.byId[d.id]
	local src = item and Items:FindFirstChild(item.model)
	if not src then return nil end
	local m = src:Clone()
	m:PivotTo(self.cf * CFrame.new(d.x, d.y or 0, d.z) * CFrame.Angles(0, math.rad(90 * (d.r or 0)), 0))
	m:SetAttribute("Uid", d.uid)
	m:SetAttribute("ItemId", d.id)
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") then p.Anchored = true; p.CanQuery = true end
	end
	m.Parent = self.decorFolder
	return m
end

function Plot:recalcDecor()
	local bonus = 0
	for _, d in ipairs(self.data.decor.placed) do
		local it = Catalog.byId[d.id]
		if it and it.stars then bonus += it.stars end
	end
	self.decorBonus = math.min(Catalog.DECOR_STAR_CAP, bonus)
	self:updateSign()
	self:pushStats()
end

function Plot:countPlaced(id: string): number
	local n = 0
	for _, d in ipairs(self.data.decor.placed) do if d.id == id then n += 1 end end
	return n
end

-- x, y, z are plot-local studs (y = roughly the floor the player aimed at); r is 0-3
function Plot:placeDecor(id: string, x: number, y: number, z: number, r: number): boolean
	local item = Catalog.byId[id]
	if not item or item.cat ~= "Decor" then return false end
	if (self.data.inventory[id] or 0) <= self:countPlaced(id) then
		Remotes.Notify:FireClient(self.player, "Buy more at the Loo Mart first!")
		return false
	end
	if #self.data.decor.placed >= self:decorLimit() then
		Remotes.Notify:FireClient(self.player, "Decor limit reached for this size. Expand to place more!")
		return false
	end
	x = math.floor(x * 2 + 0.5) / 2
	z = math.floor(z * 2 + 0.5) / 2
	r = math.floor(r) % 4
	if x ~= x or z ~= z or y ~= y or math.abs(x) > 47 or math.abs(z) > 47 or y < -2 or y > 30 then return false end
	-- find the floor just below the aimed height (pad, a ground floor or the upstairs floor)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	local floors = { self.pad }
	for _, d in ipairs(self.building:GetDescendants()) do
		if d:IsA("BasePart") and d.Name == "Floor" then table.insert(floors, d) end
	end
	params.FilterDescendantsInstances = floors
	local origin = (self.cf * CFrame.new(x, y + 3, z)).Position
	local hit = workspace:Raycast(origin, Vector3.new(0, -8, 0), params)
	if not hit then return false end
	local fy = (self.cf:PointToObjectSpace(hit.Position)).Y
	self.decorUid = (self.decorUid or 0) + 1
	local d = { id = id, x = x, y = fy, z = z, r = r, uid = tostring(os.time()) .. "_" .. self.decorUid }
	table.insert(self.data.decor.placed, d)
	self:spawnDecor(d)
	self:recalcDecor()
	self:sound("Pop", hit.Position)
	return true
end

function Plot:removeDecor(uid: string)
	for i, d in ipairs(self.data.decor.placed) do
		if d.uid == uid then
			table.remove(self.data.decor.placed, i)
			for _, m in ipairs(self.decorFolder:GetChildren()) do
				if m:GetAttribute("Uid") == uid then m:Destroy() end
			end
			self:recalcDecor()
			return
		end
	end
end

------------------------------------------------------------------ flushing (rebirth)
function Plot:flush()
	if self.flushing or self.expanding or not self.alive or not self:canFlush() then return end
	self.flushing = true
	local player = self.player
	local d = self.data
	local gained = self:flushPoints()
	Remotes.Board:FireClient(player, nil)
	-- every client spins the building down the drain; the server just waits
	local center = (self.cf * CFrame.new(0, 0, -8)).Position
	Remotes.FlushFx:FireAllClients(self.building, self.decorFolder, center)
	self:sound("Flush", center)
	task.delay(1.2, function() self:sound("Flush", center) end)
	Remotes.Notify:FireAllClients(player.DisplayName .. " just FLUSHED their toilet! 🌀")
	task.wait(3.4)
	if not self.alive or not player.Parent then return end

	-- remember worker training (used by Loyal Staff Lv2)
	d.staffLevels = d.staffLevels or {}
	for id, info in pairs(d.run.workers) do
		if WORKER_DEFS[id] then d.staffLevels[id] = math.max(d.staffLevels[id] or 1, info.level or 1) end
	end
	d.flushes = (d.flushes or 0) + 1
	d.plungerPoints = (d.plungerPoints or 0) + gained
	local grand = self:perk("GrandOpening") >= 1
	d.run = { stage = grand and 2 or 1, stalls = grand and { 1, 1, 1 } or { 1 }, tools = {}, workers = {}, earnedThisRun = 0 }
	d.cash = Config.START_CASH + (Config.HEAD_START[self:perk("HeadStart")] or 0)
	-- decor stays if it was on the ground (up to the new size limit); everything else goes back to your inventory
	local keep = {}
	local limit = Catalog.DECOR_LIMIT[d.run.stage] or 20
	for _, item in ipairs(d.decor.placed) do
		if #keep < limit and (item.y or 0) < 3 then table.insert(keep, item) end
	end
	d.decor.placed = keep
	-- milestone rewards
	local rewards = {}
	for _, it in ipairs(Catalog.list) do
		if it.reward and it.reward <= d.flushes and not d.owned[it.id] then
			d.owned[it.id] = true
			table.insert(rewards, it.name)
		end
	end
	self.economy.rebuild(player, gained, rewards)
end

------------------------------------------------------------------ cleanup
function Plot:destroy()
	self.alive = false
	for _, c in ipairs(self.queue) do
		if c.tween then c.tween:Cancel() end
	end
	for _, c in ipairs(self.vips) do
		if c.tween then c.tween:Cancel() end
	end
	local char = self.player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then hum.WalkSpeed = 16 end
	if self.building then self.building:Destroy() end
	if self.decorFolder then self.decorFolder:Destroy() end
	local sale = self.slot:FindFirstChild("SaleSign")
	if sale then
		sale.Transparency = 0
		sale.SurfaceGui.Enabled = true
	end
end

return Plot
