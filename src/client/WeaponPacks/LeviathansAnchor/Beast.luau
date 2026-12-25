--!strict
-- The beast of the Leviathan's Anchor: a broad head with a jaw, a body of 14 bones and a tail fluke, made by
-- art/leviathansanchor/beast.py. `Beast.make` gives one that can be laid along any spine (the small one round the blade),
-- `Beast.swim` sends one along a curve (the summon).
local RunService = game:GetService("RunService")

local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local Water = require(script.Parent.Water)

local Beast = {}

local BONES = 14
local SPACING = 26.8 / (BONES - 1) -- studs between two bones
local TURN = CFrame.Angles(0, math.pi, 0) -- how the import turns a bone
local VEIL = 0.12 -- it is water, not flesh: a little see-through
Beast.BONES = BONES
Beast.LENGTH = 36.8 -- studs from the neck to the end of the fluke
Beast.SPACING = SPACING

-- A curve through points, walked by studs --------------------------------------------------------------------------------------

export type Curve = { length: number, at: (studs: number) -> Vector3 }

function Beast.curve(points: { Vector3 }): Curve
	local count = #points
	local function raw(u: number): Vector3
		local i = math.clamp(math.floor(u), 0, count - 2)
		local k = u - i
		local b, c = points[i + 1], points[i + 2]
		local a, d = points[i] or b * 2 - c, points[i + 3] or c * 2 - b
		return 0.5 * (b * 2 + (c - a) * k + (a * 2 - b * 5 + c * 4 - d) * k ^ 2 + (b * 3 - a - c * 3 + d) * k ^ 3)
	end
	local steps = (count - 1) * 16
	local spots, studs = { raw(0) }, { 0 }
	for i = 1, steps do
		spots[i + 1] = raw(i / 16)
		studs[i + 1] = studs[i] + (spots[i + 1] - spots[i]).Magnitude
	end
	local length = studs[steps + 1]
	return {
		length = length,
		at = function(want)
			if want <= 0 then
				return spots[1]
			end
			local low, high = 1, steps + 1
			if want >= length then
				return spots[high]
			end
			while high - low > 1 do
				local middle = (low + high) // 2
				if studs[middle] <= want then
					low = middle
				else
					high = middle
				end
			end
			return spots[low]:Lerp(spots[high], (want - studs[low]) / math.max(studs[high] - studs[low], 1e-3))
		end,
	}
end

-- The model ----------------------------------------------------------------------------------------------------------------------

export type Creature = {
	-- lays the body along 14 frames from the neck to the tail (they look forward, +Y is the back); `mouth` in radians;
	-- `seen` 0 to 1; `beat` turns the fluke
	lay: (frames: { CFrame }, mouth: number, seen: number, beat: number) -> (),
	drop: () -> (),
	parts: { [string]: MeshPart },
}

function Beast.make(scale: number): Creature?
	local parts: { [string]: MeshPart } = {}
	for _, name in { "Head", "Jaw", "Eyes", "Body", "Fluke" } do
		local part = Water.piece(name)
		if not part then
			return nil
		end
		part.Size = Water.SHAPES[name].size * scale
		part.Transparency = 1
		parts[name] = part
	end
	local body = parts.Body
	local bones: { Bone } = table.create(BONES)
	for i = 0, BONES - 1 do
		local bone = Instance.new("Bone")
		bone.Name = string.format("Body%02d", i)
		bone.CFrame = CFrame.new((Vector3.new(0, -i * SPACING, 0) - Water.SHAPES.Body.middle) * scale) * TURN
		bone.Parent = body
		bones[i + 1] = bone
	end
	for _, part in parts do
		part.Parent = Kit.folder()
	end

	local function clear(at: Vector3): number -- right before the camera it makes room
		local studs = (at - workspace.CurrentCamera.CFrame.Position).Magnitude
		return math.clamp((studs - 2.2 * scale - 1) / (3 * scale), 0, 1)
	end

	return {
		parts = parts,
		lay = function(frames, mouth, seen, beat)
			local neck = frames[1]
			local face, trunk = clear(neck * Vector3.new(0, 0, -3 * scale)), 1
			for i = 1, BONES, 2 do
				trunk = math.min(trunk, clear(frames[i].Position))
			end
			for _, name in { "Head", "Jaw", "Eyes" } do
				local at = CFrame.new(Water.SHAPES[name].middle * scale)
				parts[name].CFrame = neck * (if name == "Jaw" then CFrame.Angles(-mouth, 0, 0) * at else at)
				parts[name].Transparency = 1 - (1 - VEIL) * seen * face
			end
			local tail = frames[BONES]
			parts.Fluke.CFrame = CFrame.fromMatrix(tail.Position, -tail.RightVector, -tail.LookVector, tail.UpVector)
				* CFrame.Angles(beat, 0, 0)
				* CFrame.new(Water.SHAPES.Fluke.middle * scale)
			parts.Fluke.Transparency = 1 - (1 - VEIL) * seen * clear(tail.Position)
			body.Transparency = 1 - (1 - VEIL) * seen * trunk
			body.CFrame = CFrame.new(frames[BONES // 2].Position)
			for i, bone in bones do
				-- a bone's Y runs toward the neck, its Z toward the back
				local frame = frames[i]
				local want = CFrame.fromMatrix(frame.Position, frame.RightVector, frame.LookVector, frame.UpVector)
				bone.Transform = (body.CFrame * bone.CFrame):Inverse() * want * TURN
			end
		end,
		drop = function()
			for _, part in parts do
				part:Destroy()
			end
		end,
	}
end

-- Swimming -----------------------------------------------------------------------------------------------------------------------

-- The way its back points: `up`, but turned with the way it swims.
local function pose(at: Vector3, way: Vector3, back: Vector3): CFrame
	local up = back - way * back:Dot(way)
	up = if up.Magnitude > 0.05 then up.Unit else way:Cross(Vector3.xAxis).Unit
	return CFrame.lookAlong(at, way, up)
end

-- The spine of a beast whose neck is `head` studs along the curve. A wave runs through the body, up and down like a whale's.
function Beast.spine(curve: Curve, head: number, scale: number, back: Vector3, clock: number, swing: number): { CFrame }
	local spacing = SPACING * scale
	local function at(studs: number, behind: number): Vector3
		local wave = math.sin(behind * 0.62 - clock * 7) * scale * swing * math.min(math.max(behind, 0) * 0.07, 0.8)
		return curve.at(studs) + back * wave
	end
	local frames = table.create(BONES)
	for i = 0, BONES - 1 do
		local studs = head - spacing * i
		local way = at(studs + spacing * 0.5, i - 0.5) - at(studs - spacing * 0.5, i + 0.5)
		if studs <= 0 or studs >= curve.length or way.Magnitude < 1e-3 then
			local s = math.clamp(studs, 0.2, curve.length - 0.2)
			way = curve.at(s + 0.2) - curve.at(s - 0.2)
		end
		local frame = pose(at(studs, i), way.Unit, back)
		back = frame.UpVector * 0.85 + back * 0.15
		frames[i + 1] = frame
	end
	return frames
end

export type Swim = {
	curve: Curve,
	scale: number,
	seconds: number, -- until the tail has reached the end of the curve
	back: Vector3, -- where its back points at the start
	travel: (k: number) -> number, -- 0 to 1 of the whole way (curve and length of the beast) for 0 to 1 of the time
	mouth: (head: number) -> number, -- radians, for the studs its neck has gone
	step: ((frames: { CFrame }, head: number, dt: number) -> ())?,
}

function Beast.swim(swim: Swim)
	local creature = Beast.make(swim.scale)
	if not creature then
		return
	end
	local lamp = Instance.new("PointLight") -- it is seen at night
	lamp.Color, lamp.Range, lamp.Brightness, lamp.Shadows = Color3.fromRGB(200, 215, 230), 16 * swim.scale, 0.8, false
	lamp.Parent = creature.parts.Head
	local born, far = os.clock(), swim.curve.length + Beast.LENGTH * swim.scale
	local link: RBXScriptConnection
	link = RunService.PreRender:Connect(function(dt)
		local age = os.clock() - born
		if age >= swim.seconds then
			link:Disconnect()
			creature.drop()
			return
		end
		local head = far * swim.travel(age / swim.seconds)
		local frames = Beast.spine(swim.curve, head, swim.scale, swim.back, age, 1)
		creature.lay(frames, swim.mouth(head), 1, math.sin(age * 9) * 0.35)
		if swim.step then
			swim.step(frames, head, dt)
		end
	end)
end

-- As small as a grain before the camera, for four seconds: the first big one then comes without a stop.
function Beast.warm()
	local grain = Beast.make(0.004)
	if not grain then
		return
	end
	local born = os.clock()
	local link: RBXScriptConnection
	link = RunService.PreRender:Connect(function()
		if os.clock() - born > 4 then
			link:Disconnect()
			grain.drop()
			return
		end
		local frames, eye = {}, workspace.CurrentCamera.CFrame * CFrame.new(1.8, -1, -6)
		for i = 1, Beast.BONES do
			frames[i] = eye * CFrame.new(0, 0, i * Beast.SPACING * 0.004)
		end
		grain.lay(frames, 0.3, 1, 0)
	end)
end

return Beast
