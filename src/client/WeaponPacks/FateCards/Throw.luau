--!strict
-- One thrown card: it spins in the plane of its throw with one gold ribbon behind it, swings out past the wielder so that
-- it can be seen, and sticks in what it meets for a blink before it cracks into leaf.
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")

local Client = script.Parent.Parent.Parent
local ViewAngle = require(Client.ViewAngle)

local Kit = require(Client.FireballFx.Kit)
local Light = require(script.Parent.Light)
local Paint = require(Client.AbilityFx.Paint)
local Stage = require(script.Parent.Stage)

local Throw = {}

export type Bolt = { move: (at: Vector3) -> (), stop: (at: Vector3, met: boolean) -> () }

local JOIN = 0.12 -- seconds until a card from the hand is on the real line of the shot
local STICK = 0.12
local SWING = 4 -- studs a card swings out past the wielder's shoulder,
local OUT = 24 -- and after how many studs it is back on its line at the latest
local TAIL = 0.17 -- seconds of its way that glow
local FLYING = 1.3 -- how much larger than in the hand a card flies, so that a blow reads from behind
local BODY = 5.5 -- height of a body that cards are made for: on taller ones they grow

-- For every blow the edge of the card's disc in the space of the flight (its normal) and its spin (radians a second).
local PLANES: { { normal: Vector3, spin: number, size: number } } = {
	{ normal = Vector3.new(0.12, 1, 0), spin = 26, size = 1.5 },
	{ normal = Vector3.new(-0.3, 1, 0), spin = -26, size = 1.5 },
	{ normal = Vector3.new(1, 0.15, 0), spin = -34, size = 2.15 }, -- an upright saw
	{ normal = Vector3.new(-1, 0.9, 0), spin = 28, size = 1.6 },
	{ normal = Vector3.new(1, -0.35, 0), spin = -36, size = 2.4 },
	{ normal = Vector3.new(0, 1, 0), spin = 40, size = 1.6 },
}
local TILT = 0.8 -- how far the disc leans to the eye behind it: edge-on a card is a line

-- What the throw will meet: how far away it is, how tall, and how much higher than the line its chest is.
local function ahead(from: Vector3, way: Vector3): (number, number, number)
	local best, tall, lift = 200, BODY, 0
	for _, tag in { "Enemy", "TrainingDummy" } do
		for _, target in CollectionService:GetTagged(tag) do
			if target:IsA("Model") and target:IsDescendantOf(workspace) then
				if (target:GetPivot().Position - from):Cross(way).Magnitude > 30 then
					continue
				end
				local middle, size = Stage.box(target)
				local gap = middle - from
				local far = gap:Dot(way)
				local beside = gap - way * far
				local reach = math.max(size.X, size.Z) / 2 + 2.5
				if far > 1 and far < best and Vector3.new(beside.X, 0, beside.Z).Magnitude < reach then
					best, tall = far, size.Y
					lift = if tall > BODY * 1.5 then beside.Y + tall * 0.18 else 0
				end
			end
		end
	end
	return best, tall, lift
end

function Throw.card(
	name: string,
	start: Vector3,
	from: Vector3,
	way: Vector3,
	step: number,
	rich: number,
	fire: boolean?
): Bolt
	local plane = PLANES[step] or PLANES[1]
	local flight = CFrame.lookAlong(Vector3.zero, way)
	local normal = (flight:VectorToWorldSpace(plane.normal.Unit) - way * TILT).Unit
	local disc = CFrame.lookAlong(Vector3.zero, normal, way)
	local first = ViewAngle.first()
	local far, tall, lift = ahead(from, way)
	local big = math.clamp(tall / BODY, 1, 2.6)
	local size = plane.size * (if name == "Great" then 1.1 else 1) * (if first then 1 else FLYING)
	local piece = Stage.take(name)
	local back = math.min(far, OUT)
	-- straight ahead it would fly hidden behind its own wielder: left and right in turn it goes round
	local swing = flight:VectorToWorldSpace(Vector3.new(if step % 2 == 0 then -1 else 1, 0.45, 0))
		* (if first then 0.5 else SWING * math.clamp(far / 16, 0.45, 1))
	Stage.star(start, 0.24, way, math.ceil(4 * rich))

	local born, off = os.clock(), start - from
	local clocks, goals = { 0 }, { from }
	local function where(t: number): Vector3
		local goal = goals[#goals]
		for i = #clocks, 2, -1 do
			if t >= clocks[i] then
				break
			end
			goal = goals[i - 1]:Lerp(goals[i], math.clamp((t - clocks[i - 1]) / (clocks[i] - clocks[i - 1]), 0, 1))
		end
		local gone = (goal - from).Magnitude
		return goal
			+ off * (1 - math.clamp(t / JOIN, 0, 1)) ^ 2 * (1 - math.min(gone / back, 1))
			+ swing * math.sin(math.pi * math.min(gone / back, 1))
			+ Vector3.new(0, lift * Stage.ease(gone / far, 0, 1), 0)
	end
	local grown = 0
	local comet = Light.comet((if first then 0.5 else 0.8) * size, TAIL, where)
	local shed = 0
	local flames: ParticleEmitter? = nil -- the page of a fire mage burns as it flies
	local tail = Kit.part("PageFire")
	if fire then
		local emitter =
			Kit.emitter(Paint.PUFF.fire, Paint.colors("Fire").main, if first then 0.7 else math.clamp(far / 20, 1.2, 3))
		emitter.Rate, emitter.Enabled = 90, true
		emitter.Parent = tail
		flames = emitter
	end
	local function draw(age: number)
		local shown = where(age)
		tail.CFrame = CFrame.new(shown)
		-- larger the further it is from the eye, and as large as what it is thrown at asks for
		local eye = (shown - workspace.CurrentCamera.CFrame.Position).Magnitude
		grown = size
			* math.clamp(eye / 17, if first then 0.6 else 0.75, 1.4)
			* (1 + (big - 1) * math.clamp((goals[#goals] - from).Magnitude / far, 0, 1))
			* math.clamp(0.55 + age / 0.1, 0.55, 1)
		if piece then
			piece.part.CFrame = Stage.at(piece, CFrame.new(shown) * disc * CFrame.Angles(0, 0, plane.spin * age), grown)
		end
		comet.step(age)
		if age > 0.1 + shed * 0.12 then
			shed += 1
			Stage.leaf(shown, way * 14, math.ceil(rich), 0.7, 0.4, 0.5)
		end
	end
	draw(0)
	local drawing = RunService.PreRender:Connect(function()
		draw(os.clock() - born)
	end)
	return {
		move = function(at)
			local age = os.clock() - born
			if age > clocks[#clocks] + 0.001 then
				table.insert(clocks, age)
				table.insert(goals, at)
			else
				goals[#goals] = at
			end
		end,
		stop = function(at, met)
			drawing:Disconnect()
			if flames then
				flames.Enabled = false
			end
			Debris:AddItem(tail, 1.5)
			local age = os.clock() - born
			table.insert(clocks, math.max(age, clocks[#clocks] + 0.001))
			table.insert(goals, at)
			local gone = (at - from).Magnitude + 0.01
			back = math.min(back, gone)
			if met then
				far = gone
			end
			draw(clocks[#clocks])
			comet.stop(clocks[#clocks])
			local place = where(clocks[#clocks])
			local function crack() -- the scraps fly on the way the card flew, and are gone before the next one comes
				Stage.leaf(place, way * 34, math.ceil((if met then 6 else 4) * rich), 0.45, 0.32 * grown, 0.38)
			end
			if not (met and piece) then
				if piece then
					Stage.give(piece)
				end
				crack()
				return
			end
			-- it sticks out of the body, edge first, trembles and cracks
			local stuck = CFrame.lookAlong(place - way * 0.75 * grown, normal, way)
			local lean = math.random() * 0.6 - 0.3
			Stage.run(STICK, function(t)
				local shake = 0.12 * math.sin(t * 150) * (1 - t / STICK)
				piece.part.CFrame = Stage.at(piece, stuck * CFrame.Angles(shake, 0, lean), grown)
			end, function()
				Stage.give(piece)
				crack()
			end)
		end,
	}
end

return Throw
