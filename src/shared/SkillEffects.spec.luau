--!strict
local SkillEffects = require(script.Parent.SkillEffects)
local P = require(script.Parent.SkillTree).POWER

local STRUCK = 100 -- when the blow lands

-- For each ping: the latest dash after the blow that still dodges it, and one just too late.
local function pings()
	for _, case in
		{
			{ ping = 0, late = 0.01 },
			{ ping = 0.08, still = 0.07, late = 0.09 },
			{ ping = 0.15, still = 0.14, late = 0.16 },
			{ ping = 0.3, still = 0.19, late = 0.21 }, -- capped at 0.2
		} :: { { ping: number, still: number?, late: number } }
	do
		local name = `ping {case.ping}`
		if case.still then
			assert(SkillEffects.late(STRUCK + case.still, STRUCK, case.ping), `{name}: a dash seen in time counts`)
		end
		assert(not SkillEffects.late(STRUCK + case.late, STRUCK, case.ping), `{name}: a later dash does not`)
	end
	assert(not SkillEffects.late(STRUCK - 0.05, STRUCK, 0.15), "a dash from before the blow is no late one")
end

local function onTime()
	assert(SkillEffects.onTime(STRUCK, STRUCK, false), "during the dash")
	assert(SkillEffects.onTime(STRUCK, STRUCK - 0.09, false), "just after it")
	assert(not SkillEffects.onTime(STRUCK, STRUCK - 0.11, false), "too long after it")
	assert(SkillEffects.onTime(STRUCK, STRUCK - 0.24, true), "Long Step")
	assert(not SkillEffects.onTime(STRUCK, STRUCK - 0.26, true), "too long after it, with Long Step")
	assert(not SkillEffects.onTime(STRUCK, -math.huge, true), "never dashed")
end

-- One letter for each frame: s slow, f fast, p fast with a push on the body. Returns what the last frame is.
local function runs()
	local function last(frames: string): SkillEffects.Run?
		local run: SkillEffects.Run? = nil
		for frame in string.gmatch(frames, ".") do
			run = SkillEffects.run(run, frame ~= "s", frame == "p")
		end
		return run
	end
	assert(last("sff") == "dash", "a dash")
	assert(last("spp") == "push", "a push")
	assert(last("sppff") == "push", "still fast after the push ended: no dash")
	assert(last("sfpf") == "push", "pushed in the middle of a dash")
	assert(last("sppsf") == "dash", "a dash after the push ran out")
	assert(last("sfs") == nil and last("sps") == nil, "slow again")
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
	runs()
	limit()
	giveBack()
	spread()
end
