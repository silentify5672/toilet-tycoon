-- Toilet Tycoon: every tunable number lives here (EconomyConfig in the plan).
-- Values come from the game plan's simulated pacing tables.
local Config = {}

Config.MAX_PLOTS = 8
Config.START_CASH = 20          -- lets a new player fix stall 2 in their first seconds
Config.BUILT_STAGES = 6         -- expansions built so far (later stages show as "coming soon")
Config.CASHIER2 = { cost = 20000, wage = 0.03, time = 1.0 } -- Second Cashier: joins the first at the front pay kiosk (from Upstairs Floor), payments twice as fast
Config.CASHIER3 = { cost = 1500000, wage = 0.03, time = 1.0 } -- runs the garden kiosk (Mega Complex)

-- Golden Customer street event: walks down the street and picks the best-rated toilet in the server
Config.GOLDEN = { firstAfter = 360, gapMin = 900, gapMax = 1200, speed = 22, rewardPays = 40, fame = 50 }

-- Visiting other players' toilets
Config.VISIT = {
	useTime = 3.5,        -- seconds sitting in someone else's stall
	useCooldown = 300,    -- once per toilet every 5 minutes
	ownerBonusPays = 3,   -- the owner gets 3 customers' worth of pay (paid by the game)
	buff = 1.1,           -- "Relieved!" +10% walking speed
	buffTime = 60,
}

-- VIP Lounge: VIP customers only use VIP stalls, wait on the sofa and pay extra
Config.VIP = { pay = 5, desp = 25, maxWaiting = 2 }

-- Flushing (rebirth). Unlocks when every stall of the Mega Complex is fixed.
Config.FLUSH = {
	basePoints = 10,      -- Plunger Points for any flush
	pointsPerFlush = 2,   -- +2 for every flush you've already done
	earnedPerPoint = 5e6, -- +1 point per $5M earned in the run
	maxEarnedBonus = 20,
}
-- Titles on your toilet sign for big flush counts
Config.TITLES = { { at = 10, name = "Flush Master" }, { at = 15, name = "Royal Flush" }, { at = 20, name = "Legendary Flusher" } }
function Config.title(flushes: number): string?
	local t = nil
	for _, x in ipairs(Config.TITLES) do if flushes >= x.at then t = x.name end end
	return t
end
-- Perks are bought with Plunger Points and kept forever. Every flush 1-5 unlocks new ones.
Config.PERKS = {
	{ id = "HeadStart",    name = "Head Start",    icon = "💵", unlock = 1, max = 2, cost = 10, desc = "Start each run with $1,500 (Lv2: $15,000)." },
	{ id = "BigTipper",    name = "Big Tipper",    icon = "🤑", unlock = 1, max = 5, cost = 15, desc = "+10% pay per level." },
	{ id = "StrongArms",   name = "Strong Arms",   icon = "💪", unlock = 1, max = 2, cost = 12, desc = "Plunging takes 1 fewer tap per level." },
	{ id = "QuickFeet",    name = "Quick Feet",    icon = "👟", unlock = 2, max = 5, cost = 8,  desc = "Customers walk and finish 5% faster per level." },
	{ id = "AutoRestock",  name = "Auto Restock",  icon = "🧻", unlock = 2, max = 3, cost = 15, desc = "Paper and soap refill themselves every 60s / 40s / 20s." },
	{ id = "FamousName",   name = "Famous Name",   icon = "🌟", unlock = 3, max = 5, cost = 15, desc = "+10% fame per level." },
	{ id = "LoyalStaff",   name = "Loyal Staff",   icon = "👷", unlock = 3, max = 2, cost = 25, desc = "Lv1: workers cost half to hire. Lv2: they keep their training after a flush." },
	{ id = "VIPMagnet",    name = "VIP Magnet",    icon = "👑", unlock = 4, max = 3, cost = 20, desc = "+20% more VIP customers per level." },
	{ id = "LuckyFlush",   name = "Lucky Flush",   icon = "🍀", unlock = 4, max = 3, cost = 20, desc = "4% chance per level that a customer pays 10x." },
	{ id = "GrandOpening", name = "Grand Opening", icon = "🎉", unlock = 5, max = 1, cost = 40, desc = "Every run starts with the Extension already built." },
	{ id = "RushLover",    name = "Rush Lover",    icon = "🚨", unlock = 5, max = 3, cost = 20, desc = "+25% event rewards and events 10% more often per level." },
}
Config.PERK_BY_ID = {}
for _, p in ipairs(Config.PERKS) do Config.PERK_BY_ID[p.id] = p end
Config.HEAD_START = { 1500, 15000 }
Config.RESTOCK_EVERY = { 60, 40, 20 }

-- Tools: the player's own speed. Tier 1 is free. Bought on the upgrade board.
Config.TOOLS = {
	{ id = "Plunger", tiers = {
		{ name = "Plunger",        cost = 0,     taps = 5, range = 10 },
		{ name = "Golden Plunger", cost = 500,   taps = 3, range = 10 },
		{ name = "Plunger Gun",    cost = 25000, taps = 1, range = 20 },
	} },
	{ id = "Scrubber", tiers = {
		{ name = "Brush",          cost = 0,     hold = 2.0, range = 10 },
		{ name = "Power Scrubber", cost = 600,   hold = 1.0, range = 10 },
		{ name = "Bubble Blaster", cost = 30000, hold = 0.3, range = 18 },
	} },
	{ id = "Mop", tiers = {
		{ name = "Mop",       cost = 0,     hold = 1.0, range = 10 },
		{ name = "Turbo Mop", cost = 400,   hold = 0.4, range = 10 },
		{ name = "Hover Mop", cost = 20000, hold = 0.1, range = 18 },
	} },
	{ id = "Paper", tiers = {
		{ name = "Paper Roll",   cost = 0,     carry = 1,  range = 10 },
		{ name = "Paper Bag",    cost = 300,   carry = 5,  range = 10 },
		{ name = "Paper Cannon", cost = 15000, carry = 12, range = 22 },
	} },
	{ id = "Sneakers", tiers = {
		{ name = "Old Sneakers",     cost = 0,     speed = 16 },
		{ name = "Running Shoes",    cost = 800,   speed = 20 },
		{ name = "Rocket Sneakers",  cost = 40000, speed = 26 },
	} },
}
Config.TOOL_BY_ID = {}
for _, t in ipairs(Config.TOOLS) do Config.TOOL_BY_ID[t.id] = t end

-- Rush events (one at a time per toilet)
Config.EVENTS = {
	firstAfter = 150,      -- seconds after joining before the first event
	gapMin = 240, gapMax = 360, -- seconds between events
	RushHour = { minFame = 1, weight = 3, duration = 60, rate = 2, pay = 2 },
	PipeBurst = { minFame = 1, weight = 2, bonusWindow = 20, bonusPays = 20 },
	Inspector = { minFame = 2, weight = 2, inspectTime = 15, bonusPays = 30, ratingBoost = 0.5, boostTime = 600 },
	HalftimeRush = { minFame = 3, weight = 2, crowd = 20, rewardPays = 25 },
}
Config.LOUNGE_CALM = 0.85       -- Second Wing lounge: queue gets desperate 15% slower
Config.WASH_TIME = { 0.9, 0.9, 0.6 } -- seconds at the sink by stage (hand dryers from stage 3)

-- Workers (the Cashier is separate and runs the till)
-- jobs: what they do from level 1; jobs3: extra job learned at level 3
Config.WORKERS = {
	{ id = "MopKid",     name = "Mop Kid",     jobs = { "Mop" },            jobs3 = { "Scrub" }, stage = 2, cost = 300,   wage = 0.03 },
	{ id = "JanitorJim", name = "Janitor Jim", jobs = { "Scrub" },          jobs3 = { "Mop" },   stage = 2, cost = 900,   wage = 0.05 },
	{ id = "PaperPete",  name = "Paper Pete",  jobs = { "Paper", "Soap" }, jobs3 = { "Mop" },   stage = 3, cost = 5000,  wage = 0.05 },
	{ id = "PlumberPam", name = "Plumber Pam", jobs = { "Plunge" },         jobs3 = { "Scrub" }, stage = 3, cost = 10000, wage = 0.06 },
}
Config.WORKER_SLOTS = { 0, 1, 2, 3, 3, 4 } -- by expansion stage (a gamepass adds one later)
-- cashier id -> settings and the till they run
Config.CASHIERS = {
	Cashier = { till = "Till" },
	Cashier2 = { till = "Till" }, -- helper at the same kiosk
	Cashier3 = { till = "Till3" },
}
Config.WORKER_MAX_LEVEL = 5
Config.WORKER_SPEED = 9.5        -- studs/s at level 1 (players walk 16)
Config.WORKER_JOB_TIME = { Plunge = 3, Scrub = 3, Mop = 2, Paper = 1.2, Soap = 1.5 }
Config.WORKER_PRIORITY = { "Plunge", "Scrub", "Paper", "Soap", "Mop" }
function Config.workerLevelCost(baseCost: number, level: number): number
	return math.floor(baseCost * 1.6 ^ level / 10 + 0.5) * 10
end
function Config.workerBoost(level: number): number
	return 1 + 0.1 * (level - 1) -- +10% speed per level
end

-- Fame (permanent). Each level brings new customers.
Config.FAME_LEVELS = {
	{ name = "Unknown",         need = 0 },
	{ name = "Local Favourite", need = 200 },
	{ name = "Popular",         need = 2500 },
	{ name = "Famous",          need = 15000 },
	{ name = "Legendary",       need = 50000 },
	{ name = "Galactic",        need = 120000 },
}
function Config.fameLevel(fame: number): number
	local lvl = 1
	for i, f in ipairs(Config.FAME_LEVELS) do
		if fame >= f.need then lvl = i end
	end
	return lvl
end
Config.TILL_PATIENCE = 15       -- seconds a customer waits at the till before using the honesty jar
Config.CASHIER = { cost = 250, wage = 0.03, time = 0.75 } -- first worker: runs the main till (handles all 10 ground-floor stalls)
Config.CASHIERS.Cashier.def = Config.CASHIER
Config.CASHIERS.Cashier2.def = Config.CASHIER2
Config.CASHIERS.Cashier3.def = Config.CASHIER3
Config.WALK_SPEED = 12          -- studs per second for customers
Config.RUN_SPEED = 22           -- running away
Config.BUSY = 0.85              -- owned stalls are kept about 85% busy
Config.MAX_QUEUE_SHOWN = 6      -- queue models; the rest are a counter
Config.MAX_OVERFLOW = 20        -- people waiting outside as a number
Config.STAR_WINDOW = 20         -- rating = average of last N customers
Config.START_RATING = 4
Config.DESPERATION_TIME = { Regular = 40, VIP = 25, King = 10 }

-- Expansion stages (only The Shed is built in the week 1 prototype)
Config.STAGES = {
	{ name = "The Shed",       cost = 0,          firstStall = 1,  lastStall = 3,  basePay = 15 },
	{ name = "Extension",      cost = 1200,       firstStall = 4,  lastStall = 6,  basePay = 35 },
	{ name = "Second Wing",    cost = 12000,      firstStall = 7,  lastStall = 10, basePay = 90 },
	{ name = "Upstairs Floor", cost = 200000,     firstStall = 11, lastStall = 15, basePay = 250 },
	{ name = "VIP Lounge",     cost = 2500000,    firstStall = 16, lastStall = 17, basePay = 600 },
	{ name = "Mega Complex",   cost = 20000000,   firstStall = 18, lastStall = 20, basePay = 1500 },
}

-- Toilet tiers
Config.TIERS = {
	-- dirtMult: better toilets also get dirty less often
	{ name = "Basic",         cost = 0,      useTime = 20, payMult = 1.0,  needsStage = 1, clogChance = 1/10, dirtMult = 1.0 },
	{ name = "Comfy",         cost = 60,     useTime = 16, payMult = 1.1,  needsStage = 1, clogChance = 1/10, dirtMult = 0.9 },
	{ name = "Heated Seat",   cost = 3000,   useTime = 13, payMult = 1.25, needsStage = 3, clogChance = 1/14, dirtMult = 0.75 },
	{ name = "Bidet Deluxe",  cost = 50000,  useTime = 10, payMult = 1.5,  needsStage = 4, clogChance = 1/20, dirtMult = 0.6 },
	{ name = "Golden Throne", cost = 800000, useTime = 8,  payMult = 2.0,  needsStage = 5, clogChance = 0,    dirtMult = 0.4 },
}

-- Price of fixing / building stall n
function Config.stallCost(n: number): number
	if n <= 1 then return 0 end
	if n == 2 then return 20 end
	if n == 3 then return 40 end
	for _, st in ipairs(Config.STAGES) do
		if n >= st.firstStall and n <= st.lastStall then
			local c = st.cost * 0.25 * 1.3 ^ (n - st.firstStall)
			return math.floor(c / 10 + 0.5) * 10
		end
	end
	return math.huge
end

-- Problems
Config.DIRTY_CHANCE = 1/14      -- per use
Config.PAPER_PER_ROLL = 12      -- uses per paper roll
Config.SOAP_PER_REFILL = 20     -- washes per refill
Config.PUDDLE_CHANCE = 0.2      -- per hand wash
Config.SLIP_CHANCE = 0.3        -- per customer passing a puddle
Config.PLUNGE_TAPS = 5
Config.SCRUB_TIME = 2
Config.MOP_TIME = 1

-- Meter -> stars and tip
function Config.moodFromMeter(m: number): (number, number)
	if m < 0.4 then return 5, 1.2 end
	if m < 0.7 then return 4, 1.1 end
	if m < 0.9 then return 3, 1.0 end
	return 2, 1.0 -- served just in time
end

-- Star rating (1..5) -> share of the customer flow
function Config.starFactor(rating: number): number
	return 0.5 + 0.5 * (math.clamp(rating, 1, 5) - 1) / 4
end

-- Short money text: 1500 -> $1.5K
function Config.money(n: number): string
	local units = { "", "K", "M", "B", "T", "Qd", "Qn" }
	local i = 1
	local v = math.abs(n)
	while v >= 1000 and i < #units do
		v /= 1000
		i += 1
	end
	local s
	if i == 1 then s = tostring(math.floor(v)) elseif v >= 100 then s = string.format("%d", v) else s = string.format("%.1f", v):gsub("%.0$", "") end
	return (n < 0 and "-$" or "$") .. s .. units[i]
end

return Config
