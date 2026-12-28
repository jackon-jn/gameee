--!strict
-- Crouch and crawl for the local character. C (or the right stick press) toggles crouch, and slides while
-- sprinting; X goes from crouch down to a
-- crawl and back. Sets the character attributes Crouching and Crawling at once and sends them, so others see it too.
-- Low stances cannot jump, need head room to stand up, and end in the air, in a seat or in water.
-- ponytail: no touch button yet; add one to the touch row when phones need crouch.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local MoveAnims = require(ReplicatedStorage.Shared.MoveAnims)
local Net = require(ReplicatedStorage.Shared.Net)
local Parkour = require(script.Parent.Parent.Parkour)
local Sounds = require(script.Parent.Parent.Parent.Sounds)

local STAND_ROOM = 2.5 -- studs above the root that must be free to stand up from a crouch
local CRAWL_ROOM = 1 -- the same for a crawl up to a crouch
local AIR_CANCEL = 0.5 -- seconds in the air after which the stance ends

local CONFIRM = 1.2 -- seconds

local player = Players.LocalPlayer
local Stance = {}

local ready = false -- the remotes exist
local airTime = 0
local jumpsOff: Humanoid? = nil -- the humanoid whose jumping is switched off
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true

-- The server drops presses that come too fast, so the last stance is sent once more when the keys are quiet.
local want = { Crouching = false, Crawling = false }
local changes = 0
local function confirm(char: Model)
	changes += 1
	local mine = changes
	task.delay(CONFIRM, function()
		if mine == changes and char == player.Character then
			char:SetAttribute("Crouching", want.Crouching)
			char:SetAttribute("Crawling", want.Crawling)
			Net.fireServer("CharacterAnims.Crouch", want.Crouching)
			Net.fireServer("CharacterAnims.Crawl", want.Crawling)
		end
	end)
end

local function set(char: Model, name: "Crouching" | "Crawling", on: boolean)
	if (char:GetAttribute(name) == true) == on then
		return
	end
	want[name] = on
	char:SetAttribute(name, on)
	Net.fireServer(if name == "Crouching" then "CharacterAnims.Crouch" else "CharacterAnims.Crawl", on)
	confirm(char)
end

local function roomAbove(char: Model, root: BasePart, studs: number): boolean
	params.FilterDescendantsInstances = { char }
	return workspace:Raycast(root.Position, Vector3.new(0, studs, 0), params) == nil
end

local function busy(char: Model): boolean
	local hold = char:GetAttribute("MoveHold")
	return type(hold) == "number" and os.clock() < hold
end

local function body(): (Model?, Humanoid?, BasePart?)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if char and hum and hum.Health > 0 and root and root:IsA("BasePart") then
		return char, hum, root
	end
	return nil, nil, nil
end

local function crawl(char: Model, on: boolean)
	-- The feet stop while the body goes down or up.
	char:SetAttribute("MoveHold", os.clock() + MoveAnims.length(if on then "crawlDown" else "crawlUp"))
	set(char, "Crawling", on)
end

local function crouchPressed()
	local char, hum, root = body()
	if not (ready and char and hum and root) or busy(char) then
		return
	end
	if char:GetAttribute("Crawling") then
		if roomAbove(char, root, CRAWL_ROOM) then
			crawl(char, false)
			Sounds.play("GetUp", root)
		end
	elseif char:GetAttribute("Crouching") then
		if roomAbove(char, root, STAND_ROOM) then
			set(char, "Crouching", false)
			Sounds.play("GetUp", root)
		end
	elseif hum.FloorMaterial == Enum.Material.Air then
		return
	elseif player:GetAttribute("Sprinting") and hum.MoveDirection.Magnitude > 0.1 then
		Parkour.slide()
	else
		set(char, "Crouching", true)
		Sounds.play("Crouch", root, 0.2)
	end
end

local function crawlPressed()
	local char, hum, root = body()
	if not (ready and char and hum and root) or busy(char) then
		return
	end
	if char:GetAttribute("Crawling") then
		crouchPressed()
	elseif char:GetAttribute("Crouching") and hum.FloorMaterial ~= Enum.Material.Air then
		crawl(char, true)
		Sounds.play("Crouch", root, 0.2)
	end
end

local function onHeartbeat(dt: number)
	local char, hum = body()
	if not (char and hum) then
		return
	end
	airTime = if hum.FloorMaterial == Enum.Material.Air then airTime + dt else 0
	local low = char:GetAttribute("Crouching") == true
	if low and (airTime > AIR_CANCEL or hum.Sit or hum.PlatformStand) then
		set(char, "Crawling", false)
		set(char, "Crouching", false)
		low = false
	end
	if low and jumpsOff ~= hum then
		jumpsOff = hum
		hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
	elseif not low and jumpsOff == hum then
		jumpsOff = nil
		hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
	end
end

local function action(context: InputContext, name: string, keys: { Enum.KeyCode }, pressed: () -> ())
	local act = Instance.new("InputAction")
	act.Name = name
	act.Type = Enum.InputActionType.Bool
	act.Parent = context
	for _, code in keys do
		local binding = Instance.new("InputBinding")
		binding.KeyCode = code
		binding.Parent = act
	end
	act.Pressed:Connect(pressed)
end

-- The remotes are ready: presses count from now on.
function Stance.ready()
	ready = true
end

function Stance.start()
	local context = Instance.new("InputContext")
	context.Name = "CharacterAnims"
	action(context, "Crouch", { Enum.KeyCode.C, Enum.KeyCode.ButtonR3 }, crouchPressed)
	action(context, "Crawl", { Enum.KeyCode.X }, crawlPressed)
	context.Parent = ReplicatedStorage -- same home as Movement's context
	RunService.Heartbeat:Connect(onHeartbeat)
end

return Stance
