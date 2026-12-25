--!strict
-- Return button and H key: send the player to the nearest attuned surface waystone (docs/MVP-SPEC.md, "Open-world pass").
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local CaveLayout = require(ReplicatedStorage.Shared.CaveLayout)
local CombatUIConfig = require(ReplicatedStorage.Shared.CombatUIConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local OpenWorld = require(ReplicatedStorage.Shared.OpenWorld)
local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)
local ZoneDiscovery = require(ReplicatedStorage.Shared.ZoneDiscovery)
local Theme = require(script.Parent.Parent.Theme)

local DEBOUNCE = 1 -- seconds between two sends
local REFRESH = 0.5

local player = Players.LocalPlayer
local stones: { { id: string, x: number, z: number } } = {}
for _, stone in WorldLayout.WAYSTONES do
	if stone.layer == "Overworld" then
		table.insert(stones, { id = stone.id, x = stone.at.X, z = stone.at.Y })
	end
end

local lastSend = -math.huge

-- Nearest attuned Overworld stone (the hub stone always counts) and its distance, from the character's root.
local function nearestHome(): (string?, number)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return nil, math.huge
	end
	local attuned = ZoneDiscovery.decode(player:GetAttribute("WaystonesUnlocked"))
	attuned.Hub = true
	local id, distance = OpenWorld.nearest(stones, root.Position.X, root.Position.Z, function(stoneId)
		return attuned[stoneId] == true
	end)
	return id, distance
end

local function goHome()
	local now = os.clock()
	if now - lastSend < DEBOUNCE then
		return
	end
	local id = nearestHome()
	if id then
		lastSend = now
		Net.fireServer("Waystones.Travel", id, true)
	end
end

local WayHome = {}

function WayHome.start()
	local screen = Theme.screen("ReturnButton", 4)
	local button = Theme.button(screen, "Return", 16)
	button.Visible = false
	button.AnchorPoint = Vector2.new(0, 1)
	button.Activated:Connect(goHome)

	local function place()
		local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		-- touch: beside the vitals, on the hotbar's right end and left of the combat arc; desktop: bottom left, above the
		-- island Build button, clear of the centred vitals
		local bar, vitals = CombatUIConfig.HOTBAR, CombatUIConfig.VITALS
		button.Position = if touch
			then UDim2.new(0.5, vitals.touchWidth / 2 + bar.gap, 1, -(bar.touchBottom + bar.touchSlot + bar.gap))
			else UDim2.new(0, 16, 1, -68)
		button.Text = if touch then "Return" else `Return ({OpenWorld.RETURN.key})`
		button.TextSize = if touch then 14 else 16
		button.Size = if touch then UDim2.fromOffset(48, 48) else UDim2.fromOffset(110, 44)
	end
	place()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(place)

	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and button.Visible and input.KeyCode.Name == OpenWorld.RETURN.key then
			goHome()
		end
	end)

	task.spawn(function()
		while true do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then
				local _, distance = nearestHome()
				button.Visible = OpenWorld.showReturn(root.Position.Y, distance)
					or CaveLayout.gloomAt(root.Position) > 0
			else
				button.Visible = false -- dead or respawning: nothing to return
			end
			task.wait(REFRESH)
		end
	end)
end

return WayHome
