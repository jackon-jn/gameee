--!strict
-- The one picture of a parry and of a dodge, shared by every weapon. A parry is read from the character attribute
-- `Guard` ("parry|seq", server Combat.Harm) of any player; Combat.Hit, sent right after it, names the attacker. A dodge
-- is TrainingYard.Dodged "Dodge" (the training counter: walked out of, or its blow did no damage). Flat billboard
-- pictures from a small pool, no parts. Reduced Motion: no flash and no rings, the streaks and the freeze stay.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.ImpactConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local Feel = require(script.Parent.Parent.Feel)
local ScreenFeel = require(script.Parent.Parent.FireballFx.Feel)

local RING_IMAGE = "rbxassetid://116604875426361" -- a thin broken ring, as in FireballFx.Kit
local POOL = 3 -- bursts that can show at once; the oldest is taken over
local CANVAS = Config.CANVAS

type Burst = { gui: BillboardGui, rings: { ImageLabel }, streaks: { Frame }, serial: number }

local ImpactFrames = {}

local player = Players.LocalPlayer
local pool: { Burst } = {}
local nextBurst = 0
local lastOn: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local parried: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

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
	gui.Size = UDim2.fromScale(CANVAS, CANVAS) -- scale of a BillboardGui is studs
	gui.LightInfluence = 0
	gui.MaxDistance = 150
	gui.ResetOnSpawn = false
	gui.Enabled = false
	local made: Burst = { gui = gui, rings = {}, streaks = {}, serial = 0 }
	for _ = 1, 2 do
		local ring = Instance.new("ImageLabel")
		ring.AnchorPoint = Vector2.new(0.5, 0.5)
		ring.BackgroundTransparency = 1
		ring.Image = RING_IMAGE
		ring.Parent = gui
		table.insert(made.rings, ring)
	end
	for _ = 1, Config.STREAKS.full do
		local streak = Instance.new("Frame")
		streak.AnchorPoint = Vector2.new(0.5, 0.5)
		streak.BorderSizePixel = 0
		streak.Parent = gui
		table.insert(made.streaks, streak)
	end
	gui.Parent = player:WaitForChild("PlayerGui")
	return made
end

-- The next pooled burst, blank, on `root`, `studs` from it in camera space; gone again after `seconds`.
local function take(root: BasePart, studs: Vector3, seconds: number): Burst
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
	burst.gui.Enabled = true
	task.delay(seconds, function()
		if burst.serial == serial then
			burst.gui.Enabled = false
		end
	end)
	return burst
end

local function tween(object: Instance, seconds: number, goal: { [string]: any })
	TweenService:Create(object, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal):Play()
end

local function ring(label: ImageLabel, color: { number }, offset: number)
	local spec = Config.RING
	label.ImageColor3 = rgb(color)
	label.ImageTransparency = 0
	label.Position = at(offset, 0)
	label.Size = scale(spec.from, spec.from)
	label.Visible = true
	tween(label, spec.seconds, { Size = scale(spec.to, spec.to), ImageTransparency = 1 })
end

local function streak(frame: Frame, color: { number }, from: UDim2, to: UDim2, size: UDim2, turn: number, life: number)
	frame.BackgroundColor3 = rgb(color)
	frame.BackgroundTransparency = 0
	frame.Position = from
	frame.Size = size
	frame.Rotation = turn
	frame.Visible = true
	tween(frame, life, { Position = to, BackgroundTransparency = 1 })
end

-- The body and root of a living character, unless it showed a burst less than GAP ago.
local function fresh(char: Model): BasePart?
	local root = char:FindFirstChild("HumanoidRootPart")
	local now = os.clock()
	if not (root and root:IsA("BasePart")) or now - (lastOn[char] or 0) < Config.GAP then
		return nil
	end
	lastOn[char] = now
	return root
end

local function parry(char: Model)
	parried[char] = os.clock()
	Feel.hitstop(Config.PARRY_STOP, { char })
	local root = fresh(char)
	if not root then
		return
	end
	local spec = Config.STREAK
	local burst = take(root, Vector3.new(0, 0, 2), math.max(spec.life[2], Config.RING.seconds))
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local count = if touch then Config.STREAKS.touch else Config.STREAKS.full
	local turn = math.random() * 360
	for index = 1, count do
		local angle = math.rad(turn + index * 360 / count)
		local x, y = math.cos(angle), math.sin(angle)
		streak(
			burst.streaks[index],
			Config.WARM,
			at(x * spec.from, y * spec.from),
			at(x * spec.to, y * spec.to),
			scale(spec.length, spec.width),
			math.deg(angle),
			spec.life[1] + math.random() * (spec.life[2] - spec.life[1])
		)
	end
	if not GuiService.ReducedMotionEnabled then
		ring(burst.rings[2], Config.COOL, Config.RING.split)
		ring(burst.rings[1], Config.WARM, 0)
		if char == player.Character then
			ScreenFeel.impactFrame() -- the screen is only the parrier's
		end
	end
end

local function dodge()
	local char = player.Character
	if not char then
		return
	end
	local root = fresh(char) -- a parry of the training blow also arrives as "Dodge": the parry's burst stands
	if not root then
		return
	end
	Feel.hitstop(Config.DODGE_STOP, { char })
	local spec = Config.AFTERIMAGE
	local burst = take(root, Vector3.new(0, 0, -0.5), spec.seconds)
	-- the afterimages trail behind the way the body moves, as seen on screen
	local camera = workspace.CurrentCamera
	local side = if camera and root.AssemblyLinearVelocity:Dot(camera.CFrame.RightVector) < 0 then 1 else -1
	for index = 1, spec.count do
		local y = if index == 1 then -0.8 else 0.9
		local x = side * (1.5 + index * 0.5)
		streak(
			burst.streaks[index],
			Config.DODGE,
			at(x, y),
			at(x + side * 1.5, y),
			scale(spec.length, spec.width),
			0,
			spec.seconds
		)
	end
	if not GuiService.ReducedMotionEnabled then
		ring(burst.rings[1], Config.DODGE, 0)
	end
end

local function watch(char: Model)
	char:GetAttributeChangedSignal("Guard"):Connect(function()
		local guard = char:GetAttribute("Guard")
		if type(guard) == "string" and string.match(guard, "^parry|") then
			parry(char)
		end
	end)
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
	Net.onClient("Combat.Hit", function(attacker: any, target: any)
		if
			typeof(attacker) == "Instance"
			and attacker:IsA("Model")
			and os.clock() - (parried[target] or 0) < Config.ATTACKER_WINDOW
		then
			Feel.hitstop(Config.PARRY_STOP, { attacker })
		end
	end)
	Net.onClient("TrainingYard.Dodged", function(kind: any)
		if kind == "Dodge" then
			dodge()
		end
	end)
end

return ImpactFrames
