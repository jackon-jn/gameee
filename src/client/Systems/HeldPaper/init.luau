--!strict
-- Shows the map or the book in other players' hands: reads their character attribute Holding, raises the right arm and
-- puts a sheet in front of them. Local parts only. The player's own sheet is src/client/HeldPaper.luau.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local RANGE = 150 -- studs from the camera; past this nobody can tell
local RAISE_TIME = 0.25
local ARM = CFrame.Angles(0, 0, 1.3) -- Right Shoulder turn that points the hand forward
local HOLD = CFrame.new(0.5, 0.8, -1.55) * CFrame.Angles(math.rad(-15), 0, math.rad(-3)) -- from the torso, top away
local LOOKS = {
	WorldMap = { size = Vector3.new(2.4, 1.7, 0.05), color = Color3.fromRGB(214, 190, 146) },
	MemoryBook = { size = Vector3.new(2, 1.4, 0.2), color = Color3.fromRGB(46, 30, 22) },
}
local SEAL = Color3.fromRGB(142, 28, 26)

type Held = { sheet: Part, kind: string, raised: number }

local localPlayer = Players.LocalPlayer
local held: { [Player]: Held } = {}

local function piece(size: Vector3, color: Color3): Part
	local part = Instance.new("Part")
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
	part.Massless = true
	return part
end

local function join(part: Part, to: BasePart, offset: CFrame)
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1, weld.C0 = to, part, offset
	weld.Parent = part
end

local function makeSheet(torso: BasePart, kind: string): Part
	local look = LOOKS[kind]
	local sheet = piece(look.size, look.color)
	sheet.Name = "HeldSheet"
	join(sheet, torso, HOLD)
	local seal = piece(Vector3.new(0.05, 0.4, 0.4), SEAL) -- wax on the side the others see
	seal.Shape = Enum.PartType.Cylinder
	join(seal, sheet, CFrame.new(0, 0, -look.size.Z / 2) * CFrame.Angles(0, math.rad(90), 0))
	seal.Parent = sheet
	sheet.Parent = torso
	return sheet
end

local function drop(player: Player)
	local item = held[player]
	if item then
		item.sheet:Destroy()
		held[player] = nil
	end
end

local function pose(player: Player, eye: Vector3, dt: number)
	local character = player.Character
	local torso = character and character:FindFirstChild("Torso")
	local shoulder = torso and torso:FindFirstChild("Right Shoulder")
	if
		not character
		or not torso
		or not torso:IsA("BasePart")
		or not shoulder
		or not shoulder:IsA("Motor6D")
		or (torso.Position - eye).Magnitude > RANGE
	then
		drop(player)
		return
	end
	local kind = character:GetAttribute("Holding")
	local item = held[player]
	if type(kind) == "string" and LOOKS[kind] and (not item or item.kind ~= kind or item.sheet.Parent ~= torso) then
		local raised = if item then item.raised else 0
		drop(player)
		local fresh: Held = { sheet = makeSheet(torso, kind), kind = kind, raised = raised }
		held[player], item = fresh, fresh
	end
	if not item then
		return
	end
	item.raised = math.clamp(item.raised + (if kind then dt else -dt) / RAISE_TIME, 0, 1)
	if item.raised == 0 then
		drop(player)
		return
	end
	item.sheet.LocalTransparencyModifier = if item.raised < 0.5 then 1 else 0 -- the arm comes up first
	shoulder.Transform = shoulder.Transform:Lerp(ARM, item.raised)
end

local HeldPaper = {}

function HeldPaper.start()
	Players.PlayerRemoving:Connect(drop)
	-- PreSimulation runs after the Animator has written the joints for this frame.
	RunService.PreSimulation:Connect(function(dt: number)
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		for _, player in Players:GetPlayers() do
			if player ~= localPlayer then
				pose(player, camera.CFrame.Position, dt)
			end
		end
	end)
end

return HeldPaper
