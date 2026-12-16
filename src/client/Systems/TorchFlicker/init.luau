--!strict
-- Flickers the warm PointLights tagged TorchFlicker (braziers and torches) near the camera; a client-only look (docs/MVP-SPEC.md, tags).
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local TAG = "TorchFlicker"
local RANGE = 260 -- studs from the camera; farther lights rest at their base brightness
local STEP = 1 / 20 -- seconds between updates
local SPEED = 3.2 -- noise steps per second
local DEPTH = 0.7 -- brightness swings about +-35% around 0.9 of the base

type Torch = { light: PointLight, base: number, seed: number, at: Vector3, dimmed: boolean }

local TorchFlicker = {}

function TorchFlicker.start()
	local torches: { [PointLight]: Torch } = {}
	local seed = 0

	local function add(instance: Instance)
		if not instance:IsA("PointLight") or torches[instance] then
			return
		end
		local parent = instance.Parent
		local at = if parent and parent:IsA("BasePart")
			then parent.Position
			elseif parent and parent:IsA("Attachment") then parent.WorldPosition
			else nil
		if not at then
			return
		end
		seed += 1
		torches[instance] =
			{ light = instance, base = instance.Brightness, seed = seed * 7.31, at = at, dimmed = false }
	end

	local function remove(instance: Instance)
		local torch = if instance:IsA("PointLight") then torches[instance] else nil
		if torch then
			torch.light.Brightness = torch.base
			torches[instance :: PointLight] = nil
		end
	end

	CollectionService:GetInstanceAddedSignal(TAG):Connect(add)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(remove)
	for _, instance in CollectionService:GetTagged(TAG) do
		add(instance)
	end

	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed < STEP then
			return
		end
		elapsed = 0
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local eye = camera.CFrame.Position
		local t = os.clock() * SPEED
		for _, torch in torches do
			if (torch.at - eye).Magnitude > RANGE then
				if torch.dimmed then
					torch.light.Brightness = torch.base
					torch.dimmed = false
				end
			else
				-- math.noise gives about -0.5..0.5; two octaves read as fire, not a sine pulse
				local n = math.noise(t, torch.seed) + 0.5 * math.noise(t * 2.7, torch.seed + 3.1)
				torch.light.Brightness = torch.base * math.max(0.4, 0.9 + DEPTH * n)
				torch.dimmed = true
			end
		end
	end)
end

return TorchFlicker
