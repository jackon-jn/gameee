--!strict
-- The forest well elevator (docs/spec/WORLD.md): a servo-driven platform carries riders between the surface well-house
-- and the Starlight Abyss plaza. Prompts at both stations call it, a prompt on the platform rides it; the server checks
-- every distance, runs one ride at a time and closes the station gates while the platform is away. Landmark lifts reuse
-- it: optional model attributes LiftName, TopLabel, BottomLabel and HomeStation replace the well's defaults.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bosses = require(ReplicatedStorage.Shared.Bosses)

local RULES = Bosses.ELEVATOR
local ARRIVE_TOLERANCE = 0.4 -- studs from the end point that count as arrived
local POLL = 0.1 -- seconds between arrival checks
local BOARD_DY = 8 -- a rider's root must be within this height of the platform centre
local STATIONS: { [string]: string } = { Top = "Surface", Bottom = "Starlight Abyss" }

type Lift = {
	model: Model,
	platform: BasePart,
	slide: PrismaticConstraint,
	topY: number,
	bottomY: number,
	at: string, -- "Top" or "Bottom"
	labels: { [string]: string },
	busy: boolean,
	gates: { [string]: BasePart },
	callPrompts: { [string]: ProximityPrompt },
	ridePrompt: ProximityPrompt,
}

local lifts: { [Model]: Lift } = {}

local function rootOf(player: Player): BasePart?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then
		return root
	end
	return nil
end

local function refresh(lift: Lift)
	for station, gate in lift.gates do
		local open = lift.at == station and not lift.busy
		gate.CanCollide = not open
		gate.Transparency = if open then 1 else 0
	end
	for station, prompt in lift.callPrompts do
		prompt.Enabled = lift.at ~= station and not lift.busy
	end
	local other = if lift.at == "Top" then "Bottom" else "Top"
	lift.ridePrompt.ActionText = `Ride to {lift.labels[other]}`
	lift.ridePrompt.Enabled = not lift.busy
end

local function heightOf(lift: Lift, station: string): number
	return if station == "Top" then lift.topY else lift.bottomY
end

-- Landmark lifts have no bottom gate: anyone under the descending platform would be crushed, so move them out.
-- They go onto the bottom call pad, not the footprint edge: the rail column stands on the edge facing the pad.
local function clearUnderside(lift: Lift)
	local station = lift.model:FindFirstChild("StationBottom")
	if not (station and station:IsA("BasePart")) then
		return
	end
	local platform = lift.platform
	local size = platform.Size
	local pad = station.Position + Vector3.new(0, station.Size.Y / 2 + 3, 0)
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		local character = player.Character
		if root and character then
			local rel = platform.CFrame:PointToObjectSpace(root.Position)
			if
				math.abs(rel.X) <= size.X / 2 + 1.5
				and math.abs(rel.Z) <= size.Z / 2 + 1.5
				and rel.Y < -size.Y / 2
				and root.Position.Y >= lift.bottomY - 6
			then
				character:PivotTo(CFrame.new(pad) * root.CFrame.Rotation)
			end
		end
	end
end

-- Sends the platform to a station and returns once it is there and the gates have had their settle time.
local function travel(lift: Lift, station: string)
	if lift.busy or lift.at == station then
		return
	end
	lift.busy = true
	refresh(lift)
	local goal = heightOf(lift, station)
	if station == "Bottom" then
		clearUnderside(lift)
	end
	lift.slide.TargetPosition = goal - lift.bottomY
	local expected = math.abs(heightOf(lift, lift.at) - goal) / RULES.speed
	local deadline = os.clock() + expected * RULES.timeoutScale + 2
	while math.abs(lift.platform.Position.Y - goal) > ARRIVE_TOLERANCE and os.clock() < deadline do
		task.wait(POLL)
		if station == "Bottom" then
			clearUnderside(lift)
		end
	end
	if math.abs(lift.platform.Position.Y - goal) > ARRIVE_TOLERANCE then
		-- stuck (blocked or physics hiccup): snap the platform to the end so the lift never jams
		lift.platform.Anchored = true
		local from = lift.platform.CFrame
		lift.platform.CFrame = from + Vector3.new(0, goal - from.Y, 0)
		lift.platform.Anchored = false
		pcall(lift.platform.SetNetworkOwner, lift.platform, nil)
	end
	lift.at = station
	task.wait(RULES.settle)
	lift.busy = false
	refresh(lift)
end

local function near(player: Player, target: BasePart, range: number): boolean
	local root = rootOf(player)
	return root ~= nil and (root.Position - target.Position).Magnitude <= range
end

local function prompt(parent: BasePart, name: string, action: string, object: string): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.KeyboardKeyCode = Enum.KeyCode.T
	p.Name = name
	p.ActionText = action
	p.ObjectText = object
	p.HoldDuration = 0.4
	p.MaxActivationDistance = RULES.callRange
	p.RequiresLineOfSight = false
	p.Parent = parent
	return p
end

local function addLift(model: Instance)
	if not model:IsA("Model") or lifts[model] then
		return
	end
	local platform = model:FindFirstChild("Platform")
	local rail = model:FindFirstChild("Rail")
	local slide = platform and platform:FindFirstChildOfClass("PrismaticConstraint")
	local topY, bottomY = model:GetAttribute("TopY"), model:GetAttribute("BottomY")
	if
		not (
			platform
			and platform:IsA("BasePart")
			and rail
			and slide
			and type(topY) == "number"
			and type(bottomY) == "number"
		)
	then
		warn("[WellElevator] incomplete lift model", model:GetFullName())
		return
	end
	local gates: { [string]: BasePart } = {}
	for _, gate in CollectionService:GetTagged("WellElevatorGate") do
		local station = gate:GetAttribute("Station")
		if gate:IsDescendantOf(model) and gate:IsA("BasePart") and type(station) == "string" then
			gates[station] = gate
		end
	end
	local labels: { [string]: string } = {}
	for station, default in STATIONS do
		local label = model:GetAttribute(`{station}Label`)
		labels[station] = if type(label) == "string" and label ~= "" then label else default
	end
	local liftName = model:GetAttribute("LiftName")
	local object = if type(liftName) == "string" and liftName ~= "" then liftName else "Forest Well Elevator"
	local callPrompts: { [string]: ProximityPrompt } = {}
	local lift: Lift = {
		model = model,
		platform = platform,
		slide = slide,
		topY = topY,
		bottomY = bottomY,
		at = "Bottom", -- the builder leaves the platform at the foot of the shaft
		labels = labels,
		busy = false,
		gates = gates,
		callPrompts = callPrompts,
		ridePrompt = prompt(platform, "RidePrompt", "Ride", object),
	}
	lifts[model] = lift
	pcall(platform.SetNetworkOwner, platform, nil)
	slide.TargetPosition = 0
	for station, _ in STATIONS do
		local anchor = model:FindFirstChild(`Station{station}`)
		if anchor and anchor:IsA("BasePart") then
			local call = prompt(anchor, "CallPrompt", "Call the elevator", object)
			callPrompts[station] = call
			call.Triggered:Connect(function(player)
				if near(player, anchor, RULES.callRange + 4) then
					travel(lift, station)
				end
			end)
		end
	end
	lift.ridePrompt.Triggered:Connect(function(player)
		local root = rootOf(player)
		if lift.busy or not root then
			return
		end
		local offset = root.Position - platform.Position
		if Vector3.new(offset.X, 0, offset.Z).Magnitude <= RULES.boardRange and math.abs(offset.Y) <= BOARD_DY then
			travel(lift, if lift.at == "Top" then "Bottom" else "Top")
		end
	end)
	-- The platform starts at the bottom; the well sends it to the surface so the first rider finds it at the well-house.
	-- A landmark lift with HomeStation = "Bottom" waits at its foot, where players arrive.
	refresh(lift)
	if model:GetAttribute("HomeStation") ~= "Bottom" then
		task.spawn(travel, lift, "Top")
	end
end

local WellElevator = {}

function WellElevator.start()
	for _, model in CollectionService:GetTagged("WellElevator") do
		addLift(model)
	end
	CollectionService:GetInstanceAddedSignal("WellElevator"):Connect(addLift)
end

return WellElevator
