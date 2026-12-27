--!strict
-- The bound moon: a moon half as wide again as before, with two big chains crossed over it. The moon itself is the
-- Sky's (this file owns its size); the chains are rounded frames on a billboard far out along the moon's direction, so
-- hills, the World Tree and the painted clouds hide them. Client only; hidden, it writes nothing.
local ChainedMoon = {}

local BOUND = true -- off: the old moon, no chains
ChainedMoon.DEGREES = if BOUND then 14 else 9 -- the moon's width in the sky

-- Behind every landmark and the painted clouds (5,600): nearer, the chains would be drawn over the World Tree from afar.
-- shortcut: haze turns the far chains towards the sky's own colour, 5,000 if they are lost on the moon in Studio.
local DISTANCE = 12000
local SPAN = 2.05 -- half the billboard's side, in moon radii
-- all in moon radii
local LENGTH, WIDTH, WIRE = 0.5, 0.32, 0.1
local PITCH = LENGTH - WIRE * 1.7 -- each link reaches through the next one's end
local FADE_FROM, FADE_TO = 1.05, 1.85 -- past the moon's edge the chains go out in the dark
local LIT, DARK = Color3.fromRGB(104, 114, 146), Color3.fromRGB(24, 27, 42) -- cold steel: seen on the moon and beside it

-- from, bow (the middle is pulled there, so a chain lies round a ball, not on a plate), to; +Y is down, as on a gui
local CHAINS = {
	{ Vector2.new(-1.78, -0.78), Vector2.new(0.2, -0.5), Vector2.new(1.55, 1.12) },
	{ Vector2.new(-1.62, 1.1), Vector2.new(-0.1, 0.55), Vector2.new(1.75, -0.8) },
}

type Link = { at: Vector2, turn: number, flat: boolean } -- `flat`: seen from the side, as a bar

local function along(chain: { Vector2 }, t: number): Vector2
	return chain[1]:Lerp(chain[2], t):Lerp(chain[2]:Lerp(chain[3], t), t)
end

-- The links of a chain, one PITCH apart along its curve.
local function links(chain: { Vector2 }): { Link }
	local made: { Link } = {}
	local last = chain[1]
	for i = 1, 400 do
		local at = along(chain, i / 400)
		if (at - last).Magnitude >= PITCH then
			local run = at - last
			table.insert(made, {
				at = (at + last) / 2,
				turn = math.deg(math.atan2(run.Y, run.X)),
				flat = #made % 2 == 1,
			})
			last = at
		end
	end
	return made
end

local function steel(parent: Instance)
	local shade = Instance.new("UIGradient")
	shade.Color = ColorSequence.new(LIT, DARK)
	shade.Rotation = 90
	shade.Parent = parent
end

-- One link; returns what shows it (0 to 1).
local function draw(gui: BillboardGui, link: Link): (number) -> ()
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5 + link.at.X / SPAN / 2, 0.5 + link.at.Y / SPAN / 2)
	frame.Size = UDim2.fromScale(LENGTH / SPAN / 2, (if link.flat then WIRE else WIDTH) / SPAN / 2)
	frame.Rotation = link.turn
	frame.BackgroundColor3 = Color3.new(1, 1, 1)
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.ZIndex = if link.flat then 2 else 1 -- a link seen from the side has the near half of itself over the next
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = frame
	local past = math.clamp((link.at.Magnitude - FADE_FROM) / (FADE_TO - FADE_FROM), 0, 1)
	local most = 1 - past
	frame.Parent = gui
	if link.flat then
		steel(frame)
		return function(visible)
			frame.BackgroundTransparency = 1 - most * visible
		end
	end
	local ring = Instance.new("UIStroke")
	ring.StrokeSizingMode = Enum.StrokeSizingMode.ScaledSize -- a share of the link's width: the billboard has no pixels
	ring.BorderStrokePosition = Enum.BorderStrokePosition.Inner
	ring.Thickness = WIRE / WIDTH
	ring.Color = Color3.new(1, 1, 1)
	ring.Transparency = 1
	steel(ring)
	ring.Parent = frame
	return function(visible)
		ring.Transparency = 1 - most * visible
	end
end

-- The invisible part to keep under the camera; `show` (0 to 1); `follow`, every frame, does nothing while hidden.
function ChainedMoon.build(): (Part, (visible: number) -> (), (eye: Vector3, toMoon: Vector3) -> ())
	local part = Instance.new("Part")
	part.Name = "MoonChains"
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Transparency = 1
	part.Size = Vector3.one
	local gui = Instance.new("BillboardGui")
	local side = 2 * DISTANCE * math.tan(math.rad(ChainedMoon.DEGREES / 2)) * SPAN
	gui.Size = UDim2.fromScale(side, side) -- scale is studs on a BillboardGui
	gui.LightInfluence = 0
	gui.MaxDistance = 1e9
	gui.Active = false
	gui.Enabled = false
	gui.Parent = part
	local shows: { (number) -> () } = {}
	for _, chain in CHAINS do
		for _, link in links(chain) do
			table.insert(shows, draw(gui, link))
		end
	end
	local shown = 0
	local function show(visible: number)
		visible = if BOUND then math.round(visible * 50) / 50 else 0 -- in steps, so a slow dusk is not a write a frame
		if visible == shown then
			return
		end
		shown = visible
		gui.Enabled = visible > 0
		for _, set in shows do
			set(visible)
		end
	end
	return part,
		show,
		function(eye, toMoon)
			if shown > 0 then
				part.CFrame = CFrame.new(eye + toMoon * DISTANCE)
			end
		end
end

return ChainedMoon
