--!strict
-- The decisions behind the dodge runes and Spread (docs/MVP-SPEC.md "Skill tree"), pure, so that the specs run them.
-- The server's SkillTree/Effects asks here with what it saw. All times are seconds of one server clock.
local JustDodge = require(script.Parent.JustDodge)
local P = require(script.Parent.SkillTree).POWER

local SkillEffects = {}

SkillEffects.GRACE = 0.1 -- a dash still counts this long after its last fast frame: the server sees it a little late
SkillEffects.LATE_MOST = 0.2 -- the longest ping that is made up for, so faked lag gains next to nothing

-- True at most once in the rune's `every` seconds, which it remembers in `readyAt`.
function SkillEffects.ready(readyAt: { [string]: number }, id: string, now: number): boolean
	if now < (readyAt[id] or 0) then
		return false
	end
	readyAt[id] = now + P[id].every
	return true
end

-- A blow at `now` meets a dash that was last seen at `dashed`.
function SkillEffects.onTime(now: number, dashed: number, longStep: boolean): boolean
	return now - dashed <= SkillEffects.GRACE + (if longStep then P.dodge_2.window else 0)
end

-- A dash first seen at `began` was pressed against the blow that landed at `struck`: the server sees every dash late, and
-- with lag the player saw that blow late too, together by the player's ping.
function SkillEffects.late(began: number, struck: number, ping: number): boolean
	return began >= struck and began - struck <= JustDodge.SEEN_AFTER + math.clamp(ping, 0, SkillEffects.LATE_MOST)
end

-- The health a late dodge gives back, of what the blow took. Nothing raises the dead.
function SkillEffects.giveBack(lost: number, health: number, maxHealth: number): number
	return if health <= 0 then 0 else math.clamp(lost * P.dodge_1.share, 0, math.max(0, maxHealth - health))
end

-- Who of `near` (nearest first) catches a felled foe's ailment: never a player who only stands by.
function SkillEffects.spreadTo<T>(near: { T }, isPlayer: (T) -> boolean, felledPlayer: boolean): T?
	for _, body in near do
		if felledPlayer or not isPlayer(body) then
			return body
		end
	end
	return nil
end

return SkillEffects
