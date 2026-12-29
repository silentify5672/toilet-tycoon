-- Daily rewards, badges and the first-time tutorial.
--
-- BADGES: create each badge in the Creator Dashboard (Creations > this experience > Badges)
-- and paste its ID into `id`. Badges with id = 0 are simply skipped (in Studio you still see
-- a test message so you can check they trigger).
local Rewards = {}

-- 7-day streak. Claim once per day (UTC). Miss a day and the streak starts again from day 1.
-- kind: "cash" pays N customers' worth at your current size; "boost" = minutes of 2x cash;
-- "decor" = a random decor item; "points" = Plunger Points (cash instead if you've never flushed)
Rewards.DAILY = {
	{ kind = "cash", pays = 10,  icon = "💵", text = "Cash" },
	{ kind = "cash", pays = 20,  icon = "💵", text = "More cash" },
	{ kind = "decor",            icon = "🌷", text = "Free decor" },
	{ kind = "cash", pays = 40,  icon = "💰", text = "Big cash" },
	{ kind = "boost", minutes = 15, icon = "⚡", text = "15 min 2× cash" },
	{ kind = "cash", pays = 80,  icon = "💰", text = "Huge cash" },
	{ kind = "points", points = 5, pays = 150, icon = "💠", text = "5 Plunger Points" },
}
Rewards.DAILY_DECOR = { "plant", "rug", "flowers", "lamp", "bench", "painting", "palm", "fishtank" }

Rewards.BADGES = {
	{ key = "Welcome",    id = 0, name = "Grand Opening",       desc = "Open your very first toilet." },
	{ key = "FirstFix",   id = 0, name = "Handy Plumber",       desc = "Fix your first boarded-up stall." },
	{ key = "Cashier",    id = 0, name = "Ka-ching!",           desc = "Hire a Cashier." },
	{ key = "Worker",     id = 0, name = "The Boss",            desc = "Hire your first worker." },
	{ key = "Stage3",     id = 0, name = "Growing Business",    desc = "Open the Second Wing." },
	{ key = "Stage4",     id = 0, name = "Moving On Up",        desc = "Open the Upstairs Floor." },
	{ key = "Stage5",     id = 0, name = "Very Important Pooper", desc = "Open the VIP Lounge." },
	{ key = "Stage6",     id = 0, name = "Mega Mogul",          desc = "Open the Mega Complex." },
	{ key = "Flush1",     id = 0, name = "First Flush",         desc = "Flush your toilet for the first time." },
	{ key = "Flush5",     id = 0, name = "Flush Fanatic",       desc = "Flush 5 times." },
	{ key = "Legendary",  id = 0, name = "Legendary Loo",       desc = "Reach Legendary fame." },
	{ key = "Golden",     id = 0, name = "Golden Touch",        desc = "Get picked by the Golden Customer." },
	{ key = "Visitor",    id = 0, name = "Toilet Tourist",      desc = "Visit another player's toilet." },
	{ key = "Liked",      id = 0, name = "Five Stars",          desc = "Get a like from another player." },
}
Rewards.BADGE_BY_KEY = {}
for _, b in ipairs(Rewards.BADGES) do Rewards.BADGE_BY_KEY[b.key] = b end

-- Tutorial steps (the server moves you on when you do each thing)
Rewards.TUTORIAL = {
	{ text = "👋 Welcome to your toilet! A customer is on the way. When they pay, tap the 💵 till to collect.", target = "Till" },
	{ text = "Nice! Now open ⬆ Upgrades and fix Stall 2 so more people can go at once.", target = "Upgrades" },
	{ text = "Fix Stall 3 too. Then hire a Cashier, so the till runs itself.", target = "Upgrades" },
	{ text = "Problems will pop up: 💩 clogs, 🧽 dirt, 🧻 no paper and wet floors. Walk up and hold the button to fix them. Have fun!" },
}

return Rewards
