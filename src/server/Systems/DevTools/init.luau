--!strict
-- Test tools, server half: the admin commands (Commands.luau), and the older remotes for the time of day and a
-- recipe-tree weapon. For admins only: every call asks Server.Admins, and a call from anyone else is dropped without an
-- answer.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPack = game:GetService("StarterPack")

local AdminCommands = require(ReplicatedStorage.Shared.AdminCommands)
local Clock = require(ReplicatedStorage.Shared.WorldClock)
local Net = require(ReplicatedStorage.Shared.Net)
local Admins = require(script.Parent.Parent.Admins)
local Commands = require(script.Commands)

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

-- No flight survives the character it was given to.
local function ground(player: Player)
	player:SetAttribute("AdminFly", nil)
	player:SetAttribute("AdminNoclip", nil)
end

local function watch(player: Player)
	hint(player)
	local function onCharacter(character: Model)
		ground(player)
		local humanoid = character:WaitForChild("Humanoid", 10)
		if humanoid and humanoid:IsA("Humanoid") then
			humanoid.Died:Once(function()
				ground(player)
			end)
		end
	end
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		onCharacter(player.Character)
	end
end

-- Whoever is off the list keeps nothing it gave them. Only the test account of a Studio server can leave it.
local function sweep()
	for _, player in Players:GetPlayers() do
		if Admins.has(player) then
			hint(player)
		else
			ground(player)
			player:SetAttribute("AdminSpeed", nil)
			player:SetAttribute("Developer", nil)
		end
	end
end

-- The caller is an admin by now, so a mistake in the panel gets an answer. Every command leaves a line in the log.
local function run(player: Player, command: string, args: { [string]: any })
	if not AdminCommands.known(command) then
		Net.fire("DevTools.Reply", player, command, false, "Unknown command")
		return
	elseif not AdminCommands.valid(command, args) then
		Net.fire("DevTools.Reply", player, command, false, "Wrong arguments")
		return
	end
	local ran, ok, message = pcall(Commands[command], player, args)
	if not ran then
		warn(`[Admin] {command} failed: {ok}`)
		ok, message = false, "That failed. The reason is in the server log"
	end
	print(`[Admin] {player.UserId} {command} {HttpService:JSONEncode(args)}: {ok}, {message}`)
	Net.fire("DevTools.Reply", player, command, ok, message)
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
	Net.declare("DevTools.Reply") -- there from the start, so that its first use tells nobody anything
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
	Net.on("DevTools.Run", {
		check = function(player: Player, command: any, args: any): boolean
			return Admins.check(player, "DevTools.Run")
				and type(command) == "string"
				and #command <= 24
				and type(args) == "table"
		end,
		perSecond = 5,
	}, run)
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		task.spawn(watch, player)
	end
	workspace:GetAttributeChangedSignal("AdminTestUser"):Connect(sweep)
end

return DevTools
