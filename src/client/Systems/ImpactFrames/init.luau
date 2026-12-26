--!strict
-- The one picture of a parry and of a dodge at the last moment, shared by every weapon and drawn for every player. Both
-- are read from character attributes the server writes: `Guard` ("parry|seq", Combat.Harm) and `Dodge` (a number that
-- goes up, JustDodge). Flat billboard pictures from a small pool, no parts. When what shows: Shared.ImpactConfig.answer.
local ContentProvider = game:GetService("ContentProvider")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.ImpactConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local Combat = require(script.Parent.Combat)
local ScreenFeel = require(script.Parent.Parent.FireballFx.Feel)
local ViewAngle = require(script.Parent.Parent.ViewAngle)

local RING_IMAGE = "rbxassetid://116604875426361" -- a thin broken ring, as in FireballFx.Kit
local STREAK_IMAGE = "rbxassetid://78137628214357" -- a spark streak, its bright head at the top, as in FireballFx.Kit
local POOL = 3 -- bursts that can show at once; the oldest is taken over
local CANVAS = Config.CANVAS

-- rings, back to front: red copy, cyan copy, second, main
type Burst = { gui: BillboardGui, rings: { ImageLabel }, streaks: { ImageLabel }, serial: number }

local ImpactFrames = {}

local player = Players.LocalPlayer
local pool: { Burst } = {}
local nextBurst = 0
local lastOn: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local parriedAt: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local heldAt: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

local function scale(x: number, y: number): UDim2
	return UDim2.fromScale(x / CANVAS, y / CANVAS)
end

-- A point `x`, `y` studs right of and below the centre of the canvas.
local function at(x: number, y: number): UDim2
	return UDim2.fromScale(0.5 + x / CANVAS, 0.5 + y / CANVAS)
end

local function build(): Burst
	local gui = Instance.new("BillboardGui")
	gui.Name = "ImpactBurst"
	gui.LightInfluence = 0
	gui.MaxDistance = 150
	gui.ResetOnSpawn = false
	gui.Enabled = false
	local function label(image: string): ImageLabel
		local made = Instance.new("ImageLabel")
		made.AnchorPoint = Vector2.new(0.5, 0.5)
		made.BackgroundTransparency = 1
		made.Image = image
		made.Parent = gui
		return made
	end
	local made: Burst = { gui = gui, rings = {}, streaks = {}, serial = 0 }
	for _ = 1, 4 do
		table.insert(made.rings, label(RING_IMAGE))
	end
	for _ = 1, Config.STREAKS do
		table.insert(made.streaks, label(STREAK_IMAGE))
	end
	gui.Parent = player:WaitForChild("PlayerGui")
	return made
end

-- The next pooled burst, blank, on `root`, `studs` from it in camera space; gone again after `seconds`.
local function take(root: BasePart, studs: Vector3, size: number, seconds: number): Burst
	nextBurst = nextBurst % POOL + 1
	local old: Burst? = pool[nextBurst]
	local burst: Burst = if old and old.gui.Parent then old else build()
	pool[nextBurst] = burst
	burst.serial += 1
	local serial = burst.serial
	for _, ring in burst.rings do
		ring.Visible = false
	end
	for _, streak in burst.streaks do
		streak.Visible = false
	end
	burst.gui.Adornee = root
	burst.gui.StudsOffset = studs
	burst.gui.Size = UDim2.fromScale(CANVAS * size, CANVAS * size) -- scale of a BillboardGui is studs
	burst.gui.Enabled = true
	task.delay(seconds, function()
		if burst.serial == serial then
			burst.gui.Enabled = false
		end
	end)
	return burst
end

local function tween(object: Instance, seconds: number, goal: { [string]: any }, ease: Enum.EasingDirection?)
	local info = TweenInfo.new(seconds, Enum.EasingStyle.Quad, ease or Enum.EasingDirection.Out)
	TweenService:Create(object, info, goal):Play()
end

-- Every ring grows the same way; each fades in its own time.
local function ring(label: ImageLabel, color: { number }, place: UDim2, fade: number, ease: Enum.EasingDirection?)
	local spec = Config.RING
	label.ImageColor3 = rgb(color)
	label.ImageTransparency = 0
	label.Position = place
	label.Size = scale(spec.from, spec.from)
	label.Visible = true
	tween(label, spec.seconds, { Size = scale(spec.to, spec.to) })
	tween(label, fade, { ImageTransparency = 1 }, ease)
end

local function streak(
	label: ImageLabel,
	color: { number },
	from: UDim2,
	to: UDim2,
	size: UDim2,
	turn: number,
	life: number
)
	label.ImageColor3 = rgb(color)
	label.ImageTransparency = 0
	label.Position = from
	label.Size = size
	label.Rotation = turn
	label.Visible = true
	tween(label, life, { Position = to, ImageTransparency = 1 })
end

local function draw(root: BasePart, look: Config.Look, rings: boolean, inEyes: boolean)
	local camera = workspace.CurrentCamera
	local size, studs = look.size, Vector3.new(0, 0, 2)
	if inEyes then -- round the body it would stand behind the eyes or fill the view
		size *= Config.FIRST.size
		studs = Vector3.new(0, 0, -Config.FIRST.ahead) - camera.CFrame:PointToObjectSpace(root.Position)
	end
	local spark, after = Config.SPARK, Config.AFTERIMAGE
	local burst = take(root, studs, size, math.max(spark.life[2], after.seconds, Config.RING.seconds))

	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local count = if touch then look.sparks.touch else look.sparks.full
	local turn = math.random() * 360
	for index = 1, count do
		local degrees = turn + index * 360 / count
		local x, y = math.cos(math.rad(degrees)), math.sin(math.rad(degrees))
		streak(
			burst.streaks[index],
			look.ring,
			at(x * spark.from, y * spark.from),
			at(x * spark.to, y * spark.to),
			scale(spark.width, spark.length),
			degrees + 90, -- the picture's head is at its top
			spark.life[1] + math.random() * (spark.life[2] - spark.life[1])
		)
	end
	-- the afterimages trail behind the way the body moves, as seen on screen
	local side = if root.AssemblyLinearVelocity:Dot(camera.CFrame.RightVector) < 0 then 1 else -1
	for index = 1, look.afterimages do
		local x, y = side * (1.5 + index * 0.5), if index == 1 then -0.8 else 0.9
		streak(
			burst.streaks[count + index],
			look.ring,
			at(x, y),
			at(x + side * 1.5, y),
			scale(after.width, after.length),
			180 + side * 90,
			after.seconds
		)
	end

	if rings then
		local fringe = Config.FRINGE
		for index, color in { fringe.red, fringe.cyan } do
			local pixels = if index == 1 then -fringe.pixels else fringe.pixels
			-- In: whole for its first frames, there are only three
			ring(burst.rings[index], color, UDim2.new(0.5, pixels, 0.5, 0), fringe.seconds, Enum.EasingDirection.In)
		end
		if look.second then
			ring(burst.rings[3], look.second, at(Config.RING.split, 0), Config.RING.seconds)
		end
		ring(burst.rings[4], look.ring, at(0, 0), Config.RING.seconds)
	end
end

-- The pose stands still at most once per GAP: the hits of one blow, or two who parry it, never add up.
local function hold(char: Model, seconds: number)
	local now = os.clock()
	if now - (heldAt[char] or -math.huge) >= Config.GAP then
		heldAt[char] = now
		Combat.freeze(char, seconds)
	end
end

local function show(char: Model, value: any)
	local root = char:FindFirstChild("HumanoidRootPart")
	local own = char == player.Character
	local now = os.clock()
	local answer = Config.answer(value, now - (lastOn[char] or -math.huge), GuiService.ReducedMotionEnabled, own)
	if not answer or not (root and root:IsA("BasePart")) then
		return
	end
	lastOn[char] = now
	if answer.look == Config.LOOKS.Parry then
		parriedAt[char] = now
	end
	hold(char, answer.look.freeze)
	draw(root, answer.look, answer.rings, own and ViewAngle.first())
	if answer.flash then
		ScreenFeel.impactFrame() -- a flash of contrast with less colour; the colour split is the ring's
	end
end

local function watch(char: Model)
	for _, name in { "Guard", "Dodge" } do
		-- Two blows in one frame leave only the last value: a parry right before another blow draws nothing.
		char:GetAttributeChangedSignal(name):Connect(function()
			show(char, char:GetAttribute(name))
		end)
	end
end

local function join(who: Player)
	who.CharacterAdded:Connect(watch)
	if who.Character then
		watch(who.Character)
	end
end

function ImpactFrames.start()
	Players.PlayerAdded:Connect(join)
	for _, who in Players:GetPlayers() do
		join(who)
	end
	-- Only a player's weapon sends Combat.Hit, so only a player who was parried freezes too, never a monster. Someone else
	-- who hits the same body within the window is taken for the parried one: a few frames of a wrong freeze. One's own blow
	-- already had its hit-stop as it landed; this comes a round trip later and would stop it twice.
	Net.onClient("Combat.Hit", function(attacker: any, target: any, name: any, step: any)
		local other = typeof(attacker) == "Instance" and attacker:IsA("Model") and attacker ~= player.Character
		if not (other and Combat.stops(attacker, name, step)) then
			return
		end
		task.wait() -- the parry's `Guard` can arrive just after its hit
		if os.clock() - (parriedAt[target] or -math.huge) < Config.ATTACKER_WINDOW then
			hold(attacker, Config.LOOKS.Parry.freeze)
		end
	end)
	ContentProvider:PreloadAsync({ RING_IMAGE, STREAK_IMAGE }) -- else the first burst is over before they load
end

return ImpactFrames
