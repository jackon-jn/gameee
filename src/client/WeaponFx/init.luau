--!strict
-- The look of the recipe-tree weapons (Shared.WeaponStyles): slashes, stabs and hits made of painted light (Sheets) with
-- a few sparks, wisps and flames. Low tiers are one clean crescent; each tier band adds layers up to the legendary.
-- Cosmetic and local: Systems/Combat calls prepare when a styled weapon is in hand, swing at each attack, hit at each hit.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local SlashPath = require(ReplicatedStorage.Shared.SlashPath)
local WeaponAnims = require(ReplicatedStorage.Shared.WeaponAnims)
local WeaponStyles = require(ReplicatedStorage.Shared.WeaponStyles)

local Kit = require(script.Parent.FireballFx.Kit)
local Sheets = require(script.Sheets)

local WeaponFx = {}

local rad = math.rad

-- By band (1 clean .. 4 legendary)
local LIFE = { 0.42, 0.5, 0.6, 0.72 } -- seconds a slash lives
local REACH = { 1.2, 1.3, 1.45, 1.7 } -- slash radius over the blade tip's own
local WIDTH = { 0.34, 0.44, 0.52, 0.6 } -- crescent thickness over its radius
local SWEEP = { 150, 180, 215, 250 } -- degrees, at least
local POOL: { { [Sheets.Kind]: number } } = {
	{ body = 2, stab = 3, rays = 1, strands = 1 },
	{ body = 4, stab = 4, rays = 2, strands = 1 },
	{ body = 5, stab = 5, rays = 2, strands = 3 },
	{ body = 6, stab = 6, rays = 3, strands = 4 },
}

-- Only soft round lights and mist: hard-edged sparks and stars read as triangles.
local EMBER: Kit.Spec = {
	texture = Kit.T.dot,
	size = { 0.2, 0.15, 0 },
	life = { 0.3, 0.75 },
	speed = { 8, 26 },
	spread = 26,
	drag = 4,
	accel = Vector3.new(0, 3, 0),
	emission = 1,
	brightness = 5,
	shades = { 0.75, 0.2, 0 },
	alpha = { 0, 0, 0.4 },
}
local WISP: Kit.Spec = {
	texture = Kit.T.smoke,
	size = { 0.9, 2.4 },
	life = { 0.35, 0.65 },
	speed = { 2, 6 },
	spread = 40,
	drag = 3,
	rot = { 0, 360 },
	rotSpeed = { -90, 90 },
	emission = 0.6,
	brightness = 1.2,
	shades = { 0.1, -0.3 },
	alpha = { 0.6, 0.8, 1 },
}
local CORE: Kit.Spec = {
	texture = Kit.T.dot,
	size = { 0.8, 2.2, 0.3 },
	life = { 0.12, 0.16 },
	speed = { 0, 0 },
	emission = 1,
	brightness = 4,
	shades = { 0.9, 0.4 },
	alpha = { 0.35, 0.55, 1 },
	zOffset = 1.5,
}

-- Sheets: a pool per weapon, made when it is first held -----------------------------------------------------------------

-- A step may return how far the sheet has faded (0..1).
type Step = (sheet: Sheets.Sheet, k: number, t: number) -> number?
type Playing = { sheet: Sheets.Sheet, born: number, life: number, step: Step }
type Pool = { folder: Folder, sheets: { [string]: { Sheets.Sheet } }, used: number, state: string } -- making, ready, failed

local KEPT = 4 -- weapons whose sheets stay in memory

local pools: { [string]: Pool } = {}
local playing: { Playing } = {}

local function dropOldest()
	local count, oldest = 0, nil :: string?
	for id, pool in pools do
		count += 1
		if pool.state ~= "making" and (not oldest or pool.used < pools[oldest].used) then
			oldest = id
		end
	end
	if count < KEPT or not oldest then
		return
	end
	local pool = pools[oldest]
	pools[oldest] = nil
	for i = #playing, 1, -1 do
		if playing[i].sheet.part.Parent == pool.folder then
			table.remove(playing, i)
		end
	end
	local all = {}
	for _, list in pool.sheets do
		table.move(list, 1, #list, #all + 1, all)
	end
	pool.folder:Destroy()
	Sheets.free(oldest, all)
end

-- Makes the sheets of weapon `id`; call it when the weapon comes into someone's hands.
function WeaponFx.prepare(id: string)
	local style = WeaponStyles.DATA[id]
	if not style then
		return
	elseif pools[id] then
		pools[id].used = os.clock()
		return
	end
	dropOldest()
	local folder = Instance.new("Folder")
	folder.Name = `WeaponFx_{id}`
	folder.Parent = workspace
	local pool: Pool = { folder = folder, sheets = {}, used = os.clock(), state = "making" }
	pools[id] = pool
	task.spawn(function()
		for kind: Sheets.Kind, count in POOL[WeaponStyles.band(style.tier)] :: any do
			pool.sheets[kind] = {}
			for _ = 1, count do
				local sheet = Sheets.new(id, kind, folder)
				if not sheet then
					pool.state = "failed" -- not allowed here: the plain trails stay on
					return
				end
				table.insert(pool.sheets[kind], sheet)
			end
		end
		pool.state = "ready"
	end)
end

-- The painted effects of weapon `id` can be drawn (else the caller keeps its plain trails).
function WeaponFx.ready(id: string): boolean
	return pools[id] ~= nil and pools[id].state == "ready"
end

local function play(id: string, kind: Sheets.Kind, delay: number, life: number, step: Step)
	local list = pools[id] and pools[id].sheets[kind]
	if not list then
		return
	end
	for _, sheet in list do
		if not sheet.busy then
			sheet.busy = true
			table.insert(playing, { sheet = sheet, born = os.clock() + delay, life = life, step = step })
			return
		end
	end
end

RunService.PreRender:Connect(function()
	local now = os.clock()
	for i = #playing, 1, -1 do
		local p = playing[i]
		local t = now - p.born
		if t >= p.life then
			p.sheet.part.Transparency = 1
			p.sheet.busy = false
			table.remove(playing, i)
		elseif t >= 0 then
			-- 0 would drop the texture's soft edge
			p.sheet.part.Transparency = math.max(p.step(p.sheet, t / p.life, t) or 0, 0.02)
		end
	end
end)

-- Slashes ---------------------------------------------------------------------------------------------------------------

type Arc = {
	radius: number,
	sweep: number,
	width: number,
	head: number, -- seconds the head travels
	life: number,
	delay: number?,
	tilt: CFrame?, -- turned about the slash's own centre
	grow: number?, -- extra size by the end (0.1 = 10 %)
	fly: Vector3?, -- studs per second, once the head stopped
}

-- `frame` gives the arc's place each frame; it stops being asked once the head has stopped, so the slash hangs in the
-- air where it was cut.
local function arc(id: string, kind: Sheets.Kind, frame: () -> CFrame, a: Arc)
	local last = CFrame.new()
	local tilt = a.tilt or CFrame.new()
	play(id, kind, a.delay or 0, a.life, function(sheet, k, t)
		if t <= a.head or last == CFrame.new() then
			last = frame() * tilt
		end
		local head, tail = SlashPath.ends(t, a.head, a.life)
		Sheets.arc(sheet, tail, head, a.sweep, a.width * (1 - k ^ 3 * 0.6))
		local r = a.radius * (1 + (a.grow or 0.06) * k)
		sheet.part.Size = Vector3.new(r * 2, r * 2, r * 0.6)
		sheet.part.CFrame = if a.fly then last + a.fly * math.max(t - a.head, 0) else last
		return nil
	end)
end

-- A stroke through space from `from` along `dir`, turned about its own line to face the camera.
local function stab(
	id: string,
	from: Vector3,
	dir: Vector3,
	length: number,
	width: number,
	head: number,
	life: number,
	delay: number
)
	play(id, "stab", delay, life, function(sheet, k, t)
		local h, tail = SlashPath.ends(t, head, life)
		Sheets.stab(sheet, tail, h, 0.9 * (1 - k ^ 3 * 0.6))
		local middle = from + dir * length / 2
		local eye = workspace.CurrentCamera.CFrame.Position - middle
		local side = dir:Cross(eye)
		side = if side.Magnitude > 1e-3 then side.Unit else dir:Cross(Vector3.yAxis).Unit
		sheet.part.Size = Vector3.new(length, width, 0.1)
		sheet.part.CFrame = CFrame.fromMatrix(middle, dir, side)
		return nil
	end)
end

-- A burst of light spikes opening in the plane of `frame` (its Z), or facing the camera without `turn`.
local function burst(id: string, at: Vector3, turn: CFrame?, radius: number, life: number, delay: number)
	local spin = math.random() * math.pi * 2
	play(id, "rays", delay, life, function(sheet, k)
		local out = 1 - (1 - k) ^ 3
		Sheets.ring(sheet, 0.02 + 0.75 * out * k, 0.2 + 0.8 * out) -- the streaks fly out and thin away
		local camera = workspace.CurrentCamera.CFrame
		local frame = turn or (camera.Rotation + (at + (camera.Position - at).Unit * 1.2))
		sheet.part.Size = Vector3.new(radius * 2, radius * 2, 0.1)
		sheet.part.CFrame = frame * CFrame.Angles(0, 0, spin)
		return math.clamp((k - 0.5) / 0.22, 0, 1) -- quick: half-faded streaks look grey
	end)
end

local function amount(count: number, scale: number): number
	return math.max(1, math.round(count * scale))
end

local cut: { [Model]: { dir: Vector3, normal: Vector3 } } = setmetatable({}, { __mode = "k" }) :: any -- the last swing, for hits
local paths: { [WeaponAnims.Clip]: { [number]: SlashPath.Path | false } } = {}

local function pathOf(clip: WeaponAnims.Clip, length: number): SlashPath.Path?
	local byLength = paths[clip] or {}
	paths[clip] = byLength
	if byLength[length] == nil then
		byLength[length] = SlashPath.read(clip, length) or false
	end
	return byLength[length] or nil
end

local function drawArc(root: BasePart, id: string, path: SlashPath.Path, heavy: boolean, scale: number)
	local style = WeaponStyles.DATA[id]
	local band = WeaponStyles.band(style.tier)
	local radius = path.radius * REACH[band] * (if heavy then 1.12 else 1)
	local sweep = math.max(path.sweep + rad(35), rad(SWEEP[band]))
	if heavy and band >= 3 then
		sweep = rad(330)
	end
	sweep = math.min(sweep, rad(345))
	local head = math.clamp(path.to - path.from, 0.12, 0.2)
	local life, width = LIFE[band] * (if heavy then 1.2 else 1), WIDTH[band]
	local function frame(): CFrame
		return root.CFrame * path.frame
	end
	local fly = if heavy and band >= 3 then root.CFrame.LookVector * (6 + band * 3) else nil
	local base: Arc = { radius = radius, sweep = sweep, width = width, head = head, life = life, fly = fly }
	local function with(changes: any): Arc
		local out: any = table.clone(base)
		for key, value in changes do
			out[key] = value
		end
		return out
	end
	arc(id, "body", frame, base)
	if band >= 2 then -- a second, thinner blade of light just behind, slightly tilted
		arc(
			id,
			"body",
			frame,
			with({
				radius = radius * 0.8,
				width = width * 0.6,
				delay = 0.05,
				tilt = CFrame.Angles(rad(9), rad(-7), rad(-12)),
			})
		)
		arc(
			id,
			"strands",
			frame,
			with({
				radius = radius * 1.14,
				sweep = math.min(sweep + rad(40), rad(350)),
				width = 0.42,
				delay = 0.02,
				life = life * 1.1,
				grow = 0.14,
				tilt = CFrame.Angles(rad(-5), rad(4), 0),
			})
		)
	end
	if band >= 3 then
		arc(
			id,
			"strands",
			frame,
			with({
				radius = radius * 0.72,
				sweep = rad(320),
				width = 0.55,
				delay = 0.06,
				tilt = CFrame.Angles(rad(12), rad(10), rad(30)),
				grow = 0.3,
			})
		)
		if heavy then -- the finisher crosses itself
			arc(id, "body", frame, with({ delay = 0.07, width = width * 0.8, tilt = CFrame.Angles(rad(55), 0, 0) }))
		end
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

local function drawStab(root: BasePart, id: string, path: SlashPath.Path, heavy: boolean, scale: number)
	local style = WeaponStyles.DATA[id]
	local band = WeaponStyles.band(style.tier)
	local frame = root.CFrame * path.frame
	local dir = frame.LookVector
	local head = math.clamp(path.to - path.from, 0.08, 0.14)
	local length = path.radius * (1.35 + band * 0.25) * (if heavy then 1.25 else 1)
	local life = LIFE[band] * 0.85
	stab(id, frame.Position, dir, length, 1.7 + band * 0.5, head, life, 0)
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

-- One attack: draws its slash or stab when the blade starts to move. `clip` is nil for bare hands (`step` picks the
-- fist, 0 = the lunge); `length` is the blade's.
function WeaponFx.swing(
	char: Model,
	id: string,
	step: number,
	heavy: boolean,
	clip: WeaponAnims.Clip?,
	length: number,
	scale: number
)
	local root = char:FindFirstChild("HumanoidRootPart")
	if not (WeaponFx.ready(id) and root and root:IsA("BasePart")) then
		return
	end
	local path: SlashPath.Path?
	if clip then
		path = pathOf(clip, math.round(length * 10) / 10)
	else
		local side = if step == 1 then -0.7 else 0.7
		local start = if step == 0 then 0.36 else 0.08
		path = SlashPath.thrust(Vector3.new(side, 0.6, -1), Vector3.new(side * 0.2, 0.6, -4.2), start, start + 0.1)
	end
	if not path then
		return
	end
	local swing = path
	task.delay(math.max(swing.from - 0.02, 0), function()
		if not char.Parent then
			return
		end
		local frame = root.CFrame * swing.frame
		cut[char] = {
			dir = if swing.thrust then frame.LookVector else frame.UpVector,
			normal = if swing.thrust then frame.RightVector else -frame.LookVector,
		}
		if swing.thrust then
			drawStab(root, id, swing, heavy, scale)
		else
			drawArc(root, id, swing, heavy, scale)
		end
	end)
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

return WeaponFx
