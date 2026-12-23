--!strict
-- Sea monsters, client half (looks only): bends each monster's spine as it swims, shows the sphere a bite will hit, and
-- puffs ink when one dies. The server owns where they are and whom they hurt (docs/MVP-SPEC.md "The Inkdeep and sea
-- monsters").
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local RANGE = 450 -- studs from the camera beyond which nothing is drawn
local INK = Color3.fromRGB(20, 16, 30)
local MARK = Color3.fromRGB(255, 96, 72)

type Beast = { model: Model, spine: { Motor6D }, mark: Part?, fast: number, last: Vector3?, conn: RBXScriptConnection }
local beasts: { [Instance]: Beast } = {}

local function burst(model: Model)
	local root = model.PrimaryPart
	if not root then
		return
	end
	local anchor = Instance.new("Attachment")
	anchor.WorldPosition = root.Position
	anchor.Parent = workspace.Terrain
	local ink = Instance.new("ParticleEmitter")
	ink.Color = ColorSequence.new(INK)
	ink.Size = NumberSequence.new(root.Size.X * 0.5, root.Size.X * 2)
	ink.Transparency = NumberSequence.new(0.2, 1)
	ink.Lifetime = NumberRange.new(1, 2.2)
	ink.Speed = NumberRange.new(4, 14)
	ink.SpreadAngle = Vector2.new(180, 180)
	ink.Enabled = false
	ink.Parent = anchor
	ink:Emit(24)
	task.delay(3, anchor.Destroy, anchor)
end

local function untrack(model: Instance)
	local beast = beasts[model]
	if beast then
		beasts[model] = nil
		beast.conn:Disconnect()
		if beast.mark then
			beast.mark:Destroy()
		end
	end
end

local function track(model: Instance)
	if not model:IsA("Model") or beasts[model] then
		return
	end
	beasts[model] = {
		model = model,
		spine = {},
		fast = 0,
		conn = model:GetAttributeChangedSignal("Alive"):Connect(function()
			if model:GetAttribute("Alive") == false then
				burst(model)
			end
		end),
	}
end

-- The bite's sphere: a pale shell of the full size, and it fills in as the moment comes.
local function showMark(beast: Beast, now: number)
	local at, center = beast.model:GetAttribute("StrikeAt"), beast.model:GetAttribute("StrikeCenter")
	local radius = beast.model:GetAttribute("StrikeRadius")
	local left = if type(at) == "number" then at - now else -1
	if left <= 0 or typeof(center) ~= "Vector3" or type(radius) ~= "number" then
		if beast.mark then
			beast.mark:Destroy()
			beast.mark = nil
		end
		return
	end
	local ball = beast.mark or Instance.new("Part")
	if not beast.mark then
		ball.Shape = Enum.PartType.Ball
		ball.Anchored = true
		ball.CanCollide, ball.CanQuery, ball.CanTouch = false, false, false
		ball.CastShadow = false
		ball.Material = Enum.Material.Neon
		ball.Color = MARK
		ball.Size = Vector3.one * radius * 2
		-- A ball is invisible from inside, and the one it warns is inside: a disc across the middle shows them the edge.
		local disc = Instance.new("Part")
		disc.Name = "Disc"
		disc.Shape = Enum.PartType.Cylinder
		disc.Anchored = true
		disc.CanCollide, disc.CanQuery, disc.CanTouch = false, false, false
		disc.CastShadow = false
		disc.Material = Enum.Material.Neon
		disc.Color = MARK
		disc.Size = Vector3.new(0.3, radius * 2, radius * 2)
		disc.CFrame = CFrame.new(center) * CFrame.Angles(0, 0, math.pi / 2)
		disc.Parent = ball
		ball.Parent = workspace
		beast.mark = ball
	end
	ball.Position = center
	ball.Transparency = 0.6 + 0.3 * math.clamp(left / 2, 0, 1)
	local disc = ball:FindFirstChild("Disc") :: Part
	disc.Transparency = ball.Transparency
end

local function step(dt: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local now = workspace:GetServerTimeNow()
	for model, beast in beasts do
		local root = beast.model.PrimaryPart
		if not root or (root.Position - camera.CFrame.Position).Magnitude > RANGE then
			if beast.mark then
				beast.mark:Destroy()
				beast.mark = nil
			end
			continue
		end
		showMark(beast, now)
		local moved = if beast.last then (root.Position - beast.last).Magnitude / math.max(dt, 1 / 240) else 0
		beast.last = root.Position
		beast.fast += (math.min(moved, 40) - beast.fast) * math.min(1, dt * 3)
		if #beast.spine == 0 then -- streamed in piece by piece: gather once the body is there
			for _, d in model:GetDescendants() do
				if d:IsA("Motor6D") then
					table.insert(beast.spine, d)
				end
			end
		end
		local swing = 0.1 + beast.fast * 0.004
		local pace = 14 / root.Size.X + 1.4 -- small bodies beat faster
		for _, motor in beast.spine do
			local order = motor:GetAttribute("Order")
			if type(order) == "number" then
				motor.Transform = CFrame.Angles(0, math.sin(now % 3600 * pace - order * 0.7) * swing, 0)
			end
		end
	end
end

local SeaMonsters = {}

function SeaMonsters.start()
	CollectionService:GetInstanceAddedSignal("SeaMonster"):Connect(track)
	CollectionService:GetInstanceRemovedSignal("SeaMonster"):Connect(untrack)
	for _, model in CollectionService:GetTagged("SeaMonster") do
		track(model)
	end
	RunService.PreSimulation:Connect(step)
end

return SeaMonsters
