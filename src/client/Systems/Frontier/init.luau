--!strict
-- Frontier client: "Coming Soon" toast when pulled back, signs on the seals, and a haze and veil near a locked border (docs/MVP-SPEC.md, Frontier).
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage.Shared.Net)
local Rules = require(ReplicatedStorage.Shared.Frontier)
local Banners = require(script.Parent.Banners)
local Theme = require(script.Parent.Parent.Theme)

local HAZE_PERIOD = 0.25 -- seconds between haze updates
local HAZE_SATURATION = -0.2 -- at the border
local SIGN_DISTANCE = 400
local SIGN_SIZE = Vector2.new(24, 8) -- studs
local SIGN_LIFT = 6 -- studs above the top of the part, for a seal built without a SignAt spot
local VEIL_SIZE = Vector3.new(300, 400, 4) -- studs; a local wall of tint that follows the player along the border,
-- tall so its foot stays below the ground when the player looks down from a ridge
local VEIL_TOP = 80 -- veil top above the higher of the root and the ground at the border, so a climb never buries it
local VEIL_FADE = 66 -- studs at the top that fade out like fog
local VEIL_SIDE_FADE = 0.2 -- share of the width at each end that fades out, so the sheet has no hard side edges
local VEIL_BEHIND = 14 -- studs past the border, beyond the 12-thick border wall, so it never shares a plane with one
local VEIL_CLEAREST = 0.45 -- transparency when the player is at the border

local function regionById(id: string): Rules.Region?
	for _, region in Rules.REGIONS do
		if region.id == id then
			return region
		end
	end
	return nil
end

local function addSign(seal: Instance)
	local id = seal:GetAttribute("Region")
	if not seal:IsA("BasePart") or seal:GetAttribute("ShowSign") ~= true or type(id) ~= "string" then
		return
	end
	local region = regionById(id)
	if not region or Rules.isOpen(region, Rules.CURRENT_WEEK) or seal:FindFirstChild("FrontierSign") then
		return
	end
	local sign = Instance.new("BillboardGui")
	sign.Name = "FrontierSign"
	sign.AlwaysOnTop = false
	sign.MaxDistance = SIGN_DISTANCE
	sign.Size = UDim2.fromScale(SIGN_SIZE.X, SIGN_SIZE.Y) -- scale is studs on a BillboardGui
	local at = seal:GetAttribute("SignAt") -- WorldBarriers: on the ground in front of the wall
	sign.StudsOffsetWorldSpace = if typeof(at) == "Vector3"
		then at - seal.Position
		else Vector3.new(0, seal.Size.Y / 2 + SIGN_LIFT, 0)
	sign.ResetOnSpawn = false
	local top = Theme.label(sign, "COMING SOON", {
		size = 40,
		title = true,
		color = Theme.GOLD,
		alignX = Enum.TextXAlignment.Center,
	})
	top.Size = UDim2.fromScale(1, 0.55)
	local bottom =
		Theme.label(sign, region.name, { size = 24, color = Theme.TEXT, alignX = Enum.TextXAlignment.Center })
	bottom.Position = UDim2.fromScale(0, 0.55)
	bottom.Size = UDim2.fromScale(1, 0.45)
	top.TextScaled = true -- the sign shrinks with distance; fixed-size text would wrap and clip
	bottom.TextScaled = true
	sign.Parent = seal
end

local function startHaze()
	local tint = Instance.new("ColorCorrectionEffect")
	tint.Name = "FrontierTint"
	tint.Parent = Lighting
	local veil = Instance.new("Part")
	veil.Name = "FrontierVeil"
	veil.Anchored = true
	veil.CanCollide = false
	veil.CanQuery = false
	veil.CanTouch = false
	veil.CastShadow = false
	veil.Size = VEIL_SIZE
	veil.Transparency = 1
	veil.Parent = workspace
	-- the visible sheet is a SurfaceGui on the side facing the player, fading out toward the top like fog and
	-- toward both ends (the group's gradient fades the whole sheet; a frame takes only one gradient)
	local surface = Instance.new("SurfaceGui")
	surface.Face = Enum.NormalId.Back
	surface.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	surface.CanvasSize = Vector2.new(64, 64)
	surface.Parent = veil
	local group = Instance.new("CanvasGroup")
	group.BackgroundTransparency = 1
	group.Size = UDim2.fromScale(1, 1)
	group.Parent = surface
	local sides = Instance.new("UIGradient")
	sides.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(VEIL_SIDE_FADE, 0),
		NumberSequenceKeypoint.new(1 - VEIL_SIDE_FADE, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	sides.Parent = group
	local sheet = Instance.new("Frame")
	sheet.BorderSizePixel = 0
	sheet.BackgroundTransparency = 1
	sheet.Size = UDim2.fromScale(1, 1)
	sheet.Parent = group
	local fade = Instance.new("UIGradient")
	fade.Rotation = 90 -- top to bottom
	fade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(VEIL_FADE / VEIL_SIZE.Y, 0),
		NumberSequenceKeypoint.new(1, 0),
	})
	fade.Parent = sheet
	local ground = RaycastParams.new()
	ground.FilterType = Enum.RaycastFilterType.Include
	ground.FilterDescendantsInstances = { workspace.Terrain }
	local player = Players.LocalPlayer
	local info = TweenInfo.new(HAZE_PERIOD * 2)
	while true do
		task.wait(HAZE_PERIOD)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local color, saturation = Color3.new(1, 1, 1), 0
		local goal: { [string]: any } = { BackgroundTransparency = 1 }
		if
			player:GetAttribute("FrontierBypass") ~= true
			and root
			and root:IsA("BasePart")
			and root.Position.Y < Rules.SKY_Y
		then
			local distance, locked = Rules.lockedEdge(root.Position.X, root.Position.Z, Rules.CURRENT_WEEK)
			if locked and distance < Rules.WARN_DISTANCE then
				local amount = 1 - math.max(distance, 0) / Rules.WARN_DISTANCE
				color = Color3.new(1, 1, 1):Lerp(locked.tint, amount)
				saturation = HAZE_SATURATION * amount
				local x, z = root.Position.X, root.Position.Z
				local own = Rules.regionAt(x, z)
				if own ~= locked then -- inside a locked region the server is already pulling the player back
					local normal = Vector3.new(locked.seed.x - own.seed.x, 0, locked.seed.z - own.seed.z).Unit
					local at = Vector3.new(x, 0, z) + normal * (math.max(distance, 0) + VEIL_BEHIND)
					local hit = workspace:Raycast(at + Vector3.new(0, 2000, 0), Vector3.new(0, -4000, 0), ground)
					local top = math.max(root.Position.Y, if hit then hit.Position.Y else root.Position.Y) + VEIL_TOP
					at += Vector3.new(0, top - VEIL_SIZE.Y / 2, 0)
					veil.CFrame = CFrame.lookAt(at, at + normal)
					goal.BackgroundColor3 = locked.tint
					goal.BackgroundTransparency = 1 - (1 - VEIL_CLEAREST) * amount
				end
			end
		end
		TweenService:Create(tint, info, { TintColor = color, Saturation = saturation }):Play()
		TweenService:Create(sheet, info, goal):Play()
	end
end

local Frontier = {}

function Frontier.start()
	Net.onClient("Frontier.Blocked", function(regionId: string)
		local region = regionById(regionId)
		if region then
			Banners.toast(`Coming Soon: {region.name}`, region.line, region.tint)
		end
	end)
	for _, seal in CollectionService:GetTagged("FrontierSeal") do
		addSign(seal)
	end
	CollectionService:GetInstanceAddedSignal("FrontierSeal"):Connect(addSign)
	startHaze()
end

return Frontier
