--!strict
-- The look of the recipe-tree weapons (Shared.WeaponStyles): slashes, stabs and hits made of painted light (Sheets) with
-- a few sparks, wisps and flames. Low tiers are one clean crescent; each tier band adds layers up to the legendary.
-- Every slash wears its weapon's myth (Skins): a wing streams off the blade, a serpent chases it. It grows with each blow
-- of the combo, and the last blow lets it loose (Powers.finisher).
-- Cosmetic and local: Systems/Combat calls prepare when a styled weapon is in hand, swing at each attack, hit at each hit.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local SlashPath = require(ReplicatedStorage.Shared.SlashPath)
local WeaponAnims = require(ReplicatedStorage.Shared.WeaponAnims)
local WeaponStyles = require(ReplicatedStorage.Shared.WeaponStyles)

local Kit = require(script.Parent.FireballFx.Kit)
local Beasts = require(script.Beasts)
local Blocks = require(script.Blocks)
local Powers = require(script.Powers)
local Skins = require(script.Skins)
local Spirits = require(script.Spirits)
local Strokes = require(script.Strokes)

local WeaponFx = {}

local arc, stab, burst, amount = Strokes.arc, Strokes.stab, Strokes.burst, Strokes.amount
local EMBER, WISP, CORE = Strokes.EMBER, Strokes.WISP, Strokes.CORE
function WeaponFx.prepare(id: string)
	Strokes.prepare(id)
	Spirits.prepare(id)
end
WeaponFx.block = Blocks
WeaponFx.ready = Strokes.ready -- the painted effects can be drawn (else the caller keeps its plain trails)

local rad = math.rad

-- By band (1 clean .. 4 legendary)
local LIFE = { 0.42, 0.5, 0.6, 0.72 } -- seconds a slash lives
local REACH = { 1.2, 1.3, 1.45, 1.7 } -- slash radius over the blade tip's own
local WIDTH = { 0.34, 0.44, 0.52, 0.6 } -- crescent thickness over its radius
local SWEEP = { 150, 180, 215, 250 } -- degrees, at least

local cut: { [Model]: { dir: Vector3, normal: Vector3 } } = setmetatable({}, { __mode = "k" }) :: any -- the last swing, for hits
local paths: { [WeaponAnims.Clip]: { SlashPath.Path } } = {} -- a clip has one weapon

local function pathsOf(id: string, clip: WeaponAnims.Clip): { SlashPath.Path }
	local known = paths[clip]
	if known then
		return known
	end
	local list: { SlashPath.Path } = {}
	paths[clip] = list
	local set, reach = WeaponAnims.SETS[id], WeaponStyles.DATA[id].reach
	for _, stroke in SlashPath.strokes(clip) do
		local wrist = if stroke.side == 1 then set.wrist else set.leftWrist
		local path = SlashPath.read(clip, reach, stroke, wrist)
		if path then
			table.insert(list, path)
		end
	end
	return list
end

-- `share` (0..1) is how far the combo has come: the myth grows with it.
local function drawArc(root: BasePart, id: string, path: SlashPath.Path, heavy: boolean, scale: number, share: number)
	local style = WeaponStyles.DATA[id]
	local band = WeaponStyles.band(style.tier)
	local radius = path.radius * REACH[band] * (if heavy then 1.12 else 1)
	local sweep = math.max(path.sweep + rad(35), rad(SWEEP[band]))
	if heavy and band >= 3 then
		sweep = rad(330)
	end
	sweep = math.min(sweep, rad(345))
	-- A slash that comes round behind the wielder passes the camera and fills the screen: none reaches that far, and
	-- an upright one (a somersault's middle is behind the back) opens ahead instead.
	radius = math.min(radius, 10)
	local aim = path.frame
	if math.abs(aim.ZVector.Y) < 0.75 then
		radius, sweep = math.min(radius, 8), math.min(sweep, rad(175))
		if aim.XVector.Z > -0.2 then
			local ahead = aim:VectorToObjectSpace(Vector3.new(0, 0, -1))
			aim *= CFrame.Angles(0, 0, math.atan2(ahead.Y, ahead.X))
		end
		if math.abs(aim.ZVector.X) > 0.85 then -- straight up and down is only a line to the camera behind: lean it
			aim = CFrame.Angles(0, 0, rad(28)) * aim
		end
	end
	if sweep > rad(240) then -- it comes all the way round, so it passes under the camera: closer in
		radius = math.min(radius, 7)
	end
	local head = math.clamp(path.to - path.from, 0.12, 0.2)
	local life, width = LIFE[band] * (if heavy then 1.2 else 1), WIDTH[band]
	local function frame(): CFrame
		return root.CFrame * aim
	end
	local fly = if heavy and band >= 3 then root.CFrame.LookVector * (6 + band * 3) else nil
	local base: Strokes.Arc = { radius = radius, sweep = sweep, width = width, head = head, life = life, fly = fly }
	local function with(changes: any): Strokes.Arc
		local out: any = table.clone(base)
		for key, value in changes do
			out[key] = value
		end
		return out
	end
	arc(id, "body", frame, base)
	Strokes.skin(id, frame, {
		radius = radius * (1 + 0.14 * share),
		sweep = sweep,
		head = head * 1.15,
		life = life * 1.3,
		wide = 0.7 + 0.3 * share,
		strength = 0.55 + 0.45 * share,
		fly = fly,
		grow = 0.12,
	})
	if band >= 2 then -- thin threads of light outside it
		arc(
			id,
			"strands",
			frame,
			with({
				radius = radius * 1.2,
				sweep = math.min(sweep + rad(40), rad(350)),
				width = 0.3,
				delay = 0.02,
				grow = 0.14,
				tilt = CFrame.Angles(rad(-5), rad(4), 0),
			})
		)
	end
	if heavy and band >= 3 then -- the finisher crosses itself
		arc(id, "body", frame, with({ delay = 0.07, width = width * 0.8, tilt = CFrame.Angles(rad(55), 0, 0) }))
	end
	if band >= 4 then
		arc(
			id,
			"body",
			frame,
			with({
				radius = radius * 1.2,
				width = width * 0.3,
				delay = 0.09,
				tilt = CFrame.Angles(rad(-14), rad(-6), rad(14)),
				grow = 0.2,
			})
		)
	end

	-- sparks thrown off the head while it moves, flames and wisps left along the arc
	local born, seed = os.clock(), 0
	local connection: RBXScriptConnection
	connection = RunService.PreRender:Connect(function(dt: number)
		local t = os.clock() - born
		if t > head * 1.3 or not root.Parent then
			connection:Disconnect()
			return
		end
		local at = SlashPath.ends(t, head, life)
		local angle = (at - 0.5) * sweep
		local place = frame() * CFrame.Angles(0, 0, angle) * CFrame.new(radius * 0.92, 0, 0)
		seed += dt * 60 * band * scale
		local count = math.floor(seed)
		seed -= count
		if count > 0 then
			Kit.shoot(EMBER, place * CFrame.Angles(0, 0, rad(-25)), style.glow, count, 8, 18 + band * 8)
			if band >= 3 then
				Kit.burst(WISP, place, style.deep:Lerp(style.glow, 0.4), 0.5 + band * 0.15, 1)
			end
		end
	end)
	local middle = (frame() * CFrame.new(radius * 0.7, 0, 0)).Position
	Kit.flash(middle, style.glow, 7 + band)
end

local function drawStab(
	root: BasePart,
	id: string,
	path: SlashPath.Path,
	heavy: boolean,
	scale: number,
	share: number,
	many: boolean
)
	local style = WeaponStyles.DATA[id]
	local band = WeaponStyles.band(style.tier)
	local frame = root.CFrame * path.frame
	local dir = frame.LookVector
	local head = math.clamp(path.to - path.from, 0.08, 0.14)
	local length = path.radius * (1.35 + band * 0.25) * (if heavy then 1.25 else 1)
	local life = LIFE[band] * 0.85
	stab(id, frame.Position, dir, length, 1.7 + band * 0.5, head, life, 0)
	local beast = Beasts.OF[id]
	if beast and beast.beast == "bird" then
		if heavy or not many then -- the thrust is the bird itself; a flurry stays its talons
			Powers.dart(id, frame.Position + dir, dir, length, 4 + band * 1.6 * share, life * 1.3)
		end
	elseif Skins.OF[id] then
		local thick = (2 + band * 0.7) * (0.7 + 0.3 * share) * (if heavy then 1.3 else 1)
		Strokes.lance(id, frame.Position, dir, length * 1.1, thick, head * 1.4, life * 1.3, 0.55 + 0.45 * share)
	end
	for i = 1, band do -- thin strokes beside it
		local around = CFrame.Angles(0, 0, i * 2.4 + math.random())
			* CFrame.new(0.35 + band * 0.18, 0, -length * 0.12 * i)
		stab(
			id,
			(frame * around).Position,
			dir,
			length * (0.75 - i * 0.07),
			0.35 + band * 0.06,
			head,
			life * 0.8,
			0.02 * i
		)
	end
	local tip = frame.Position + dir * length * 0.62
	if band >= 2 then -- the air breaks open round the point
		burst(id, tip, CFrame.lookAt(tip, tip + dir), 1.2 + band * 0.7, life * 0.7, head * 0.6)
	end
	for i = 1, math.max(band - 1, 1) do
		local ring = CFrame.lookAt(frame.Position + dir * length * (0.25 + i * 0.2), frame.Position + dir * length)
		arc(id, "strands", function()
			return ring
		end, {
			radius = 1.3 + i * 0.6,
			sweep = rad(320),
			width = 0.5,
			head = 0.14,
			life = life * 0.8,
			delay = 0.03 * i,
			grow = 0.6,
			tilt = CFrame.Angles(0, 0, i * 2),
		})
	end
	Kit.shoot(
		EMBER,
		CFrame.lookAt(tip, tip + dir) * CFrame.Angles(rad(-90), 0, 0),
		style.glow,
		amount(4 * band, scale),
		14,
		26 + band * 8
	)
	Kit.flash(tip, style.glow, 6 + band * 3)
end

-- The bow lets go: light breaks open round the arrow and streaks along it.
local function drawShot(root: BasePart, id: string, heavy: boolean, scale: number)
	local style = WeaponStyles.DATA[id]
	local band = WeaponStyles.band(style.tier)
	local dir = root.CFrame.LookVector
	local at = root.Position + dir * 2.4 + Vector3.new(0, 0.9, 0)
	local size = if heavy then 1.5 else 1
	stab(id, at - dir, dir, 7 * size, (0.8 + band * 0.25) * size, 0.08, 0.3, 0)
	burst(id, at + dir, CFrame.lookAt(at + dir, at + dir * 2), (1.2 + band * 0.4) * size, 0.34, 0)
	local muzzle = CFrame.fromMatrix(at + dir * 1.2, root.CFrame.RightVector, Vector3.yAxis)
	Strokes.skin(id, function() -- the shot goes through its own myth: a sun, a wheel of runes, a crown of leaves
		return muzzle
	end, {
		radius = (1.7 + band * 0.4) * size,
		sweep = rad(345),
		head = 0.1,
		life = 0.5,
		grow = 0.35,
		run = 0.12,
		lean = 0.2,
	})
	if heavy and Beasts.OF[id] then -- a sun crow flies in the great arrow
		Powers.dart(id, at, dir, 34, 9, 0.7)
	end
	for i = 1, if heavy then band else 1 do
		local ring = CFrame.lookAt(at + dir * i * 1.8, at + dir * 40)
		arc(id, "strands", function()
			return ring
		end, {
			radius = (1 + i * 0.35) * size,
			sweep = rad(330),
			width = 0.4,
			head = 0.12,
			life = 0.36,
			delay = 0.03 * i,
			grow = 0.5,
			tilt = CFrame.Angles(0, 0, i * 2),
		})
	end
	Kit.shoot(
		EMBER,
		CFrame.lookAt(at, at + dir) * CFrame.Angles(rad(-90), 0, 0),
		style.glow,
		amount(3 * band, scale),
		14,
		34
	)
	Kit.flash(at, style.glow, 6 + band * 2)
end

-- One attack: draws each of its slashes, stabs or shots when that hand's blade starts to move. `clip` is nil for bare
-- hands (`step` picks the fist, 0 = the lunge).
function WeaponFx.swing(char: Model, id: string, step: number, heavy: boolean, clip: WeaponAnims.Clip?, scale: number)
	local root = char:FindFirstChild("HumanoidRootPart")
	if not (WeaponFx.ready(id) and root and root:IsA("BasePart")) then
		return
	end
	if clip and clip.shape == "shot" then
		for _, stroke in SlashPath.strokes(clip) do
			task.delay(stroke.from, function()
				if char.Parent then
					cut[char] = { dir = root.CFrame.LookVector, normal = root.CFrame.RightVector }
					drawShot(root, id, heavy, scale)
				end
			end)
		end
		return
	end
	local share = if heavy then 1 else math.clamp(step / #WeaponStyles.DATA[id].moves, 0, 0.8)
	local list: { SlashPath.Path } = {}
	if clip then
		list = pathsOf(id, clip)
	else
		local side = if step == 1 then -0.7 else 0.7
		local start = if step == 0 then 0.36 else 0.08
		list[1] = SlashPath.thrust(Vector3.new(side, 0.6, -1), Vector3.new(side * 0.2, 0.6, -4.2), start, start + 0.1)
	end
	for i, swing in list do
		task.delay(math.max(swing.from - 0.02, 0), function()
			if not char.Parent then
				return
			end
			local frame = root.CFrame * swing.frame
			cut[char] = {
				dir = if swing.thrust then frame.LookVector else frame.UpVector,
				normal = if swing.thrust then frame.RightVector else -frame.LookVector,
			}
			local last = heavy and i == #list
			if swing.thrust then
				drawStab(root, id, swing, last, scale, share, #list > 2)
			else
				drawArc(root, id, swing, last, scale, share)
			end
			if last then
				Powers.finisher(char, root, id, swing, scale)
			end
		end)
	end
end

-- One hit at `at`: a cut in the swing's direction and an opening burst; higher bands add rings of light round the target,
-- a second cut, dark strokes, fire.
function WeaponFx.hit(attacker: Model, id: string, at: Vector3, heavy: boolean, scale: number)
	local style = WeaponStyles.DATA[id]
	if not (style and WeaponFx.ready(id)) then
		return
	end
	local band = WeaponStyles.band(style.tier)
	local loud = band + (if heavy then 1 else 0)
	local look = workspace.CurrentCamera.CFrame
	local swing = cut[attacker] or { dir = look.RightVector, normal = look.UpVector }
	-- a stab points into the screen: show its cut across the view instead
	local dir = swing.dir
	if math.abs(dir:Dot(look.LookVector)) > 0.75 then
		dir = (look.RightVector + look.UpVector * 0.5).Unit
	end
	local length = 4.5 + loud * 1.6
	local front = at + (look.Position - at).Unit * 1.4
	stab(id, front - dir * length / 2, dir, length, 0.7 + loud * 0.22, 0.07, 0.24 + band * 0.04, 0)
	burst(id, at, nil, 1.6 + loud * 0.75, 0.26 + band * 0.05, 0)
	if band >= 2 then
		local other = CFrame.fromAxisAngle(look.LookVector, rad(65)):VectorToWorldSpace(dir)
		stab(id, front - other * length * 0.36, other, length * 0.72, 0.6 + band * 0.12, 0.07, 0.3, 0.04)
	end
	for i = 1, band - 1 do -- light swirling round the struck body
		local turn = CFrame.Angles(rad(math.random(50, 130)), rad(math.random(-35, 35)), i * 2.1 + math.random())
		arc(id, if i % 2 == 1 then "strands" else "body", function()
			return CFrame.new(at) * turn
		end, {
			radius = 2 + loud * 0.45 + i * 0.35,
			sweep = rad(300),
			width = if i % 2 == 1 then 0.5 else 0.26,
			head = 0.16,
			life = 0.4 + band * 0.06,
			delay = 0.03 * i,
			grow = 0.35,
		})
	end
	if heavy and band >= 3 then
		burst(id, at, CFrame.new(at) * CFrame.Angles(rad(90), 0, 0), 5 + band * 1.2, 0.5, 0.05) -- a wave along the ground plane
	end
	Kit.burst(CORE, CFrame.new(at), style.glow, 0.7 + loud * 0.28, 1)
	Kit.burst(
		EMBER,
		CFrame.lookAt(at, at + dir) * CFrame.Angles(rad(-90), 0, 0),
		style.glow,
		1,
		amount(5 + loud * 4, scale)
	)
	Kit.burst(
		EMBER,
		CFrame.new(at) * CFrame.Angles(math.random() * 6, 0, math.random() * 6),
		style.glow,
		1,
		amount(2 + loud * 2, scale)
	)
	if band >= 2 then
		Kit.burst(WISP, CFrame.new(at), style.deep:Lerp(style.glow, 0.5), 0.8 + band * 0.2, amount(1 + band, scale))
	end
	Kit.flash(at, style.glow, 7 + loud)
end

WeaponFx.power = Powers.power
WeaponFx.reveal = Powers.reveal
WeaponFx.draw = Powers.draw

return WeaponFx
