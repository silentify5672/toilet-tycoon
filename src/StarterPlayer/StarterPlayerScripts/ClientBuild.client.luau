-- Build mode: place decor on a grid, pick decor up, and restyle toilets/doors by tapping them.
-- Works with mouse and touch. The server re-checks everything.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Catalog = require(ReplicatedStorage:WaitForChild("Catalog"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local Items = ReplicatedStorage:WaitForChild("Items")
local player = Players.LocalPlayer
local FONT = Enum.Font.FredokaOne
local GRID = 0.5
local LIMIT = 47

local function new(class, props, parent)
	local i = Instance.new(class)
	for k, v in pairs(props) do i[k] = v end
	i.Parent = parent
	return i
end
local function round(inst, r) new("UICorner", { CornerRadius = UDim.new(0, r or 12) }, inst) end
local function stroke(inst, t) new("UIStroke", { Thickness = t or 3, Color = Color3.fromRGB(30,30,40), ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, inst) end

local hud = player:WaitForChild("PlayerGui"):WaitForChild("ToiletHUD")
local buildBtn = hud:WaitForChild("Quick"):WaitForChild("Build")

local gui = new("ScreenGui", { Name = "BuildGui", ResetOnSpawn = false, DisplayOrder = 4, Enabled = false }, player.PlayerGui)
local bar = new("Frame", { Size = UDim2.new(1, -24, 0, 150), Position = UDim2.new(0, 12, 1, -162), BackgroundColor3 = Color3.fromRGB(250,245,255) }, gui)
round(bar, 16); stroke(bar, 3)
local info = new("TextLabel", { Size = UDim2.new(1, -20, 0, 26), Position = UDim2.fromOffset(10, 4), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, Text = "", TextColor3 = Color3.fromRGB(90,60,140) }, bar)
local list = new("ScrollingFrame", { Size = UDim2.new(1, -20, 0, 108), Position = UDim2.fromOffset(10, 34), BackgroundTransparency = 1, ScrollBarThickness = 6, ScrollingDirection = Enum.ScrollingDirection.X, AutomaticCanvasSize = Enum.AutomaticSize.X, CanvasSize = UDim2.new() }, bar)
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8) }, list)

local tools = new("Frame", { Size = UDim2.fromOffset(120, 300), Position = UDim2.new(1, -132, 0.5, -150), BackgroundTransparency = 1 }, gui)
new("UIListLayout", { Padding = UDim.new(0, 8) }, tools)
local function toolBtn(text, color)
	local b = new("TextButton", { Size = UDim2.fromOffset(120, 52), BackgroundColor3 = color, Font = FONT, TextScaled = true, Text = text, TextColor3 = Color3.new(1,1,1) }, tools)
	round(b, 12); stroke(b, 2)
	new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }, b)
	return b
end
local placeBtn = toolBtn("✔ Place", Color3.fromRGB(60,180,90))
local rotateBtn = toolBtn("🔄 Rotate", Color3.fromRGB(70,140,220))
local pickBtn = toolBtn("🗑 Pick up", Color3.fromRGB(230,110,60))
local styleBtn = toolBtn("🎨 Restyle", Color3.fromRGB(200,90,170))

local active = false
local mode = "none" -- "place", "pick", "style"
local selectedId = nil
local ghost = nil
local rot = 0
local pointer = Vector2.new(0, 0)
local ghostOk = false
local ghostLocal = nil
local data = nil

local function myPlot()
	local slot = player:GetAttribute("PlotSlot")
	return slot and workspace.Plots:FindFirstChild("Plot" .. slot)
end

local function placedCount(id)
	local plot = myPlot()
	local f = plot and plot:FindFirstChild("Decor")
	local n = 0
	if f then for _, m in ipairs(f:GetChildren()) do if m:GetAttribute("ItemId") == id then n += 1 end end end
	return n
end

local function clearGhost()
	if ghost then ghost:Destroy() end
	ghost = nil
end

local function setMode(m)
	mode = m
	pickBtn.BackgroundColor3 = m == "pick" and Color3.fromRGB(150,60,30) or Color3.fromRGB(230,110,60)
	styleBtn.BackgroundColor3 = m == "style" and Color3.fromRGB(130,40,110) or Color3.fromRGB(200,90,170)
	placeBtn.Visible = m == "place"
	rotateBtn.Visible = m == "place"
	if m ~= "place" then clearGhost(); selectedId = nil end
	if m == "pick" then info.Text = "🗑 Tap a decoration to put it back in your inventory"
	elseif m == "style" then info.Text = "🎨 Tap a toilet or stall door to change its design"
	elseif m == "place" then info.Text = "Move to aim • 🔄 Rotate (R) • ✔ Place (click)"
	else info.Text = data and string.format("🔨 Build mode • Decor placed: %d / %d • Buy more at the 🛒 Loo Mart", data.placed, data.limit) or "🔨 Build mode" end
end

local function renderList()
	for _, ch in ipairs(list:GetChildren()) do if ch:IsA("GuiObject") then ch:Destroy() end end
	if not data then return end
	local any = false
	for _, item in ipairs(Catalog.list) do
		if item.cat == "Decor" then
			local free = (data.inventory[item.id] or 0) - placedCount(item.id)
			if free > 0 then
				any = true
				local b = new("TextButton", { Size = UDim2.fromOffset(110, 104), BackgroundColor3 = selectedId == item.id and Color3.fromRGB(255,230,140) or Color3.new(1,1,1), Text = "", AutoButtonColor = true }, list)
				round(b, 12); stroke(b, 2)
				local vp = new("ViewportFrame", { Size = UDim2.new(1, -10, 0, 66), Position = UDim2.fromOffset(5, 5), BackgroundTransparency = 1, Ambient = Color3.fromRGB(200,200,200) }, b)
				local m = Items[item.model]:Clone()
				m.Parent = vp
				local cf, size = m:GetBoundingBox()
				local r = math.max(size.X, size.Y, size.Z)
				local cam = new("Camera", { FieldOfView = 40 }, vp)
				cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(r * 0.9, r * 0.6, -r * 1.3), cf.Position)
				vp.CurrentCamera = cam
				new("TextLabel", { Size = UDim2.new(1, -8, 0, 26), Position = UDim2.new(0, 4, 1, -30), BackgroundTransparency = 1, Font = FONT, TextScaled = true, Text = item.name .. " x" .. free, TextColor3 = Color3.fromRGB(50,50,70) }, b)
				b.Activated:Connect(function()
					setMode("place")
					selectedId = item.id
					clearGhost()
					ghost = Items[item.model]:Clone()
					for _, p in ipairs(ghost:GetDescendants()) do
						if p:IsA("BasePart") then
							p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
							p.Transparency = math.max(p.Transparency, 0.45)
						end
					end
					local hl = Instance.new("Highlight"); hl.Name = "Tint"; hl.FillTransparency = 0.6; hl.OutlineTransparency = 0.2; hl.Parent = ghost
					ghost.Parent = workspace
					renderList()
				end)
			end
		end
	end
	if not any then
		new("TextLabel", { Size = UDim2.fromOffset(420, 90), BackgroundTransparency = 1, Font = FONT, TextScaled = true, Text = "No decor to place yet. Visit the 🛒 Loo Mart!", TextColor3 = Color3.fromRGB(120,120,140) }, list)
	end
end

local function refresh(newData)
	data = newData or Remotes.GetData:InvokeServer()
	if active then
		renderList()
		if mode == "none" then setMode("none") end
	end
end
Remotes.ShopBuy.OnClientEvent:Connect(function(d) if d then data = d end; if active then renderList(); if mode == "none" then setMode("none") end end end)

local function setActive(on)
	active = on
	gui.Enabled = on
	buildBtn.Text = on and "✖ Done" or "🔨 Build"
	if on then
		refresh()
		setMode("none")
	else
		setMode("none")
		clearGhost()
	end
end
buildBtn.Activated:Connect(function() setActive(not active) end)

-- Raycast from the screen point into the world
local function rayFrom(screen: Vector2, include)
	local cam = workspace.CurrentCamera
	local ray = cam:ScreenPointToRay(screen.X, screen.Y) -- input positions exclude the top-bar inset
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = include
	return workspace:Raycast(ray.Origin, ray.Direction * 400, params)
end

local function floorsOf(plot)
	local t = { plot:FindFirstChild("Pad") }
	local b = plot:FindFirstChild("Building")
	if b then for _, d in ipairs(b:GetDescendants()) do if d:IsA("BasePart") and d.Name == "Floor" then table.insert(t, d) end end end
	return t
end

RunService.RenderStepped:Connect(function()
	if not (active and mode == "place" and ghost) then return end
	local plot = myPlot()
	if not plot then return end
	local hit = rayFrom(pointer, floorsOf(plot))
	if not hit then return end
	local pad = plot.Pad
	local base = pad.CFrame * CFrame.new(0, pad.Size.Y / 2, 0)
	local lp = base:PointToObjectSpace(hit.Position)
	local x = math.floor(lp.X / GRID + 0.5) * GRID
	local z = math.floor(lp.Z / GRID + 0.5) * GRID
	ghostOk = math.abs(x) <= LIMIT and math.abs(z) <= LIMIT
	ghostLocal = Vector3.new(x, lp.Y, z)
	ghost:PivotTo(base * CFrame.new(x, lp.Y, z) * CFrame.Angles(0, math.rad(90 * rot), 0))
	local hl = ghost:FindFirstChild("Tint")
	if hl then hl.FillColor = ghostOk and Color3.fromRGB(80,230,120) or Color3.fromRGB(240,70,60) end
end)

local function tryPlace()
	if mode ~= "place" or not selectedId or not ghostLocal then return end
	if not ghostOk then return end
	Remotes.Place:FireServer(selectedId, ghostLocal.X, ghostLocal.Y, ghostLocal.Z, rot)
	task.delay(0.3, function()
		local left = (data and (data.inventory[selectedId] or 0) or 0) - placedCount(selectedId)
		if left <= 0 then setMode("none") end
		renderList()
	end)
end

local function tapAt(screen: Vector2)
	local plot = myPlot()
	if not plot then return end
	if mode == "pick" then
		local f = plot:FindFirstChild("Decor")
		local hit = f and rayFrom(screen, { f })
		if hit then
			local m = hit.Instance
			while m and m.Parent ~= f do m = m.Parent end
			if m and m:GetAttribute("Uid") then Remotes.RemoveDecor:FireServer(m:GetAttribute("Uid")) end
		end
	elseif mode == "style" then
		local b = plot:FindFirstChild("Building")
		local hit = b and rayFrom(screen, { b })
		if hit then
			local inst = hit.Instance
			local stall = inst
			while stall and not stall:GetAttribute("Index") do stall = stall.Parent end
			if stall then
				local kind = (inst.Name == "Door") and "Door" or (inst:FindFirstAncestor("Toilet") and "Toilet") or nil
				if kind then Remotes.Design:FireServer(kind, stall:GetAttribute("Index")) end
			end
		end
	elseif mode == "place" then
		tryPlace()
	end
end

placeBtn.Activated:Connect(tryPlace)
rotateBtn.Activated:Connect(function() rot = (rot + 1) % 4 end)
pickBtn.Activated:Connect(function() setMode(mode == "pick" and "none" or "pick") end)
styleBtn.Activated:Connect(function() setMode(mode == "style" and "none" or "style") end)

UserInputService.InputChanged:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
		pointer = Vector2.new(input.Position.X, input.Position.Y)
	end
end)
UserInputService.InputBegan:Connect(function(input, processed)
	if not active then return end
	if input.KeyCode == Enum.KeyCode.R and not processed then rot = (rot + 1) % 4 return end
	if processed then return end
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		pointer = Vector2.new(input.Position.X, input.Position.Y)
		-- on touch the first tap only aims the ghost; the Place button places it
		if input.UserInputType == Enum.UserInputType.Touch and mode == "place" then return end
		tapAt(pointer)
	end
end)
