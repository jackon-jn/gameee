--!strict
-- Blink client: while the Blink tool is equipped, a click (or tap) sends the point under the cursor to the server,
-- which checks it and does the teleport (src/server/Blink.server.luau).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TOOL_NAME = "Blink"
local MAX_RAY = 1200 -- from the camera, so a bit past the server range (1000 from the root)

local player = Players.LocalPlayer
local mouse = player:GetMouse() -- X/Y also follow touch taps
local remote = ReplicatedStorage:WaitForChild("BlinkTo") :: RemoteEvent

local hooked: { [Tool]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function blink()
	local character = player.Character
	if character == nil then
		return
	end
	local ray = workspace.CurrentCamera:ScreenPointToRay(mouse.X, mouse.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.RespectCanCollide = true -- skip trigger zones and other walk-through parts
	local result = workspace:Raycast(ray.Origin, ray.Direction * MAX_RAY, params)
	if result then
		-- step back off the surface, so a click on a wall lands at its foot, not inside it
		remote:FireServer(result.Position + result.Normal * 2)
	end
end

local function hook(child: Instance)
	if child:IsA("Tool") and child.Name == TOOL_NAME and not hooked[child] then
		hooked[child] = true
		child.Activated:Connect(blink)
	end
end

local function watch(character: Model)
	character.ChildAdded:Connect(hook)
end

player.CharacterAdded:Connect(watch)
if player.Character then
	watch(player.Character)
end
