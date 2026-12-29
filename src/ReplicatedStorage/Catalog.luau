-- Everything sold at the Loo Mart. Prices in cash. Decor gives a small star bonus.
local Catalog = {}

local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end
local SP = Enum.Material.SmoothPlastic

Catalog.list = {
	-- Decor (placed in Build mode)
	{ id = "plant",        cat = "Decor", name = "Potted Plant",        price = 150,   stars = 0.05, model = "Plant" },
	{ id = "freshener",    cat = "Decor", name = "Air Freshener",       price = 80,    stars = 0.04, model = "AirFreshener" },
	{ id = "trash",        cat = "Decor", name = "Trash Can",           price = 120,   stars = 0.03, model = "TrashCan" },
	{ id = "rug",          cat = "Decor", name = "Fancy Rug",           price = 200,   stars = 0.05, model = "Rug" },
	{ id = "flowers",      cat = "Decor", name = "Flower Bed",          price = 250,   stars = 0.05, model = "FlowerBed" },
	{ id = "lamp",         cat = "Decor", name = "Floor Lamp",          price = 300,   stars = 0.05, model = "FloorLamp" },
	{ id = "bench",        cat = "Decor", name = "Waiting Bench",       price = 350,   stars = 0.08, model = "Bench" },
	{ id = "painting",     cat = "Decor", name = "The Mona Loo-sa",     price = 400,   stars = 0.06, model = "Painting" },
	{ id = "palm",         cat = "Decor", name = "Palm Tree",           price = 800,   stars = 0.06, model = "PalmTree" },
	{ id = "fishtank",     cat = "Decor", name = "Fish Tank",           price = 1200,  stars = 0.12, model = "FishTank" },
	{ id = "duck",         cat = "Decor", name = "Giant Rubber Duck",   price = 2500,  stars = 0.10, model = "DuckStatue" },
	{ id = "vending",      cat = "Decor", name = "Vending Machine",     price = 3000,  stars = 0.10, model = "VendingMachine" },
	{ id = "disco",        cat = "Decor", name = "Disco Ball",          price = 6000,  stars = 0.12, model = "DiscoBall" },
	{ id = "goldplunger",  cat = "Decor", name = "Golden Plunger Statue", price = 10000, stars = 0.15, model = "GoldenPlunger" },
	-- Robux decor packs (pass = the game pass that unlocks buying them with cash)
	{ id = "neonsign",     cat = "Decor", name = "Neon OPEN Sign",      price = 1500,  stars = 0.10, model = "NeonSign",      pass = "NeonPack" },
	{ id = "flamingo",     cat = "Decor", name = "Neon Flamingo",       price = 2500,  stars = 0.12, model = "NeonFlamingo",  pass = "NeonPack" },
	{ id = "neontubes",    cat = "Decor", name = "Neon Tube Lights",    price = 2000,  stars = 0.10, model = "NeonTubes",     pass = "NeonPack" },
	{ id = "pumpkin",      cat = "Decor", name = "Jack-o'-Lantern",     price = 1200,  stars = 0.10, model = "Pumpkin",       pass = "SpookyPack" },
	{ id = "ghost",        cat = "Decor", name = "Friendly Ghost",      price = 2500,  stars = 0.12, model = "Ghost",         pass = "SpookyPack" },
	{ id = "tombstone",    cat = "Decor", name = "R.I.P. Clog",         price = 1500,  stars = 0.10, model = "Tombstone",     pass = "SpookyPack" },
	{ id = "umbrella",     cat = "Decor", name = "Beach Umbrella",      price = 1500,  stars = 0.10, model = "BeachUmbrella", pass = "BeachPack" },
	{ id = "surfboard",    cat = "Decor", name = "Surfboard",           price = 1200,  stars = 0.10, model = "Surfboard",     pass = "BeachPack" },
	{ id = "sandcastle",   cat = "Decor", name = "Sandcastle",          price = 2500,  stars = 0.12, model = "Sandcastle",    pass = "BeachPack" },
	-- VIP Pass gift (given once, can't be bought)
	{ id = "goldstatue",   cat = "Decor", name = "Golden Throne Statue", price = 0,    stars = 0.15, model = "GoldStatue",    pass = "VIP", gift = true },

	-- Toilet designs (looks only; speed and pay come from the toilet tier)
	{ id = "t_classic", cat = "Toilet", name = "Classic",         price = 0,     scheme = { porc = rgb(246,243,232), shade = rgb(222,218,205), seat = rgb(236,228,205), metal = rgb(185,188,195) } },
	{ id = "t_wood",    cat = "Toilet", name = "Wooden Outhouse", price = 500,   scheme = { porc = rgb(170,120,70),  shade = rgb(140,95,55),   seat = rgb(205,155,95),  metal = rgb(90,90,95),  mat = Enum.Material.Wood } },
	{ id = "t_modern",  cat = "Toilet", name = "Modern Black",    price = 1500,  scheme = { porc = rgb(245,245,245), shade = rgb(40,40,45),    seat = rgb(30,30,35),    metal = rgb(40,40,45) } },
	{ id = "t_bubble",  cat = "Toilet", name = "Bubblegum",       price = 3000,  scheme = { porc = rgb(255,170,210), shade = rgb(170,220,255), seat = rgb(255,240,120), metal = rgb(255,255,255) } },
	{ id = "t_gold",    cat = "Toilet", name = "Solid Gold",      price = 25000, scheme = { porc = rgb(255,200,50),  shade = rgb(230,170,30),  seat = rgb(255,215,90),  metal = rgb(255,240,180), reflect = 0.25 } },
	-- flush rewards (reward = the flush that unlocks it; can't be bought)
	{ id = "t_bronze",  cat = "Toilet", name = "Bronze Trophy",   price = 0, reward = 1, scheme = { porc = rgb(205,127,50), shade = rgb(170,100,40), seat = rgb(230,160,90), metal = rgb(120,80,40), reflect = 0.15 } },
	{ id = "t_diamond", cat = "Toilet", name = "Diamond",         price = 0, reward = 5, scheme = { porc = rgb(200,240,255), shade = rgb(150,215,255), seat = rgb(235,250,255), metal = rgb(255,255,255), reflect = 0.35, mat = Enum.Material.Glass } },
	-- Premium Toilet Pack (Robux pass)
	{ id = "t_rainbow", cat = "Toilet", name = "Rainbow",         price = 0, pass = "ToiletPack", scheme = { porc = rgb(255,120,120), shade = rgb(255,220,90), seat = rgb(120,200,255), metal = rgb(190,120,255) } },
	{ id = "t_lava",    cat = "Toilet", name = "Lava",            price = 0, pass = "ToiletPack", scheme = { porc = rgb(60,45,45), shade = rgb(255,110,30), seat = rgb(255,150,40), metal = rgb(255,90,20), mat = Enum.Material.Basalt } },
	{ id = "t_galaxy",  cat = "Toilet", name = "Galaxy",          price = 0, pass = "ToiletPack", scheme = { porc = rgb(40,25,80), shade = rgb(120,70,200), seat = rgb(70,200,255), metal = rgb(255,255,255), reflect = 0.2 } },

	-- Stall doors
	{ id = "d_mint",   cat = "Door", name = "Mint",        price = 0,   color = rgb(140,178,132) },
	{ id = "d_red",    cat = "Door", name = "Fire Red",    price = 100, color = rgb(220,70,70) },
	{ id = "d_blue",   cat = "Door", name = "Ocean Blue",  price = 100, color = rgb(70,130,220) },
	{ id = "d_yellow", cat = "Door", name = "Sunny",       price = 100, color = rgb(250,200,60) },
	{ id = "d_pink",   cat = "Door", name = "Pink",        price = 150, color = rgb(255,140,190) },
	{ id = "d_black",  cat = "Door", name = "Midnight",    price = 200, color = rgb(40,40,48) },
	{ id = "d_wood",   cat = "Door", name = "Oak",         price = 300, color = rgb(160,110,65), mat = Enum.Material.Wood },
	{ id = "d_silver", cat = "Door", name = "Silver",      price = 0, reward = 2, color = rgb(200,205,215), mat = Enum.Material.Metal },

	-- Walls (whole building)
	{ id = "w_cream",    cat = "Walls", name = "Shabby Cream", price = 0,   color = rgb(226,211,170) },
	{ id = "w_mint",     cat = "Walls", name = "Mint",         price = 300, color = rgb(180,230,200) },
	{ id = "w_sky",      cat = "Walls", name = "Sky Blue",     price = 300, color = rgb(170,210,245) },
	{ id = "w_peach",    cat = "Walls", name = "Peach",        price = 300, color = rgb(255,200,170) },
	{ id = "w_lavender", cat = "Walls", name = "Lavender",     price = 400, color = rgb(210,190,240) },
	{ id = "w_white",    cat = "Walls", name = "Clean White",  price = 500, color = rgb(245,245,242) },
	{ id = "w_brick",    cat = "Walls", name = "Red Brick",    price = 800, color = rgb(170,80,60), mat = Enum.Material.Brick },
	{ id = "w_rainbow",  cat = "Walls", name = "Rainbow",      price = 0, reward = 3, color = rgb(255,120,180), rainbow = true },

	-- Floors (whole building)
	{ id = "f_cracked", cat = "Floor", name = "Cracked Tiles", price = 0,    color = rgb(214,206,184) },
	{ id = "f_blue",    cat = "Floor", name = "Blue Tiles",    price = 300,  color = rgb(150,190,230) },
	{ id = "f_wood",    cat = "Floor", name = "Wood Planks",   price = 400,  color = rgb(170,120,75), mat = Enum.Material.WoodPlanks },
	{ id = "f_grass",   cat = "Floor", name = "Grass (why?)",  price = 600,  color = rgb(110,190,90), mat = Enum.Material.Grass },
	{ id = "f_marble",  cat = "Floor", name = "Marble",        price = 1200, color = rgb(235,235,240), mat = Enum.Material.Marble },
	{ id = "f_goldmarble", cat = "Floor", name = "Gold Marble", price = 0, reward = 4, color = rgb(240,200,90), mat = Enum.Material.Marble },
}

-- Is this design free / owned for this save? hasPass(key) says whether the player owns a game pass.
function Catalog.isOwned(item, owned, hasPass): boolean
	if item.pass then return hasPass ~= nil and hasPass(item.pass) == true end
	if item.reward then return owned[item.id] == true end
	return item.price == 0 or owned[item.id] == true
end

Catalog.byId = {}
for i, it in ipairs(Catalog.list) do
	it.order = i
	Catalog.byId[it.id] = it
end

-- Renovation styles: change the outside look (trim, sign, path, banners and corner props). Free to switch once your fame unlocks them.
Catalog.STYLES = {
	{ id = "Shabby", name = "Shabby", fame = 1, icon = "🏚",
		trim = { color = rgb(160,82,45) }, path = { color = rgb(175,150,110), mat = Enum.Material.Ground },
		sign = { text = "TOILET 50¢", bg = rgb(245,245,240), fg = rgb(40,30,30), font = Enum.Font.PermanentMarker } },
	{ id = "ModernMall", name = "Modern Mall", fame = 2, icon = "🛍",
		trim = { color = rgb(225,228,235), reflect = 0.15 }, path = { color = rgb(230,232,236), mat = Enum.Material.Marble },
		sign = { text = "LOO MALL", bg = rgb(40,110,210), fg = rgb(255,255,255), font = Enum.Font.GothamBlack } },
	{ id = "Stadium", name = "Stadium", fame = 3, icon = "🏟",
		trim = { color = rgb(210,45,45) }, path = { color = rgb(80,160,70), mat = Enum.Material.Grass },
		sign = { text = "THE BOWL", bg = rgb(25,25,30), fg = rgb(255,220,60), font = Enum.Font.Arcade } },
	{ id = "Royal", name = "Royal", fame = 5, icon = "👑",
		trim = { color = rgb(240,190,50), reflect = 0.25 }, path = { color = rgb(170,20,40), mat = Enum.Material.Fabric },
		sign = { text = "ROYAL FLUSH", bg = rgb(90,30,110), fg = rgb(255,210,70), font = Enum.Font.Fondamento } },
}
Catalog.STYLE_BY_ID = {}
for _, s in ipairs(Catalog.STYLES) do Catalog.STYLE_BY_ID[s.id] = s end

Catalog.CATEGORIES = { "Decor", "Toilet", "Door", "Walls", "Floor" }
Catalog.DEFAULTS = { Toilet = "t_classic", Door = "d_mint", Walls = "w_cream", Floor = "f_cracked" }
Catalog.DECOR_LIMIT = { 20, 35, 50, 70, 90, 120 } -- by expansion stage
Catalog.DECOR_STAR_CAP = 1
Catalog.MATERIAL_DEFAULT = SP

return Catalog
