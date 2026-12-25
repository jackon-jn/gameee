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
local Sky = require(script.Sky)
local Voice = require(script.Voice)
local Worn = require(script.Worn)

-- WeaponPacks.Held; written out, because WeaponPacks loads this module and must not be loaded by it
type Held = { char: Model, root: BasePart, left: BasePart?, scale: number }

local REACH = 6.2 -- shared style.reach
local HIT = 1.25 -- storm.delay
local LAST = 6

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
		Cut.stab(body, Vector3.new(0.9, 7, 0.5), Vector3.new(0.1, -2.6, -5.2), seconds, 3, near)
	elseif path.thrust then
		local from = path.frame.Position
		local to = from + path.frame.LookVector * (path.radius + (if step == 5 then 3 else 1.4))
		Cut.stab(body, from:Lerp(to, 0.12), to, seconds, if step == 5 then 3 elseif step == 4 then 2.6 else 2.2, near)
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

local struck: { [Model]: number } = {} -- the blow that already left its star

local Pack = {
	form = Sky.GOLD,
	eyes = true,

	wear = function(held: Held)
		return Worn.wear(held.char, held.root)
	end,

	-- The first draw: the sign of the bull stands over the fighter and bands of night sky turn round the body; then its
	-- stars fall one after another into the line of the spear, and light runs from foot to point while the steel appears.
	reveal = function(held: Held)
		local near = first(held)
		local host = Sky.host()
		-- the sign in the space of the body, from horn tip to horn tip, and where each star falls on the spear
		local SIGN = {
			Vector3.new(-5.2, 5.4, 0),
			Vector3.new(-3.7, 3, 0),
			Vector3.new(-1.7, 1.9, 0),
			Vector3.new(-1.1, -0.2, 0),
			Vector3.new(0, -1.9, 0),
			Vector3.new(1.1, -0.2, 0),
			Vector3.new(1.7, 1.9, 0),
			Vector3.new(3.7, 3, 0),
			Vector3.new(5.2, 5.4, 0),
		}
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
		}
		local stars, links = {}, {}
		for index in SIGN do
			stars[index] = Sky.piece(host, "star", if index % 3 == 0 then Sky.CYAN else nil)
			links[index] = Sky.piece(host, "link")
		end
		local sky = { Sky.band(host, "night"), Sky.band(host, "veil"), Sky.band(host, "night") }
		local streak, heart = Sky.piece(host, "thrust", Sky.CYAN), Sky.piece(host, "thrust", Sky.GOLD)
		local small = if near then 0.4 else 1
		local flashed = false
		Sky.run(1.75, function(t)
			if not held.root.Parent then
				return false
			end
			local shaft, stand = held.root.CFrame, bodyOf(held).CFrame
			local over = stand * (if near then CFrame.new(0, 2.6, -11) else CFrame.new(0, 6.4, -1.5))
			local spots = {}
			for index, spot in OUTLINE do
				local late = 0.05 * math.abs(index - 5) -- the sign opens from the muzzle to the tips
				local fall = 0.44 + index * 0.045
				local fly = Sky.ease(t, fall, fall + 0.28)
				local a, b = over * SIGN[index], shaft * (spot * held.scale)
				local way = a:Lerp(b, fly) - stand.LookVector * (math.sin(fly * math.pi) * (if near then 0 else 2))
				spots[index] = way
				local size = 3.2 - 1.2 * Sky.ease(t, late + 0.05, late + 0.25) - 1 * fly
				size *= math.clamp((t - late) / 0.06, 0, 1) * (1 + 0.12 * math.sin(t * 14 + index))
				Sky.star(stars[index], way, size * small, Sky.ease(t, 1.2, 1.6))
			end
			for index, link in links do
				if index > 1 then
					local reach = Sky.ease(t, 0.05 * math.abs(index - 5) + 0.04, 0.05 * math.abs(index - 5) + 0.16)
					local a, b = spots[index - 1], spots[index]
					Sky.line(
						link,
						a,
						a:Lerp(b, reach),
						0.7 * small,
						if reach < 0.03 then 1 else Sky.ease(t, 1.05, 1.35)
					)
				end
			end
			-- the night turns round the body, climbs and closes on the spear
			for index, band in sky do
				local open = Sky.ease(t, 0.06 * index, 0.4 + 0.06 * index)
				local shut = Sky.ease(t, 0.85, 1.3)
				local turn = -t * 7 + index * math.pi * 2 / 3
				local high = -2.4 + index * 0.7 + 3.2 * Sky.ease(t, 0.2, 1.2)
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
			Sky.line(streak, a, b, 2.8 * small, clear)
			Sky.line(heart, a, b, 1.1 * small, clear)
			if not flashed and t > 1.14 then
				flashed = true
				local core = shaft * Vector3.new(0, 3, 0)
				Sky.flash(core, 7 * small, 0.45)
				Sky.sparks(core, shaft.UpVector, 18, 1.1 * small)
				Kit.flash(core, Sky.NIGHT, 14)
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
		local streak = Sky.piece(host, "thrust")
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

	hit = function(held: Held, target: Model, at: Vector3, step: number, stab: boolean, heavy: boolean)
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
		local small = if near then 0.4 else 1
		-- beside the fighter's own body, so that it is seen from behind
		local side = bodyOf(held).CFrame.RightVector * (if step % 2 == 0 then -1.3 else 1.3)
		local open = at + side + Vector3.yAxis * 0.9 - way * 0.4
		Sky.flash(open, (if heavy then 7.5 else 5.2) * small, if heavy then 0.3 else 0.22)
		Sky.sparks(at, way + Vector3.yAxis * 0.25, (if heavy then 14 else 8) * (if stab then 1 else 0.8), small)
	end,

	storm = function(held: Held, at: Vector3, caught: { Model })
		local stars = Sign.take(held.char)
		local body = bodyOf(held)
		Voice.open(at)
		Bull.charge(at, body.CFrame.LookVector, stars, caught[1], first(held), {
			gallop = function()
				Voice.gallop(at, HIT - 0.55)
			end,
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

	voice = {
		swing = Voice.swing,
		hit = Voice.hit,
		reveal = Voice.reveal,
		stow = Voice.stow,
		raise = Voice.raise,
	},
}

return Pack
