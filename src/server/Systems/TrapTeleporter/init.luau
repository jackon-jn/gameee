--!strict
-- Trap chests and pocket exits (docs/spec/WORLD.md): a prompt on every TrapChest (surface ruins) and PocketExit (cave
-- portal) teleports the user to the part's Dest with a white flash. The server checks distance, life and a per-player
-- cooldown, streams the destination in first, and holds the character still for the jump.
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Bosses = require(ReplicatedStorage.Shared.Bosses)
local Net = require(ReplicatedStorage.Shared.Net)

local RULES = Bosses.TRAP
local LIFT = 3 -- studs the landing point is raised so the character settles onto the floor
local FLASH_SIZE = 14

-- The chest's Pocket attribute is an id, not a name: the notice needs the name (only two pockets exist).
local POCKET_NAMES: { [string]: string } = { AmethystHollow = "the Amethyst Hollow", CrimsonMire = "the Crimson Mire" }

local lastUse: { [Player]: number } = {}

local function flash(position: Vector3)
	local ball = Instance.new("Part")
	ball.Shape = Enum.PartType.Ball
	ball.Anchored = true
	ball.CanCollide = false
	ball.CanQuery = false
	ball.CanTouch = false
	ball.CastShadow = false
	ball.Material = Enum.Material.Neon
	ball.Color = Color3.new(1, 1, 1)
	ball.Size = Vector3.one * 2
	ball.Position = position
	ball.Parent = workspace
	TweenService:Create(ball, TweenInfo.new(RULES.flash), { Size = Vector3.one * FLASH_SIZE, Transparency = 1 }):Play()
	Debris:AddItem(ball, RULES.flash + 0.1)
end

local function teleport(player: Player, source: BasePart, dest: Vector3, fellInto: string?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not (character and root and root:IsA("BasePart") and humanoid and humanoid.Health > 0) then
		return
	end
	if (root.Position - source.Position).Magnitude > RULES.useRange then
		return
	end
	local now = os.clock()
	if now - (lastUse[player] or -math.huge) < RULES.cooldown then
		return
	end
	lastUse[player] = now
	flash(root.Position)
	root.Anchored = true
	local streamed = false
	task.spawn(function()
		pcall(player.RequestStreamAroundAsync, player, dest, RULES.streamTimeout)
		streamed = true
	end)
	task.wait(RULES.flash / 2)
	local deadline = os.clock() + RULES.streamTimeout
	while not streamed and os.clock() < deadline do
		task.wait(0.1)
	end
	if player.Character == character and root.Parent then
		character:PivotTo(CFrame.new(dest + Vector3.new(0, LIFT, 0)))
		root.AssemblyLinearVelocity = Vector3.zero
		root.Anchored = false
		flash(dest)
		if fellInto then
			Net.fire("Chronicle.Line", player, "trapFell", fellInto)
		end
	end
end

-- A faint dark-red wisp rising from a trap chest: the danger cue.
local function addWisp(target: BasePart)
	local wisp = Instance.new("ParticleEmitter")
	wisp.Name = "DangerWisp"
	wisp.Color = ColorSequence.new(Color3.fromRGB(120, 12, 16))
	wisp.Rate = 3
	wisp.Lifetime = NumberRange.new(2, 3)
	wisp.Size = NumberSequence.new(0.6, 1.4)
	wisp.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 0.5),
		NumberSequenceKeypoint.new(1, 1),
	})
	wisp.LightEmission = 0
	wisp.Speed = NumberRange.new(0.8, 1.5)
	wisp.EmissionDirection = Enum.NormalId.Top
	wisp.Parent = target
end

local function wire(part: Instance, action: string)
	local target = if part:IsA("Model") then part.PrimaryPart else part
	local dest = part:GetAttribute("Dest")
	if not (target and target:IsA("BasePart") and typeof(dest) == "Vector3") or target:FindFirstChild("TrapPrompt") then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.KeyboardKeyCode = Enum.KeyCode.T
	prompt.Name = "TrapPrompt"
	prompt.ActionText = action
	prompt.ObjectText = if action == "Open" then "Old chest" else "Way out"
	prompt.HoldDuration = 0.5
	prompt.MaxActivationDistance = RULES.useRange - 2
	prompt.RequiresLineOfSight = false
	prompt.Parent = target
	local fellInto: string? = nil
	if action == "Open" then
		addWisp(target)
		local pocket = part:GetAttribute("Pocket")
		fellInto = (type(pocket) == "string" and POCKET_NAMES[pocket]) or "a hidden hollow"
	end
	prompt.Triggered:Connect(function(player)
		teleport(player, target, dest, fellInto)
	end)
end

local TrapTeleporter = {}

function TrapTeleporter.start()
	local actions: { [string]: string } = { TrapChest = "Open", PocketExit = "Leave" }
	for tag, action in actions do
		for _, part in CollectionService:GetTagged(tag) do
			wire(part, action)
		end
		CollectionService:GetInstanceAddedSignal(tag):Connect(function(part)
			wire(part, action)
		end)
	end
	Players.PlayerRemoving:Connect(function(player)
		lastUse[player] = nil
	end)
end

return TrapTeleporter
