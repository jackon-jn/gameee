--!strict
-- TEMPORARY test tool (remove before release): puts a drawn weapon in an admin's hands, picked in the client half.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local WeaponStyles = require(ReplicatedStorage.Shared.WeaponStyles)
local Admins = require(script.Parent.Parent.Admins)

local WeaponLab = {}

-- The Tool: a small unseen handle in the right hand; the client draws the weapon on it (Client.WeaponModels) and
-- moves the marks to its real length. `Style` picks its effects, `Weapon` its moves and powers.
function WeaponLab.build(id: string): Tool
	local style = WeaponStyles.DATA[id]
	local tool = Instance.new("Tool")
	tool.Name = style.name
	tool.CanBeDropped = false
	tool:SetAttribute("Weapon", id)
	tool:SetAttribute("Style", id)
	tool:SetAttribute("Charge", 0)
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.2, 1, 0.2)
	handle.Transparency = 1
	handle.CanCollide, handle.CanQuery, handle.CanTouch, handle.Massless = false, false, false, true
	handle.Parent = tool
	local marks: { [string]: number } = { Base = 0.6, TipIn = style.reach * 0.6, Tip = style.reach }
	for name, y in marks do
		local mark = Instance.new("Attachment")
		mark.Name = name
		mark.Position = Vector3.new(0, y, 0)
		mark.Parent = handle
	end
	return tool
end

-- "" puts the test weapon away. False when there is no living character to do it for.
function WeaponLab.pick(player: Player, id: string): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not (character and humanoid and humanoid.Health > 0 and backpack) then
		return false
	end
	for _, place in { character, backpack } :: { Instance } do
		for _, tool in place:GetChildren() do
			if tool:IsA("Tool") and tool:GetAttribute("Style") then
				tool:Destroy()
			end
		end
	end
	humanoid:UnequipTools()
	if not WeaponStyles.DATA[id] then
		return true
	end
	local tool = WeaponLab.build(id)
	tool.Parent = backpack
	humanoid:EquipTool(tool)
	return true
end

function WeaponLab.start()
	Net.on("WeaponLab.Pick", {
		check = function(player: Player, id: any): boolean
			return Admins.check(player, "WeaponLab.Pick")
				and type(id) == "string"
				and (id == "" or WeaponStyles.DATA[id] ~= nil)
		end,
		perSecond = 4,
	}, function(player: Player, id: string)
		WeaponLab.pick(player, id)
	end)
end

return WeaponLab
