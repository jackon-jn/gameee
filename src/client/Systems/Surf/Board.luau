--!strict
-- The board under every surfing character near the camera (any Player with the "Surfing" attribute). "Page": a
-- parchment slab with a thin matte gold rim, round bow spray at the front corners, white wake trails at the tail and, at
-- speed, sparkling droplets thrown off behind. "Sword": a broad steel blade with a thin matte gold inlay, a gold guard
-- at the tail, wind streaks off its edges and grass and dust kicked up behind. Other riders throw less of all that than
-- the player's own board, and on a phone only their trails show (rates: shared/EffectBudget).
-- Scanned at 10 Hz; the board is removed when the attribute clears, the character goes or the player walks far off.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local EffectBudget = require(ReplicatedStorage.Shared.EffectBudget)
local Kingdoms = require(ReplicatedStorage.Shared.Kingdoms)
local SurfConfig = require(ReplicatedStorage.Shared.SurfConfig)
local VisualDirection = require(ReplicatedStorage.Shared.VisualDirection)
local WeatherConfig = require(ReplicatedStorage.Shared.WeatherConfig)
local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)

local PARCHMENT = Color3.fromRGB(236, 222, 182)
local STEEL = Color3.fromRGB(196, 204, 214)
local BRASS = Color3.fromRGB(201, 164, 92)
local LEATHER = Color3.fromRGB(74, 50, 36)
-- Grass is lime only in the capital and the meadow round it; every other realm's is a duller green.
local LUSH = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(112, 168, 62)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(158, 200, 84)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(214, 190, 100)),
})
local WILD = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(84, 112, 70)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(118, 138, 92)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(164, 154, 112)),
})
local DUST_BARE = Color3.fromRGB(176, 160, 134)
-- Dust takes the ground's colour; a material not listed here kicks DUST_BARE.
local DUST_COLORS: { [Enum.Material]: Color3 } = {
	[Enum.Material.Sand] = Color3.fromRGB(226, 204, 156),
	[Enum.Material.Sandstone] = Color3.fromRGB(214, 176, 130),
	[Enum.Material.Snow] = Color3.fromRGB(242, 246, 252),
	[Enum.Material.Glacier] = Color3.fromRGB(226, 238, 248),
	[Enum.Material.Ice] = Color3.fromRGB(226, 238, 248),
	[Enum.Material.Mud] = Color3.fromRGB(120, 94, 70),
	[Enum.Material.Grass] = Color3.fromRGB(184, 176, 124),
	[Enum.Material.LeafyGrass] = Color3.fromRGB(184, 176, 124),
}
local GRASSY = { [Enum.Material.Grass] = true, [Enum.Material.LeafyGrass] = true }
local KICK_MIN_SPEED = 10
local GROUND_LOOK = 14 -- studs the downward ray reaches under the rider
local GROUND_EVERY = 0.2 -- seconds between those rays, per rider
local GROUND_RANGE = 200 -- studs from the camera within which a rider gets its ground looked at
local PUFF = "rbxasset://textures/particles/smoke_main.dds"
local SCAN_SECONDS = 0.1
local TRAIL_MIN_SPEED = 8
local SPRAY_MIN_SPEED = 5
local DROPLET = "rbxasset://textures/whiteCircle.png" -- built-in round white disc
local GLINT = "rbxasset://textures/glow.png" -- built-in soft dot

type Entry = {
	mode: string,
	root: BasePart,
	folder: Folder,
	spray: { ParticleEmitter }, -- page: bow spray
	blades: { ParticleEmitter }, -- sword: grass blades flung up to both sides
	dust: ParticleEmitter?, -- sword: low soft tail behind
	ground: Enum.Material?, -- sword: the material last seen under it (nil: air or water, nothing is kicked up)
	dusted: Enum.Material?, -- the material and the grass its dust and blades have the colour of
	lush: boolean?,
	nextLook: number,
	glints: ParticleEmitter?,
	trails: { Trail },
}

local Board = {}
Board.GRASSY = GRASSY
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
local entries: { [Player]: Entry } = {}

-- Root height above the water while riding, for any character (own or another player's).
function Board.rideOffset(char: Model): number
	local hum = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart")
	if not hum or not root or not root:IsA("BasePart") then
		return SurfConfig.rideOffset("R15", 2, 2)
	end
	return SurfConfig.rideOffset(hum.RigType.Name, hum.HipHeight, root.Size.Y)
end

local function part(name: string, size: Vector3, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material
	p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
	p.Massless = true
	return p
end

local function sprayEmitter(parent: BasePart, x: number): ParticleEmitter
	local attach = Instance.new("Attachment")
	-- local Y (the emit direction) leans outward and up
	attach.CFrame = CFrame.new(x, 0.2, -3) * CFrame.Angles(0, 0, if x < 0 then 0.8 else -0.8)
	attach.Parent = parent
	local e = Instance.new("ParticleEmitter")
	e.Texture = DROPLET
	e.Rate = 0
	e.Enabled = false
	e.Lifetime = NumberRange.new(0.5, 0.9)
	e.Speed = NumberRange.new(8, 14)
	e.SpreadAngle = Vector2.new(18, 18)
	e.Acceleration = Vector3.new(0, -35, 0)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 0.2) }) -- few, so large
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) })
	e.Color = ColorSequence.new(Color3.new(1, 1, 1))
	e.LightEmission = 0.2
	e.Parent = attach
	return e
end

-- Brighter than the bloom threshold, so each droplet blooms into a glint.
local function glintEmitter(parent: BasePart): ParticleEmitter
	local attach = Instance.new("Attachment")
	attach.CFrame = CFrame.new(0, 0.2, 3) * CFrame.Angles(0.6, 0, 0) -- local Y (the emit direction) leans back and up
	attach.Parent = parent
	local e = Instance.new("ParticleEmitter")
	e.Texture = GLINT
	e.Rate = 0
	e.Enabled = false
	e.Lifetime = NumberRange.new(0.5, 1)
	e.Speed = NumberRange.new(8, 16) -- out past the white foam, where they show against the water
	e.SpreadAngle = Vector2.new(60, 35)
	e.Acceleration = Vector3.new(0, -22, 0)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.1), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 0.6) })
	e.Color = ColorSequence.new(Color3.fromRGB(235, 250, 255))
	e.LightEmission = 1
	e.Brightness = 3
	e.Parent = attach
	return e
end

local function trail(parent: BasePart, x: number): Trail
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Position = Vector3.new(x * 0.4, 0.1, 3)
	a1.Position = Vector3.new(x * 1.6, 0.1, 3)
	a0.Parent, a1.Parent = parent, parent
	local t = Instance.new("Trail")
	t.Attachment0, t.Attachment1 = a0, a1
	t.Lifetime = 1.1
	t.WidthScale = NumberSequence.new(1, 2.2) -- the foam fans out behind
	t.Enabled = false
	t.FaceCamera = false
	t.Color = ColorSequence.new(Color3.new(1, 1, 1))
	t.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.4, 0.3),
		NumberSequenceKeypoint.new(1, 1),
	})
	t.LightEmission = 0.3
	t.Parent = parent
	return t
end

-- A low soft tail of dust behind the sword; its colour follows the ground.
local function dustEmitter(parent: BasePart): ParticleEmitter
	local attach = Instance.new("Attachment")
	attach.CFrame = CFrame.new(0, 0, 3.4) * CFrame.Angles(1.2, 0, 0) -- local Y (the emit direction) leans back, low
	attach.Parent = parent
	local e = Instance.new("ParticleEmitter")
	e.Texture = PUFF
	e.Rate = 0
	e.Enabled = false
	e.Lifetime = NumberRange.new(0.6, 1)
	e.Speed = NumberRange.new(5, 9)
	e.SpreadAngle = Vector2.new(30, 20)
	e.Acceleration = Vector3.new(0, -4, 0)
	e.Drag = 2
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(1, 4.5) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
	e.Color = ColorSequence.new(DUST_BARE)
	e.Parent = attach
	return e
end

-- Grass blades: a thin tumbling sliver (as Breeze's leaves, no upload) flung up and out to one side, falling back.
local function bladeEmitter(parent: BasePart, x: number): ParticleEmitter
	local attach = Instance.new("Attachment")
	attach.CFrame = CFrame.new(x * 0.8, 0.3, 2.6) * CFrame.Angles(0.45, 0, if x < 0 then 0.9 else -0.9)
	attach.Parent = parent
	local e = Instance.new("ParticleEmitter")
	e.Texture = DROPLET
	e.Rate = 0
	e.Enabled = false
	e.Lifetime = NumberRange.new(0.9, 1.4)
	e.Speed = NumberRange.new(12, 24)
	e.SpreadAngle = Vector2.new(25, 25)
	e.Acceleration = Vector3.new(0, -40, 0)
	e.Size = NumberSequence.new(0.75, 0.55)
	e.Squash = NumberSequence.new(-1.2)
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-420, 420)
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.75, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Color = LUSH
	e.LightInfluence = 1
	e.Parent = attach
	return e
end

-- The sword's grass blades and dust follow the ground under it, looked at 5 times a second. `share`: 1 for the player's
-- own board, less for the others.
local function kickUp(entry: Entry, speed: number, camera: Camera, scale: number, share: number, now: number)
	if share > 0 and now >= entry.nextLook then
		entry.nextLook = now + GROUND_EVERY
		local root = entry.root
		entry.ground = nil
		if (root.Position - camera.CFrame.Position).Magnitude <= GROUND_RANGE then
			rayParams.FilterDescendantsInstances = { entry.folder.Parent or entry.folder }
			local hit = workspace:Raycast(root.Position, Vector3.new(0, -GROUND_LOOK, 0), rayParams)
			if hit and hit.Material ~= Enum.Material.Water then -- the ray stops at the water's surface
				entry.ground = hit.Material
				local dust = entry.dust
				if dust and entry.dusted ~= hit.Material then
					entry.dusted = hit.Material
					dust.Color = ColorSequence.new(DUST_COLORS[hit.Material] or DUST_BARE)
				end
				if GRASSY[hit.Material] then
					local lush = Kingdoms.realmAt(WorldLayout.ZONES, root.Position) == "DawnMeadow" -- holds the capital
					if lush ~= entry.lush then
						entry.lush = lush
						for _, e in entry.blades do
							e.Color = if lush then LUSH else WILD
						end
					end
				end
			end
		end
	end
	local ground = entry.ground
	local moving = ground ~= nil and speed > KICK_MIN_SPEED and share > 0
	local grassy = ground ~= nil and moving and GRASSY[ground] == true
	local turn = math.min(math.abs(entry.root.AssemblyAngularVelocity.Y) / 2, 1) -- full at a yaw spin of 2 rad/s
	for _, e in entry.blades do
		e.Enabled = grassy
		e.Rate = speed * EffectBudget.surf("blades", scale) * (1 + EffectBudget.TURN_BOOST * turn) * share
	end
	local dust = entry.dust
	if dust then
		dust.Enabled = moving
		dust.Rate = speed * EffectBudget.surf("dust", scale) * share
	end
end

local function weldAll(root: BasePart, folder: Folder, parts: { BasePart })
	for _, p in parts do
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = root, p
		weld.Parent = p
		p.Parent = folder
	end
end

-- Blade centre under the feet, tip at the front (-Z), guard, grip and pommel at the tail.
local function buildSword(char: Model, root: BasePart): Entry
	local folder = Instance.new("Folder")
	folder.Name = "SurfBoard"
	local down = Board.rideOffset(char) - SurfConfig.BOARD_LIFT / 2
	local at = root.CFrame * CFrame.new(0, -down, 0)
	local blade = part("Blade", Vector3.new(1.2, SurfConfig.BOARD_LIFT, 6.8), STEEL, Enum.Material.Metal)
	blade.CFrame = at
	local tip = part("Tip", Vector3.new(0.85, SurfConfig.BOARD_LIFT, 0.85), STEEL, Enum.Material.Metal)
	tip.CFrame = at * CFrame.new(0, 0, -3.4) * CFrame.Angles(0, math.pi / 4, 0)
	local inlay = part("Inlay", Vector3.new(0.12, 0.04, 5.8), BRASS, Enum.Material.SmoothPlastic)
	inlay.CFrame = at * CFrame.new(0, SurfConfig.BOARD_LIFT / 2 + 0.01, 0)
	local guard = part("Guard", Vector3.new(3.2, 0.4, 0.5), BRASS, Enum.Material.Metal)
	guard.CFrame = at * CFrame.new(0, 0.05, 3.6)
	local grip = part("Grip", Vector3.new(0.36, 0.36, 1.2), LEATHER, Enum.Material.Fabric)
	grip.CFrame = at * CFrame.new(0, 0, 4.45)
	local pommel = part("Pommel", Vector3.new(0.6, 0.6, 0.6), BRASS, Enum.Material.Metal)
	pommel.Shape = Enum.PartType.Ball
	pommel.CFrame = at * CFrame.new(0, 0, 5.2)
	weldAll(root, folder, { blade, tip, inlay, guard, grip, pommel })
	local entry: Entry = {
		mode = "Sword",
		root = root,
		folder = folder,
		spray = {},
		blades = { bladeEmitter(blade, -1), bladeEmitter(blade, 1) },
		dust = dustEmitter(blade),
		ground = nil,
		nextLook = 0,
		glints = nil,
		trails = { trail(blade, -0.5), trail(blade, 0.5) },
	}
	for _, t in entry.trails do
		t.Lifetime = 0.45 -- thin wind streaks, not foam
		t.WidthScale = NumberSequence.new(1, 0.2)
		t.LightEmission = 0.6
	end
	folder.Parent = char
	return entry
end

local function build(char: Model, root: BasePart, mode: string): Entry
	if mode == "Sword" then
		return buildSword(char, root)
	end
	local folder = Instance.new("Folder")
	folder.Name = "SurfBoard"
	local board = part("Board", Vector3.new(2.4, SurfConfig.BOARD_LIFT, 6), PARCHMENT, Enum.Material.SmoothPlastic)
	local rim = part("Rim", Vector3.new(2.56, 0.08, 6.16), BRASS, Enum.Material.SmoothPlastic)
	local down = Board.rideOffset(char) - SurfConfig.BOARD_LIFT / 2 -- root to board centre
	board.CFrame = root.CFrame * CFrame.new(0, -down, 0)
	rim.CFrame = board.CFrame * CFrame.new(0, -0.1, 0)
	weldAll(root, folder, { board, rim })
	local entry: Entry = {
		mode = "Page",
		root = root,
		folder = folder,
		spray = { sprayEmitter(board, -1.1), sprayEmitter(board, 1.1) },
		blades = {},
		dust = nil,
		ground = nil,
		nextLook = 0,
		glints = glintEmitter(board),
		trails = { trail(board, -1), trail(board, 1) },
	}
	folder.Parent = char
	return entry
end

local function remove(player: Player)
	local entry: Entry? = entries[player]
	if entry then
		entries[player] = nil
		entry.folder:Destroy()
	end
end

local function scan()
	local camera = workspace.CurrentCamera
	local now = os.clock()
	local tier = VisualDirection.TIERS[Players.LocalPlayer:GetAttribute("QualityTier") :: string]
		or VisualDirection.TIERS.Ultra
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local scale = WeatherConfig.particleScale(tier.weather, touch)
	local others = 0 -- riders in view beside the player: they split one share
	for player in entries do
		others += if player == Players.LocalPlayer then 0 else 1
	end
	for _, player in Players:GetPlayers() do
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local value = player:GetAttribute("Surfing")
		local mode = if value == "Sword" then "Sword" elseif value ~= nil then "Page" else nil
		local want = mode ~= nil
			and char ~= nil
			and root ~= nil
			and root:IsA("BasePart")
			and camera ~= nil
			and (root.Position - camera.CFrame.Position).Magnitude <= SurfConfig.LOOK_RANGE
		local entry: Entry? = entries[player]
		if
			entry
			and (not want or entry.mode ~= mode or entry.root ~= root or not entry.folder:IsDescendantOf(workspace))
		then
			remove(player)
			entry = nil
		end
		if want and mode and not entry and char and root and root:IsA("BasePart") then
			entry = build(char, root, mode)
			entries[player] = entry
		end
		if entry then
			local v = entry.root.AssemblyLinearVelocity
			local speed = Vector3.new(v.X, 0, v.Z).Magnitude
			local share = if player == Players.LocalPlayer
				then 1
				else EffectBudget.surf("others", scale) / math.max(1, others)
			for _, e in entry.spray do
				e.Enabled = speed > SPRAY_MIN_SPEED and share > 0
				e.Rate = speed * EffectBudget.surf("spray", scale) * share
			end
			if entry.mode == "Sword" and camera then
				kickUp(entry, speed, camera, scale, share, now)
			end
			local glints = entry.glints
			if glints then
				glints.Enabled = speed > SurfConfig.SPEED / 2 and share > 0
				glints.Rate = speed * EffectBudget.surf("sparkle", scale) * share
			end
			for _, t in entry.trails do
				t.Enabled = speed > TRAIL_MIN_SPEED
			end
		end
	end
end

function Board.start()
	Players.PlayerRemoving:Connect(remove)
	task.spawn(function()
		while true do
			scan()
			task.wait(SCAN_SECONDS)
		end
	end)
end

return Board
