--!strict
local JustDodge = require(script.Parent.JustDodge)
local SkillEffects = require(script.Parent.SkillEffects)
local P = require(script.Parent.SkillTree).POWER

local STRUCK = 100 -- when the blow lands

-- For each ping: how long after the blow the server may first see the dash that still dodges it, and one just too late.
local function pings()
	local seen = JustDodge.SEEN_AFTER
	for _, case in
		{
			{ ping = 0, most = seen },
			{ ping = 0.08, most = seen + 0.08 },
			{ ping = 0.15, most = seen + 0.15 },
			{ ping = 0.3, most = seen + 0.2 }, -- capped at 0.2
		}
	do
		local name = `ping {case.ping}`
		assert(SkillEffects.late(STRUCK + case.most - 0.01, STRUCK, case.ping), `{name}: a dash seen in time counts`)
		assert(not SkillEffects.late(STRUCK + case.most + 0.01, STRUCK, case.ping), `{name}: a later dash does not`)
	end
	-- Measured in Studio at no ping: the server saw a dash 0.31 to 0.36 s after the client began it.
	assert(SkillEffects.late(STRUCK - 0.16 + 0.31, STRUCK, 0), "pressed 0.16 s before the blow")
	assert(SkillEffects.late(STRUCK + 0.36, STRUCK, 0), "pressed as the blow lands")
	assert(not SkillEffects.late(STRUCK + 0.2 + 0.31, STRUCK, 0), "pressed 0.2 s after it, when the pain shows")
	assert(not SkillEffects.late(STRUCK - 0.05, STRUCK, 0.15), "a dash seen before the blow is no late one")
end

local function onTime()
	assert(SkillEffects.onTime(STRUCK, STRUCK, false), "during the dash")
	assert(SkillEffects.onTime(STRUCK, STRUCK - 0.09, false), "just after it")
	assert(not SkillEffects.onTime(STRUCK, STRUCK - 0.11, false), "too long after it")
	assert(SkillEffects.onTime(STRUCK, STRUCK - 0.24, true), "Long Step")
	assert(not SkillEffects.onTime(STRUCK, STRUCK - 0.26, true), "too long after it, with Long Step")
	assert(not SkillEffects.onTime(STRUCK, -math.huge, true), "never dashed")
end

local function limit()
	local readyAt = {}
	assert(P.dodge_1.every == 3, "once in 3 s")
	assert(SkillEffects.ready(readyAt, "dodge_1", STRUCK), "the first")
	assert(not SkillEffects.ready(readyAt, "dodge_1", STRUCK + 2.9), "not twice in 3 s")
	assert(SkillEffects.ready(readyAt, "dodge_4", STRUCK + 2.9), "each rune has its own limit")
	assert(SkillEffects.ready(readyAt, "dodge_1", STRUCK + 3), "a refusal does not start it again")
end

local function giveBack()
	assert(math.abs(SkillEffects.giveBack(40, 60, 100) - 40 * P.dodge_1.share) < 1e-9, "a share of what was lost")
	assert(SkillEffects.giveBack(40, 95, 100) == 5, "never over full health")
	assert(SkillEffects.giveBack(40, 120, 100) == 0, "never takes any")
	assert(SkillEffects.giveBack(40, 0, 100) == 0, "never for the dead")
end

local function spread()
	local function isPlayer(body: string): boolean
		return body == "stranger"
	end
	assert(
		SkillEffects.spreadTo({ "stranger", "wolf", "bear" }, isPlayer, false) == "wolf",
		"past a stranger standing by"
	)
	assert(SkillEffects.spreadTo({ "stranger" }, isPlayer, false) == nil, "nobody else there")
	assert(
		SkillEffects.spreadTo({ "stranger", "wolf" }, isPlayer, true) == "stranger",
		"from a felled player to the nearest"
	)
end

return function()
	pings()
	onTime()
	limit()
	giveBack()
	spread()
end
