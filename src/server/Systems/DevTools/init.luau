--!strict
-- Test tools, server half: sets the time of day and puts a recipe-tree weapon in the caller's hands. For admins only:
-- every call asks Server.Admins, and a call from anyone else is dropped without an answer.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPack = game:GetService("StarterPack")

local Clock = require(ReplicatedStorage.Shared.WorldClock)
local Net = require(ReplicatedStorage.Shared.Net)
local Admins = require(script.Parent.Parent.Admins)

local DevTools = {}

-- The weapon tree is not in this repo yet: without its table the weapon half does nothing.
local stylesModule = ReplicatedStorage.Shared:FindFirstChild("WeaponStyles")
local STYLES: { [string]: { name: string, moves: string } } = if stylesModule
	then (require :: any)(stylesModule).DATA
	else {}

-- Only a hint for the client half, which draws its button for whoever has it. No check may read it.
local function hint(player: Player)
	if Admins.has(player) then
		player:SetAttribute("Developer", true)
	end
end

-- Until the tree's own models are in the game, a weapon is a copy of the StarterPack Tool whose moves it borrows.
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
	local style = STYLES[id]
	if not style then
		return
	end
	if style.moves == "Fists" then
		character:SetAttribute("Style", id) -- bare hands: the character itself carries the look
		return
	end
	local source = stand(style.moves)
	if not source then
		warn(`[DevTools] no {style.moves} in StarterPack to lend its moves to {style.name}`)
		return
	end
	local tool = source:Clone()
	tool.Name = style.name
	tool:SetAttribute("Style", id)
	tool.Parent = backpack
	humanoid:EquipTool(tool)
end

function DevTools.start()
	Net.on("DevTools.Clock", {
		check = function(player: Player, clock: any): boolean
			return Admins.check(player, "DevTools.Clock") and type(clock) == "number" and clock >= 0 and clock <= 24
		end,
		perSecond = 4,
	}, function(_player: Player, clock: number)
		workspace:SetAttribute("CycleStart", workspace:GetServerTimeNow() - Clock.elapsedFor(clock))
	end)
	Net.on("DevTools.Weapon", {
		check = function(player: Player, id: any): boolean
			return Admins.check(player, "DevTools.Weapon") and type(id) == "string" and (id == "" or STYLES[id] ~= nil)
		end,
		perSecond = 4,
	}, pick)
	-- Phase 1 admin commands (docs/spec/PHASE1.md). Locked: no command exists yet, so every allowed call is refused.
	Net.on("DevTools.Run", {
		check = function(player: Player, command: any, args: any): boolean
			return Admins.check(player, "DevTools.Run")
				and type(command) == "string"
				and #command <= 24
				and type(args) == "table"
		end,
		perSecond = 5,
	}, function(player: Player, command: string)
		Net.fire("DevTools.Reply", player, command, false, "Not built yet")
	end)
	Players.PlayerAdded:Connect(hint)
	for _, player in Players:GetPlayers() do
		hint(player)
	end
end

return DevTools
