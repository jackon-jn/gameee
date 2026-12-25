--!strict
-- The eclipse (docs/MVP-SPEC.md "World event", The eclipse): decides when the sky is dark; WorldClock publishes it and the
-- client's Ambience draws it. It stays dark while anything holds it: the server-wide eclipse (WorldEventConfig.eclipse: the
-- same minutes on every server), the last phase of a fight that the whole server knows of, or an admin. Workspace attribute
-- EclipseEndsAt (server time) is there only while the server-wide one lasts.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local C = require(ReplicatedStorage.Shared.WorldEventConfig)
local Phases = require(ReplicatedStorage.Shared.BossPhases)
local BossPhases = require(script.Parent.Parent.BossPhases)
local Chronicle = require(script.Parent.Parent.Chronicle)
local WorldClock = require(script.Parent.Parent.WorldClock)

local holds: { [Model | string]: boolean? } = {} -- what keeps the sky dark: a boss, "wide" (server-wide) or "admin"
local limits: { [Model]: number? } = {} -- os.clock() until which a boss may hold the sky, however often it heals back
local endsAt: number? = nil -- server time the running server-wide eclipse ends
local lastEnd = 0 -- the end of the newest one here, so one an admin called off does not come back
local began = -math.huge

local LEAST = 30 -- seconds; a server that starts with less than this left of a server-wide eclipse leaves it out

local Eclipse = {}

local function hold(who: Model | string, on: boolean)
	holds[who] = if on then true else nil
	WorldClock.forceEclipse(next(holds) ~= nil)
end

local function endWide()
	if endsAt then
		Chronicle.note("eclipseEnds", {})
	end
	endsAt = nil
	workspace:SetAttribute("EclipseEndsAt", nil)
	hold("wide", false)
end

-- Once a second (WorldEvent): begins and ends the server-wide eclipse. The seconds it will last when it begins now.
function Eclipse.step(): number?
	local now = workspace:GetServerTimeNow()
	if endsAt and now >= endsAt then
		endWide()
	end
	local from, to = C.eclipse(now)
	if now < from or to == lastEnd or to - now < LEAST then
		return nil
	end
	endsAt, lastEnd, began = to, to, os.clock()
	workspace:SetAttribute("EclipseEndsAt", to)
	hold("wide", true)
	Chronicle.note("eclipseBegins", {})
	return to - now
end

-- True while the server-wide eclipse lasts.
function Eclipse.wide(): boolean
	return endsAt ~= nil
end

-- os.clock() at the start of the newest server-wide eclipse.
function Eclipse.began(): number
	return began
end

-- For the admin command `eclipse`. "On" only darkens the sky, until it is turned off. "Off" clears the sky whatever
-- holds it, and ends a server-wide eclipse.
function Eclipse.force(on: boolean)
	if not on then
		table.clear(holds)
		endWide()
	end
	hold("admin", on)
end

-- Not for a lair's warden: one of them is being fought most of the time.
BossPhases.onPhase(function(model: Model, bossId: string, phase: number)
	local known = bossId == "StoneGolem" or model:GetAttribute("WorldEvent") == true
	if not known or Phases.cue(bossId, phase + 1) then
		return
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local limit = limits[model] or os.clock() + C.ECLIPSE.fight
	if not limits[model] then
		limits[model] = limit
		model.Destroying:Once(function()
			limits[model] = nil
		end)
	end
	if os.clock() >= limit then
		return
	end
	hold(model, true)
	repeat
		task.wait(0.5)
	until not holds[model]
		or os.clock() >= limit
		or humanoid == nil
		or humanoid.Health <= 0
		or not model:IsDescendantOf(workspace)
		or model:GetAttribute("BossPhase") ~= phase
	hold(model, false)
end)

return Eclipse
