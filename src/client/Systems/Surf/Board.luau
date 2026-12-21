--!strict
-- The glowing page board under every surfing character near the camera (any Player with the "Surfing" attribute): a
-- parchment slab with a gold rim and light, round bow spray at the front corners, white wake trails at the tail and,
-- at speed, sparkling droplets thrown off behind.
-- Scanned at 10 Hz; the board is removed when the attribute clears, the character goes or the player walks far off.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SurfConfig = require(ReplicatedStorage.Shared.SurfConfig)
local VisualDirection = require(ReplicatedStorage.Shared.VisualDirection)

local PARCHMENT = Color3.fromRGB(236, 222, 182)
local GOLD = Color3.fromRGB(255, 205, 120)
local SCAN_SECONDS = 0.1
local TRAIL_MIN_SPEED = 8
local SPRAY_MIN_SPEED = 5
local SPRAY_RATE = 2.2 -- particles per second per stud/s of speed
local GLINT_RATE = 0.8
local DROPLET = "rbxasset://textures/whiteCircle.png" -- built-in round white disc
local GLINT = "rbxasset://textures/glow.png" -- built-in soft dot

type Entry = { root: BasePart, folder: Folder, spray: { ParticleEmitter }, glints: ParticleEmitter, trails: { Trail } }

local Board = {}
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
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 0.12) })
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
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.85), NumberSequenceKeypoint.new(1, 0) })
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

local function build(char: Model, root: BasePart): Entry
	local folder = Instance.new("Folder")
	folder.Name = "SurfBoard"
	local board = part("Board", Vector3.new(2.4, SurfConfig.BOARD_LIFT, 6), PARCHMENT, Enum.Material.SmoothPlastic)
	local rim = part("Rim", Vector3.new(2.7, 0.14, 6.4), GOLD, Enum.Material.Neon)
	local down = Board.rideOffset(char) - SurfConfig.BOARD_LIFT / 2 -- root to board centre
	board.CFrame = root.CFrame * CFrame.new(0, -down, 0)
	rim.CFrame = board.CFrame * CFrame.new(0, -0.1, 0)
	for _, p in { board, rim } do
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = root, p
		weld.Parent = p
		p.Parent = folder
	end
	local light = Instance.new("PointLight")
	light.Color = GOLD
	light.Brightness = 1.2
	light.Range = 12
	light.Parent = board
	local entry: Entry = {
		root = root,
		folder = folder,
		spray = { sprayEmitter(board, -1.1), sprayEmitter(board, 1.1) },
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
	local tier = VisualDirection.TIERS[Players.LocalPlayer:GetAttribute("QualityTier") :: string]
		or VisualDirection.TIERS.Ultra
	local scale = 0.4 + 0.6 * tier.motes -- Performance throws less spray (as Seascape's Wake)
	for _, player in Players:GetPlayers() do
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local want = player:GetAttribute("Surfing") == true
			and char ~= nil
			and root ~= nil
			and root:IsA("BasePart")
			and camera ~= nil
			and (root.Position - camera.CFrame.Position).Magnitude <= SurfConfig.LOOK_RANGE
		local entry: Entry? = entries[player]
		if entry and (not want or entry.root ~= root or not entry.folder:IsDescendantOf(workspace)) then
			remove(player)
			entry = nil
		end
		if want and not entry and char and root and root:IsA("BasePart") then
			entry = build(char, root)
			entries[player] = entry
		end
		if entry then
			local v = entry.root.AssemblyLinearVelocity
			local speed = Vector3.new(v.X, 0, v.Z).Magnitude
			for _, e in entry.spray do
				e.Enabled = speed > SPRAY_MIN_SPEED
				e.Rate = speed * SPRAY_RATE * scale
			end
			entry.glints.Enabled = speed > SurfConfig.SPEED / 2
			entry.glints.Rate = speed * GLINT_RATE * scale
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
