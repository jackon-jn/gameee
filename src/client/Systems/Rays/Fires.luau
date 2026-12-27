--!strict
-- Fires, the forge and the realm lifts on a phone: only the nearest few of their emitters run, thinned until they fit
-- beside the weather and the player's ride (shared/EffectBudget.fires). A PC keeps every emitter as the map built it.
-- Only Rate is written here: whether a fire burns at all is its Enabled, which is the server's (a smothered beacon).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EffectBudget = require(ReplicatedStorage.Shared.EffectBudget)
local MountConfig = require(ReplicatedStorage.Shared.MountConfig)
local VisualDirection = require(ReplicatedStorage.Shared.VisualDirection)

local TAGS = { "TorchFlicker", "NightGlow", "AmbientLoop", "CookingFire", "ForgeSparks", "StandingFx" }
local LOOKS = 10 -- passes (5 s) in which a tagged part is searched for a flame: its emitters may replicate after it
local ZOOM = 130 -- studs: a camera farther than this from the character shows some other place

local Fires = {}

local player = Players.LocalPlayer
local fresh: { [BasePart]: number } = {} -- tagged, no flame found yet: the looks left
local fires: { [BasePart]: { [ParticleEmitter]: EffectBudget.Standing } } = {}
local stormed = -math.huge -- when it last stormed

-- Most NightGlow and AmbientLoop parts are windows, lanterns and brooks.
local function burns(part: BasePart): boolean
	if part:HasTag("ForgeSparks") or part:HasTag("StandingFx") then
		return true
	end
	for _, inst in part:GetDescendants() do
		if inst:IsA("ParticleEmitter") and inst.Texture == VisualDirection.FIRE.FLAME_TEXTURE then
			return true
		end
	end
	return false
end

local function measure(emitter: ParticleEmitter): EffectBudget.Standing
	local size = 0
	for _, point in emitter.Size.Keypoints do
		size = math.max(size, point.Value)
	end
	return { rate = emitter.Rate, size = size, share = 1 }
end

function Fires.start()
	local function add(inst: Instance)
		local part = if inst:IsA("BasePart") then inst else inst:FindFirstAncestorWhichIsA("BasePart")
		if part then
			fresh[part] = LOOKS
		end
	end
	for _, tag in TAGS do
		CollectionService:GetInstanceAddedSignal(tag):Connect(add)
		for _, inst in CollectionService:GetTagged(tag) do
			add(inst)
		end
	end
end

-- Twice a second, from Rays. `eye` is the camera.
function Fires.step(eye: Vector3, phone: boolean)
	for part, looks in fresh do
		if not fires[part] and burns(part) then
			fires[part] = {}
		end
		fresh[part] = if fires[part] or looks == 1 then nil :: any else looks - 1
	end

	-- measured from the character, so that turning the camera swaps nothing
	local root = player.Character and player.Character.PrimaryPart
	local at = if root and (root.Position - eye).Magnitude < ZOOM then root.Position else eye
	local list: { EffectBudget.Fire } = {}
	for part, known in fires do
		local here = part:IsDescendantOf(workspace)
		if not (here and phone) then
			for emitter, own in known do
				emitter.Rate = own.rate -- a part that streamed out may come in again
			end
			table.clear(known)
			if not here then
				fires[part] = nil
			end
			continue
		end
		local emitters = {}
		for _, inst in part:GetDescendants() do -- read again each time: the forge's sparks come later
			if inst:IsA("ParticleEmitter") then
				local own = known[inst] or measure(inst)
				known[inst] = own
				if inst.Enabled then
					table.insert(emitters, own)
				else
					own.share = 0
				end
			end
		end
		local back = if part:GetAttribute("Chimney") then VisualDirection.FIRE.CHIMNEY_BACK else 1
		table.insert(list, { away = (part.Position - at).Magnitude * back, emitters = emitters })
	end

	local now = os.clock()
	if workspace:GetAttribute("Weather") == "Storm" then
		stormed = now
	end
	local mount = if player:GetAttribute("Riding") == true
		then MountConfig.MOUNTS[player:GetAttribute("MountId") :: any]
		else nil
	local velocity = if root then root.AssemblyLinearVelocity else Vector3.zero
	if mount then
		velocity *= Vector3.new(1, 0, 1) -- as Mount measures it: a jump is no gallop
	end
	local surfing = player:GetAttribute("Surfing") ~= nil
	EffectBudget.fires(list, EffectBudget.taken(now - stormed, surfing, mount and mount.gallop, velocity.Magnitude))
	for _, known in fires do
		for emitter, own in known do
			emitter.Rate = own.rate * own.share
		end
	end
end

return Fires
