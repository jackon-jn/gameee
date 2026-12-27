--!strict
-- Sea chests, client half: chests this player has opened (Player attribute SeaChests) show their lid swung back and no
-- prompt, and a newly opened one toasts its gold (docs/MVP-SPEC.md "Sea chests").
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MountConfig = require(ReplicatedStorage.Shared.MountConfig)
local PlateauLayout = require(ReplicatedStorage.Shared.PlateauLayout)
local Realms = require(ReplicatedStorage.Shared.Realms)
local SeaLayout = require(ReplicatedStorage.Shared.SeaLayout)
local SiteChests = require(ReplicatedStorage.Shared.SiteChests)
local Banners = require(script.Parent.Banners)
local Sounds = require(script.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Theme)

local LID_OPEN = math.rad(110)

local player = Players.LocalPlayer
local shown: { [string]: boolean } = {} -- ids already toasted (or opened in an earlier session)
local ready = false -- the saved list has arrived; later additions are new openings

local function openedIds(): { [string]: boolean }
	local ids = {}
	local raw = player:GetAttribute("SeaChests")
	if type(raw) == "string" then
		for id in raw:gmatch("[^,]+") do
			ids[id] = true
		end
	end
	return ids
end

local function showOpen(model: Instance)
	local lid = model:FindFirstChild("Lid")
	local prompt = model:FindFirstChildWhichIsA("ProximityPrompt", true)
	if prompt then
		prompt.Enabled = false
	end
	if lid and lid:IsA("BasePart") and not lid:GetAttribute("Swung") then
		local hinge = lid:GetAttribute("Hinge")
		if typeof(hinge) == "Vector3" then
			-- about the lid's lower edge on the hinge's side, so that it stands up open instead of dropping behind the chest
			local edge = CFrame.new(0, -lid.Size.Y / 2, hinge.Z)
			lid.CFrame = lid.CFrame * edge * CFrame.Angles(LID_OPEN * math.sign(hinge.Z), 0, 0) * edge:Inverse()
		end
		lid:SetAttribute("Swung", true)
	end
end

local function refresh(model: Instance)
	local id = model:GetAttribute("ChestId")
	if type(id) == "string" and openedIds()[id] then
		showOpen(model)
	end
end

local function onChanged()
	local ids = openedIds()
	for id in ids do
		if not shown[id] then
			shown[id] = true
			for _, chest in SeaLayout.CHESTS do
				if chest.id == id and ready then
					Banners.toast("Sea chest", `+{chest.gold} gold`, Theme.GOLD)
					if id == SeaLayout.SHARK_CHEST then
						Banners.toast(
							`{MountConfig.MOUNTS.Shark.name} found`,
							"Call it with Y in deep water",
							Theme.GOLD
						)
					end
					Sounds.play("Reveal")
				end
			end
			for _, chest in PlateauLayout.CHESTS do
				if chest.id == id and ready then
					Banners.toast("Plateau chest", `+{chest.gold} gold`, Theme.GOLD)
					Sounds.play("Reveal")
				end
			end
			for _, chest in SiteChests do
				if chest.id == id and ready then
					Banners.toast("Forgotten chest", `+{chest.gold} gold`, Theme.GOLD)
					Sounds.play("Reveal")
				end
			end
			for _, chest in Realms.CHESTS do
				if chest.id == id and ready then
					Banners.toast("Hidden chest", `+{chest.gold} gold`, Theme.GOLD)
					Sounds.play("Reveal")
				end
			end
		end
	end
	for _, model in CollectionService:GetTagged("SeaChest") do
		refresh(model)
	end
end

local SeaTreasure = {}

function SeaTreasure.start()
	local function catchUp()
		for id in openedIds() do
			shown[id] = true -- the saved list from the server: no toasts for it
		end
		ready = true
	end
	if player:GetAttribute("SeaChests") ~= nil then
		catchUp()
	end
	player:GetAttributeChangedSignal("SeaChests"):Connect(function()
		if not ready then
			catchUp()
		end
		onChanged()
	end)
	for _, model in CollectionService:GetTagged("SeaChest") do
		refresh(model)
	end
	CollectionService:GetInstanceAddedSignal("SeaChest"):Connect(refresh)
end

return SeaTreasure
