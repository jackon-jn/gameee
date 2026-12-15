--!strict
-- Replaces the slab bridge in Map.SpawnHub.Bridge with the Bridge_A kit mesh. The gate stays, the NightGlow lanterns
-- move onto the kit's lamp posts, and invisible boxes give the deck, parapets and piers their collision: the mesh's
-- convex pieces slope from the deck up to the parapets, so the mesh itself does not collide.
-- Old slab parts go to ServerStorage.GreyboxBackup.Bridge. Run once through Studio MCP execute_luau in Edit.

local SS = game:GetService("ServerStorage")

local bridge = (workspace :: any).Map.SpawnHub.Bridge
assert(not bridge:FindFirstChild("KitBridge"), "bridge already swapped")

local CENTRE_Z = -140.45 -- the kit is 120.9 long: its south end meets the gate at z -80
local DECK_Y = 0 -- the old deck top; the kit deck sits 24 above its base
local LENGTH = 120.9
local LAMP_Z = { -50, -30, -10, 10, 30, 50 } -- kit lamp cups, along the bridge from its centre
local LAMP_X, LAMP_TOP = 8.1, 7.6 -- cup centre off the middle line, cup top above the deck
local PIER_Z = 19 -- the two river piers, z 15..23 from the centre, 26 wide, arches spring 9.6 above the base

local base = DECK_Y - 24
local kit = (SS:WaitForChild("GameeeKit"):WaitForChild("Bridge_A") :: Model):Clone()
kit.Name = "KitBridge"
kit:SetAttribute("KitAsset", "Bridge_A")
kit:PivotTo(CFrame.new(0, base, CENTRE_Z))
for _, p in kit:GetDescendants() do
	if p:IsA("BasePart") then
		p.CanCollide = false
	end
end
kit.Parent = bridge

local function collider(name: string, size: Vector3, at: Vector3)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = CFrame.new(at)
	p.Anchored = true
	p.Transparency = 1
	p.Material = Enum.Material.Cobblestone -- footstep sound
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = kit
end
collider("DeckCollider", Vector3.new(19, 2, LENGTH), Vector3.new(0, DECK_Y - 1, CENTRE_Z))
for _, side in { -1, 1 } do
	collider("ParapetCollider", Vector3.new(2.2, 3.5, LENGTH), Vector3.new(side * 8.4, DECK_Y + 1.75, CENTRE_Z))
	collider("PierCollider", Vector3.new(26, 19.6, 8), Vector3.new(0, base - 0.2, CENTRE_Z + side * PIER_Z))
end

local backup: Instance = SS:FindFirstChild("GreyboxBackup") or Instance.new("Folder")
backup.Name = "GreyboxBackup"
backup.Parent = SS
local old = Instance.new("Folder")
old.Name = "Bridge"
old.Parent = backup

local lanterns: { BasePart } = {}
for _, p in bridge:GetChildren() do
	if p:IsA("BasePart") and p.Name == "Lantern" then
		table.insert(lanterns, p)
	elseif p:IsA("BasePart") and not string.find(p.Name, "^Gate") then
		p:SetAttribute("From", p:GetFullName())
		p.Parent = old
	end
end
assert(#lanterns > 0, "no NightGlow lanterns found")
local i = 0
for _, side in { -1, 1 } do
	for _, z in LAMP_Z do
		i += 1
		local lantern = lanterns[i] or lanterns[1]:Clone() -- the clone keeps the NightGlow tag
		lantern.CFrame = CFrame.new(side * LAMP_X, DECK_Y + LAMP_TOP + lantern.Size.Y / 2, CENTRE_Z + z)
		lantern.Parent = bridge
	end
end
for j = i + 1, #lanterns do
	lanterns[j].Parent = old
end

game:GetService("ChangeHistoryService"):SetWaypoint("Swap bridge to Bridge_A")
return string.format("bridge swapped: %d old parts backed up, %d lanterns on lamp posts", #old:GetChildren(), i)
