-- Robux store: game passes (buy once) and developer products (buy again and again).
--
-- HOW TO GO LIVE: create each pass / product in the Creator Dashboard
-- (Creations > this experience > Monetization > Passes / Developer Products),
-- then paste its ID into `id` below. Items left at id = 0 show as "Soon" in live games,
-- and in Studio they can be test-bought for free so everything can be tried out.
-- `robux` is only the suggested price shown before the real price loads.
local Store = {}

Store.PASSES = {
	{ key = "DoubleCash",    id = 2108572919, robux = 299, icon = "💰", name = "2× Cash",            desc = "Double all the cash you earn, forever." },
	{ key = "VIP",           id = 2107469145, robux = 249, icon = "👑", name = "VIP Pass",           desc = "Gold VIP tag over your head, +10% fame and the Golden Throne Statue decor." },
	{ key = "ExtraWorker",   id = 2108891486, robux = 149, icon = "👷", name = "Extra Worker Slot",  desc = "Hire one more worker than normal." },
	{ key = "AutoTill",      id = 2104128251, robux = 199, icon = "💵", name = "Auto-Collect Tills", desc = "Every till takes payments by itself. No cashier wages." },
	{ key = "GoldenPlunger", id = 2107445746, robux = 149, icon = "⚜️", name = "Golden Plunger",     desc = "Unclog any toilet in 1 tap, from further away." },
	{ key = "SuperSneakers", id = 2109820544, robux = 99,  icon = "👟", name = "Super Sneakers",     desc = "+4 walking speed everywhere." },
	{ key = "BiggerBuild",   id = 2108980834, robux = 99,  icon = "🔨", name = "Bigger Build",       desc = "Place 30 more decor items." },
	{ key = "ToiletPack",    id = 2105862141, robux = 129, icon = "🚽", name = "Premium Toilet Pack", desc = "Rainbow, Lava and Galaxy toilet designs." },
	{ key = "NeonPack",      id = 2104362230, robux = 79,  icon = "🌈", name = "Neon Decor Pack",    desc = "Unlocks neon decor at the Loo Mart: sign, flamingo and tube lights." },
	{ key = "SpookyPack",    id = 2108381630, robux = 79,  icon = "👻", name = "Spooky Decor Pack",  desc = "Unlocks spooky decor: pumpkin, ghost and tombstone." },
	{ key = "BeachPack",     id = 2109466658, robux = 79,  icon = "🏖️", name = "Beach Decor Pack",   desc = "Unlocks beach decor: umbrella, surfboard and sandcastle." },
}

Store.PRODUCTS = {
	{ key = "CashS",    id = 0, robux = 25,  icon = "💵", name = "Bag of Cash",        pays = 100,  desc = "Cash worth 100 customers at your current size." },
	{ key = "CashM",    id = 0, robux = 99,  icon = "💰", name = "Box of Cash",        pays = 600,  desc = "Cash worth 600 customers at your current size." },
	{ key = "CashL",    id = 0, robux = 399, icon = "🚚", name = "Truck of Cash",      pays = 3000, desc = "Cash worth 3,000 customers at your current size." },
	{ key = "Boost2x",  id = 0, robux = 49,  icon = "⚡", name = "2× Cash (30 min)",  desc = "Double cash for 30 minutes. Stacks with the 2× Cash pass." },
	{ key = "RushHour", id = 0, robux = 19,  icon = "🚨", name = "Instant Rush Hour",  desc = "Start a Rush Hour right now: double customers, double pay." },
	{ key = "CleanAll", id = 0, robux = 15,  icon = "✨", name = "Clean Everything",   desc = "Unclog, scrub and restock every stall and sink instantly." },
	{ key = "Golden",   id = 0, robux = 59,  icon = "🌟", name = "Call the Golden Customer", desc = "The Golden Customer comes straight to YOUR toilet." },
	{ key = "Tip",      id = 0, robux = 5,   icon = "🧻", name = "Buy the Dev a Toilet Roll", desc = "A tiny thank-you. You get a toilet-roll shower!" },
}

Store.BOOST_SECONDS = 30 * 60

Store.PASS_BY_KEY, Store.PRODUCT_BY_KEY, Store.PASS_BY_ID, Store.PRODUCT_BY_ID = {}, {}, {}, {}
for _, p in ipairs(Store.PASSES) do
	Store.PASS_BY_KEY[p.key] = p
	if p.id ~= 0 then Store.PASS_BY_ID[p.id] = p end
end
for _, p in ipairs(Store.PRODUCTS) do
	Store.PRODUCT_BY_KEY[p.key] = p
	if p.id ~= 0 then Store.PRODUCT_BY_ID[p.id] = p end
end

return Store
