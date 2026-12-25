--!strict
-- The broken end of the Dawnbreaker: nine shards that float where the blade was. Together they are the rest of the blade,
-- so nearer simply means whole. In a cut they lag behind the steel along its arc; in a block they stand over the blade
-- like the rays of a rising sun; round the sword arm runs a small broken ring of light that closes with the power.
local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local SoulKit = require(Client.WeaponFx.SoulKit)
local ViewAngle = require(Client.ViewAngle)

local Panes = require(script.Parent.Panes)

local Shards = {}

export type Held = { char: Model, root: BasePart, left: BasePart?, scale: number } -- as in WeaponPacks

local COUNT = 9
local MIDDLE = Vector3.new(0.13, 4, 0) -- of the missing part of the blade, seen from the hand
local LAG = 0.055 -- seconds the last shard is behind the steel at full spread
local FAN = math.rad(76) -- how far the outer rays of a block lean
-- both edges of the whole blade, from the guard to the tip, seen from the hand
local EDGES = {
	{ Vector3.new(1.1, 1.6, 0), Vector3.new(0.18, 6.1, 0) },
	{ Vector3.new(-0.75, 1.6, 0), Vector3.new(0.06, 6.1, 0) },
}
local RING = Vector3.new(0.86, 0.86, 0.86) -- the ring round the forearm
local SUN = 3.1 -- how far the ring opens in front of the body while it blocks
Shards.DAWN = Color3.fromRGB(255, 120, 92)
Shards.LIGHT = Color3.fromRGB(70, 150, 255)

type Shard = { weld: Weld, home: Vector3, seed: number, late: number }
type State = {
	near: number, -- 0 broken wide .. 1 whole: what the blows ask for
	until_: number, -- os.clock() at which that ends
	kick: number, -- 1 at a burst, falls to 0: throws the shards out
	raised: number, -- os.clock() of the last block
	form: number, -- os.clock() of the first draw
	whole: number, -- os.clock() until which the edges of the whole blade burn
}
local states: { [Model]: State } = setmetatable({}, { __mode = "k" }) :: any

local function stateOf(char: Model): State
	local s = states[char]
	if not s then
		s = { near = 0, until_ = 0, kick = 0, raised = -9, form = -9, whole = 0 }
		states[char] = s
	end
	return s
end

-- The shards come this near (1 = the whole blade) for `seconds`.
function Shards.pull(char: Model, near: number, seconds: number)
	local s = stateOf(char)
	s.near, s.until_ = near, os.clock() + seconds
end

-- They are thrown apart and drift back.
function Shards.burst(char: Model, power: number)
	local s = stateOf(char)
	s.kick, s.until_ = power, 0
end

-- For `seconds` the shards are one blade, and all its light turns from blue to the red of dawn.
function Shards.join(char: Model, seconds: number)
	Shards.pull(char, 1, seconds)
	stateOf(char).whole = os.clock() + seconds
end

function Shards.raise(char: Model)
	stateOf(char).raised = os.clock()
end

function Shards.form(char: Model)
	stateOf(char).form = os.clock()
end

local MOTES: Kit.Spec = {
	texture = Kit.T.dot,
	size = { 0.16, 0.1, 0 },
	life = { 0.6, 1.2 },
	speed = { 0.4, 1.4 },
	spread = 60,
	accel = Vector3.new(0, 1.6, 0),
	emission = 0.8,
	brightness = 2,
	shades = { 0.3, 0 },
	alpha = { 0, 0.2, 1 },
	locked = false,
}

local function shardsOf(model: Model): { Shard }
	local list = table.create(COUNT) :: { Shard }
	for i = 1, COUNT do
		local piece = model:FindFirstChild(`Shard{i}`)
		local weld = piece and piece:FindFirstChildWhichIsA("Weld")
		if weld then
			table.insert(list, {
				weld = weld,
				home = weld.C0.Position,
				seed = i * 1.7,
				late = math.clamp((weld.C0.Position.Y - 3.7) / 1.8, 0.15, 1),
			})
		end
	end
	return list
end

-- Where shard `i` floats, seen from the hand, when the blade is broken `open` wide (0 is whole).
local function floating(shard: Shard, i: number, open: number, clock: number): CFrame
	local side = if i % 2 == 0 then 1 else -1
	local off = shard.home - MIDDLE
	local bob = math.sin(clock * 1.3 + shard.seed) * 0.06
	return CFrame.new(shard.home + Vector3.new(off.X * 0.7, off.Y * 0.5 + 0.3 + bob, side * 0.2 + bob * 0.5) * open)
		* CFrame.fromEulerAnglesXYZ(
			0.3 * math.sin(shard.seed + clock * 0.7) * open,
			0.45 * side * open,
			0.28 * math.sin(shard.seed * 2 + clock * 0.5) * open
		)
end

-- On the back: the shards sleep close to the broken edge.
function Shards.back(model: Model): SoulKit.Worn
	local list, clock = shardsOf(model), 0
	return {
		step = function(dt: number)
			clock += dt * 0.6
			for i, shard in list do
				shard.weld.C0 = floating(shard, i, 0.62, clock)
			end
		end,
		drop = function() end,
	}
end

function Shards.wear(held: Held, model: Model): SoulKit.Worn
	local char, handle = held.char, held.root
	local root, arm = char:FindFirstChild("HumanoidRootPart"), char:FindFirstChild("Right Arm")
	local list = shardsOf(model)

	-- a haze of light along the place of the missing blade, and motes that leave the broken edge
	local foot, tip, edge = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Attachment")
	foot.Position, tip.Position, edge.Position =
		Vector3.new(0.05, 1.5, 0), Vector3.new(0.13, 6.4, 0), Vector3.new(0.13, 3.7, 0)
	local haze = Instance.new("Beam")
	haze.Attachment0, haze.Attachment1 = foot, tip
	haze.Texture, haze.TextureMode, haze.TextureLength = Kit.T.ray, Enum.TextureMode.Stretch, 1
	haze.TextureSpeed, haze.FaceCamera, haze.LightEmission = 0.25, true, 0.7
	haze.Segments = 1
	foot.Parent, tip.Parent, edge.Parent, haze.Parent = handle, handle, handle, handle
	local edges, extra = {} :: { Beam }, {} :: { Instance }
	for _, line in EDGES do
		local a, b, beam = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
		a.Position, b.Position = line[1], line[2]
		beam.Attachment0, beam.Attachment1 = a, b
		beam.Texture, beam.TextureMode, beam.TextureLength = Kit.T.ray, Enum.TextureMode.Stretch, 1
		beam.FaceCamera, beam.LightEmission, beam.Brightness, beam.Segments = true, 0.6, 2, 1
		beam.Color, beam.Width0, beam.Width1 = ColorSequence.new(Shards.DAWN), 0.6, 0.45
		beam.Enabled = false
		a.Parent, b.Parent, beam.Parent = handle, handle, handle
		table.insert(edges, beam)
		table.insert(extra, a)
		table.insert(extra, b)
		table.insert(extra, beam)
	end
	-- the blade has two skins: its own blue light, and the dawn it burns in while it is whole
	local skins, burning = {} :: { { part: Instance, cool: SurfaceAppearance, burn: SurfaceAppearance } }, false
	local store = script.Parent:FindFirstChild("Skins")
	local dawn = store and store:FindFirstChild("Burn") :: SurfaceAppearance?
	for _, thing in model:GetDescendants() do
		if dawn and thing:IsA("SurfaceAppearance") and thing.Parent and thing.Parent.Name ~= "Hilt" then
			local burn = dawn:Clone()
			table.insert(skins, { part = thing.Parent, cool = thing, burn = burn })
			table.insert(extra, burn)
		end
	end
	-- a skin is white until it has been drawn once: a grain in the guard, as good as invisible, always wears the burning one
	if skins[1] and skins[1].part:IsA("MeshPart") then
		local grain, weld = skins[1].part:Clone() :: MeshPart, Instance.new("Weld")
		grain:ClearAllChildren()
		grain.Size *= 0.1
		grain.Transparency, grain.LocalTransparencyModifier = 0.98, 0
		grain.Anchored, grain.Massless, grain.CastShadow = false, true, false
		grain.CanCollide, grain.CanQuery, grain.CanTouch = false, false, false
		skins[1].burn:Clone().Parent = grain
		weld.Part0, weld.Part1, weld.C0, weld.Parent = handle, grain, CFrame.new(0, 1.2, 0), grain
		grain.Parent = Kit.folder()
		table.insert(extra, grain)
	end
	local function light(whole: boolean)
		if whole ~= burning then
			burning = whole
			for _, one in skins do
				one.cool.Parent = if whole then nil else one.part
				one.burn.Parent = if whole then one.part else nil
			end
		end
	end
	local motes = Kit.emitter(MOTES, Shards.LIGHT, 1)
	motes.Rate, motes.Enabled, motes.Parent = 0, true, edge

	local ring: { { part: MeshPart, size: Vector3 } } = {}
	local past: { { at: CFrame, age: number } } = {}
	local spread, level, fan, clock = 1, 0, 0, 0

	local function back(rel: CFrame, late: number): CFrame
		local before, passed = rel, 0
		for _, old in past do
			local gap = old.age - passed
			if old.age >= late and gap > 0 then
				return before:Lerp(old.at, (late - passed) / gap)
			end
			before, passed = old.at, old.age
		end
		return before
	end

	local worn = {}
	function worn.step(dt: number, goal: number, power: number, pose: SoulKit.Pose?)
		if not (root and root:IsA("BasePart")) then
			return
		end
		clock += dt
		local now, s = os.clock(), stateOf(char)
		level += math.clamp(goal - level, -dt / 0.5, dt / 0.35)
		s.kick = math.max(s.kick - dt / 0.45, 0)

		-- how far the blade is from whole
		local want = if goal == 0 then 0.1 else 1 - 0.55 * math.clamp(power, 0, 1)
		if now < s.until_ then
			want = math.min(want, 1 - s.near)
		end
		spread += (want - spread) * (1 - math.exp(-dt * (if want < spread then 16 else 5)))
		local forming = now - s.form
		local swirl = if forming < 1.12 then 1 - math.clamp((forming - 0.55) / 0.5, 0, 1) else 0
		local open = if forming < 1.2 then 0 else spread + s.kick * 1.3

		local holding = now - s.raised < 0.35 or (char:GetAttribute("Blocking") == true and now - s.raised < 60)
		fan += ((if holding and goal > 0 then 1 else 0) - fan) * (1 - math.exp(-dt * 18))

		local steel = if pose then pose.at else handle.CFrame
		local body = root.CFrame
		local rel = body:ToObjectSpace(steel)
		for _, old in past do
			old.age += dt
		end
		table.insert(past, 1, { at = rel, age = 0 })
		if #past > 12 then
			table.remove(past)
		end

		local blade = steel.YVector
		local up = Vector3.yAxis - blade * blade.Y
		up = if up.Magnitude > 0.2 then up.Unit else steel.XVector
		local ahead = up:Cross(blade)
		if ahead:Dot(body.LookVector) < 0 then
			ahead = -ahead
		end
		for i, shard in list do
			local place = floating(shard, i, open, clock)
			if swirl > 0 then -- the first draw: they fly in from a wide whirl
				local round = shard.seed * 2.4 + swirl * 5
				place = CFrame.new(math.cos(round) * 3.6 * swirl, 0, math.sin(round) * 3.6 * swirl)
					* place
					* CFrame.Angles(swirl * 4, swirl * 6, 0)
			end
			local late = LAG * shard.late * math.clamp(open, 0, 1)
			local at = steel:ToObjectSpace(body * back(rel, late)) * place
			if fan > 0.01 then
				local lean = FAN * ((i - 5) / 4)
				local dir = up * math.cos(lean) + blade * math.sin(lean)
				local spot = steel * Vector3.new(0, 2.7, 0) + dir * (1.75 + 0.45 * (i % 2) + s.kick) + ahead * 0.4
				local ray = CFrame.fromMatrix(spot, dir:Cross(ahead), dir, ahead)
				at = at:Lerp(steel:ToObjectSpace(ray), fan)
			end
			shard.weld.C0 = at
		end

		local first = ViewAngle.first() and char == (game:GetService("Players").LocalPlayer.Character :: Model?)
		local calm = level * (if first then 0.35 else 1)
		local tint = Shards.LIGHT:Lerp(Shards.DAWN, math.clamp((power - 0.85) / 0.15, 0, 1))
		haze.Color = ColorSequence.new(tint)
		haze.Width0, haze.Width1 = 0.9, 1.5
		haze.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.45, 1 - (0.3 + 0.3 * power) * calm),
			NumberSequenceKeypoint.new(1, 1),
		})
		for _, beam in edges do
			beam.Enabled = now < s.whole and level > 0.5
		end
		light(now < s.whole)
		motes.Rate = calm * (8 + 14 * power)
		motes.Color = ColorSequence.new(tint)

		-- the broken ring round the sword arm
		if arm and arm:IsA("BasePart") then
			local shown = level > 0.02 and not first and arm.LocalTransparencyModifier < 0.5
			if shown and #ring == 0 then
				for i = 1, Panes.COUNT do
					local part, size = Panes.one(i, "Slash")
					if part then
						part.Parent = handle
						ring[i] = { part = part, size = size }
					end
				end
			end
			local seat = arm.CFrame
				* CFrame.new(0, -0.35, 0)
				* CFrame.Angles(math.rad(90), 0, 0)
				* CFrame.Angles(0, 0, clock * 0.8)
			local gap = 1 + 0.35 * (1 - math.clamp(power, 0, 1)) + s.kick * 0.5
			local wide = 0.86
			if fan > 0.01 then -- a block: the ring opens to a half sun that stands before the body
				seat = seat:Lerp(body * CFrame.new(0, -0.4, -2.1), fan)
				wide += (SUN * (1 + s.kick * 0.25) - wide) * fan
				gap = wide / RING.X * (1 + (gap - 1) * (1 - fan))
			end
			for i, pane in ring do
				if shown then
					local middle = Panes.middle(i, RING) * gap
					pane.part.CFrame = seat * CFrame.new(middle + Vector3.new(0, 0, math.sin(clock + i * 2) * 0.08))
					pane.part.Size = pane.size * Vector3.new(wide, wide, 1.5) * level
				end
				pane.part.LocalTransparencyModifier = if shown then 0 else 1
			end
		end
	end
	function worn.drop()
		if model.Parent then
			light(false)
		end
		for _, pane in ring do
			pane.part:Destroy()
		end
		for _, things in { { foot, tip, edge, haze } :: { Instance }, extra } do
			for _, thing in things do
				thing:Destroy()
			end
		end
	end
	return worn
end

return Shards
