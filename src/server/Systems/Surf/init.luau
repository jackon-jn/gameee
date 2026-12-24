--!strict
-- Surfing, server half: accepts "Surf.Set" (the page board from a live character near sea level, the sword from one
-- outside the hub) and mirrors it to the cosmetic Player attribute "Surfing" ("Page" or "Sword") that every client reads
-- to draw the board. Cleared on death, respawn and leave. "Surf.Crash" from a sword rider costs health by impact speed
-- and ragdolls the character (Ragdoll.luau). Contract: docs/MVP-SPEC.md "Surfing" and "Sword surfing".
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local SurfConfig = require(ReplicatedStorage.Shared.SurfConfig)
local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)

local Ragdoll = require(script.Ragdoll)

local Surf = {}
local nextCrash: { [Player]: number } = {} -- os.clock before which a crash is ignored (ragdoll plus cooldown)

local charConns: { [Player]: { RBXScriptConnection } } = {}

local function clear(player: Player)
	player:SetAttribute("Surfing", nil)
end

local function disconnect(player: Player)
	local conns = charConns[player]
	if conns then
		charConns[player] = nil
		for _, c in conns do
			c:Disconnect()
		end
	end
end

local function bindCharacter(player: Player, char: Model)
	disconnect(player)
	clear(player)
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum then
		return
	end
	charConns[player] = {
		hum.Died:Connect(function()
			clear(player)
		end),
	}
end

local function allowed(player: Player, mode: string): boolean
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not char or not hum or hum.Health <= 0 or not root or not root:IsA("BasePart") then
		return false
	end
	if mode == "Sword" then
		return not SurfConfig.noSword(root.Position) and char:GetAttribute("Ragdolled") == nil
	end
	local y = root.Position.Y
	return y >= WorldLayout.SEA_Y - 8 and y <= WorldLayout.SEA_Y + 12
end

-- A sword rider hit a wall at `speed`: small damage by speed (server numbers), then a ragdoll. The claimed speed is
-- capped at MAX_SPEED, so a cheater can only hurt themselves, at most DAMAGE_MAX per RAGDOLL_SECONDS + CRASH_COOLDOWN.
local function crash(player: Player, speed: number)
	local S = SurfConfig.SWORD
	local now = os.clock()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if player:GetAttribute("Surfing") ~= "Sword" or not char or not hum or hum.Health <= 0 then
		return
	end
	if now < (nextCrash[player] or 0) then
		return
	end
	local damage = SurfConfig.crashDamage(speed)
	if damage <= 0 then
		return
	end
	nextCrash[player] = now + S.RAGDOLL_SECONDS + S.CRASH_COOLDOWN
	clear(player)
	hum:TakeDamage(damage)
	if hum.Health > 0 then
		Ragdoll.knock(char, S.RAGDOLL_SECONDS)
	end
end

function Surf.start()
	Net.on("Surf.Set", {
		perSecond = 4, -- a toggle, not a stream: other clients rebuild a board on each change
		check = function(_, on, mode)
			return type(on) == "boolean" and (mode == nil or mode == "Page" or mode == "Sword")
		end,
	}, function(player: Player, on: boolean, mode: string?)
		local m = mode or "Page"
		if not on then
			clear(player)
		elseif allowed(player, m) then
			player:SetAttribute("Surfing", m)
		end
	end)
	Net.on("Surf.Crash", {
		perSecond = 2,
		check = function(_, speed)
			return type(speed) == "number" and speed == speed and speed >= 0 and speed <= 1000
		end,
	}, crash)

	local function track(player: Player)
		player.CharacterAdded:Connect(function(char)
			bindCharacter(player, char)
		end)
		if player.Character then
			bindCharacter(player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(track)
	for _, player in Players:GetPlayers() do
		track(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		disconnect(player)
		clear(player)
		nextCrash[player] = nil
	end)
end

return Surf
