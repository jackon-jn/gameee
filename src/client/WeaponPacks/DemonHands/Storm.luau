--!strict
-- The summon: a demon hand bursts out of the ground behind everyone who was caught and closes round them, a hundred
-- fists come out of the air beside the wielder, and one giant fist ends it from above.
local RunService = game:GetService("RunService")

local Client = script.Parent.Parent.Parent
local Feel = require(Client.Feel)
local ViewAngle = require(Client.ViewAngle)
local Kit = require(Client.FireballFx.Kit)

local Arms = require(script.Parent.Arms)
local Force = require(script.Parent.Force)
local Stage = require(script.Parent.Stage)
local Voice = require(script.Parent.Voice)

local Storm = {}

local v = Vector3.new
local FLAT = v(1, 0, 1)
local BLOW = 1.3 -- the giant fist lands (`burst.delay` of the weapon)
local FISTS = { 0.34, 1.12 } -- between these seconds the hundred fists fly
local MANY = 100
local FLIGHT = 0.15 -- seconds one of them is on its way
local VEIL = 0.1 -- how far one sees through them
local rng = Random.new()

type Place = () -> (Vector3, Vector3) -- middle and size of a target

local function placeOf(target: Model?, at: Vector3): Place
	local middle, size = at + v(0, 2.5, 0), v(4, 5, 2)
	return function()
		if target and target.Parent then
			middle, size = Force.box(target)
		end
		return middle, size
	end
end

-- The hand that holds one of the caught: up out of the ground, then the fingers close; it breaks under the last blow.
local function hold(place: Place, ahead: Vector3, scale: number, till: number)
	local middle, box = place()
	local size = math.clamp(box.Y / 3.5, 1.2, 4.5)
	local ground = Kit.ground(middle)
	local wide = math.max(box.X, box.Z) * 0.5
	Force.crack(ground + ahead * wide, 5 * size, till + 0.8)
	Force.shards(ground + ahead * wide, Vector3.yAxis, 8 * scale, 30, 0.8 * size)
	local arm = Arms.make(if rng:NextNumber() < 0.5 then 1 else -1, 0.4 * scale)
	if not arm then -- the model is still loading: the ground alone holds them
		return Force.fangs(ground + ahead * wide, math.atan2(ahead.X, ahead.Z), 0.8 * size, till)
	end
	-- the palm looks back at the wielder, the fingers lean over the target
	Stage.run(till + 0.12, function(t)
		middle = place()
		local up = 1 - (1 - math.clamp(t / 0.22, 0, 1)) ^ 3
		local shut = Stage.ease(t, 0.14, 0.34)
		local shake = v(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), 0) * 0.06 * size * shut
		local wrist = v(middle.X, ground.Y, middle.Z)
			+ ahead * (wide + 0.75 * size)
			+ v(0, (math.min(box.Y * 0.42, 2.2 * size) - 5 * size * (1 - up)), 0)
			+ shake
		local frame = Arms.look(wrist, (Vector3.yAxis - ahead * (0.1 + 0.22 * shut)).Unit, ahead)
		local gone = Stage.ease(t, till, till + 0.12)
		Arms.pose(
			arm,
			frame,
			size * (0.6 + 0.4 * up) * (1 - gone), -- it breaks: what is left shrinks into the splinters
			-0.8 + 1.35 * shut,
			VEIL
		)
	end, function()
		Arms.drop(arm)
	end)
	task.delay(till, function()
		Force.shards(middle, Vector3.yAxis, 10 * scale, 30, 0.7 * size)
	end)
end

type Fist = { piece: Stage.Piece, born: number, from: Vector3, bend: Vector3, off: Vector3, size: number, hit: boolean }

-- A hundred solid fists, a few at a time, out of a wide wall of air onto the target.
local function barrage(char: Model, place: Place, ahead: Vector3, scale: number, own: boolean)
	local start = os.clock()
	local fists: { Fist } = {}
	local many = math.ceil(MANY * math.clamp(scale, 0.45, 1))
	local sent, landed = 0, 0
	local side = ahead:Cross(Vector3.yAxis)
	local eyes = own and ViewAngle.first() -- then the head of the target stays free
	-- High enough to light the arms and not the ground, where it would draw a red disc.
	local lamp = v(0, 9, 0) - ahead * 4
	local light = Stage.light(workspace.Terrain, (place()) + lamp, 8.5)
	local link: RBXScriptConnection
	link = RunService.PreRender:Connect(function()
		local t = os.clock() - start
		local middle, box = place()
		local host = light.Parent :: Attachment
		host.WorldPosition = middle + lamp
		light.Brightness = 1.7 * Stage.dusk() * math.min(Stage.ease(t, 0, 0.3), 1 - Stage.ease(t, BLOW, BLOW + 0.5))
		local root = char.PrimaryPart
		local due = math.floor(many * math.clamp((t - FISTS[1]) / (FISTS[2] - FISTS[1]), 0, 1))
		while sent < due do
			sent += 1
			local piece = root and Stage.take(if sent % 2 == 0 then "Fist" else "FistL")
			if piece and root then
				-- an arch above and beside the wielder, open in the middle so the view stays free
				local a = math.rad(rng:NextNumber(14, 166))
				if eyes then -- from both sides only
					a = math.rad(if rng:NextNumber() < 0.5 then rng:NextNumber(-8, 38) else rng:NextNumber(142, 188))
				end
				local wide = rng:NextNumber(4.4, 8.5)
				local from = root.Position
					-- before the wielder's own eyes they come from further out, or they would fill the view
					+ ahead * (if eyes then rng:NextNumber(3, 5) else rng:NextNumber(-2.5, 1))
					+ side * math.cos(a) * wide
					+ v(0, math.sin(a) * wide * 0.8 + 0.4, 0)
				table.insert(fists, {
					piece = piece,
					born = t,
					from = from,
					bend = (side * math.cos(a) + v(0, math.sin(a), 0)) * rng:NextNumber(0.5, 2),
					off = side * rng:NextNumber(-0.42, 0.42) * math.max(box.X, box.Z)
						+ v(0, rng:NextNumber(-0.36, if eyes then 0.08 else 0.4) * box.Y, 0),
					size = rng:NextNumber(0.55, 0.95) * math.clamp(box.Y / 5, 1, 2),
					hit = false,
				})
			end
		end
		for i = #fists, 1, -1 do
			local fist = fists[i]
			local u = (t - fist.born) / FLIGHT
			if u >= 1.35 then
				Stage.give(fist.piece)
				fists[i] = fists[#fists]
				table.remove(fists)
				continue
			end
			local goal = middle + fist.off - ahead * (math.min(box.X, box.Z) * 0.4 + 0.3)
			local k = math.min(u, 1) ^ 1.7
			local spot = fist.from:Lerp(goal, k) + fist.bend * math.sin(k * math.pi)
			local soon = fist.from:Lerp(goal, math.min(k + 0.05, 1.05)) + fist.bend * math.sin((k + 0.05) * math.pi)
			local way = soon - spot
			way = if way.Magnitude > 0.01 then way.Unit else ahead
			-- `spot` is where the knuckles are; long while it is fast
			local frame = Arms.look(spot - way * Arms.KNUCKLES * fist.size, way, Vector3.yAxis)
			local long = 1 + 0.35 * math.sin(math.min(u, 1) * math.pi)
			-- solid from first to last: it grows out of nothing and shrinks into what it struck
			local full = math.min(1, 0.15 + 3 * u) * (1 - 0.95 * Stage.ease(u, 1, 1.35))
			fist.piece.part.CFrame = Stage.stretch(fist.piece, frame, v(fist.size, fist.size * long, fist.size) * full)
			fist.piece.part.Transparency = if Stage.clear(spot, 3.5) then VEIL else 1
			if u >= 1 and not fist.hit then
				fist.hit = true
				landed += 1
				if landed % 3 == 0 then
					Force.embers(goal, -ahead + fist.bend * 0.4, 3 * scale, 0.9)
				end
				if landed % 7 == 0 then
					Force.crown(goal, -ahead, fist.size * 1.1)
				end
				if landed % 10 == 0 then
					Force.star(goal, fist.size * 0.8)
				end
			end
		end
		if t > BLOW + 0.5 and #fists == 0 then
			host:Destroy()
			link:Disconnect()
		end
	end)
end

-- One fist, as large as a house: it rises behind the target, so that the wielder sees all of it, turns over and comes
-- down on the target.
local function giant(place: Place, ahead: Vector3, scale: number, own: boolean)
	local arm: Arms.Arm? = nil
	local _, box = place()
	local size = math.clamp(box.Y / 1.9, 2.9, 7)
	local side = ahead:Cross(Vector3.yAxis)
	local fall = 0.2
	-- before the wielder's own eyes it comes down close behind the target: its face stays in view
	local eyes = own and ViewAngle.first()
	local begin = 0.7
	local floor = Kit.ground((place()))
	local function goal(): Vector3
		local middle = place()
		return v(middle.X, floor.Y, middle.Z) + (if eyes then ahead * 1.05 * size else Vector3.zero)
	end
	task.delay(begin, function()
		local made = Arms.make(1, 1)
		if not made then
			return
		end
		arm = made
		local wait = BLOW - begin
		local hole = Kit.ground(goal() + (ahead * 3.2 + side * 1.2) * size)
		Force.crack(hole, 2.6 * size, 1.6)
		Force.shards(hole, Vector3.yAxis, 8 * scale, 40, 0.5 * size)
		Stage.run(wait + 0.8, function(t)
			local spot = goal()
			local high = spot + (v(0, 4.4, 0) + ahead * 2.6 + side * 1.2) * size
			local down = math.clamp((t - (wait - fall)) / fall, 0, 1) ^ 2.4
			local ready = 1 - (1 - math.clamp(t / (wait - fall), 0, 1)) ^ 2
			-- knuckles to the sky, then over towards the wielder and down
			local turned = -0.15 + 2.99 * down
			local way = v(0, math.cos(turned), 0) - ahead * math.sin(turned)
			local back = ahead * math.cos(turned) + v(0, math.sin(turned), 0)
			-- it stays a moment in the broken ground, which then swallows all of it
			local rest = math.clamp((t - wait - 0.32) / 0.42, 0, 1) ^ 1.6
			local meet = spot + v(0, 0.35 * size, 0) - way * Arms.KNUCKLES * size
			local at = (high - (v(0, 6, 0) - ahead * 0.6) * (1 - ready) * size):Lerp(meet, down)
				- v(0, 3.4 * size * rest, 0)
			Arms.pose(made, Arms.look(at, way, back), size * (0.45 + 0.55 * ready) * (1 - 0.45 * rest), 1, VEIL)
		end, function()
			Arms.drop(made)
		end)
	end)
	task.delay(BLOW - fall, function()
		Force.gust(function()
			return if arm then arm.frame else nil
		end, size, fall, 5)
	end)
	task.delay(BLOW, function()
		local at = goal()
		local k = size / 2.9
		Force.ground(at, 2.1 * k, scale, 3.2)
		Force.shards(at + v(0, 1, 0), Vector3.yAxis, 14 * scale, 52, 1.7 * k)
		Force.star(at + v(0, (if eyes then 0.8 else 2.4) * k, 0) - ahead * 2, (if eyes then 1.8 else 3) * k)
		Force.embers(at + v(0, 1, 0), Vector3.yAxis, 40 * scale, 1.6 * k)
		for i = 0, 6 do
			local a = (i - 3) * 0.72 -- round the far side, away from the wielder's legs
			local out = ahead * math.cos(a) + side * math.sin(a)
			task.delay(0.02 + 0.015 * i, function()
				Force.fangs(
					at + out * (5.6 + (i % 2) * 1.8) * k,
					math.atan2(out.X, out.Z),
					(1.1 + 0.35 * (i % 3)) * k,
					0.8 + 0.05 * i
				)
			end)
		end
		Feel.shake(if own then 1.4 else 0.9, at, 90)
	end)
end

function Storm.call(char: Model, at: Vector3, caught: { Model }, scale: number, own: boolean)
	local main = caught[1]
	local place = placeOf(main, at)
	local root = char.PrimaryPart
	local way = (place() - (if root then root.Position else at + Vector3.zAxis)) * FLAT
	local ahead = if way.Magnitude > 0.1 then way.Unit elseif root then root.CFrame.LookVector else -Vector3.zAxis

	Voice.storm(at + v(0, 2, 0), BLOW)
	if main then
		for i = 1, math.min(#caught, 3) do
			local target = caught[i]
			task.delay(0.08 * (i - 1), function()
				local theirs = placeOf(target, at)
				local out = ((theirs() - (if root then root.Position else at)) * FLAT)
				hold(theirs, if out.Magnitude > 0.1 then out.Unit else ahead, scale, BLOW - 0.08 * (i - 1))
				Force.flash(target, 0.3)
			end)
		end
	end
	barrage(char, place, ahead, scale, own)
	giant(place, ahead, scale, own)
end

return Storm
