-- Dresses a customer rig: archetype, colours, hair, hats and props.
-- Each customer gets ~2-6 extra parts, all massless and non-colliding.
local Looks = {}

local SKINS = {
	Color3.fromRGB(255,224,189), Color3.fromRGB(241,194,150), Color3.fromRGB(224,172,105),
	Color3.fromRGB(198,134,66), Color3.fromRGB(141,85,36), Color3.fromRGB(100,62,35),
}
local HAIR = {
	Color3.fromRGB(35,25,20), Color3.fromRGB(90,55,30), Color3.fromRGB(200,150,70),
	Color3.fromRGB(150,40,30), Color3.fromRGB(240,220,150), Color3.fromRGB(60,60,60),
}
local BRIGHT = {
	Color3.fromRGB(70,130,220), Color3.fromRGB(230,80,80), Color3.fromRGB(250,200,60), Color3.fromRGB(120,200,110),
	Color3.fromRGB(180,110,220), Color3.fromRGB(255,140,60), Color3.fromRGB(60,190,190), Color3.fromRGB(255,130,180),
}
local PANTS = { Color3.fromRGB(60,60,80), Color3.fromRGB(40,70,140), Color3.fromRGB(110,80,50), Color3.fromRGB(35,35,35), Color3.fromRGB(90,110,90), Color3.fromRGB(150,140,120) }
local GREYS = { Color3.fromRGB(200,200,205), Color3.fromRGB(170,170,175), Color3.fromRGB(235,235,235) }

local function pick(t) return t[math.random(#t)] end

-- Add a part welded to `base`, placed at `offset` relative to base's CFrame
local function add(model: Model, base: BasePart, name: string, size: Vector3, offset: CFrame, color: Color3, shape: Enum.PartType?)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then p.Shape = shape end
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
	p.CFrame = base.CFrame * offset
	-- A Weld (not WeldConstraint) keeps the exact offset even if the rig moves before it is parented
	local w = Instance.new("Weld")
	w.Part0 = base
	w.Part1 = p
	w.C0 = offset
	w.Parent = p
	p.Parent = model
	return p
end

local UP = CFrame.Angles(0, 0, math.rad(90)) -- cylinder standing up

------------------------------------------------------------------ hair (head is 1.3 studs, face is -Z)
local HAIRSTYLES = {
	Short = function(m, h, c)
		add(m, h, "Hair", Vector3.new(1.42, 0.4, 1.42), CFrame.new(0, 0.62, 0.02), c)
		add(m, h, "HairBack", Vector3.new(1.42, 0.9, 0.3), CFrame.new(0, 0.25, 0.58), c)
	end,
	Bun = function(m, h, c)
		add(m, h, "Hair", Vector3.new(1.42, 0.4, 1.42), CFrame.new(0, 0.62, 0.02), c)
		add(m, h, "Bun", Vector3.new(0.7, 0.7, 0.7), CFrame.new(0, 0.95, 0.45), c, Enum.PartType.Ball)
	end,
	Long = function(m, h, c)
		add(m, h, "Hair", Vector3.new(1.42, 0.4, 1.42), CFrame.new(0, 0.62, 0.02), c)
		add(m, h, "HairBack", Vector3.new(1.5, 1.9, 0.35), CFrame.new(0, -0.1, 0.6), c)
	end,
	Afro = function(m, h, c)
		add(m, h, "Hair", Vector3.new(2.0, 2.0, 2.0), CFrame.new(0, 0.45, 0.25), c, Enum.PartType.Ball)
	end,
	Mohawk = function(m, h, c)
		add(m, h, "Hair", Vector3.new(0.3, 0.7, 1.45), CFrame.new(0, 0.9, 0.05), c)
	end,
	Ponytail = function(m, h, c)
		add(m, h, "Hair", Vector3.new(1.42, 0.4, 1.42), CFrame.new(0, 0.62, 0.02), c)
		add(m, h, "Tail", Vector3.new(0.4, 1.2, 0.4), CFrame.new(0, 0.0, 0.85) * CFrame.Angles(math.rad(-20), 0, 0), c)
	end,
	Bald = function() end,
}
local HAIR_NAMES = { "Short", "Short", "Bun", "Long", "Afro", "Mohawk", "Ponytail", "Bald" }

------------------------------------------------------------------ hats
local HATS = {
	Cap = function(m, h, c)
		add(m, h, "Cap", Vector3.new(1.48, 0.45, 1.48), CFrame.new(0, 0.7, 0), c)
		add(m, h, "Brim", Vector3.new(1.3, 0.1, 0.8), CFrame.new(0, 0.52, -0.95), c)
	end,
	Beanie = function(m, h, c)
		add(m, h, "Beanie", Vector3.new(1.5, 0.7, 1.5), CFrame.new(0, 0.62, 0), c)
		add(m, h, "Pom", Vector3.new(0.45, 0.45, 0.45), CFrame.new(0, 1.1, 0), Color3.new(1, 1, 1), Enum.PartType.Ball)
	end,
	HardHat = function(m, h)
		add(m, h, "HardHat", Vector3.new(0.6, 1.6, 1.6), CFrame.new(0, 0.78, 0) * UP, Color3.fromRGB(255, 205, 30), Enum.PartType.Cylinder)
		add(m, h, "HatBrim", Vector3.new(0.1, 2.0, 2.0), CFrame.new(0, 0.5, -0.1) * UP, Color3.fromRGB(255, 205, 30), Enum.PartType.Cylinder)
	end,
	Bucket = function(m, h, c)
		add(m, h, "Bucket", Vector3.new(0.55, 1.5, 1.5), CFrame.new(0, 0.75, 0) * UP, c, Enum.PartType.Cylinder)
		add(m, h, "HatBrim", Vector3.new(0.08, 2.2, 2.2), CFrame.new(0, 0.5, 0) * UP, c, Enum.PartType.Cylinder)
	end,
	TopHat = function(m, h)
		add(m, h, "TopHat", Vector3.new(1.2, 1.05, 1.05), CFrame.new(0, 1.2, 0) * UP, Color3.fromRGB(30, 30, 35), Enum.PartType.Cylinder)
		add(m, h, "HatBrim", Vector3.new(0.08, 1.75, 1.75), CFrame.new(0, 0.66, 0) * UP, Color3.fromRGB(30, 30, 35), Enum.PartType.Cylinder)
	end,
	Sweatband = function(m, h, c)
		add(m, h, "Band", Vector3.new(1.42, 0.25, 1.42), CFrame.new(0, 0.35, 0), c)
	end,
}

------------------------------------------------------------------ props
local function glasses(m, h, round)
	local c = Color3.fromRGB(25, 25, 30)
	local shape = round and Enum.PartType.Cylinder or nil
	local rot = round and CFrame.Angles(0, math.rad(90), 0) or CFrame.new()
	add(m, h, "LensL", Vector3.new(round and 0.05 or 0.42, 0.38, round and 0.42 or 0.05), CFrame.new(-0.3, 0.12, -0.67) * rot, c, shape)
	add(m, h, "LensR", Vector3.new(round and 0.05 or 0.42, 0.38, round and 0.42 or 0.05), CFrame.new(0.3, 0.12, -0.67) * rot, c, shape)
	add(m, h, "Bridge", Vector3.new(0.2, 0.06, 0.05), CFrame.new(0, 0.18, -0.67), c)
end

local function inRightHand(m, ra, name, size, color)
	return add(m, ra, name, size, CFrame.new(0, -1.1 - size.Y / 2 + 0.3, 0), color)
end

------------------------------------------------------------------ archetypes
-- Each returns: walk speed multiplier, body scale
local ARCHETYPES = {
	{ name = "Local", weight = 34, minFame = 1, dress = function(m, parts)
		parts.Torso.Color = pick(BRIGHT)
		local pants = pick(PANTS)
		parts.LeftLeg.Color = pants; parts.RightLeg.Color = pants
		HAIRSTYLES[pick(HAIR_NAMES)](m, parts.Head, pick(HAIR))
		if math.random() < 0.3 then HATS[pick({ "Cap", "Beanie" })](m, parts.Head, pick(BRIGHT)) end
		if math.random() < 0.25 then glasses(m, parts.Head, math.random() < 0.5) end
		if math.random() < 0.3 then
			add(m, parts.Torso, "Stripe", Vector3.new(2.04, 0.45, 1.04), CFrame.new(0, 0.2, 0), pick(BRIGHT))
		end
		if math.random() < 0.25 then
			add(m, parts.LeftArm, "Phone", Vector3.new(0.15, 0.7, 0.45), CFrame.new(0, -1.05, -0.3), Color3.fromRGB(20, 20, 25))
		end
		return 1, 1
	end },
	{ name = "Jogger", weight = 10, minFame = 1, dress = function(m, parts)
		local c = pick(BRIGHT)
		parts.Torso.Color = c
		parts.LeftLeg.Color = parts.Head.Color; parts.RightLeg.Color = parts.Head.Color
		add(m, parts.Torso, "Shorts", Vector3.new(2.08, 0.9, 1.08), CFrame.new(0, -1.35, 0), pick(PANTS))
		HAIRSTYLES[pick({ "Short", "Ponytail", "Bald" })](m, parts.Head, pick(HAIR))
		HATS.Sweatband(m, parts.Head, Color3.new(1, 1, 1))
		add(m, parts.LeftArm, "Wristband", Vector3.new(0.95, 0.3, 0.95), CFrame.new(0, -0.6, 0), c)
		return 1.35, 1
	end },
	{ name = "Office", weight = 12, minFame = 1, dress = function(m, parts)
		local suit = pick({ Color3.fromRGB(40, 45, 60), Color3.fromRGB(70, 70, 75), Color3.fromRGB(30, 30, 35) })
		parts.Torso.Color = suit
		parts.LeftArm.Color = suit; parts.RightArm.Color = suit
		parts.LeftLeg.Color = suit; parts.RightLeg.Color = suit
		add(m, parts.Torso, "Shirt", Vector3.new(0.7, 1.2, 0.05), CFrame.new(0, 0.35, -0.51), Color3.new(1, 1, 1))
		add(m, parts.Torso, "Tie", Vector3.new(0.28, 1.3, 0.06), CFrame.new(0, 0.25, -0.55), pick(BRIGHT))
		HAIRSTYLES[pick({ "Short", "Bun", "Bald", "Short" })](m, parts.Head, pick(HAIR))
		if math.random() < 0.4 then glasses(m, parts.Head, false) end
		inRightHand(m, parts.RightArm, "Briefcase", Vector3.new(0.45, 1.1, 1.5), Color3.fromRGB(110, 70, 40))
		return 1.1, 1
	end },
	{ name = "Kid", weight = 14, minFame = 1, dress = function(m, parts)
		parts.Torso.Color = pick(BRIGHT)
		local pants = pick(BRIGHT)
		parts.LeftLeg.Color = pants; parts.RightLeg.Color = pants
		HAIRSTYLES[pick({ "Short", "Ponytail", "Afro", "Long" })](m, parts.Head, pick(HAIR))
		if math.random() < 0.5 then HATS.Cap(m, parts.Head, pick(BRIGHT)) end
		if math.random() < 0.5 then
			add(m, parts.Torso, "Backpack", Vector3.new(1.5, 1.6, 0.6), CFrame.new(0, 0.1, 0.8), pick(BRIGHT))
		end
		return 1.15, 0.72
	end },
	{ name = "Elder", weight = 10, minFame = 1, dress = function(m, parts)
		parts.Torso.Color = pick({ Color3.fromRGB(160, 110, 140), Color3.fromRGB(120, 140, 110), Color3.fromRGB(180, 150, 110), Color3.fromRGB(110, 120, 160) })
		local pants = pick(PANTS)
		parts.LeftLeg.Color = pants; parts.RightLeg.Color = pants
		HAIRSTYLES[pick({ "Bun", "Short", "Bald" })](m, parts.Head, pick(GREYS))
		glasses(m, parts.Head, true)
		add(m, parts.Torso, "Cardigan", Vector3.new(0.5, 2.02, 1.04), CFrame.new(0, 0, 0), pick(GREYS))
		if math.random() < 0.5 then
			inRightHand(m, parts.RightArm, "Cane", Vector3.new(0.2, 2.4, 0.2), Color3.fromRGB(110, 70, 40))
		end
		return 0.75, 0.95
	end },
	{ name = "Builder", weight = 8, minFame = 1, dress = function(m, parts)
		parts.Torso.Color = Color3.fromRGB(255, 130, 30)
		add(m, parts.Torso, "Reflect1", Vector3.new(2.04, 0.22, 1.04), CFrame.new(0, 0.3, 0), Color3.fromRGB(230, 230, 210))
		add(m, parts.Torso, "Reflect2", Vector3.new(2.04, 0.22, 1.04), CFrame.new(0, -0.4, 0), Color3.fromRGB(230, 230, 210))
		local pants = Color3.fromRGB(50, 70, 120)
		parts.LeftLeg.Color = pants; parts.RightLeg.Color = pants
		HATS.HardHat(m, parts.Head)
		inRightHand(m, parts.RightArm, "Toolbox", Vector3.new(0.6, 0.8, 1.4), Color3.fromRGB(200, 40, 40))
		return 1, 1.05
	end },
	{ name = "Tourist", weight = 8, minFame = 4, pay = 1.5, dress = function(m, parts)
		parts.Torso.Color = pick({ Color3.fromRGB(255, 120, 100), Color3.fromRGB(60, 200, 200), Color3.fromRGB(250, 220, 70) })
		add(m, parts.Torso, "Flower1", Vector3.new(0.5, 0.5, 0.05), CFrame.new(-0.5, 0.4, -0.52), Color3.new(1, 1, 1))
		add(m, parts.Torso, "Flower2", Vector3.new(0.5, 0.5, 0.05), CFrame.new(0.55, -0.4, -0.52), Color3.new(1, 1, 1))
		parts.LeftLeg.Color = parts.Head.Color; parts.RightLeg.Color = parts.Head.Color
		add(m, parts.Torso, "Shorts", Vector3.new(2.08, 0.9, 1.08), CFrame.new(0, -1.35, 0), Color3.fromRGB(200, 180, 140))
		HATS.Bucket(m, parts.Head, Color3.fromRGB(240, 230, 200))
		glasses(m, parts.Head, false)
		add(m, parts.Torso, "Camera", Vector3.new(0.7, 0.5, 0.35), CFrame.new(0, -0.2, -0.65), Color3.fromRGB(30, 30, 35))
		return 0.9, 1
	end },
	{ name = "Shopper", weight = 12, minFame = 2, dress = function(m, parts)
		parts.Torso.Color = pick(BRIGHT)
		local pants = pick(PANTS)
		parts.LeftLeg.Color = pants; parts.RightLeg.Color = pants
		HAIRSTYLES[pick({ "Long", "Bun", "Ponytail", "Short" })](m, parts.Head, pick(HAIR))
		if math.random() < 0.3 then HATS.TopHat(m, parts.Head) end
		inRightHand(m, parts.RightArm, "Bag", Vector3.new(0.5, 1.2, 1.1), pick(BRIGHT))
		if math.random() < 0.5 then
			add(m, parts.LeftArm, "Bag2", Vector3.new(0.5, 1.0, 0.9), CFrame.new(0, -1.3, 0), pick(BRIGHT))
		end
		return 1, 1
	end },
	{ name = "SportsFan", weight = 14, minFame = 3, pay = 1.2, dress = function(m, parts)
		local team = pick({ Color3.fromRGB(220, 50, 50), Color3.fromRGB(50, 90, 220), Color3.fromRGB(40, 160, 80) })
		parts.Torso.Color = team
		parts.LeftArm.Color = team; parts.RightArm.Color = team
		add(m, parts.Torso, "Number", Vector3.new(0.8, 0.9, 0.05), CFrame.new(0, 0.1, -0.52), Color3.new(1, 1, 1))
		local pants = pick(PANTS)
		parts.LeftLeg.Color = pants; parts.RightLeg.Color = pants
		add(m, parts.Head, "PaintL", Vector3.new(0.3, 0.12, 0.05), CFrame.new(-0.4, -0.1, -0.66), team)
		add(m, parts.Head, "PaintR", Vector3.new(0.3, 0.12, 0.05), CFrame.new(0.4, -0.1, -0.66), team)
		HATS.Cap(m, parts.Head, team)
		add(m, parts.RightArm, "FoamHand", Vector3.new(0.9, 1.3, 1.1), CFrame.new(0, -1.5, 0), Color3.fromRGB(255, 220, 60))
		add(m, parts.RightArm, "FoamFinger", Vector3.new(0.35, 1.0, 0.35), CFrame.new(0, -2.6, -0.2), Color3.fromRGB(255, 220, 60))
		return 1.1, 1
	end },
	{ name = "Traveller", weight = 12, minFame = 4, pay = 1.3, dress = function(m, parts)
		parts.Torso.Color = pick(BRIGHT)
		local pants = pick(PANTS)
		parts.LeftLeg.Color = pants; parts.RightLeg.Color = pants
		HAIRSTYLES[pick({ "Short", "Long", "Bun" })](m, parts.Head, pick(HAIR))
		add(m, parts.Torso, "NeckPillow", Vector3.new(1.7, 0.45, 1.3), CFrame.new(0, 1.05, 0), Color3.fromRGB(120, 180, 240))
		add(m, parts.RightArm, "Suitcase", Vector3.new(0.8, 1.9, 1.5), CFrame.new(0.3, -1.6, 0.5), pick({ Color3.fromRGB(200, 60, 60), Color3.fromRGB(60, 60, 70), Color3.fromRGB(240, 170, 40) }))
		add(m, parts.RightArm, "Handle", Vector3.new(0.15, 1.2, 0.15), CFrame.new(0.3, -0.4, 0.5), Color3.fromRGB(40, 40, 45))
		return 0.95, 1
	end },
	{ name = "Celebrity", weight = 3, minFame = 4, pay = 3, desp = 25, special = "⭐ A CELEBRITY is here! Don't keep them waiting!", dress = function(m, parts)
		local suit = pick({ Color3.fromRGB(150, 60, 200), Color3.fromRGB(240, 240, 245), Color3.fromRGB(30, 30, 35) })
		for _, n in ipairs({ "Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg" }) do parts[n].Color = suit end
		add(m, parts.Torso, "GoldChain", Vector3.new(1.3, 0.15, 0.05), CFrame.new(0, 0.6, -0.53), Color3.fromRGB(255, 205, 60))
		add(m, parts.Torso, "Medallion", Vector3.new(0.35, 0.35, 0.05), CFrame.new(0, 0.35, -0.54), Color3.fromRGB(255, 205, 60))
		HAIRSTYLES[pick({ "Short", "Long", "Afro" })](m, parts.Head, pick(HAIR))
		glasses(m, parts.Head, false)
		return 1, 1
	end },
	{ name = "Knight", weight = 10, minFame = 5, pay = 1.5, dress = function(m, parts)
		local steel = Color3.fromRGB(180, 185, 195)
		for _, n in ipairs({ "Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg" }) do parts[n].Color = steel; parts[n].Reflectance = 0.15 end
		add(m, parts.Torso, "Tabard", Vector3.new(1.2, 1.8, 0.06), CFrame.new(0, -0.1, -0.53), pick({ Color3.fromRGB(200, 40, 40), Color3.fromRGB(40, 70, 180) }))
		add(m, parts.Head, "Helmet", Vector3.new(1.45, 1.45, 1.45), CFrame.new(0, 0.05, 0), steel)
		add(m, parts.Head, "Visor", Vector3.new(1.0, 0.15, 0.05), CFrame.new(0, 0.15, -0.74), Color3.fromRGB(30, 30, 35))
		add(m, parts.Head, "Plume", Vector3.new(0.3, 0.8, 1.0), CFrame.new(0, 1.1, 0.2), Color3.fromRGB(220, 40, 40))
		return 0.9, 1.05
	end },
	{ name = "King", weight = 1, minFame = 5, pay = 5, desp = 10, special = "👑 THE KING has arrived! Hurry!!", dress = function(m, parts)
		local robe = Color3.fromRGB(170, 30, 50)
		for _, n in ipairs({ "Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg" }) do parts[n].Color = robe end
		add(m, parts.Torso, "Cape", Vector3.new(2.3, 3.6, 0.2), CFrame.new(0, -0.7, 0.62), robe)
		add(m, parts.Torso, "Fur", Vector3.new(2.4, 0.4, 1.2), CFrame.new(0, 0.9, 0), Color3.fromRGB(245, 245, 240))
		add(m, parts.Head, "Beard", Vector3.new(1.0, 0.7, 0.3), CFrame.new(0, -0.55, -0.6), Color3.fromRGB(240, 240, 240))
		add(m, parts.Head, "Crown", Vector3.new(0.6, 1.3, 1.3), CFrame.new(0, 0.95, 0) * UP, Color3.fromRGB(255, 205, 50), Enum.PartType.Cylinder)
		for k = 0, 3 do
			local a = math.rad(k * 90)
			add(m, parts.Head, "Jewel", Vector3.new(0.25, 0.25, 0.25), CFrame.new(math.sin(a) * 0.62, 1.35, math.cos(a) * 0.62), Color3.fromRGB(220, 30, 60), Enum.PartType.Ball)
		end
		return 0.8, 1.05
	end },
	{ name = "Astronaut", weight = 10, minFame = 6, pay = 1.5, dress = function(m, parts)
		for _, n in ipairs({ "Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg" }) do parts[n].Color = Color3.fromRGB(240, 240, 245) end
		add(m, parts.Head, "SpaceHelmet", Vector3.new(2.0, 2.0, 2.0), CFrame.new(0, 0.1, 0), Color3.fromRGB(180, 220, 255), Enum.PartType.Ball).Transparency = 0.55
		add(m, parts.Torso, "AirPack", Vector3.new(1.6, 1.8, 0.7), CFrame.new(0, 0, 0.85), Color3.fromRGB(200, 200, 210))
		add(m, parts.Torso, "Patch", Vector3.new(0.5, 0.35, 0.05), CFrame.new(-0.5, 0.5, -0.52), Color3.fromRGB(60, 90, 200))
		return 0.85, 1
	end },
	{ name = "Alien", weight = 6, minFame = 6, pay = 3, special = "👽 An ALIEN wants to try your toilet!", dress = function(m, parts)
		local skin = Color3.fromRGB(120, 220, 110)
		parts.Head.Color = skin; parts.LeftArm.Color = skin; parts.RightArm.Color = skin
		parts.Torso.Color = Color3.fromRGB(170, 175, 190)
		parts.LeftLeg.Color = Color3.fromRGB(170, 175, 190); parts.RightLeg.Color = Color3.fromRGB(170, 175, 190)
		local face = parts.Head:FindFirstChild("face")
		if face then face:Destroy() end
		add(m, parts.Head, "EyeL", Vector3.new(0.45, 0.6, 0.2), CFrame.new(-0.3, 0.1, -0.62), Color3.fromRGB(20, 20, 25), Enum.PartType.Ball)
		add(m, parts.Head, "EyeR", Vector3.new(0.45, 0.6, 0.2), CFrame.new(0.3, 0.1, -0.62), Color3.fromRGB(20, 20, 25), Enum.PartType.Ball)
		add(m, parts.Head, "AntennaL", Vector3.new(0.1, 0.8, 0.1), CFrame.new(-0.35, 0.95, 0) * CFrame.Angles(0, 0, math.rad(15)), skin)
		add(m, parts.Head, "AntennaR", Vector3.new(0.1, 0.8, 0.1), CFrame.new(0.35, 0.95, 0) * CFrame.Angles(0, 0, math.rad(-15)), skin)
		add(m, parts.Head, "TipL", Vector3.new(0.25, 0.25, 0.25), CFrame.new(-0.46, 1.38, 0), Color3.fromRGB(255, 240, 80), Enum.PartType.Ball)
		add(m, parts.Head, "TipR", Vector3.new(0.25, 0.25, 0.25), CFrame.new(0.46, 1.38, 0), Color3.fromRGB(255, 240, 80), Enum.PartType.Ball)
		return 1.1, 0.9
	end },
}

------------------------------------------------------------------ worker uniforms
local WORKER_LOOKS = {
	MopKid = function(m, parts)
		parts.Torso.Color = Color3.fromRGB(255, 210, 50)
		parts.LeftLeg.Color = Color3.fromRGB(50, 80, 160); parts.RightLeg.Color = Color3.fromRGB(50, 80, 160)
		HAIRSTYLES.Short(m, parts.Head, pick(HAIR))
		add(m, parts.Head, "Cap", Vector3.new(1.48, 0.45, 1.48), CFrame.new(0, 0.7, 0), Color3.fromRGB(60, 170, 90))
		add(m, parts.Head, "Brim", Vector3.new(1.3, 0.1, 0.8), CFrame.new(0, 0.52, 0.95), Color3.fromRGB(60, 170, 90)) -- backwards cap
		add(m, parts.RightArm, "MopStick", Vector3.new(0.18, 4.2, 0.18), CFrame.new(0, -0.9, -0.4), Color3.fromRGB(150, 100, 60))
		add(m, parts.RightArm, "MopHead", Vector3.new(0.9, 0.5, 0.9), CFrame.new(0, -3.1, -0.4), Color3.fromRGB(235, 235, 220))
		return 0.75
	end,
	JanitorJim = function(m, parts)
		local blue = Color3.fromRGB(60, 100, 170)
		parts.Torso.Color = Color3.fromRGB(230, 230, 230)
		add(m, parts.Torso, "Bib", Vector3.new(1.3, 1.4, 0.06), CFrame.new(0, -0.3, -0.53), blue)
		parts.LeftLeg.Color = blue; parts.RightLeg.Color = blue
		add(m, parts.Head, "Cap", Vector3.new(1.48, 0.45, 1.48), CFrame.new(0, 0.7, 0), Color3.fromRGB(120, 120, 130))
		add(m, parts.Head, "Brim", Vector3.new(1.3, 0.1, 0.8), CFrame.new(0, 0.52, -0.95), Color3.fromRGB(120, 120, 130))
		add(m, parts.Head, "Moustache", Vector3.new(0.8, 0.18, 0.08), CFrame.new(0, -0.2, -0.66), Color3.fromRGB(70, 50, 35))
		add(m, parts.RightArm, "Brush", Vector3.new(0.6, 0.4, 1.0), CFrame.new(0, -1.25, -0.2), Color3.fromRGB(240, 200, 60))
		return 1.02
	end,
	PaperPete = function(m, parts)
		parts.Torso.Color = Color3.fromRGB(240, 240, 235)
		add(m, parts.Torso, "Apron", Vector3.new(1.5, 2.1, 0.06), CFrame.new(0, -0.3, -0.53), Color3.fromRGB(70, 160, 90))
		parts.LeftLeg.Color = Color3.fromRGB(60, 60, 70); parts.RightLeg.Color = Color3.fromRGB(60, 60, 70)
		glasses(m, parts.Head, true)
		add(m, parts.RightArm, "Roll", Vector3.new(0.7, 0.7, 0.7), CFrame.new(0, -1.25, -0.3) * UP, Color3.new(1, 1, 1), Enum.PartType.Cylinder)
		return 1
	end,
	PlumberPam = function(m, parts)
		local red = Color3.fromRGB(210, 50, 50)
		parts.Torso.Color = Color3.fromRGB(60, 110, 200)
		add(m, parts.Torso, "Bib", Vector3.new(1.3, 1.4, 0.06), CFrame.new(0, -0.3, -0.53), red)
		parts.LeftLeg.Color = red; parts.RightLeg.Color = red
		HAIRSTYLES.Ponytail(m, parts.Head, pick(HAIR))
		add(m, parts.Head, "Cap", Vector3.new(1.48, 0.45, 1.48), CFrame.new(0, 0.7, 0), red)
		add(m, parts.Head, "Brim", Vector3.new(1.3, 0.1, 0.8), CFrame.new(0, 0.52, -0.95), red)
		add(m, parts.RightArm, "PlungerStick", Vector3.new(0.2, 2.6, 0.2), CFrame.new(0, -1.3, -0.5), Color3.fromRGB(150, 100, 60))
		add(m, parts.RightArm, "PlungerCup", Vector3.new(0.6, 1.0, 1.0), CFrame.new(0, -2.7, -0.5) * UP, Color3.fromRGB(200, 40, 40), Enum.PartType.Cylinder)
		return 1
	end,
}

function Looks.dressWorker(model: Model, id: string): number
	local parts = {
		Torso = model.Torso, Head = model.Head, LeftArm = model.LeftArm, RightArm = model.RightArm,
		LeftLeg = model.LeftLeg, RightLeg = model.RightLeg,
	}
	local skin = pick(SKINS)
	parts.Head.Color = skin; parts.LeftArm.Color = skin; parts.RightArm.Color = skin
	local f = WORKER_LOOKS[id]
	local scale = f and f(model, parts) or 1
	if math.abs(scale - 1) > 0.01 then model:ScaleTo(scale) end
	model:SetAttribute("Kind", id)
	return scale
end

-- Dress the model for the given fame level.
-- Returns: speed multiplier, body scale, archetype name, info { pay, desp, special }
function Looks.dress(model: Model, fameLevel: number?)
	local parts = {
		Torso = model.Torso, Head = model.Head, LeftArm = model.LeftArm, RightArm = model.RightArm,
		LeftLeg = model.LeftLeg, RightLeg = model.RightLeg,
	}
	local skin = pick(SKINS)
	parts.Head.Color = skin
	parts.LeftArm.Color = skin
	parts.RightArm.Color = skin

	local lvl = fameLevel or 1
	local total = 0
	for _, a in ipairs(ARCHETYPES) do
		if (a.minFame or 1) <= lvl then total += a.weight end
	end
	local r = math.random() * total
	local arch = ARCHETYPES[1]
	for _, a in ipairs(ARCHETYPES) do
		if (a.minFame or 1) <= lvl then
			r -= a.weight
			if r <= 0 then arch = a break end
		end
	end
	local speed, scale = arch.dress(model, parts)
	speed *= 0.9 + math.random() * 0.2 -- small personal variation
	scale *= 0.94 + math.random() * 0.12
	if math.abs(scale - 1) > 0.01 then model:ScaleTo(scale) end
	model:SetAttribute("Kind", arch.name)
	return speed, scale, arch.name, { pay = arch.pay or 1, desp = arch.desp, special = arch.special }
end

return Looks
