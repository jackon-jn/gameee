--!strict
-- The first draw: one card rises spinning before the wielder and becomes a whole deck that streams round the body into
-- the closed book; the hands strike it, and it is thrown open.
local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local SoulKit = require(Client.WeaponFx.SoulKit)
local ViewAngle = require(Client.ViewAngle)

local Stage = require(script.Parent.Stage)
local Worn = require(script.Parent.Worn)

local Opening = {}

local OPEN = 1.2 -- seconds at which the clip throws the book open
local DECK = 26
local ease = Stage.ease

local function mine(char: Model): boolean
	local subject = workspace.CurrentCamera.CameraSubject
	return subject ~= nil and subject:IsDescendantOf(char) and ViewAngle.first()
end

local function headingOf(char: Model): CFrame?
	local torso, body = char:FindFirstChild("Torso"), char.PrimaryPart
	if not (torso and torso:IsA("BasePart") and body) then
		return nil
	end
	return CFrame.new(torso.Position) * body.CFrame.Rotation
end

-- The burst of light and leaf as the covers fly apart.
function Opening.burst(char: Model, rich: number, small: number)
	local at = Worn.place(char)
	if not at then
		return
	end
	local up = Vector3.new(0, 1, 0)
	Stage.star(at + up * 0.4, 1.5 * small, up, math.ceil(20 * rich))
	Stage.leaf(at + up * 0.4, up * 22, math.ceil(24 * rich), 0.75, 1.2 * small)
	Stage.glitter(at + up * 0.4, math.ceil(24 * rich), small)
	Kit.flash(at + up, Stage.GOLD, 16)
end

function Opening.show(char: Model, rich: number)
	Worn.opens(char, OPEN)
	local first = mine(char)
	local small = if first then 0.6 else 1
	-- the first card: out of the ground, turning, and still for a blink with its face to the wielder's back
	Stage.fly("Wheel", 0.42, function(t)
		local heading = headingOf(char)
		if not heading then
			return nil, 0
		end
		local u = ease(t, 0, 0.32)
		local low = if first then -2.2 else -3.2
		local at = heading * CFrame.new(0, low + (0.7 - low) * u, if first then -4.6 else -2.9)
		return at * CFrame.Angles(0, math.pi + (1 - u) * 11, 0), 1.55 * small * (1 + 0.25 * ease(t, 0.34, 0.42))
	end)
	task.delay(0.4, function()
		local heading = headingOf(char)
		if heading then
			local at = heading * Vector3.new(0, 0.7, if first then -4.6 else -2.9)
			Stage.star(at, 1.1 * small, Vector3.yAxis, math.ceil(12 * rich))
			Stage.leaf(at, Vector3.new(0, 14, 0), math.ceil(8 * rich), 1, small)
		end
	end)
	local amount = math.ceil(DECK * math.clamp(rich, 0.5, 1))
	for i = 1, amount do
		local start = 0.38 + 0.36 * (i / amount)
		local side = if i % 2 == 0 then 1 else -1 -- two streams that cross
		local flight = 0.52
		task.delay(start, function()
			Stage.fly(Stage.CARDS[i % 5 + 1], flight, function(t)
				local heading, book = headingOf(char), Worn.place(char)
				if not heading or not book then
					return nil, 0
				end
				local u = t / flight
				local a = side * u * 6.6
				local wide = 1.2 + 1.7 * math.sin(math.pi * math.min(u * 1.25, 1))
				local center = heading * CFrame.new(0, 0, if first then -4.4 else 0)
				local round = center
					* Vector3.new(
						math.sin(a) * wide,
						0.7 + side * 1.5 * math.sin(u * 5) - 0.4 * u,
						-math.cos(a) * wide - (1 - u) * (if first then 0 else 1.4)
					)
				local join = ease(u, 0.62, 1)
				local at = round:Lerp(book + Vector3.new(0, 0.15, 0), join)
				local lies = heading.Rotation * CFrame.Angles(-math.pi / 2, 0, 0)
				local turns = heading.Rotation * CFrame.Angles(u * 9, a + math.pi, side * 0.5)
				return CFrame.new(at) * turns:Lerp(lies, join), (0.95 - 0.2 * join) * small * ease(u, 0, 0.12)
			end)
		end)
	end
	-- the hands strike the closed book, then it is thrown open
	task.delay(0.98, function()
		local at = Worn.place(char)
		if at then
			Kit.burst(SoulKit.PUFF, CFrame.new(at), Color3.fromRGB(214, 190, 148), 0.6 * small, math.ceil(5 * rich))
		end
	end)
	task.delay(OPEN + 0.03, Opening.burst, char, rich, small)
end

-- Every later draw: the book snaps open and the cards fan out of it.
function Opening.quick(char: Model, rich: number)
	Worn.opens(char, 0.08)
	task.delay(0.12, function()
		local at = Worn.place(char)
		if at then
			local small = if mine(char) then 0.5 else 0.9
			Stage.star(at, 0.7 * small, Vector3.yAxis, math.ceil(7 * rich))
			Stage.leaf(at, Vector3.new(0, 16, 0), math.ceil(8 * rich), 0.7, small)
		end
	end)
end

return Opening
