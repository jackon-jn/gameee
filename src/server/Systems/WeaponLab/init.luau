--!strict
-- TEMPORARY test tool (remove before release): puts a recipe-tree weapon in the player's hands, picked in the client half.
-- Until the tree's own models are in the game, the weapon is a copy of the StarterPack Tool whose moves it borrows.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPack = game:GetService("StarterPack")

local Net = require(ReplicatedStorage.Shared.Net)
local WeaponStyles = require(ReplicatedStorage.Shared.WeaponStyles)

local WeaponLab = {}

local function stand(moves: string): Tool?
	for _, tool in StarterPack:GetChildren() do
		if tool:IsA("Tool") and tool:GetAttribute("Weapon") == moves then
			return tool
		end
	end
	return nil
end

-- "" puts the test weapon away.
local function pick(player: Player, id: string)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not (character and humanoid and humanoid.Health > 0 and backpack) then
		return
	end
	for _, place in { character, backpack } :: { Instance } do
		for _, tool in place:GetChildren() do
			if tool:IsA("Tool") and tool:GetAttribute("Style") then
				tool:Destroy()
			end
		end
	end
	character:SetAttribute("Style", nil)
	humanoid:UnequipTools()
	local style = WeaponStyles.DATA[id]
	if not style then
		return
	end
	if style.moves == "Fists" then
		character:SetAttribute("Style", id) -- bare hands: the character itself carries the look
		return
	end
	local source = stand(style.moves)
	if not source then
		warn(`[WeaponLab] no {style.moves} in StarterPack to lend its moves to {style.name}`)
		return
	end
	local tool = source:Clone()
	tool.Name = style.name
	tool:SetAttribute("Style", id)
	tool.Parent = backpack
	humanoid:EquipTool(tool)
end

function WeaponLab.start()
	Net.on("WeaponLab.Pick", {
		check = function(_player: Player, id: any): boolean
			return type(id) == "string" and (id == "" or WeaponStyles.DATA[id] ~= nil)
		end,
		perSecond = 4,
	}, pick)
end

return WeaponLab
