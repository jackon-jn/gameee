--!strict
-- Test tools, server half: sets the time of day and puts a recipe-tree weapon in the caller's hands. For developers
-- only: this file decides who is one and marks them with the Player attribute "Developer" (the client half shows its
-- button to nobody else), and refuses a call from anyone without it.
local GroupService = game:GetService("GroupService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPack = game:GetService("StarterPack")

local Clock = require(ReplicatedStorage.Shared.WorldClock)
local Net = require(ReplicatedStorage.Shared.Net)

local DevTools = {}

local OWNER_RANK = 255 -- the group's owner
local DEVELOPER_ROLE = 928308067 -- the "co-owner" role of the group that owns the game (its rank is 1, like a plain member's)

-- The weapon tree is not in this repo yet: without its table the weapon half does nothing.
local stylesModule = ReplicatedStorage.Shared:FindFirstChild("WeaponStyles")
local STYLES: { [string]: { name: string, moves: string } } = if stylesModule
	then (require :: any)(stylesModule).DATA
	else {}

-- Studio: everyone. A live server: the group's owner and whoever holds the role; a request that fails three times
-- counts as no.
local function isDeveloper(player: Player): boolean
	if RunService:IsStudio() then
		return true
	end
	for _ = 1, 3 do
		local ok, info = pcall(GroupService.GetRolesInGroupAsync, GroupService, player.UserId, game.CreatorId)
		if ok then
			for _, role in info.Roles do
				if role.Id == DEVELOPER_ROLE or role.Rank == OWNER_RANK then
					return true
				end
			end
			return false
		end
		task.wait(2)
	end
	return false
end

local function mark(player: Player)
	if isDeveloper(player) then
		player:SetAttribute("Developer", true)
	end
end

local function marked(player: Player): boolean
	return player:GetAttribute("Developer") == true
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
			return marked(player) and type(clock) == "number" and clock >= 0 and clock <= 24
		end,
		perSecond = 4,
	}, function(_player: Player, clock: number)
		workspace:SetAttribute("CycleStart", workspace:GetServerTimeNow() - Clock.elapsedFor(clock))
	end)
	Net.on("DevTools.Weapon", {
		check = function(player: Player, id: any): boolean
			return marked(player) and type(id) == "string" and (id == "" or STYLES[id] ~= nil)
		end,
		perSecond = 4,
	}, pick)
	-- Phase 1 admin commands (docs/spec/PHASE1.md). Locked: no command exists yet, so every allowed call is refused.
	Net.on("DevTools.Run", {
		check = function(player: Player, command: any, args: any): boolean
			return marked(player) and type(command) == "string" and #command <= 24 and type(args) == "table"
		end,
		perSecond = 5,
	}, function(player: Player, command: string)
		Net.fire("DevTools.Reply", player, command, false, "Not built yet")
	end)
	Players.PlayerAdded:Connect(mark)
	for _, player in Players:GetPlayers() do
		task.spawn(mark, player)
	end
end

return DevTools
