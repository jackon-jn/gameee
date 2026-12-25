--!strict
-- The three skiffs on the south sea: built here from parts, anchored while nobody steers, given to the driver's client
-- while someone does, and brought back to their mooring when left alone, turned over or taken out of the sea.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SeaLayout = require(ReplicatedStorage.Shared.SeaLayout)
local SwimConfig = require(ReplicatedStorage.Shared.SwimConfig)

local PROMPT_RANGE = 12
local BOARD_RANGE = PROMPT_RANGE + 6 -- the server's own check, with room for lag
local CHECK_SECONDS = 1
local MAX_OFF = 8 -- studs above or below the sea at which a skiff is lost
local MIN_UPRIGHT = 0.4 -- the hull's up vector may lean this far

local WOOD, PLANK = Color3.fromRGB(58, 44, 34), Color3.fromRGB(86, 69, 52)
local ROPE = Color3.fromRGB(97, 84, 64)
local CLOTH = Color3.fromRGB(134, 123, 104)
local PATCHES = { Color3.fromRGB(104, 90, 72), Color3.fromRGB(112, 80, 62), Color3.fromRGB(88, 86, 78) }

-- Half the density of water: with the hull's middle at the waterline it floats level by itself, so the driver's
-- upward force has little to fight.
local HULL_PHYSICS = PhysicalProperties.new(0.5, 0.6, 0)

local Skiffs = {}

local function span(from: Vector3, to: Vector3): (CFrame, number)
	return CFrame.lookAt((from + to) / 2, to), (to - from).Magnitude
end

-- The bow is -Z, the root sits at the origin and the waterline at y 0.
local function build(): (Model, BasePart, VehicleSeat)
	local model = Instance.new("Model")
	model.Name = "Skiff"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic

	local hull = Instance.new("Part")

	local function dress(
		part: BasePart,
		name: string,
		size: Vector3,
		at: CFrame,
		color: Color3,
		material: Enum.Material
	)
		part.Name = name
		part.Size = size
		part.CFrame = at
		part.Color = color
		part.Material = material
		part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
		part.Massless = true
		part.CastShadow = false
		part.Parent = model
		if part ~= hull then
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1 = hull, part
			weld.Parent = part
		end
	end
	local function solid(part: BasePart)
		part.CanCollide, part.CanQuery, part.CastShadow = true, true, true
		part.Massless = false
		part.CustomPhysicalProperties = HULL_PHYSICS
	end
	local function add(name: string, size: Vector3, at: CFrame, color: Color3, material: Enum.Material): Part
		local part = Instance.new("Part")
		dress(part, name, size, at, color, material)
		return part
	end

	hull.Anchored = true
	dress(hull, "Hull", Vector3.new(6, 2.8, 14), CFrame.identity, WOOD, Enum.Material.WoodPlanks)
	solid(hull)
	model.PrimaryPart = hull
	solid(add("Deck", Vector3.new(5.4, 0.25, 13.4), CFrame.new(0, 1.4, 0), PLANK, Enum.Material.WoodPlanks))
	for _, side in { -1, 1 } do
		-- a wedge on its side: 3 wide at the hull, nothing at the stem
		local bow = Instance.new("WedgePart")
		local turned = CFrame.new(side * 1.5, 0, -10.5) * CFrame.Angles(0, 0, -side * math.pi / 2)
		dress(bow, "Bow", Vector3.new(2.8, 3, 7), turned, WOOD, Enum.Material.WoodPlanks)
		solid(bow)
		add("Rail", Vector3.new(0.5, 1.2, 14), CFrame.new(side * 2.75, 2, 0), WOOD, Enum.Material.Wood)
		local rail, length = span(Vector3.new(side * 2.75, 2, -7), Vector3.new(0, 2.3, -14))
		add("BowRail", Vector3.new(0.5, 1.2, length), rail, WOOD, Enum.Material.Wood)
		local shroud, reach = span(Vector3.new(side * 2.75, 2.5, -1), Vector3.new(0, 17, -2.5))
		add("Shroud", Vector3.new(0.1, 0.1, reach), shroud, ROPE, Enum.Material.Fabric)
	end
	add("Keel", Vector3.new(1.6, 1.2, 16), CFrame.new(0, -1.8, -1), WOOD, Enum.Material.Wood)
	add("Transom", Vector3.new(6, 1.2, 0.5), CFrame.new(0, 2, 6.75), WOOD, Enum.Material.Wood)
	add("Stem", Vector3.new(0.6, 5, 0.8), CFrame.new(0, 1.2, -14) * CFrame.Angles(-0.2, 0, 0), WOOD, Enum.Material.Wood)
	add("Rudder", Vector3.new(0.3, 3.6, 1.3), CFrame.new(0, 0.9, 7.7), WOOD, Enum.Material.Wood)
	local tiller, tillerLength = span(Vector3.new(0.1, 2.7, 7.6), Vector3.new(0.8, 3.5, 2.9))
	add("Tiller", Vector3.new(0.25, 0.25, tillerLength), tiller, PLANK, Enum.Material.Wood)

	-- The rig runs fore and aft, a little off the wind, so the sail does not hide the way ahead.
	local rig = CFrame.new(0, 1.5, -2.5) * CFrame.Angles(0, 0.2, 0)
	local mast = add(
		"Mast",
		Vector3.new(17, 0.6, 0.6),
		rig * CFrame.new(0, 8.5, 0) * CFrame.Angles(0, 0, math.pi / 2),
		WOOD,
		Enum.Material.Wood
	)
	mast.Shape = Enum.PartType.Cylinder
	add("Boom", Vector3.new(0.35, 0.35, 8.6), rig * CFrame.new(0, 5.6, 4.2), WOOD, Enum.Material.Wood)
	add("Sail", Vector3.new(0.16, 4.6, 7.8), rig * CFrame.new(0, 8.1, 4.3), CLOTH, Enum.Material.Fabric)
	local peak = rig * CFrame.new(0, 13.2, 4.3) * CFrame.Angles(0, math.pi, 0) -- its tall side at the mast
	dress(Instance.new("WedgePart"), "Sail", Vector3.new(0.16, 5.6, 7.8), peak, CLOTH, Enum.Material.Fabric)
	for i, patch in
		{
			{ size = Vector3.new(0.24, 1.8, 1.5), at = CFrame.new(0, 8.6, 2.2) * CFrame.Angles(0.2, 0, 0) },
			{ size = Vector3.new(0.24, 1.3, 2.3), at = CFrame.new(0, 7.3, 5.8) * CFrame.Angles(-0.25, 0, 0) },
			{ size = Vector3.new(0.24, 1.7, 1.4), at = CFrame.new(0, 12, 2.3) * CFrame.Angles(0.45, 0, 0) },
		}
	do
		add("Patch", patch.size, rig * patch.at, PATCHES[i], Enum.Material.Fabric)
	end
	add("Tatter", Vector3.new(0.12, 1.6, 0.9), rig * CFrame.new(0, 5, 7.4), CLOTH, Enum.Material.Fabric)
	add("Tatter", Vector3.new(0.12, 1.1, 0.7), rig * CFrame.new(0, 5.2, 2.6), PATCHES[1], Enum.Material.Fabric)

	-- CanTouch stays off, so nobody is seated by bumping into it; only the prompt seats people.
	local seat = Instance.new("VehicleSeat")
	dress(seat, "Seat", Vector3.new(2.2, 0.7, 1.6), CFrame.new(0, 1.87, 4.4), PLANK, Enum.Material.Wood)
	seat.MaxSpeed, seat.Torque, seat.TurnSpeed = 0, 0, 0 -- the driver's client moves the hull itself
	seat.HeadsUpDisplay = false
	return model, hull, seat
end

local function mooringAt(mooring: SwimConfig.Mooring): CFrame
	return CFrame.new(mooring.at.X, SeaLayout.SEA_Y, mooring.at.Y) * CFrame.Angles(0, mooring.yaw, 0)
end

-- Upright, near the surface and inside the sea.
local function sound(at: CFrame): boolean
	return SwimConfig.sails(at.X, at.Z) and math.abs(at.Y - SeaLayout.SEA_Y) <= MAX_OFF and at.UpVector.Y >= MIN_UPRIGHT
end

local function sit(player: Player, seat: VehicleSeat)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if
		character
		and humanoid
		and root
		and root:IsA("BasePart")
		and (root.Position - seat.Position).Magnitude <= BOARD_RANGE
		and humanoid.Health > 0
		and humanoid.SeatPart == nil
		and seat.Occupant == nil
		and character:GetAttribute("Ragdolled") == nil
		and player:GetAttribute("Surfing") == nil
		and player:GetAttribute("Riding") ~= true
	then
		seat:Sit(humanoid)
	end
end

local function launch(index: number, mooring: SwimConfig.Mooring, folder: Folder)
	local model, hull, seat = build()
	local home = mooringAt(mooring)
	model:SetAttribute("Mooring", index)
	model:PivotTo(home)
	CollectionService:AddTag(model, SwimConfig.BOAT_TAG)

	local prompt = Instance.new("ProximityPrompt")
	prompt.KeyboardKeyCode = Enum.KeyCode.T
	prompt.ActionText = "Sail"
	prompt.ObjectText = "Skiff"
	prompt.HoldDuration = 0
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonR1 -- X is the surfboard's
	prompt.MaxActivationDistance = PROMPT_RANGE
	prompt.RequiresLineOfSight = false
	prompt.Parent = seat
	prompt.Triggered:Connect(function(player)
		sit(player, seat)
	end)
	model.Parent = folder

	-- Moving the hull's CFrame carries everything welded to it.
	local function rest(at: CFrame)
		hull.Anchored = true
		hull.CFrame = at
	end

	local turn = 0 -- counts changes of driver, so an older wait knows it is out of date
	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		turn += 1
		local mine = turn
		local driver = seat.Occupant
		prompt.Enabled = driver == nil
		if driver then
			local player = driver.Parent and Players:GetPlayerFromCharacter(driver.Parent)
			hull.Anchored = false
			if player then
				hull:SetNetworkOwner(player)
			end
			repeat
				task.wait(CHECK_SECONDS)
				if turn == mine and not sound(hull.CFrame) then
					local weld = seat:FindFirstChild("SeatWeld")
					if weld then
						weld:Destroy() -- the driver stays behind in the water
					end
					rest(home)
				end
			until turn ~= mine
			return
		end
		-- Left where it is, level, until its time is up.
		local _, yaw = hull.CFrame:ToOrientation()
		local place = CFrame.new(hull.Position.X, SeaLayout.SEA_Y, hull.Position.Z) * CFrame.Angles(0, yaw, 0)
		rest(if sound(place) then place else home)
		task.wait(SwimConfig.BOAT_RETURN)
		if turn == mine then
			rest(home)
		end
	end)

	-- A driver can sink the hull below the world, which deletes it: another skiff is launched later.
	local lost: RBXScriptConnection
	lost = hull.AncestryChanged:Connect(function()
		if not hull:IsDescendantOf(workspace) then
			lost:Disconnect()
			turn += 1
			model:Destroy()
			task.delay(SwimConfig.BOAT_RETURN, launch, index, mooring, folder)
		end
	end)
end

function Skiffs.start()
	local folder = Instance.new("Folder")
	folder.Name = "Skiffs"
	folder.Parent = workspace
	for index, mooring in SwimConfig.MOORINGS do
		launch(index, mooring, folder)
	end
end

return Skiffs
