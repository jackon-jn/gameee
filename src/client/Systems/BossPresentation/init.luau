--!strict
-- Boss presentation: a plate (danger marks and limbs) over every boss, its name and health at the top of the screen in
-- a fight (HealthBar), its entrance the first time (Entrance), a circle in the sky over its ground (SkyCircle), and on a
-- phase change the camera framing, screen tint, stinger and Chronicler line; also draws the ground ring for
-- BossPhases.telegraph (docs/MVP-SPEC.md).
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Bosses = require(ReplicatedStorage.Shared.Bosses)
local Data = require(ReplicatedStorage.Shared.BossPhases)
local Net = require(ReplicatedStorage.Shared.Net)
local PartBreaks = require(ReplicatedStorage.Shared.PartBreaks)
local LightShaft = require(script.Parent.Parent.LightShaft)
local MapArt = require(script.Parent.Parent.MapArt)
local Sounds = require(script.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Theme)
local Chronicler = require(script.Parent.Chronicler)
local Entrance = require(script.Entrance)
local HealthBar = require(script.HealthBar)
local SkyCircle = require(script.SkyCircle)

local PLATE_DISTANCE = 220
local TINT_IN, TINT_OUT, TINT_CHECK = 1, 1, 0.5
local TINT_RECHECK = 2 -- seconds between looks for a boss in a later phase while no tint shows
local FRAME_IN, FRAME_OUT = 0.25, 0.5
local FRAME_GAP = 3 -- studs the push stops short of the camera focus (first person: no push)
local RING_COLOR = Color3.fromRGB(255, 96, 40)
local FILL_CLEAR = 0.85 -- the transparency of a telegraph's inside
local FLASH_COLOR = Color3.fromRGB(255, 200, 150)
local DANGER_COLOR = Color3.fromRGB(220, 60, 60)

local player = Players.LocalPlayer

local BossPresentation = {}

local hooks: { (model: Model, bossId: string, phase: number, cue: Data.Cue) -> () } = {}
local phases: { [Model]: number } = {} -- last phase seen per boss with a nameplate
local tint: ColorCorrectionEffect? = nil
local tintOn = false
local tintLoop = false

-- Usage (combat VFX): BossPresentation.onPhase(function(model, bossId, phase, cue) ... end) runs on this client when a
-- boss within range enters a later phase. Pick the effect by `cue.vfx` (e.g. "GolemAwaken"); the hook runs in its
-- own thread, so a slow or broken one cannot hold up the others. Nothing is drawn for you.
function BossPresentation.onPhase(fn: (model: Model, bossId: string, phase: number, cue: Data.Cue) -> ())
	table.insert(hooks, fn)
end

local function rootPosition(): Vector3?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.Position else nil
end

local function near(position: Vector3): boolean
	local mine = rootPosition()
	return mine ~= nil and (mine - position).Magnitude <= Data.PRESENT_RANGE
end

local function info(bossId: string): (string, number, number)
	if bossId == "StoneGolem" then
		return Bosses.GOLEM.name, Bosses.GOLEM.height, Bosses.GOLEM.danger
	end
	local mini = Bosses.MINI[bossId]
	if mini then
		return mini.name, mini.height, mini.danger
	end
	return bossId, 20, 1
end

local function alive(model: Model): boolean
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0 and model:GetAttribute("Alive") ~= false
end

-- Camera framing: a short push toward the camera's focus, added after the default camera and Feel each rendered
-- frame. The default camera rebuilds its CFrame every frame (Feel's shake relies on the same), so the offset never piles
-- up and needs no undo, and the field of view, which Feel saves and restores, is never touched. Skipped while another
-- script drives the camera, and it never passes the focus.
local framing = false
local function frame(seconds: number)
	if seconds <= 0 or framing then
		return
	end
	framing = true
	local started = os.clock()
	RunService:BindToRenderStep("BossFrame", Enum.RenderPriority.Camera.Value + 3, function()
		local camera = workspace.CurrentCamera
		local t = os.clock() - started
		if t > FRAME_IN + seconds + FRAME_OUT then
			RunService:UnbindFromRenderStep("BossFrame")
			framing = false
			return
		end
		if camera and camera.CameraType == Enum.CameraType.Custom then
			local amount = math.clamp(math.min(t / FRAME_IN, 1 - (t - FRAME_IN - seconds) / FRAME_OUT), 0, 1)
			local room = math.max((camera.CFrame.Position - camera.Focus.Position).Magnitude - FRAME_GAP, 0)
			camera.CFrame *= CFrame.new(0, 0, -math.min(Data.FRAME_PUSH, room) * math.sin(amount * math.pi / 2))
		end
	end)
end

local function tintTarget(): (Color3?, number)
	local best: Color3? = nil
	local bestPhase = 1
	for model, _ in phases do
		local bossId = model:GetAttribute("BossId")
		local phase = model:GetAttribute("BossPhase")
		if type(bossId) == "string" and type(phase) == "number" and phase > bestPhase and alive(model) then
			local cue = Data.cue(bossId, phase)
			if cue and model:IsDescendantOf(workspace) and near(model:GetPivot().Position) then
				best, bestPhase = Color3.new(1, 1, 1):Lerp(cue.tint, cue.tintStrength), phase
			end
		end
	end
	return best, bestPhase
end

local function fadeTint(color: Color3, seconds: number)
	local effect = tint or Instance.new("ColorCorrectionEffect")
	if tint == nil then
		effect.Name = "BossPhaseTint"
		effect.Parent = Lighting
		tint = effect
	end
	TweenService:Create(effect, TweenInfo.new(seconds), { TintColor = color }):Play()
end

-- Checks every TINT_CHECK s while a tint is wanted or shown; no work otherwise.
local function refreshTint()
	if tintLoop then
		return
	end
	tintLoop = true
	task.spawn(function()
		repeat
			local color = tintTarget()
			if color then
				fadeTint(color, TINT_IN)
				tintOn = true
			elseif tintOn then
				fadeTint(Color3.new(1, 1, 1), TINT_OUT)
				tintOn = false
			end
			task.wait(TINT_CHECK)
		until not tintOn
		tintLoop = false
	end)
end

local function onRise(model: Model, bossId: string, phase: number)
	local cue = Data.cue(bossId, phase)
	local position = model:GetPivot().Position
	if cue == nil or not near(position) then
		return
	end
	local name = info(bossId)
	frame(cue.frame)
	refreshTint()
	Sounds.play(cue.stinger)
	Chronicler.say("bossPhase", name)
	for _, fn in hooks do
		task.spawn(fn, model, bossId, phase, cue)
	end
end

-- A small figure of the boss's body on its plate. Each limb darkens from pale to red as it is worn down and goes black
-- when it breaks, and flashes when it is hit, so players can see which part they are working on.
local LIMB_WHOLE, LIMB_WORN = Color3.fromRGB(226, 214, 186), Color3.fromRGB(196, 52, 36)
local LIMB_BROKEN = Color3.fromRGB(28, 24, 22)
local FIGURE = { -- position and size in pixels; the boss faces you, so its right side is on your left
	{ limb = nil, x = 12, y = 0, w = 8, h = 7 },
	{ limb = nil, x = 9, y = 8, w = 14, h = 13 },
	{ limb = "RightArm", x = 2, y = 8, w = 6, h = 15 },
	{ limb = "LeftArm", x = 24, y = 8, w = 6, h = 15 },
	{ limb = "RightLeg", x = 9, y = 22, w = 6, h = 12 },
	{ limb = "LeftLeg", x = 17, y = 22, w = 6, h = 12 },
} :: { { limb: any, x: number, y: number, w: number, h: number } }

local function limbFigure(parent: Instance, model: Model)
	local figure = Instance.new("Frame")
	figure.Name = "Limbs"
	figure.LayoutOrder = 1
	figure.BackgroundTransparency = 1
	figure.Size = UDim2.fromOffset(32, 36)
	figure.Parent = parent
	for _, spec in FIGURE do
		local bar = Instance.new("Frame")
		bar.BorderSizePixel = 0
		bar.Position = UDim2.fromOffset(spec.x, spec.y)
		bar.Size = UDim2.fromOffset(spec.w, spec.h)
		bar.BackgroundColor3 = LIMB_WHOLE
		bar.Parent = figure
		local stroke = Instance.new("UIStroke")
		stroke.Color = LIMB_BROKEN
		stroke.Parent = bar
		if spec.limb then
			local function color(): Color3
				local share = PartBreaks.read(model, spec.limb)
				return if share <= 0 then LIMB_BROKEN else LIMB_WORN:Lerp(LIMB_WHOLE, share)
			end
			bar.BackgroundColor3 = color()
			model:GetAttributeChangedSignal(PartBreaks.attribute(spec.limb)):Connect(function()
				bar.BackgroundColor3 = Color3.new(1, 1, 1)
				TweenService:Create(bar, TweenInfo.new(0.35), { BackgroundColor3 = color() }):Play()
			end)
		end
	end
end

local function plate(model: Model, bossId: string)
	local name, height, danger = info(bossId)
	local gui = Instance.new("BillboardGui")
	gui.Name = "BossPlate"
	gui.Adornee = model
	gui.AlwaysOnTop = false
	gui.MaxDistance = PLATE_DISTANCE
	gui.Size = UDim2.fromOffset(180, 100)
	gui.StudsOffset = Vector3.new(0, height / 2 + 4, 0)
	local function showAwake() -- a lurking mini-boss is sunk out of sight: no plate over empty ground
		gui.Enabled = model:GetAttribute("Awake") ~= false
	end
	showAwake()
	model:GetAttributeChangedSignal("Awake"):Connect(showAwake)
	gui.Parent = model

	local list = Instance.new("UIListLayout")
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Parent = gui

	local title = Theme.label(gui, name, { size = 18, bold = true, alignX = Enum.TextXAlignment.Center })
	title.Name = "Title" -- hidden while the HealthBar names the boss
	title.Size = UDim2.new(1, 0, 0, 22)
	title.Visible = not model:GetAttribute("WorldEvent") -- its EventPlate (WorldEvent) names it

	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, 18)
	row.Parent = gui
	local rowList = Instance.new("UIListLayout")
	rowList.FillDirection = Enum.FillDirection.Horizontal
	rowList.HorizontalAlignment = Enum.HorizontalAlignment.Center
	rowList.Padding = UDim.new(0, 2)
	rowList.Parent = row
	for _ = 1, danger do
		local glyph = MapArt.image(row, "boss", 18)
		glyph.AnchorPoint = Vector2.zero
		glyph.ImageColor3 = DANGER_COLOR
	end

	if bossId == "StoneGolem" then
		local optional =
			Theme.label(gui, "Optional", { size = 13, color = Theme.MUTED, alignX = Enum.TextXAlignment.Center })
		optional.Size = UDim2.new(1, 0, 0, 16)
	end
	limbFigure(gui, model)
end

local function watch(instance: Instance)
	if not instance:IsA("Model") or phases[instance] then
		return
	end
	local bossId = instance:GetAttribute("BossId")
	if type(bossId) ~= "string" then
		return
	end
	local model = instance
	local last = model:GetAttribute("BossPhase")
	phases[model] = if type(last) == "number" then last else 1
	plate(model, bossId)
	model:GetAttributeChangedSignal("BossPhase"):Connect(function()
		local phase = model:GetAttribute("BossPhase")
		if type(phase) ~= "number" then
			return
		end
		local before = phases[model] or 1
		phases[model] = phase
		if phase > before then
			onRise(model, bossId, phase)
		end
	end)
	model.Destroying:Connect(function()
		phases[model] = nil
	end)
end

local function drawTelegraph(position: Vector3, radius: number, delay: number)
	local camera = workspace.CurrentCamera
	if camera == nil then
		return
	end
	-- a ring where the blow reaches, faintly filled so that inside reads as inside, and a second one that grows to meet
	-- it the moment it lands; all of it lies along the ground (or the bridge, or the floor) under the middle
	local host = LightShaft.host("BossTelegraph", camera)
	local params = RaycastParams.new()
	params.FilterType, params.RespectCanCollide = Enum.RaycastFilterType.Include, true
	params.FilterDescendantsInstances = { workspace.Terrain, workspace:FindFirstChild("Map") or workspace.Terrain }
	local hit = workspace:Raycast(position + Vector3.new(0, 4, 0), Vector3.new(0, -12, 0), params)
	local up = if hit and hit.Normal.Y > 0.7 then hit.Normal else Vector3.yAxis -- steeper is a boulder, not the ground
	local ground = (if hit then hit.Position else position) + up * 0.3
	local edge = LightShaft.ring(host, RING_COLOR, 0.5)
	local clock = LightShaft.ring(host, RING_COLOR, 0.5)
	local fill = LightShaft.host("Fill", host)
	fill.Shape = Enum.PartType.Cylinder
	fill.Material, fill.Color, fill.Transparency = Enum.Material.SmoothPlastic, RING_COLOR, FILL_CLEAR
	fill.Size = Vector3.new(0.1, 2 * radius, 2 * radius)
	fill.CFrame = CFrame.fromMatrix(ground, up, up:Cross(Vector3.zAxis).Unit)
	LightShaft.placeRing(edge, ground, radius, up)
	LightShaft.show(edge, 1)
	LightShaft.show(clock, 0.7)
	local began = os.clock()
	local growing: RBXScriptConnection
	growing = RunService.RenderStepped:Connect(function()
		local done = if delay > 0 then math.min(1, (os.clock() - began) / delay) else 1
		LightShaft.placeRing(clock, ground, math.max(0.1, radius * done), up)
		if done < 1 then
			return
		end
		growing:Disconnect()
		for _, ring in { edge, clock } do
			ring.beams[1].Color = ColorSequence.new(FLASH_COLOR)
			LightShaft.show(ring, 1)
			LightShaft.fade(ring, 0, 0.3)
		end
		TweenService:Create(fill, TweenInfo.new(0.3), { Transparency = 1 }):Play()
		task.delay(0.4, host.Destroy, host)
	end)
end

function BossPresentation.start()
	Net.onClient("BossPhases.Telegraph", function(position: any, radius: any, delay: any)
		if typeof(position) ~= "Vector3" or type(radius) ~= "number" or type(delay) ~= "number" then
			return
		end
		local r, d = Data.clampTelegraph(radius, delay)
		if r and d and near(position) then
			drawTelegraph(position, r, d)
		end
	end)
	CollectionService:GetInstanceAddedSignal("Enemy"):Connect(function(instance)
		task.defer(watch, instance)
	end)
	for _, instance in CollectionService:GetTagged("Enemy") do
		watch(instance)
	end
	task.spawn(Entrance.watch, phases, function(bossId: string): number
		local _, height = info(bossId)
		return height
	end, alive)
	task.spawn(SkyCircle.watch, phases, alive)
	task.spawn(HealthBar.watch, phases, function(bossId: string): string
		return (info(bossId))
	end, alive)
	task.spawn(function() -- walking back into range of a boss still in a later phase brings the tint back
		while true do
			task.wait(TINT_RECHECK)
			for _, phase in phases do
				if phase > 1 then
					refreshTint()
					break
				end
			end
		end
	end)
end

return BossPresentation
