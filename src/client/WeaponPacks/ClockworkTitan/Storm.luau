--!strict
-- The Titan Press, the fifth blow of a wound-up Clockwork Titan. The hammer is planted; two great gears rise out of the
-- ground on both sides and mesh, one tooth a beat, with everyone caught between them. A moment of quiet, then a rocket
-- in the sky drives a giant copy of the machine's own wheel down on the place.
local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local Cinema = require(Client.WeaponFx.Cinema)
local Feel = require(Client.Feel)
local Machine = require(script.Parent.Machine)
local Worn = require(script.Parent.Worn)
local Sounds = require(script.Parent.Sounds)

local BEATS = { 0.35, 0.6, 0.85 } -- as in the shared data
local BURST = 1.2
local QUIET = 0.12 -- before the last blow everything stands still
local AFTER = 0.7
local TOOTH = math.pi / 6

type Wheel = { part: MeshPart, side: number, size: number }

return function(char: Model, from: BasePart, at: Vector3, size: number)
	local floor = Kit.floor(at + Vector3.new(0, 3, 0))
	local ground = if floor then floor.position else at
	local flat = (ground - from.Position) * Vector3.new(1, 0, 1)
	local ahead = if flat.Magnitude > 0.5 then flat.Unit else from.CFrame.LookVector * Vector3.new(1, 0, 1)
	ahead = if ahead.Magnitude > 0.1 then ahead.Unit else -Vector3.zAxis
	local right = ahead:Cross(Vector3.yAxis)
	local width = 9 * size -- of a great gear

	-- The gears stand across the view, so their teeth and faces are seen from behind the wielder.
	local wheels: { Wheel } = {}
	for _, side in { -1, 1 } do
		local part = Machine.piece("Wheel", width / 2)
		if part then
			table.insert(wheels, { part = part, side = side, size = width })
		end
	end
	local press = Machine.piece("Wheel", width * 0.62)
	local jet = Machine.jet(3.4 * size)

	Cinema.lens(char, 7, BURST, 9)
	Worn.fire(char, 0, BURST + 0.15, 1.5)
	if floor then
		Machine.gearCrater(floor, 4 * size, 8, 1.6)
		Kit.mark(floor, Kit.T.crack, 14 * size, 2.6, Machine.GOLD, 0)
	end
	Sounds.play("clockworktitan_rise", ground, 0.7)

	local turned, beat, fallen = 0, 0, false
	local sky = 15 * size
	Machine.run(BURST + AFTER, function(dt, _, t)
		while beat < #BEATS and t >= BEATS[beat + 1] do
			beat += 1
			Feel.shake(0.22 + 0.12 * beat, ground, 50)
			Machine.sparks(ground + Vector3.new(0, 3 * size, 0), Vector3.yAxis, 14 + 6 * beat, 40)
			Machine.star(ground + Vector3.new(0, 3 * size, 0), Machine.PALE, 3 + beat)
			Machine.steam(ground + right * 4 * size, right, 4, 1.4)
			Machine.steam(ground - right * 4 * size, -right, 4, 1.4)
			if floor then
				Machine.fling(floor, 4 + beat, 26, 0.6)
			end
			Sounds.play("clockworktitan_tooth", ground, 0.5 + 0.08 * beat, 0.92 + 0.07 * beat)
		end
		-- One tooth a beat, quick and then still, and faster from beat to beat.
		local goal = beat * TOOTH * 1.5 + (if t < BURST then t * 0.5 else BURST * 0.5)
		turned += (goal - turned) * (1 - math.exp(-dt * 24))
		local up = Machine.snap(math.clamp(t / 0.28, 0, 1))
		local gone = math.clamp((t - BURST) / 0.4, 0, 1)
		for _, wheel in wheels do
			local part = wheel.part
			if part.Parent then
				local close = 1 - 0.1 * beat / #BEATS
				local spot = ground
					+ right * wheel.side * wheel.size * (0.5 * close + 0.25 * gone)
					+ Vector3.new(0, wheel.size * (0.72 * up - 0.5 - 0.9 * gone), 0)
				part.CFrame = CFrame.lookAlong(spot, ahead)
					* CFrame.Angles(0, 0, wheel.side * turned + (if wheel.side > 0 then TOOTH / 2 else 0))
				Machine.clear(part)
				part.Transparency = gone ^ 2
			end
		end

		-- The press: hangs in the sky on its rocket, sputters, waits, falls.
		local lit = math.clamp((t - 0.25) / 0.5, 0, 1)
		local drop = math.clamp((t - (BURST - 0.13)) / 0.13, 0, 1)
		local height = 0.9 * size + (sky + 2 * size * Machine.ease(lit)) * (1 - drop ^ 2)
		local middle = ground + Vector3.new(0, height, 0)
		if press and press.Parent then
			local shown = math.clamp((t - 0.2) / 0.25, 0, 1)
			press.CFrame = CFrame.new(middle) * CFrame.Angles(math.pi / 2, 0, 0) * CFrame.Angles(0, 0, turned * 1.4)
			press.Transparency = if t > BURST + 0.25 then math.clamp((t - BURST - 0.25) / 0.4, 0, 1) else 1 - shown
		end
		local quiet = t > BURST - 0.13 - QUIET and drop == 0
		local power = if t > BURST + 0.1
			then 0
			elseif drop > 0 then 1.5
			elseif quiet then 0.15
			elseif lit < 0.5 then (if math.sin(t * 60) > 0.2 then 0.35 else 0.05)
			else 0.5 + 0.4 * lit
		jet.set(CFrame.lookAlong(middle + Vector3.new(0, 1.2 * size, 0), Vector3.yAxis), if t < 0.3 then 0 else power)

		if not fallen and t >= BURST then
			fallen = true
			Cinema.flash(char, Machine.PALE, 0.2)
			Cinema.impact(char)
			Feel.shake(1.3, ground, 70)
			Kit.flash(ground + Vector3.new(0, 3, 0), Machine.HOT, 16)
			Machine.star(ground + Vector3.new(0, 2 * size, 0), Machine.HOT, 9 * size)
			Machine.sparks(ground + Vector3.yAxis, Vector3.yAxis, 60, 75)
			Machine.scrap(ground + Vector3.new(0, 2, 0), Vector3.yAxis, 14, 0.9 * size, 48)
			for turn = 0, 5 do
				local way = CFrame.Angles(0, turn * math.pi / 3, 0).LookVector
				Machine.steam(ground + way * 4 * size + Vector3.yAxis, way, 5, 2.2)
			end
			if floor then
				Machine.gearCrater(floor, 8 * size, 14, 2.4)
				Kit.mark(floor, Kit.T.crack, 24 * size, 3, Machine.GOLD, 0)
				Machine.fling(floor, 18, 42, 0.9)
			end
			Sounds.play("clockworktitan_press", ground, 1)
			Sounds.play("clockworktitan_deep", ground, 0.9)
			Sounds.play("clockworktitan_debris", ground, 0.5)
		end
	end, function()
		jet.drop()
		for _, wheel in wheels do
			wheel.part:Destroy()
		end
		if press then
			press:Destroy()
		end
	end)
	task.delay(0.28, Sounds.play, "clockworktitan_ignite", ground, 0.6)
	task.delay(BURST - 0.13, Sounds.play, "clockworktitan_drop", ground, 0.8)
end
