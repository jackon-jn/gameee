--!strict
-- The sea by depth, client only: teal shallows, navy, then almost no light, plus the depth gauge. Ambience stays the
-- only writer of Lighting: it passes its finished look through `step`. Whether the eye is in water is read from the
-- terrain, so lakes work too and an air pocket under the sea stays dry. Numbers: shared/DepthConfig.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CombatUIConfig = require(ReplicatedStorage.Shared.CombatUIConfig)
local Config = require(ReplicatedStorage.Shared.DepthConfig)
local Minimap = require(script.Parent.Minimap)
local Moods = require(script.Parent.Ambience.Moods)
local Palettes = require(script.Parent.Ambience.Palettes)
local Theme = require(script.Parent.Parent.Theme)

local CELL = 4
local GAUGE_SECONDS = 0.2
local CARD = Vector2.new(148, 46)

local player = Players.LocalPlayer

local Underwater = {}

local share = 0 -- 0 dry to 1 in the water, eased
local depth = 0 -- studs, kept while the look fades out
local lastStep = 0
local waterLeft = Color3.new(1, 1, 1)

-- Studs of water over a point, or nil when the point is dry.
local function depthAt(at: Vector3): number?
	local low = Vector3.new(at.X // CELL, at.Y // CELL, at.Z // CELL) * CELL
	local region = Region3.new(low, low + Vector3.new(CELL, Config.READ_UP, CELL))
	local cells = (Workspace.Terrain:ReadVoxelChannels(region, CELL, { "LiquidOccupancy" }) :: any).LiquidOccupancy
	local column = {}
	for i, row in cells[1] do
		column[i] = row[1]
	end
	local surface = Config.surfaceOf(column, low.Y)
	return if surface and surface > at.Y then surface - at.Y else nil
end

-- How much the water has taken over the view, 0 to 1: rain, lightning and falling stars fade with it.
function Underwater.share(): number
	return share
end

-- The terrain water's colour at the eye's depth. Seascape, its only writer, passes in the colour it would set.
function Underwater.water(own: Color3): Color3
	return own:Lerp(Color3.new(own.R * waterLeft.R, own.G * waterLeft.G, own.B * waterLeft.B), share)
end

-- Called by Ambience with its finished look. Returns the look and the share of the sky's fill light left, 0 to 1.
function Underwater.step(look: Palettes.Look, eye: Vector3): (Palettes.Look, number)
	local now = os.clock()
	local dt = math.min(now - lastStep, 0.5)
	lastStep = now
	local found = depthAt(eye)
	local target = 0
	if found then
		depth = found
		target = math.min(1, found / Config.ENTER)
	end
	local move = dt / Config.EASE
	share += math.clamp(target - share, -move, move)
	if share <= 0.001 then
		return look, 1
	end
	local water =
		Config.at(depth, Moods.nightAt(Lighting.ClockTime), player:GetAttribute(Config.LANTERN_ATTRIBUTE) == true)
	waterLeft = water.water
	local wet = table.clone(look)
	wet.ambient, wet.outdoor = water.ambient, water.outdoor
	wet.brightness, wet.exposure = water.brightness, water.exposure
	wet.density, wet.haze, wet.glare = water.density, water.haze, 0
	wet.atmoColor, wet.decay = water.color, water.decay
	wet.tint, wet.saturation, wet.contrast = water.tint, water.saturation, water.contrast
	wet.rays, wet.motes = water.rays, 0
	return Palettes.lerp(look, wet, share), 1 + (water.sky - 1) * share
end

-- A small paper card at the minimap's lower right: metres, the band's name and a bar down to the abyss.
local function makeGauge(): (number?) -> ()
	local screen = Theme.screen("DepthGauge", 5)
	screen.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets -- same screen space as the minimap
	local card = Theme.panel(screen, "Card")
	card.Size = UDim2.fromOffset(CARD.X, CARD.Y)
	card.AnchorPoint = Vector2.new(0, 1)
	card.Visible = false
	Theme.stroke(card, Theme.GOLD, 2, 0)
	local metres = Theme.label(card, "", { size = Theme.TEXT_BODY, bold = true })
	metres.Position = UDim2.fromOffset(10, 4)
	metres.Size = UDim2.new(1, -20, 0, 18)
	local band = Theme.label(card, "", { size = Theme.TEXT_SMALL, color = Theme.MUTED })
	band.Position = UDim2.fromOffset(10, 21)
	band.Size = UDim2.new(1, -20, 0, 15)
	local track = Instance.new("Frame")
	track.BackgroundColor3 = Theme.LEATHER
	track.BorderSizePixel = 0
	track.Position = UDim2.new(0, 10, 1, -8)
	track.Size = UDim2.new(1, -20, 0, 3)
	track.Parent = card
	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = Theme.GOLD
	fill.BorderSizePixel = 0
	fill.Parent = track

	local function place()
		card.Position = UDim2.fromOffset(Minimap.rightEdge() + 10, Minimap.MARGIN + Minimap.size())
	end
	place()
	Minimap.resized:Connect(place)

	return function(studs: number?)
		card.Visible = studs ~= nil
		if studs then
			metres.Text = `Depth {math.round(studs * CombatUIConfig.METRES_PER_STUD)} m`
			band.Text = Config.bandAt(studs)
			fill.Size = UDim2.fromScale(math.min(1, studs / Config.MAX_DEPTH), 1)
		end
	end
end

function Underwater.start()
	local show = makeGauge()
	while true do
		task.wait(GAUGE_SECONDS)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local studs = if root and root:IsA("BasePart") then depthAt(root.Position) else nil
		show(if studs and studs > Config.GAUGE_FROM then studs else nil)
	end
end

return Underwater
