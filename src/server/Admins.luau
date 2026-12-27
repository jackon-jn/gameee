--!strict
-- The only accounts with test powers (docs/spec/PHASE1.md, Admin list). It lives on the server, so no client can read or
-- change it. Ask on every call: never once at join, and never through an attribute.
local RunService = game:GetService("RunService")

local Admins = {}

local LIST: { [number]: boolean } = table.freeze({ [373612493] = true, [6011831852] = true })
local LOG_PERIOD = 60 -- seconds between two log lines about the same player and remote

local refusedAt: { [string]: number } = {} -- by UserId, so leaving and joining again does not bring a new line

function Admins.has(player: Player): boolean
	if LIST[player.UserId] then
		return true
	end
	-- a local test account of a Studio server; its id is always negative
	return RunService:IsStudio() and player.UserId < 0 and workspace:GetAttribute("AdminTestUser") == player.UserId
end

-- For the `check` of an admin remote: the same answer, and a refused call leaves a line in the log.
function Admins.check(player: Player, remote: string): boolean
	if Admins.has(player) then
		return true
	end
	local key = `{player.UserId} {remote}` -- one remote does not hide the attempts on another
	local now = os.clock()
	if now - (refusedAt[key] or -math.huge) >= LOG_PERIOD then
		refusedAt[key] = now
		warn(`[Admins] refused {remote} from {player.UserId}`)
	end
	return false
end

return Admins
