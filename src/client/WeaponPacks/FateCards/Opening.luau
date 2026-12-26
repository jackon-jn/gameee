--!strict
-- The first draw: one card rises spinning before the wielder and becomes a deck, two rings round the body whose cards
-- run one by one into the closed book; the hands strike it, and it is thrown open.
local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local ViewAngle = require(Client.ViewAngle)

local Stage = require(script.Parent.Stage)
local Worn = require(script.Parent.Worn)

local Opening = {}

local OPEN = 1.2 -- seconds at which the clip throws the book open
local BREAK = 0.28 -- the first card becomes the deck
local DECK = 12
local LEAVE, NEXT, JOIN = 0.3, 0.026, 0.13 -- the first card leaves its ring, the time to the next, its way to the book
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
	Stage.leaf(at + up * 0.4, up * 22, math.ceil(18 * rich), 0.75, small, 0.8)
	Stage.glitter(at + up * 0.4, math.ceil(24 * rich), small)
	Kit.flash(at + up, Stage.GOLD, 16)
end

function Opening.show(char: Model, rich: number)
	Worn.opens(char, OPEN)
	local first = mine(char)
	local small = if first then 0.6 else 1
	local front = if first then -4.6 else -2.9
	-- the first card: out of the ground, turning, and still for a blink with its face to the wielder's back
	Stage.fly("Wheel", BREAK + 0.03, function(t)
		local heading = headingOf(char)
		if not heading then
			return nil, 0
		end
		local u = ease(t, 0, BREAK - 0.06)
		local low = if first then -2.2 else -3.2
		local at = heading * CFrame.new(0, low + (0.7 - low) * u, front)
		return at * CFrame.Angles(0, math.pi + (1 - u) * 8, 0), 1.9 * small
	end)
	task.delay(BREAK, function()
		local heading = headingOf(char)
		if heading then
			Stage.star(heading * Vector3.new(0, 0.7, front), small, Vector3.yAxis, math.ceil(8 * rich))
		end
	end)
	-- it is a whole deck: two level rings of six open round the body, one turning against the other, and card by card
	-- they run into the book and lie down in it as pages
	for i = 1, DECK do
		local upper = i % 2 == 0
		local side = if upper then 1 else -1
		local leaves = LEAVE + (i - 1) * NEXT -- seconds after the rings begin to open
		task.delay(BREAK, function()
			Stage.fly(Stage.CARDS[i % 5 + 1], leaves + JOIN, function(t)
				local heading, book = headingOf(char), Worn.place(char)
				if not heading or not book then
					return nil, 0
				end
				local opened = ease(t, 0, 0.2)
				local a = side * (i * math.pi * 2 / DECK + 3.4 * t) * (0.2 + 0.8 * opened)
				local wide = (if first then 2.1 else 3.1) * opened
				local middle = heading * CFrame.new(0, 0, front * (1 - opened) + (if first then front * opened else 0))
				local out = heading:VectorToWorldSpace(Vector3.new(math.sin(a), 0, -math.cos(a)))
				local high = if upper then 1.75 else -0.75
				local ring = middle.Position + out * wide + Vector3.new(0, 0.7 + (high * small - 0.7) * opened, 0)
				local u = math.clamp((t - leaves) / JOIN, 0, 1)
				local join = u * u * (3 - 2 * u)
				local above = book + Vector3.new(0, 0.9 * small, 0)
				local at = ring:Lerp(above, join) + Vector3.new(0, 0.8 * math.sin(math.pi * u), 0)
				local stands = CFrame.lookAlong(Vector3.zero, out)
				local lies = heading.Rotation * CFrame.Angles(-math.pi / 2, 0, 0)
				return CFrame.new(at) * stands:Lerp(lies, join), (1.35 - 0.6 * join) * small * (0.4 + 0.6 * opened)
			end)
		end)
		task.delay(BREAK + leaves + JOIN, function() -- a page now: it sinks into the book
			Stage.fly("Leaf", 0.14, function(t)
				local heading, book = headingOf(char), Worn.place(char)
				if not heading or not book then
					return nil, 0
				end
				local at = book + Vector3.new(0, 0.9 * small * (1 - t / 0.14), 0)
				return CFrame.new(at) * heading.Rotation, 0.85 * small
			end)
		end)
	end
	-- the hands strike the closed book, then it is thrown open
	task.delay(0.98, function()
		local at = Worn.place(char)
		if at then
			Stage.leaf(at, Vector3.new(0, 9, 0), math.ceil(6 * rich), 1.4, 0.6 * small, 0.5)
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
