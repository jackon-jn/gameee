--!strict
-- The blocks of the soul sword and the Sun Spear (packs bring their own). Kingsguard: the blades of five dead kings rise
-- out of the ground before the wielder, and the struck one passes the blow on to the others. Hourglass Ward: a giant
-- hourglass whose sand runs while it is held; a blow makes the sand leap, a parry turns the glass over. Made of the
-- uploaded pieces of the weapons themselves, so it also shows where painted effects are switched off.
-- Cosmetic and local; Systems/Combat calls it for every character in view (spec: docs/anims/block.md).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Client = script.Parent.Parent
local Feel = require(Client.Feel)
local Kit = require(Client.FireballFx.Kit)
local ViewAngle = require(Client.ViewAngle)
local WeaponModels = require(Client.WeaponModels)
local SandBolt = require(script.Parent.SandBolt)
local SoulKit = require(script.Parent.SoulKit)

local Blocks = {}

local rad = math.rad
local UP = Vector3.yAxis
local GLOW, TEAL, INK = SoulKit.GLOW, SoulKit.TEAL, SoulKit.INK
local SAND, CORE = SandBolt.SAND, SandBolt.CORE
local GLASS = Color3.fromRGB(255, 236, 205)
local LEAST = 0.3 -- seconds a tapped guard stays up
local GONE = 0.9 -- seconds until a broken guard is gone

type Piece = {
	part: BasePart,
	size: Vector3,
	home: CFrame, -- in the weapon's own space, grip at the origin, blade up
	veil: number,
}
type Rig = {
	id: string,
	char: Model,
	root: BasePart,
	mine: boolean,
	raised: number,
	level: number, -- 0 down, 1 up
	struck: number, -- when a blow last landed
	force: number, -- 1 for a blow, -1.6 for a parry
	broken: number?,
	frame: CFrame, -- on the ground before the wielder, -Z to the foe
	pieces: { Piece },
	step: (dt: number, now: number, near: boolean) -> (),
	free: () -> (),
}
local rigs: { [Model]: Rig } = {}
local loop: RBXScriptConnection?

local function amount(count: number, scale: number): number
	return math.max(math.round(count * scale), 1)
end

-- The pieces of a weapon as loose, anchored parts. None while the model is not loaded.
local function loose(id: string, only: { [string]: boolean }): { [string]: Piece }
	local host = Kit.part("Ward")
	host.CFrame = CFrame.identity
	local look = WeaponModels.attach(id, host, CFrame.identity, Kit.folder(), only)
	local pieces: { [string]: Piece } = {}
	if look then
		for _, part in look:GetChildren() do
			local weld = part:FindFirstChildOfClass("Weld")
			if part:IsA("BasePart") and weld then
				pieces[part.Name] = { part = part, size = part.Size, home = weld.C0, veil = part.Transparency }
				weld:Destroy()
				part.Anchored, part.CastShadow, part.Transparency = true, false, 1
				part.Parent = Kit.folder()
			end
		end
		look:Destroy()
	end
	host:Destroy()
	return pieces
end

-- Shows a piece at `frame` (the grip), `scale` times its size and `clear` see-through on top of its own veil.
local function put(piece: Piece, frame: CFrame, scale: number, clear: number)
	piece.part.Size = piece.size * scale
	piece.part.CFrame = frame * (piece.home.Rotation + piece.home.Position * scale)
	piece.part.Transparency = 1 - (1 - piece.veil) * (1 - math.clamp(clear, 0, 1))
end

-- How far a struck thing `late` seconds after the blow has given way: quick back, then it trembles to rest.
local function shiver(late: number): number
	return if late < 0 then 0 else math.sin(late * 24) * math.exp(-7 * late)
end

-- Up with a small overshoot.
local function spring(k: number): number
	local left = 1 - math.clamp(k, 0, 1)
	return 1 - left * left * (1 - 1.9 * (1 - left))
end

-- Kingsguard -----------------------------------------------------------------------------------------------------------

local KINGS = 5
local STAND = { 0, 1, -1, 2, -2 } -- places from the middle, in the order in which they rise
local ROUND, ROUND_NEAR = 34, 25 -- degrees between two of them; the second in first person, where they must fit the view
local LEAN = 11 -- degrees that each place leans further out: together they are a crown
local AWAY = 4.2 -- studs before the wielder

local function kings(rig: Rig)
	local guard: { { blade: { Piece }, place: number, rise: number, out: boolean } } = {}
	for i = 1, KINGS do
		local pieces = loose("SoulSword", { Blade = true, Hilt = true })
		local blade = {}
		for _, piece in pieces do
			table.insert(blade, piece)
			table.insert(rig.pieces, piece)
		end
		guard[i] = { blade = blade, place = STAND[i], rise = 0.035 * (i - 1), out = false }
	end
	function rig.step(_dt, now, near)
		local since, hit = now - rig.raised, now - rig.struck
		local round = if near then ROUND_NEAR else ROUND
		for _, king in guard do
			local far = math.abs(king.place)
			local up = spring((since - king.rise) / 0.2)
			if not rig.broken then
				up = math.min(up, rig.level * 1.4)
			end
			local wave = rig.force * shiver(hit - far * 0.045) * math.exp(-0.35 * far)
			local scale = (if near then 0.85 else 1.55) * (1 - 0.09 * far)
			local deep = 6.4 * scale * (1 - up) + 0.9 * scale
			-- a parry: all of them lunge at the foe and come back
			local lunge = if rig.force < 0 then 1.7 * math.exp(-9 * hit) * math.min(hit * 30, 1) else 0
			local clear = if near then 0.4 else 0.05
			local frame = rig.frame
				* CFrame.Angles(0, rad(-round * king.place), 0)
				* CFrame.new(0, -deep, -(AWAY - 0.25 * far + lunge))
				* CFrame.Angles(rad(-6) + 0.32 * wave, 0, rad(-LEAN * king.place))
			local broken = rig.broken
			if broken then
				local fall = math.max(now - broken - 0.03 * far, 0)
				frame *= CFrame.new(king.place * 1.6 * fall, 2.2 * fall - 9 * fall * fall, 3 * fall) * CFrame.Angles(
					5 * fall,
					king.place * 2 * fall,
					-king.place * 2.4 * fall
				)
				clear += fall / 0.55
			end
			for _, piece in king.blade do
				put(piece, frame, scale, if up <= 0.02 then 1 else clear)
			end
			if not king.out and since > king.rise then -- the ground lets it out
				king.out = true
				local hole = (rig.frame * CFrame.Angles(0, rad(-round * king.place), 0) * CFrame.new(0, 0.2, -AWAY)).Position
				Kit.burst(SoulKit.INKBURST, CFrame.new(hole), INK, if near then 0.25 else 0.5, 2)
				Kit.shoot(SoulKit.LINES, Kit.facing(hole, UP), GLOW, 3, 8, 18)
			end
		end
	end
end

local function soulHit(rig: Rig, kind: string, scale: number, near: boolean)
	local root = rig.root
	local look = rig.frame.LookVector
	local at = rig.frame.Position + look * (AWAY + 0.6) + UP * (if near then 2.6 else 4.4)
	local small = if near then 0.5 else 1
	if kind == "guardBreak" then
		Kit.burst(SoulKit.INKBURST, CFrame.new(at), INK, 1.1 * small, amount(6, scale))
		Kit.shoot(SoulKit.LINES, Kit.facing(at, -look), GLOW, amount(26, scale), 18, 46)
		for i = 1, 3 do -- the kings leave
			local from, side = at + rig.frame.RightVector * (i - 2) * 2.2, rig.frame.RightVector * (i - 2) * 3
			SoulKit.wisp(TEAL, 0.8 * small, 0.7 + 0.1 * i, function(k)
				return from + side * k + UP * (6 * k * k) + look * math.sin(k * 7 + i) * 0.6
			end)
		end
		Kit.play("soul_slam", root, { volume = 1, pitch = 0.8 })
		Kit.play("soul_wail", root, { volume = 0.6, pitch = 0.85 })
		Kit.play("soul_thump", root, { volume = 1.1, pitch = 0.85 })
		return
	end
	local parry = kind == "parry"
	Kit.burst(SoulKit.STAR, CFrame.new(at), GLOW, (if parry then 0.95 else 0.5) * small, 1)
	Kit.shoot(SoulKit.LINES, Kit.facing(at, look + UP * 0.5), GLOW, amount(if parry then 22 else 10, scale), 16, 44)
	Kit.play("soul_block", root, { volume = if parry then 1.25 else 1, pitch = if parry then 1.2 else 0.95 })
	Kit.play("soul_thump", root, { volume = if parry then 0.8 else 0.5, pitch = 1 })
	if not parry then
		return
	end
	Kit.shape("ring", {
		cframe = CFrame.lookAlong(at, look) * CFrame.Angles(rad(90), 0, 0),
		from = Vector3.new(2, 0.4, 2) * small,
		to = Vector3.new(11, 0.1, 11) * small,
		color = GLOW,
		life = 0.26,
		alpha = { 0.15, 0.4, 1 },
	})
	Kit.flash(at, GLOW, 14)
	for i = -1, 1, 2 do -- two souls go for the foe
		SoulKit.wisp(TEAL, 0.75 * small, 0.42, function(k)
			return at + look * 9 * k + rig.frame.RightVector * i * 2.4 * math.sin(k * math.pi) + UP * 0.8 * k
		end)
	end
	Kit.play("soul_breath", root, { volume = 0.6, pitch = 1 })
end

-- Hourglass Ward -------------------------------------------------------------------------------------------------------

local TALL = 9 -- studs of the glass
local WAIST = 3.132 -- height of its narrowest point on the staff
local RUN = 4 -- seconds until its sand is through
local FLIP = 0.4 -- seconds to turn over
local SHARDS = 12
local STREAM: Kit.Spec = table.clone(SandBolt.GRAIN) -- the sand that winds round it
STREAM.size, STREAM.life, STREAM.speed = { 0.17, 0.13, 0.04 }, { 0.25, 0.42 }, { 0.2, 1.5 }
STREAM.accel = Vector3.new(0, -4, 0)

local function hourglass(rig: Rig)
	local pieces =
		loose("SunSpear", { Glass = true, Heap = true, Pool = true, Ring = true, SwirlLow = true, SwirlHigh = true })
	local glass, heap, pool, ring = pieces.Glass, pieces.Heap, pieces.Pool, pieces.Ring
	for _, piece in pieces do
		table.insert(rig.pieces, piece)
	end
	if glass then
		glass.veil = 0.5 -- so large it needs a clearer edge than on the staff
	end
	local streams: { Kit.Unit } = {}
	for i = 1, 2 do
		streams[i] = Kit.stream(STREAM, rig.frame, SAND, if rig.mine and ViewAngle.first() then 0.6 else 1, 28)
	end
	local shards: { { part: BasePart, from: CFrame, fly: Vector3, spin: Vector3 } } = {}
	local spent, turned = 0, 1 -- share of the sand that is through; of the running turn
	local parried = 0
	function rig.free()
		for _, stream in streams do
			Kit.finish(stream)
		end
		for _, shard in shards do
			shard.part:Destroy()
		end
	end
	function rig.step(dt, now, near)
		if not (glass and heap and pool and ring) then
			return
		end
		local since, hit = now - rig.raised, now - rig.struck
		local whole = if near then 0.4 else 1
		local scale = TALL / glass.size.Y * whole
		local up = if rig.broken then 1 else math.min(spring(since / 0.24), rig.level * 1.2)
		local wave = rig.force * shiver(hit)
		if turned >= 1 and (spent >= 1 or (rig.force < 0 and parried ~= rig.struck)) then
			turned, parried = 0, rig.struck
			spent = 1 - spent
		end
		turned = math.min(turned + dt / FLIP, 1)
		if turned >= 1 then
			spent = math.min(spent + dt / RUN, 1)
		end
		local soft = turned * turned * (3 - 2 * turned)
		local middle = rig.frame
			* CFrame.new(
				0,
				(if near then 1.7 else 4.6) * up + 0.1 * math.sin(now * 2),
				-(AWAY + (if near then 0.6 else 0))
			)
			* CFrame.Angles(0.16 * wave, now * 0.5 + 5 * (1 - up), 0)
		local over = middle * CFrame.Angles(0, 0, math.pi * (soft - 1))
		local grip = CFrame.new(0, -WAIST * scale, 0)
		local broken = rig.broken
		local clear = (1 - math.clamp(up * 1.5, 0, 1)) + (if near then 0.15 else 0)
		put(glass, over * grip, scale * up, if broken then 1 else clear)

		-- the sand: the lower heap grows by what the upper pool loses, and leaps when the glass is struck
		local leap = 0.25 * math.abs(wave)
		for i, piece in { heap, pool } do
			local full = math.clamp((if i == 1 then 0.25 + 0.75 * spent else 1 - 0.85 * spent) + leap, 0.05, 1.15)
			local tall = piece.size.Y * scale * up
			local side = over * grip * (piece.home.Rotation + piece.home.Position * scale)
			local fall = if broken then now - broken else 0
			piece.part.Size = Vector3.new(piece.size.X * scale, tall * full, piece.size.Z * scale)
				* Vector3.new(1 + 2.5 * fall, 1 - math.min(fall, 0.8), 1 + 2.5 * fall)
			piece.part.CFrame = side * CFrame.new(0, -tall * (1 - full) / 2, 0) - UP * 12 * fall * fall
			piece.part.Transparency = 1 - (1 - piece.veil) * (1 - math.clamp(clear + fall * 2, 0, 1))
		end

		-- the ring at its waist is thrown wide by a blow
		local wide = 1 + 0.5 * math.exp(-6 * hit) * math.min(hit * 25, 1)
		put(
			ring,
			middle * CFrame.Angles(0, now * 1.6, 0) * grip,
			scale * up,
			if broken then clear + (now - broken) * 3 else clear
		)
		ring.part.Size *= Vector3.new(wide, 1, wide)
		for i, name in { "SwirlLow", "SwirlHigh" } do
			local swirl = pieces[name]
			if swirl then
				local turn = middle * CFrame.Angles(0, -now * (3 + i), 0) * grip
				put(swirl, turn, scale * up, if broken then 1 else clear + 0.15)
			end
		end
		for i, stream in streams do
			local k = (now * 0.7 + i * 0.5) % 1
			local round = now * 7 + i * math.pi
			local radius = (1.8 + 0.7 * math.abs(k * 2 - 1)) * whole
			stream.attachment.WorldPosition = (middle * CFrame.new(
				math.cos(round) * radius,
				(k - 0.5) * TALL * whole,
				math.sin(round) * radius
			)).Position
			stream.rate = if broken then 0 else 28 * rig.level
		end

		if broken and #shards == 0 then
			for i = 1, SHARDS do
				local part = Instance.new("WedgePart")
				part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow =
					true, false, false, false, false
				part.Material, part.Color, part.Transparency = Enum.Material.Glass, GLASS, 0.35
				part.Size = Vector3.new(0.08, 0.5 + math.random() * 0.9, 0.3 + math.random() * 0.6) * whole
				local round = i / SHARDS * math.pi * 2
				local out = Vector3.new(math.cos(round), 0, math.sin(round))
				local from = middle * CFrame.new(out * whole + UP * (math.random() - 0.5) * TALL * 0.8 * whole)
				part.CFrame = from * CFrame.Angles(round, round * 2, 0)
				part.Parent = Kit.folder()
				shards[i] = {
					part = part,
					from = part.CFrame,
					fly = middle:VectorToWorldSpace(out) * (5 + math.random() * 7) + UP * (4 + math.random() * 7),
					spin = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 18,
				}
			end
		elseif broken then
			local fall = now - broken
			for _, shard in shards do
				local spin = shard.spin * fall
				shard.part.CFrame = (shard.from.Rotation * CFrame.Angles(spin.X, spin.Y, spin.Z))
					+ (shard.from.Position + shard.fly * fall - UP * 26 * fall * fall)
				shard.part.Transparency = 0.35 + 0.65 * math.clamp(fall / GONE, 0, 1) ^ 3
			end
		end
	end
	Kit.burst(SoulKit.PUFF, rig.frame * CFrame.new(0, 0.4, -AWAY), SAND, 0.6, 3)
	Kit.burst(SandBolt.SPRAY, Kit.facing((rig.frame * CFrame.new(0, 0.3, -AWAY)).Position, UP), SAND, 0.7, 12)
end

local function sandHit(rig: Rig, kind: string, scale: number, near: boolean)
	local root = rig.root
	local look = rig.frame.LookVector
	local small = if near then 0.5 else 1
	local at = rig.frame.Position + look * (AWAY + 1.4 * small) + UP * (if near then 1.8 else 4.6)
	if kind == "guardBreak" then
		Kit.burst(SandBolt.SPRAY, Kit.facing(at, UP), SAND, 1.2 * small, amount(46, scale))
		Kit.burst(SoulKit.PUFF, CFrame.new(at), SAND, 0.9 * small, amount(6, scale))
		Kit.play("sand_glass", root)
		Kit.play("sand_rumble", root, { volume = 0.8, pitch = 1.1 })
		Kit.play("soul_thump", root, { volume = 1.1, pitch = 0.9 })
		return
	end
	local parry = kind == "parry"
	Kit.burst(SandBolt.SPRAY, Kit.facing(at, look + UP * 0.6), SAND, small, amount(if parry then 34 else 14, scale))
	Kit.burst(SoulKit.STAR, CFrame.new(at), CORE, (if parry then 0.9 else 0.45) * small, 1)
	Kit.play("sand_hit", root, { volume = if parry then 1.2 else 1, pitch = if parry then 0.9 else 1 })
	Kit.play("soul_thump", root, { volume = if parry then 0.8 else 0.5, pitch = 1.1 })
	if not parry then
		return
	end
	Kit.shape("ring", {
		cframe = CFrame.lookAlong(at, look) * CFrame.Angles(rad(90), 0, 0),
		from = Vector3.new(2, 0.4, 2) * small,
		to = Vector3.new(12, 0.1, 12) * small,
		color = CORE,
		life = 0.28,
		alpha = { 0.15, 0.4, 1 },
	})
	Kit.shoot(SoulKit.LINES, Kit.facing(at, look), CORE, amount(18, scale), 24, 58)
	Kit.burst(SoulKit.PUFF, CFrame.new(at + look), SAND, 0.7 * small, amount(4, scale))
	Kit.flash(at, CORE, 14)
	Kit.play("sand_strike", root, { volume = 1, pitch = 1.1 })
end

-- Both -----------------------------------------------------------------------------------------------------------------

local WARDS = {
	SoulSword = { build = kings, hit = soulHit },
	SunSpear = { build = hourglass, hit = sandHit },
}

-- Before the feet, facing where the body stands (the torso is twisted while it blocks) or where the eyes look.
local function frameOf(root: BasePart, near: boolean): CFrame
	local look = if near then workspace.CurrentCamera.CFrame.LookVector else root.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	return CFrame.lookAlong(root.Position - UP * 3, if flat.Magnitude > 0.05 then flat.Unit else Vector3.zAxis)
end

local function drop(rig: Rig)
	rigs[rig.char] = nil
	rig.free()
	for _, piece in rig.pieces do
		piece.part:Destroy()
	end
end

local function step(dt: number)
	local now = os.clock()
	for char, rig in rigs do
		local broken = rig.broken
		local up = not broken and (char:GetAttribute("Blocking") == true or now - rig.raised < LEAST)
		rig.level += ((if up then 1 else 0) - rig.level) * (1 - math.exp(-(if up then 24 else 14) * dt))
		local over = if broken then now - broken > GONE else not up and rig.level < 0.04
		if over or not (char:IsDescendantOf(workspace) and rig.root.Parent) then
			drop(rig)
		else
			local near = rig.mine and ViewAngle.first()
			if not broken then -- a broken guard stays where it broke
				rig.frame = frameOf(rig.root, near)
			end
			rig.step(dt, now, near)
		end
	end
	if loop and not next(rigs) then
		loop:Disconnect()
		loop = nil
	end
end

local function rigOf(id: string, char: Model, root: BasePart): Rig?
	local known = rigs[char]
	if known and known.id == id and not known.broken then
		return known
	end
	local ward = WARDS[id]
	if known then
		drop(known)
	end
	if not ward then
		return nil
	end
	local mine = Players.LocalPlayer.Character == char
	local rig: Rig = {
		id = id,
		char = char,
		root = root,
		mine = mine,
		raised = os.clock(),
		level = 0,
		struck = -10,
		force = 1,
		frame = frameOf(root, mine and ViewAngle.first()),
		pieces = {},
		step = function() end,
		free = function() end,
	}
	ward.build(rig)
	rigs[char] = rig
	loop = loop or RunService.PreRender:Connect(step)
	return rig
end

-- An enemy's blow met this character's guard: "blockHit", "parry" or "guardBreak".
function Blocks.hit(id: string, char: Model, root: BasePart, outcome: string, scale: number)
	local rig = rigOf(id, char, root)
	if not rig then
		return
	end
	rig.struck, rig.force = os.clock(), if outcome == "parry" then -1.6 else 1
	if outcome == "guardBreak" then
		rig.broken = rig.struck
	end
	WARDS[id].hit(rig, outcome, scale, rig.mine and ViewAngle.first())
	if rig.mine then
		Feel.shake(if outcome == "guardBreak" then 0.45 elseif outcome == "parry" then 0.3 else 0.15)
	end
end

-- The guard goes up.
function Blocks.raise(id: string, char: Model, root: BasePart)
	local rig = rigOf(id, char, root)
	if not rig then -- a pack that shows its block in another way
		Kit.play("cloth", root, { volume = 0.45, pitch = 1.15 })
		return
	end
	rig.raised = math.max(rig.raised, os.clock() - (if rig.level > 0.5 then 1 else 0))
	if id == "SoulSword" then
		Kit.play("soul_breath", root, { volume = 0.5, pitch = 0.8 })
		Kit.play("soul_hit", root, { volume = 0.35, pitch = 0.75 })
	else
		Kit.play("sand_gust", root, { volume = 0.45, pitch = 1.1 })
		Kit.play("sand_hiss", root, { volume = 0.6, pitch = 0.9 })
	end
end

return Blocks
