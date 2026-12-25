--!strict
-- The stable's counter (docs/MVP-SPEC.md "Mount"): a prompt beside the story's own at every part tagged MountStable
-- opens the window; there a player buys a mount for gold, or picks the mount and coat that a call brings.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MountConfig = require(ReplicatedStorage.Shared.MountConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local Inventory = require(script.Parent.Parent.Inventory)
local PlayerData = require(script.Parent.Parent.PlayerData)

local TAG = "MountStable"
local HOLD = 0.4 -- seconds, as the story's prompt
local REACH = 14 -- studs

local Stable = {}

Net.declare("Mount.Stable")

local function counterOf(inst: Instance): BasePart?
	if inst:IsA("BasePart") then
		return inst
	end
	return if inst:IsA("Model") then inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart", true) else nil
end

local function near(player: Player): boolean
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return false
	end
	for _, inst in CollectionService:GetTagged(TAG) do
		local counter = counterOf(inst)
		if counter and (root.Position - counter.Position).Magnitude <= MountConfig.STABLE_RANGE then
			return true
		end
	end
	return false
end

-- For MountConfig: whether the player holds an unlock attribute.
function Stable.granted(player: Player): (attribute: string) -> boolean
	return function(attribute)
		return player:GetAttribute(attribute) == true
	end
end

-- `opens` is true when the player asked for the window: an answer never brings back one that they have closed.
local function show(player: Player, answer: string, opens: boolean)
	local data = PlayerData.get(player)
	if data then
		Net.fire("Mount.Stable", player, data.Mounts, answer, opens)
	end
end

-- `changed` runs after a player's own mount or coat did.
function Stable.start(changed: (player: Player) -> ())
	-- The save of a player who may deal here now, or nil with the reason shown.
	local function customer(player: Player): MountConfig.Saved?
		if not near(player) then
			show(player, "Come back to the stable first.", false)
			return nil
		elseif player:GetAttribute("Riding") == true then
			show(player, "Get off your mount first.", false)
			return nil
		end
		local data = PlayerData.get(player)
		return if data then data.Mounts else nil
	end

	Net.on("Mount.Buy", {
		perSecond = 2,
		check = function(_, id)
			return type(id) == "string" and MountConfig.MOUNTS[id] ~= nil
		end,
	}, function(player: Player, id: string)
		local saved = customer(player)
		if not saved then
			return
		end
		local row = MountConfig.MOUNTS[id]
		local refusal = MountConfig.refuse(saved, id, Stable.granted(player), Inventory.gold(player))
		if not refusal and not Inventory.spendGold(player, row.price :: number) then
			refusal = "Your gold could not be taken."
		end
		if refusal then
			show(player, refusal, false)
			return
		end
		saved.owned[id] = true
		saved.selected = id
		changed(player)
		show(player, `The {string.lower(row.name)} is yours.`, false)
	end)

	Net.on("Mount.Choose", {
		perSecond = 4,
		check = function(_, id, skin)
			return type(id) == "string"
				and type(skin) == "string"
				and MountConfig.MOUNTS[id] ~= nil
				and MountConfig.MOUNTS[id].skins[skin] ~= nil
		end,
	}, function(player: Player, id: string, skin: string)
		local saved = customer(player)
		if not saved then
			return
		end
		if not MountConfig.owns(saved, id, Stable.granted(player)) then
			show(player, "That mount is not yours yet.", false)
			return
		end
		if MountConfig.MOUNTS[id].kind ~= "Water" then
			saved.selected = id
		end
		saved.skins[id] = skin
		changed(player)
		show(player, "", false)
	end)

	local function setUp(inst: Instance)
		local counter = counterOf(inst)
		if not counter then
			warn(`[Mount] {inst:GetFullName()} is tagged {TAG} but has no part for a prompt`)
			return
		end
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "StablePrompt" -- each client shows this one or the story's (client Mount/Stable)
		prompt.ActionText = "Mounts"
		prompt.ObjectText = "Mount Stable"
		prompt.KeyboardKeyCode = Enum.KeyCode.T
		prompt.HoldDuration = HOLD
		prompt.MaxActivationDistance = REACH
		prompt.RequiresLineOfSight = false
		prompt.Triggered:Connect(function(player)
			if near(player) then
				show(player, "", true)
			end
		end)
		prompt.Parent = counter
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(setUp)
	for _, inst in CollectionService:GetTagged(TAG) do
		setUp(inst)
	end
end

return Stable
