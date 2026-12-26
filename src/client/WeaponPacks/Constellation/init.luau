--!strict
-- Constellation, the spear of the night sky (docs/anims/constellation.md): every blow leaves a star, lines link them to
-- the sign of the bull, and the last blow wakes it.
local Players = game:GetService("Players")

local Client = script.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local SlashPath = require(game:GetService("ReplicatedStorage").Shared.SlashPath)
local ViewAngle = require(Client.ViewAngle)
local Bull = require(script.Bull)
local Cut = require(script.Cut)
local Sign = require(script.Sign)
local Head = require(script.Head)
local Sky = require(script.Sky)
local Voice = require(script.Voice)
local Worn = require(script.Worn)

-- WeaponPacks.Held; written out, because WeaponPacks loads this module and must not be loaded by it
type Held = { char: Model, root: BasePart, left: BasePart?, scale: number }

local REACH = 6.2 -- shared style.reach
local HIT = 1.25 -- storm.delay
local LAST = 6
local STABS: { [number]: boolean } = { true, true, false, true, true }

local function first(held: Held): boolean
	return Players.LocalPlayer.Character == held.char and ViewAngle.first()
end

local function bodyOf(held: Held): BasePart
	return (held.char:FindFirstChild("HumanoidRootPart") or held.root) :: BasePart
end

local paths: { [any]: { SlashPath.Path } } = {}
local function pathsOf(step: number, clip: any): { SlashPath.Path }
	local known: { SlashPath.Path }? = paths[clip]
	if known then
		return known
	end
	local list: { SlashPath.Path } = {}
	local strokes = SlashPath.strokes(clip)
	if step == 5 then -- one round about the body, then a stab
		strokes = { { from = 0.08, to = 0.38, side = 1 }, { from = 0.4, to = 0.54, side = 1 } }
	end
	for _, stroke in strokes do
		local path = SlashPath.read(clip, REACH, stroke)
		if path then
			table.insert(list, path)
		end
	end
	paths[clip] = list
	return list
end

-- A sweep is drawn in a plane that leans to a viewer behind the fighter: `high` its middle, `pitch` and `roll` degrees.
local PLANES: { [number]: { high: number, pitch: number, roll: number, radius: number, wide: number } } = {
	[3] = { high = -0.7, pitch = 24, roll = -10, radius = 7.8, wide = 3.6 },
	[5] = { high = -1, pitch = 14, roll = 8, radius = 6.8, wide = 3 },
}

local function cut(held: Held, step: number, path: SlashPath.Path, speed: number)
	local body, near = bodyOf(held), first(held)
	local seconds = math.max((path.to - path.from) / speed, 0.07)
	if step == LAST then -- from high above into the ground ahead
		Cut.stab(body, Vector3.new(0.9, 7.5, 0.5), Vector3.new(0.1, -2.8, -5.2), seconds, 3, near)
		task.delay(seconds * 0.8, function()
			local floor = Kit.floor(body.CFrame * Vector3.new(0, -2, -5.2))
			if body.Parent and floor then
				Sky.crack(floor.position, 10, 1.6)
				Sky.blades(floor.position, if near then 5 else 8, if near then 0.6 else 1)
				Kit.burst(Bull.DUST, CFrame.new(floor.position), Color3.fromRGB(190, 186, 214), 1, 10)
			end
		end)
	elseif path.thrust then
		-- it starts over the right shoulder, where a viewer behind the fighter sees it, and ends behind the foe
		local from = if near then Vector3.new(1.9, -0.7, -1.2) else Vector3.new(1.3, 1.9, 1.2)
		local to = path.frame.Position + path.frame.LookVector * (path.radius + 4.5)
		Cut.stab(body, from, to, seconds, if step == 5 then 3 elseif step == 4 then 2.7 else 2.3, near)
	else
		local plane = PLANES[step] or PLANES[3]
		local x = Vector3.new(path.frame.XVector.X, 0, path.frame.XVector.Z).Unit
		local turning = if path.frame.ZVector.Y > 0 then 1 else -1
		local lean = CFrame.Angles(0, 0, math.rad(plane.roll)) * CFrame.Angles(math.rad(plane.pitch), 0, 0)
		local ahead = lean * x
		local up = lean * Vector3.yAxis
		local along = up:Cross(ahead) * turning
		Cut.arc(body, {
			-- lower in first person: at the height of the eye a flat band is only a line
			frame = CFrame.fromMatrix(Vector3.new(0, plane.high - (if near then 1.5 else 0), -0.6), ahead, along),
			radius = plane.radius,
			sweep = path.sweep,
			seconds = seconds,
			wide = plane.wide,
		}, near)
	end
end

local struck: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any -- the blow that already left its star

local Pack = {
	form = Sky.GOLD,
	eyes = true,

	wear = function(held: Held)
		return Worn.wear(held.char, held.root)
	end,

	-- The first draw: the bull's head of stars stands over the fighter, turned to whoever looks, and bands of night sky
	-- turn round the body; then its stars fall one after another into the line of the spear, and a glint runs along the
	-- blade while the steel appears.
	reveal = function(held: Held)
		local near = first(held)
		local host = Sky.host()
		-- the points of the head from horn tip to horn tip, then the eyes; and where each star falls on the spear
		local OUTLINE = {
			Vector3.new(0, -3.6, 0),
			Vector3.new(0, -1.9, 0),
			Vector3.new(0, -0.2, 0),
			Vector3.new(0, 1.4, 0),
			Vector3.new(0, 2.6, 0),
			Vector3.new(1.3, 4.4, 0),
			Vector3.new(0, 5.5, 0),
			Vector3.new(-1.3, 4.4, 0),
			Vector3.new(0, 2.6, 0),
			Vector3.new(0.6, 3.5, 0),
			Vector3.new(-0.6, 3.5, 0),
		}
		local LINKS = { { 1, 2 }, { 2, 3 }, { 3, 4 }, { 4, 5 }, { 5, 6 }, { 6, 7 }, { 7, 8 }, { 8, 9 }, { 3, 7 } }
		local stars, links = {}, {}
		local bull = Head.new(host)
		for index in Head.POINTS do
			stars[index] = Sky.piece(host, "star")
		end
		for index in LINKS do
			links[index] = Sky.piece(host, "chain")
		end
		local sky = { Sky.band(host, "night"), Sky.band(host, "veil"), Sky.band(host, "night") }
		local glint = Sky.piece(host, "link", Sky.PALE)
		local small = if near then 0.4 else 1
		local flashed = false
		Sky.run(1.75, function(t)
			if not held.root.Parent then
				return false
			end
			local shaft, stand = held.root.CFrame, bodyOf(held).CFrame
			local view = workspace.CurrentCamera.CFrame
			local flat = Vector3.new(view.LookVector.X, 0, view.LookVector.Z)
			flat = if flat.Magnitude > 0.05 then flat.Unit else stand.LookVector
			local middle = if near then view * Vector3.new(0, 1.7, -5.5) else stand.Position + Vector3.new(0, 5.9, 0)
			local look = 0.45 * math.cos(t * 4) + math.pi * Sky.ease(t, 0.56, 0.86) -- it looks at the viewer, then ahead
			local over = CFrame.lookAt(middle, middle - flat) * CFrame.Angles(0, look, 0)
			local grown = (1.3 + 0.6 * Sky.ease(t, 0, 0.3)) * (if near then 0.55 else 1)
			local spots = {}
			for index, spot in OUTLINE do
				local late = 0.03 * math.abs(math.min(index, 9) - 5) -- the sign opens from the muzzle to the tips
				local fall = 0.66 + index * 0.024
				local fly = Sky.ease(t, fall, fall + 0.26)
				local a, b = over * (Head.POINTS[index] * grown), shaft * (spot * held.scale)
				spots[index] = a:Lerp(b, fly) - stand.LookVector * (math.sin(fly * math.pi) * (if near then 0 else 2))
				local size = 2.6 - 0.9 * Sky.ease(t, late + 0.05, late + 0.2) - 0.5 * fly
				size *= math.clamp((t - late) / 0.06, 0, 1) * (1 + 0.14 * math.sin(t * 16 + index * 2))
				Sky.star(stars[index], spots[index], size * small, Sky.ease(t, 1.2, 1.6), index + t * 0.5)
			end
			local shown = math.max(1 - Sky.ease(t, 0.1, 0.28), Sky.ease(t, 0.72, 0.96), if near then 0.3 else 0.1)
			Head.place(bull, over, Vector3.one * grown, shown)
			for index, link in links do
				local a, b = spots[LINKS[index][1]], spots[LINKS[index][2]]
				local reach = Sky.ease(t, 0.06, 0.24)
				Sky.line(link, a, a:Lerp(b, reach), 0.8 * small, if reach < 0.03 then 1 else Sky.ease(t, 1.05, 1.35))
			end
			-- the night turns round the body, climbs and closes on the spear
			for index, band in sky do
				local open = Sky.ease(t, 0.06 * index, 0.4 + 0.06 * index)
				local shut = Sky.ease(t, 0.85, 1.3)
				local turn = -t * 7 + index * math.pi * 2 / 3
				local high = -2.6 + index * 0.7 + 2.4 * Sky.ease(t, 0.3, 1.2)
				local lean = CFrame.Angles(-math.pi / 2 + 0.24 * math.sin(index * 2), 0.2 * math.cos(index * 2), 0)
				Sky.sweep(
					band,
					stand * CFrame.new(0, high, 0) * lean,
					(5.4 - 2.6 * shut) * (0.6 + 0.4 * open),
					turn,
					turn + 2.7 * open + 0.02,
					(2.2 - 1.2 * shut) * small,
					math.max(1 - open, shut, if near then 0.4 else 0.05)
				)
			end
			local head, tail = Sky.ease(t, 0.88, 1.14), Sky.ease(t, 1.02, 1.36)
			local a, b = shaft * Vector3.new(0, -4 + 10 * tail, 0), shaft * Vector3.new(0, -4 + 10 * head, 0)
			local clear = if head - tail < 0.02 then 1 else 0
			Sky.line(glint, a, b, 0.7 * small, clear)
			if not flashed and t > 1.14 then
				flashed = true
				local core = shaft * Vector3.new(0, 3, 0)
				Sky.flash(core + stand.LookVector * 0.8, 2.6 * small, 0.35)
				Sky.sparks(core, shaft.UpVector, 8, 0.7 * small)
				Kit.flash(core, Sky.NIGHT, 10)
			end
			return true
		end, function()
			host:Destroy()
		end)
	end,

	-- Later: one light runs up the shaft and the core wakes.
	draw = function(held: Held)
		local small = if first(held) then 0.4 else 1
		local host = Sky.host()
		local streak = Sky.piece(host, "lance")
		Voice.draw(held.root)
		Sky.run(0.4, function(t)
			if not held.root.Parent then
				return false
			end
			local shaft = held.root.CFrame
			local head, tail = Sky.ease(t, 0, 0.26), Sky.ease(t, 0.1, 0.38)
			Sky.line(
				streak,
				shaft * Vector3.new(0, -4 + 10 * tail, 0),
				shaft * Vector3.new(0, -4 + 10 * head, 0),
				1.6 * small,
				if head - tail < 0.02 then 1 else 0
			)
			return true
		end, function()
			host:Destroy()
			if held.root.Parent then
				Sky.flash(held.root.CFrame * Vector3.new(0, 3, 0), 4 * small, 0.3)
			end
		end)
	end,

	swing = function(held: Held, step: number, clip: any, speed: number, _full: boolean)
		struck[held.char] = 0
		for _, path in pathsOf(step, clip) do
			task.delay(path.from / speed, function()
				if held.root.Parent and bodyOf(held).Parent then
					cut(held, step, path, speed)
				end
			end)
		end
		if step < LAST then -- a blow into the air leaves its star too
			task.delay((clip.hit or 0.3) / speed + 0.08, function()
				if struck[held.char] ~= step and held.root.Parent then
					local body = bodyOf(held).CFrame
					Sign.add(held.char, step, body * Vector3.new(0, 0.4, -7.5), nil)
				end
			end)
		end
	end,

	hit = function(held: Held, target: Model, at: Vector3, step: number, _torn: boolean, heavy: boolean)
		local stab = STABS[step] == true
		local near = first(held)
		local way = bodyOf(held).CFrame.LookVector
		Sky.struck(target, heavy)
		if step >= LAST then
			return -- the bull does the rest
		end
		if struck[held.char] ~= step then
			struck[held.char] = step
			Sign.add(held.char, step, at, target)
		end
		local small = if near then 0.45 else 1
		local through = if stab then way else bodyOf(held).CFrame.RightVector * (if step % 2 == 0 then -1 else 1)
		if not (near and stab) then -- seen from its own end it is only a white blot
			Sky.pierce(at, through, (if heavy then 5 else 3.6) * small)
		end
		if stab then
			Sky.ring(at, if heavy then 6 else 4.4, 0.26)
			Sky.rays(at, if heavy then 9 else 7, (if heavy then 1.25 else 1) * small)
		end
		-- beside the fighter's own body, so that it is seen from behind
		local side = bodyOf(held).CFrame.RightVector * (if step % 2 == 0 then -1.3 else 1.3)
		Sky.flash(at + side + Vector3.yAxis * 0.9 - way * 0.4, (if heavy then 5.4 else 4.4) * small, 0.24)
		Sky.sparks(at, through + Vector3.yAxis * 0.25, if heavy then 16 else 9, small)
	end,

	storm = function(held: Held, at: Vector3, caught: { Model })
		local stars = Sign.take(held.char)
		local body = bodyOf(held)
		Voice.open(at)
		Bull.charge(at, body.CFrame.LookVector, stars, caught[1], first(held), {
			gallop = function()
				Voice.gallop(at, HIT - 0.55)
			end,
			hoof = Voice.hoof,
			strike = function()
				Voice.strike(at)
				for _, target in caught do
					if target.Parent then
						Sky.struck(target, true)
					end
				end
			end,
		})
	end,

	raise = function(held: Held)
		Worn.raise(held.char, held.root)
	end,

	block = function(held: Held, kind: string, _mine: boolean)
		Worn.struck(held.char, held.root, kind)
		Voice.struck(held.root.Position, kind)
	end,

	rest = CFrame.fromMatrix( -- first person: the head lies in the lower right, its flat side to the eye
		Vector3.new(3.6, -2.9, -3.6),
		Vector3.new(0.947, 0.299, 0.119),
		Vector3.new(-0.03, 0.45, -0.892)
	),

	voice = {
		swing = Voice.swing,
		hit = Voice.hit,
		reveal = Voice.reveal,
		stow = Voice.stow,
		raise = Voice.raise,
	},
}

return Pack
