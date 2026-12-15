--!strict
-- Plays the sleeping giant's stirs on its hands and head, and opens its eyes during Storm and Starfall (docs/MVP-SPEC.md, Giant).
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Banners = require(script.Parent.Banners)
local Sounds = require(script.Parent.Parent.Sounds)

local COLD = Color3.fromRGB(170, 205, 255)
local SHAKE_RANGE = 300
local SHAKE_SECONDS = 0.5
local SHAKE_SIZE = 0.15
local EYE_FADE = 2
local EYE_LIGHT_RANGE = 30
local EYE_LIGHT_BRIGHTNESS = 2
local EYE_WEATHER = { Storm = true, Starfall = true }

-- Each stir: which tags move, total seconds (up and back), and the offset at the peak.
-- `world` offsets move the pivot in world space; the others turn it around its own joint.
local STIRS = {
	Hand = { tags = { "GiantHand" }, seconds = 4, peak = CFrame.Angles(math.rad(6), 0, 0), world = false },
	Head = { tags = { "GiantHead" }, seconds = 6, peak = CFrame.Angles(0, math.rad(3), 0), world = false },
	Breath = { tags = { "GiantHead", "GiantHand" }, seconds = 5, peak = CFrame.new(0, 0.5, 0), world = true },
}

local originals: { [PVInstance]: CFrame } = {}
local eyes: { [BasePart]: boolean } = {}
local busy = false
local wasOpen = false

local function remember(instance: Instance)
	if instance:IsA("PVInstance") and not originals[instance] then
		originals[instance] = instance:GetPivot()
	end
end

local function shake(position: Vector3)
	local camera = workspace.CurrentCamera
	if not camera or (camera.CFrame.Position - position).Magnitude > SHAKE_RANGE then
		return
	end
	local started = os.clock()
	local rng = Random.new()
	RunService:BindToRenderStep("GiantShake", Enum.RenderPriority.Camera.Value + 1, function()
		local left = 1 - (os.clock() - started) / SHAKE_SECONDS
		if left <= 0 then
			RunService:UnbindFromRenderStep("GiantShake")
			return
		end
		local cam = workspace.CurrentCamera
		if cam then
			cam.CFrame *= CFrame.new(
				rng:NextNumber(-1, 1) * SHAKE_SIZE * left,
				rng:NextNumber(-1, 1) * SHAKE_SIZE * left,
				0
			)
		end
	end)
end

-- Where the rumble comes from: the head if there is one, else a hand.
local function rumbleSource(): Vector3?
	for _, tag in { "GiantHead", "GiantHand" } do
		local found = CollectionService:GetTagged(tag)[1]
		if found and found:IsA("PVInstance") then
			return found:GetPivot().Position
		end
	end
	return nil
end

local function stir(kind: string)
	local def = STIRS[kind]
	if not def or busy then
		return
	end
	local moving: { PVInstance } = {}
	for _, tag in def.tags do
		for _, instance in CollectionService:GetTagged(tag) do
			remember(instance)
			if instance:IsA("PVInstance") then
				table.insert(moving, instance)
			end
		end
	end
	if #moving == 0 then
		return
	end
	busy = true
	local source = rumbleSource()
	Sounds.play("Rumble", source)
	if source then
		shake(source)
	end

	local offset = Instance.new("CFrameValue")
	local function apply(value: CFrame)
		for _, instance in moving do
			local original = originals[instance]
			if original and instance.Parent then
				instance:PivotTo(if def.world then value * original else original * value)
			end
		end
	end
	local connection = offset.Changed:Connect(apply)
	local tween = TweenService:Create(
		offset,
		TweenInfo.new(def.seconds / 2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 0, true),
		{ Value = def.peak }
	)
	tween.Completed:Once(function()
		connection:Disconnect()
		apply(CFrame.identity) -- exactly the original pivot
		offset:Destroy()
		busy = false
	end)
	tween:Play()
end

local function onStirAt()
	local at = workspace:GetAttribute("GiantStirAt")
	local kind = workspace:GetAttribute("GiantStir")
	if type(at) ~= "number" or type(kind) ~= "string" then
		return
	end
	local wait = at - workspace:GetServerTimeNow()
	if wait < -1 then
		return
	end
	task.delay(math.max(0, wait), stir, kind)
end

local function eyeLight(eye: BasePart): PointLight
	local light = eye:FindFirstChild("GiantEyeLight")
	if light and light:IsA("PointLight") then
		return light
	end
	local created = Instance.new("PointLight")
	created.Name = "GiantEyeLight"
	created.Color = COLD
	created.Range = EYE_LIGHT_RANGE
	created.Brightness = EYE_LIGHT_BRIGHTNESS
	created.Enabled = false
	created.Parent = eye
	return created
end

local function setEye(eye: BasePart, open: boolean, seconds: number)
	local light = eyeLight(eye)
	if open then
		eye.Material = Enum.Material.Neon
		eye.Color = COLD
		light.Enabled = true
	else
		light.Enabled = false
	end
	if seconds <= 0 then
		eye.Transparency = if open then 0 else 1
	else
		TweenService:Create(eye, TweenInfo.new(seconds), { Transparency = if open then 0 else 1 }):Play()
	end
end

local function eyesOpen(): boolean
	return EYE_WEATHER[workspace:GetAttribute("Weather")] == true
end

local function addEye(instance: Instance)
	if instance:IsA("BasePart") then
		eyes[instance] = true
		setEye(instance, eyesOpen(), 0)
	end
end

local function onWeather()
	local open = eyesOpen()
	for eye in eyes do
		setEye(eye, open, EYE_FADE)
	end
	-- One rumble and one toast each time the eyes open (Clear always comes between two weathers).
	local opening = open and not wasOpen
	wasOpen = open
	if opening then
		local first = next(eyes)
		if first then
			Sounds.play("Rumble", first)
			Banners.toast("The giant opens its eyes", nil, COLD)
		end
	end
end

local Giant = {}

function Giant.start()
	for _, tag in { "GiantHand", "GiantHead" } do
		for _, instance in CollectionService:GetTagged(tag) do
			remember(instance)
		end
		CollectionService:GetInstanceAddedSignal(tag):Connect(remember)
		CollectionService:GetInstanceRemovedSignal(tag):Connect(function(instance)
			originals[instance :: PVInstance] = nil
		end)
	end
	workspace:GetAttributeChangedSignal("GiantStirAt"):Connect(onStirAt)

	for _, eye in CollectionService:GetTagged("GiantEye") do
		addEye(eye)
	end
	CollectionService:GetInstanceAddedSignal("GiantEye"):Connect(addEye)
	CollectionService:GetInstanceRemovedSignal("GiantEye"):Connect(function(eye)
		if eye:IsA("BasePart") then
			eyes[eye] = nil
		end
	end)
	workspace:GetAttributeChangedSignal("Weather"):Connect(onWeather)
end

return Giant
