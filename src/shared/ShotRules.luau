--!strict
-- Pure rules of the camera shots, the place cards and the Chronicler's queue (docs/MVP-SPEC.md, "Shots, cards and
-- narrator lines"): who holds the screen (client CameraShot), when a boss makes its entrance (client BossPresentation),
-- which place a player stands in and whether it gets a card (client ZoneDiscovery), and which line is written next, has
-- to go, or comes too late (client Chronicler).
local Bosses = require(script.Parent.Bosses)
local Chronicle = require(script.Parent.Chronicle)
local ChronicleAge = require(script.Parent.ChronicleAge)
local ZoneDiscovery = require(script.Parent.ZoneDiscovery)

local ShotRules = {}

-- Adds or removes one named holder; true while anybody still holds. The HUD comes back only when the last one lets go.
function ShotRules.hold(holders: { [string]: true }, name: string, on: boolean): boolean
	if on then
		holders[name] = true
	else
		holders[name] = nil
	end
	return next(holders) ~= nil
end

-- Whether somebody other than `name` holds too: the camera is theirs then.
function ShotRules.shared(holders: { [string]: true }, name: string): boolean
	for holder in holders do
		if holder ~= name then
			return true
		end
	end
	return false
end

ShotRules.FILM = 2 -- seconds of a boss's entrance, in which the player stands still
ShotRules.CALM = 8 -- seconds since the last blow, given or taken, before a boss may take the camera
ShotRules.PROMPT_CALM = 15 -- seconds after a prompt: its panel, its harvest or its talk still has the player
ShotRules.ENTRANCE_RANGE = 130 -- studs: from farther away the camera's way back is a whip
-- Studs: another awake enemy, or another player, this close could strike during the film. It covers melee and most casts,
-- not the long shots (90 to 230 studs: Ember Bolt, Kiln of the Sky, the ranged weapons): there the blow ends the film.
ShotRules.OTHERS = 60

-- By BossId: how far its longest blow lands and how near it may be for a player who then stands still for the whole film
-- (studs), and how long it rises when it wakes (seconds). A boss without a row (the sea's, which only swimmers meet)
-- makes no entrance.
export type Boss = { reach: number, near: number, rise: number }
local function boss(reach: number, chase: number, rise: number): Boss
	return { reach = reach, near = reach + ShotRules.FILM * chase, rise = rise }
end
local golem = Bosses.GOLEM
local bosses: { [string]: Boss } = {
	StoneGolem = boss(
		math.max(golem.attackRange, golem.stompRadius, golem.comboReach + golem.comboRadius),
		golem.chaseSpeed,
		0 -- it never sleeps
	),
}
for id, mini in Bosses.MINI do
	bosses[id] = boss(math.max(mini.swipeRange, mini.swipeRadius), mini.speed, mini.emergeTime)
end
ShotRules.BOSSES = bosses

ShotRules.RISE_SEEN = 0.3 -- seconds into a rise after which its film would be too short
ShotRules.RISE_SLEPT = 2 -- seconds a boss must have slept: a swipe it began before it sank has landed by then

-- Seconds of film left in the rise of a boss that slept for `slept` seconds and woke `risen` seconds ago. Until it is up
-- it neither moves nor strikes (server RoamingMiniBoss).
function ShotRules.riseLeft(row: Boss, slept: number, risen: number): number
	return if slept >= ShotRules.RISE_SLEPT and risen <= ShotRules.RISE_SEEN then row.rise - risen else 0
end

-- How many seconds of entrance an awake boss in plain sight makes now. 0: it is too near for one and counts as met; nil:
-- nothing yet. `flat` is the distance its blows are measured by, `sinceBlow` the seconds since the player last hit or was
-- hit. A film that begins in its rise (`riseLeft` above 0) may begin nearer than `near`, and is over before the rise is.
function ShotRules.entrance(row: Boss, distance: number, flat: number, sinceBlow: number, riseLeft: number): number?
	if distance > ShotRules.ENTRANCE_RANGE then
		return nil
	end
	local seconds = 0
	if riseLeft > 0 and flat >= row.reach then
		seconds = math.min(riseLeft, ShotRules.FILM)
	elseif flat >= row.near then
		seconds = ShotRules.FILM
	end
	return if seconds == 0 or sinceBlow >= ShotRules.CALM then seconds else nil
end

-- Somebody else around the player. `alive`: it could strike, so also awake; `bossId` where it is a boss.
export type Other = { distance: number, alive: boolean, player: boolean, bossId: string? }

-- How an entrance is staged among `others`, asked before the film and all through it. "none": wait, another enemy could
-- strike during the film. "soft": so could another player, but a group always has one near, so it gets the bars, the
-- theme and the footnote and keeps its hands.
function ShotRules.staging(others: { Other }): "full" | "soft" | "none"
	local staging: "full" | "soft" = "full"
	for _, other in others do
		local row = if other.bossId then ShotRules.BOSSES[other.bossId] else nil
		if other.alive and other.distance < math.max(ShotRules.OTHERS, if row then row.near else 0) then
			if not other.player then
				return "none"
			end
			staging = "soft"
		end
	end
	return staging
end

local AWAY, AWAY_HEIGHTS = 45, 1.2 -- the camera stands this many studs from the boss, or heights of a taller one ...
local BEHIND = 8 -- ... but this many studs nearer to it than the player

-- How far from the boss the film's camera stands, `flat` being the player's distance; nil where it would be in the body.
function ShotRules.cameraAway(height: number, flat: number): number?
	local away = math.min(math.max(AWAY, height * AWAY_HEIGHTS), flat - BEHIND)
	return if away >= height then away else nil
end

ShotRules.CARD_AGAIN = 180 -- seconds before the same place may show a card again
ShotRules.CARD_GAP = 10 -- seconds between two cards: a run along a border does not flash a card per step

-- The card for entering a place: "full" the first time, a quiet one on later entries, or none. `sinceSame` is the
-- seconds since this place last showed a card (nil: not yet this session).
function ShotRules.card(first: boolean, sinceSame: number?): ("full" | "quiet")?
	if sinceSame and sinceSame < ShotRules.CARD_AGAIN then
		return nil
	end
	return if first then "full" else "quiet"
end

-- The named place at `position`: a zone, or a card-only place (WorldLayout.PLACES) where its box is the smaller one, so
-- a village stays a village inside its vale and a waterfall is itself inside a castle's grounds.
function ShotRules.placeAt(zones: { any }, places: { any }, position: Vector3): any?
	local zone = ZoneDiscovery.zoneAt(zones, position)
	local place = ZoneDiscovery.zoneAt(places, position)
	if zone and place then
		return if place.max.X - place.min.X < zone.max.X - zone.min.X then place else zone
	end
	return place or zone
end

-- Notices nobody did anything to earn: they are never held back for later.
ShotRules.AMBIENT = { nightFalls = true, dawnBreaks = true } :: { [string]: true }
-- An event inside a fight: it goes before every waiting line and does not wait for calm. Only the latest is kept.
ShotRules.URGENT = { bossPhase = true } :: { [string]: true }
-- The footnote of a boss's entrance. It goes with the moment: hurt, or seconds later, nobody has eyes for it.
local footnotes: { [string]: true } = { eventSeen = true }
for _, id in Chronicle.SEEN do
	footnotes[id] = true
end
ShotRules.FOOTNOTE_LIFE = 7 -- seconds; with the paper's one-second fade a footnote is gone after 8

-- A line of a camera shot (VistaReveal, BossPresentation): written over its bars, and before every other line.
function ShotRules.filmed(id: string): boolean
	return id == "firstSteps" or footnotes[id] == true
end

function ShotRules.arrives(id: string): boolean
	return string.sub(id, 1, 7) == "arrive_"
end

-- What the Chronicler knows of the moment it wants to write in.
export type Moment = {
	intro: boolean, -- the title screen still stands
	covered: boolean, -- a dialogue or a window lies over the paper
	shot: boolean, -- a camera shot runs
	card: boolean, -- a chapter or place card stands where the strip would
	sinceHurt: number, -- seconds since the player last lost health
}

local function rank(id: string): number
	return if ShotRules.URGENT[id] or ShotRules.filmed(id)
		then 1
		elseif id == "told" or ShotRules.arrives(id) then 2
		else 3
end

-- Whether a line may be written now. What somebody earned waits out the fight; one that waits never holds up another.
function ShotRules.ready(id: string, now: Moment): boolean
	if now.intro then
		return false
	elseif ShotRules.filmed(id) then
		return not now.covered
	elseif now.shot then
		return false
	end
	local _, style = Chronicle.text(id)
	if style == "fable" and now.card then
		return false
	end
	return ShotRules.URGENT[id] == true
		or ShotRules.AMBIENT[id] == true
		or (now.sinceHurt >= ShotRules.CALM and not now.covered)
end

-- Where in the queue the next line stands: the first of the best rank that may be written now.
function ShotRules.pick(queue: { any }, now: Moment): number?
	local best: number? = nil
	for i, waiting in queue do
		if (not best or rank(waiting.id) < rank(queue[best].id)) and ShotRules.ready(waiting.id, now) then
			best = i
		end
	end
	return best
end

-- Whether a footnote is over, also when it is being written.
function ShotRules.spent(id: string, age: number, sinceHurt: number): boolean
	return footnotes[id] == true and (age > ShotRules.FOOTNOTE_LIFE or sinceHurt < ShotRules.CALM)
end

-- Whether a waiting line comes too late: its moment or its place is long gone.
function ShotRules.late(id: string, age: number, sinceHurt: number): boolean
	return ShotRules.spent(id, age, sinceHurt)
		or ((ShotRules.filmed(id) or ShotRules.arrives(id)) and age > ChronicleAge.TOLD_LIFE)
end

-- Whether a line on the paper has to go at once and come again: something covers it, a shot runs that it is no part of,
-- or a boss line waits.
function ShotRules.cut(id: string, queue: { any }, now: Moment): boolean
	if ShotRules.URGENT[id] then
		return false
	elseif now.covered or (now.shot and not ShotRules.filmed(id)) then
		return true
	end
	for _, waiting in queue do
		local first = ShotRules.URGENT[waiting.id] or (ShotRules.filmed(waiting.id) and not ShotRules.filmed(id))
		if first and ShotRules.ready(waiting.id, now) then
			return true
		end
	end
	return false
end

return ShotRules
