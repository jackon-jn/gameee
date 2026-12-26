--!strict
-- The world event (docs/MVP-SPEC.md "World event"): at no fixed minute a beacon is lit at one beacon site
-- (WorldLayout.WILD_SITES) and GATHER seconds later a mini-boss stands up there (Boss). Which site and which of its
-- bosses is drawn by how far the players here are in the story and by what the server's book points at
-- (WorldEventConfig.picks, Chronicle.omens), never close to a new player (Newcomers). Reaching the arena finds the
-- site's waystone. While the boss stands, the site's own fire goes out now and then; lighting it again staggers the
-- boss (Fire). When the boss falls, everyone who fought it, mended a fighter or lit the fire (Credit) gets gold, the
-- boss's own item and one item roll as personal loot (Loot), plus a warden's first aid and gear from the limbs broken
-- on it (Limbs); who only stood there gets nothing. The book hears of every step (Chronicle, Told). The state is on
-- workspace attributes, which every client reads: EventSite (a site id), EventBoss (a Bosses.MINI id), EventAt (server
-- time the boss comes) and EventState ("Idle" | "Gathering" | "Active" | "Won" | "Lost"), written in that order; and
-- EventFire (where the site's fire is, only while it is out). Every hour or two a server-wide eclipse takes the place of
-- one event (Eclipse). In Studio, setting the workspace attribute EventForce to a beacon site id starts one there at once.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BossCredit = require(ReplicatedStorage.Shared.BossCredit)
local Bosses = require(ReplicatedStorage.Shared.Bosses)
local C = require(ReplicatedStorage.Shared.WorldEventConfig)
local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)
local Chronicle = require(script.Parent.Chronicle)
local Frontier = require(script.Parent.Frontier)
local Journal = require(script.Parent.Journal)
local Limbs = require(script.Parent.Limbs)
local Loot = require(script.Parent.Loot)
local MemoryBook = require(script.Parent.MemoryBook)
local Waystones = require(script.Parent.Waystones)
local Boss = require(script.Boss)
local Credit = require(script.Credit)
local Eclipse = require(script.Eclipse)
local Fire = require(script.Fire)
local Newcomers = require(script.Newcomers)
local Told = require(script.Told)

type Fight = {
	home: Vector3,
	seen: { [Player]: number },
	up: number, -- studs above the boss (or the site) a player may stand and still be in reach: its swipe's height
	model: Model?,
	ledger: BossCredit.Ledger?, -- who fought it, from the moment it stands
	endFire: (() -> ())?, -- lets the site's fire burn on, once the fight is over
	stopped: boolean?, -- by an admin: it ends as lost and pays nobody
}

local FORCED_GATHER = 5 -- seconds from a forced beacon to its boss
local PRESENT_FOR = 5 -- seconds since a player was last in the arena that their damage still counts

local fight: Fight? = nil
local running = false
local due = math.huge -- os.clock() of the next rally
local endedAt = -math.huge -- os.clock() when the last event ended
local lastSite: string? = nil

local WorldEvent = {}

local function siteById(id: string): WorldLayout.Site?
	for _, site in WorldLayout.WILD_SITES do
		if site.beacon and site.id == id then
			return site
		end
	end
	return nil
end

local function between(span: { min: number, max: number }): number
	return span.min + (span.max - span.min) * math.random()
end

-- Site, boss and time first, so a client reading the state on its change already has them all.
local function setState(state: string, site: WorldLayout.Site?, bossId: string?, bossAt: number?)
	workspace:SetAttribute("EventSite", if site then site.id else nil)
	workspace:SetAttribute("EventBoss", bossId)
	workspace:SetAttribute("EventAt", bossAt)
	workspace:SetAttribute("EventState", state)
end

-- True while a player was in the boss's reach in the last PRESENT_FOR seconds.
local function present(f: Fight, player: Player): boolean
	local seen = f.seen[player]
	return seen ~= nil and os.clock() - seen <= PRESENT_FOR
end

-- Once a second from the beacon to the end: who is in the boss's reach (the arena and its LEASH), within ARENA_HEIGHT
-- of the site's ground or of the boss and no higher above it than its swipe reaches (a perch the boss cannot hit earns
-- nothing). Being there finds the site's waystone.
local function track(f: Fight, siteId: string)
	while fight == f do
		local root = f.model and f.model.PrimaryPart
		local at = if root then root.Position else f.home
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local theirs = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if theirs and humanoid and humanoid.Health > 0 then
				local p = theirs.Position
				local flat = Vector2.new(p.X - f.home.X, p.Z - f.home.Z).Magnitude
				local near = math.abs(p.Y - f.home.Y) <= C.ARENA_HEIGHT or math.abs(p.Y - at.Y) <= C.ARENA_HEIGHT
				local level = near and p.Y - at.Y <= f.up
				if flat <= C.ARENA_RADIUS + C.LEASH and level and Frontier.allows(player, p) then
					if not f.seen[player] then
						Waystones.unlockId(player, siteId)
					end
					f.seen[player] = os.clock()
				end
			end
		end
		task.wait(1)
	end
end

local function payOut(f: Fight, site: WorldLayout.Site, bossId: string, at: Vector3, forced: boolean?)
	if not f.ledger or not f.model then
		return
	end
	local spec = Bosses.MINI[bossId]
	local dark = if Eclipse.wide() then C.ECLIPSE.gold else 1
	local i = 0
	Credit.pay(f.ledger, at, spec.name, function(player, part)
		i += 1
		local items: { [string]: number } = { [spec.item] = spec.itemCount }
		local rolled = C.roll(math.random())
		items[rolled] = (items[rolled] or 0) + 1
		local a = i * 2.4
		Loot.drop(player, Boss.floor(at + Vector3.new(math.cos(a), 0, math.sin(a)) * 7), {
			gold = math.round(C.reward(part, site.tier) * dark),
			items = items,
		})
		Limbs.bossFelled(player, "Warden", f.model)
		MemoryBook.record(player, "mini:" .. bossId, spec.name)
		Journal.felled(player, site.id, part)
	end)
	Told.fell(spec.name, at, f.ledger, site.id, forced)
end

-- The event itself, from the beacon to the fall or the timeout. True when the boss was defeated.
local function play(f: Fight, site: WorldLayout.Site, bossId: string, gather: number, caller: number?, forced: boolean?)
	setState("Gathering", site, bossId, workspace:GetServerTimeNow() + gather)
	local told: Chronicle.Data = { boss = Bosses.MINI[bossId].name, place = site.id, x = f.home.X, z = f.home.Z }
	local called = table.clone(told)
	if caller then
		called.who = caller
	end
	Chronicle.note("rally", called)
	task.spawn(track, f, site.id)
	local bossAt = os.clock() + gather
	while os.clock() < bossAt and not f.stopped do
		task.wait(math.min(0.5, bossAt - os.clock()))
	end
	local ok, defeated, at = true, false, f.home
	if not f.stopped then
		setState("Active", site, bossId, workspace:GetServerTimeNow())
		local ends = os.clock() + C.LIMIT
		ok, defeated, at = pcall(Boss.fight, bossId, f.home, C.ARENA_RADIUS + C.LEASH, function()
			return f.stopped or os.clock() >= ends
		end, function(model: Model)
			f.model = model
			-- a player out of its reach earns nothing: it cannot hit back at them
			local function inFight(player: Player): boolean
				return present(f, player)
			end
			local ledger = Credit.open(model, inFight)
			f.ledger = ledger
			model:SetAttribute("EventSite", site.id)
			f.endFire = Fire.tend(site.id, f.home, inFight, function(player)
				BossCredit.tended(ledger, player.UserId)
				Boss.stagger(model)
			end)
		end)
	end
	if not ok then
		warn(`[WorldEvent] {site.id}: {defeated}`)
	elseif defeated then
		local paid, err: any = pcall(payOut, f, site, bossId, at, forced)
		if not paid then
			warn(`[WorldEvent] {site.id} pay-out: {err}`)
		end
	elseif not f.stopped then
		Chronicle.note("rallyFailed", told)
	end
	return ok and defeated
end

-- One event at `site`: the beacon burns for `gather` seconds, then the boss stands for at most LIMIT. `caller` is the
-- UserId of the hunter who called it, and the server's book names them. `forced`: `light` started it. However `play` ends,
-- the server is left ready for the next one.
local function run(site: WorldLayout.Site, bossId: string, gather: number, caller: number?, forced: boolean?)
	local f: Fight = { home = Boss.ground(site.at), seen = {}, up = Bosses.MINI[bossId].height }
	running = true
	lastSite = site.id
	fight = f
	local ran, won = pcall(play, f, site, bossId, gather, caller, forced)
	if not ran then
		warn(`[WorldEvent] {site.id}: {won}`)
	end
	fight = nil
	setState(if ran and won then "Won" else "Lost", site, bossId)
	if f.endFire then
		local out, err: any = pcall(f.endFire) -- after the state, so clients do not take it for a relighting
		if not out then
			warn(`[WorldEvent] {site.id} fire: {err}`)
		end
	end
	task.wait(10)
	setState("Idle")
	endedAt = os.clock()
	due = endedAt + between(C.GAP)
	running = false
end

-- The next rally, drawn for the players here now. While new players stand at every site it waits a little.
local function rally()
	local ranks: { number } = {}
	for _, player in Players:GetPlayers() do
		local rank = player:GetAttribute("ReaderRank")
		table.insert(ranks, if type(rank) == "number" then rank else 1)
	end
	table.sort(ranks)
	local shut: { [string]: boolean } = {}
	for _, site in WorldLayout.WILD_SITES do
		shut[site.id] = Newcomers.near(Vector3.new(site.at.X, 0, site.at.Y), C.ARENA_RADIUS + C.NEW_CLEAR)
	end
	local picks = C.picks(ranks[math.ceil(#ranks / 2)] or 1, lastSite, shut, Chronicle.omens())
	if #picks == 0 then
		due = os.clock() + C.RETRY
		return
	end
	local pick = C.draw(picks, math.random())
	task.spawn(run, siteById(pick.site) :: WorldLayout.Site, pick.boss, C.GATHER)
end

-- An event at one site now, with any of its bosses. False when one still runs or it is no beacon site.
local function light(siteId: string): boolean
	local site = siteById(siteId)
	if site == nil or running then
		return false
	end
	local bosses = C.BOSSES[siteId]
	task.spawn(run, site, bosses[math.random(#bosses)], FORCED_GATHER, nil, true)
	return true
end

-- A hunter stands at the lair of the beast they hunt (Journal, "The hunt"): its rally starts now, unless one runs or ended
-- less than REST ago, or a new player who doesn't hunt here is close.
local function sighted(player: Player, siteId: string, bossId: string): boolean
	local site = siteById(siteId)
	if site == nil or running or os.clock() - endedAt < C.REST or not table.find(C.BOSSES[siteId], bossId) then
		return false
	end
	local x, z = site.at.X, site.at.Y
	local function hunting(other: Player): boolean
		return Journal.hunting(other, siteId)
	end
	if Newcomers.near(Vector3.new(x, 0, z), C.ARENA_RADIUS + C.NEW_CLEAR, hunting) then
		return false
	end
	task.spawn(run, site, bossId, C.GATHER, player.UserId)
	return true
end

-- For the admin command `event`. "start" lights the beacon at a beacon site now, "stop" ends the event there: lost, and
-- nobody is paid. False when an event still runs (start) or none runs at that site (stop).
function WorldEvent.force(siteId: string, action: string): boolean
	if action == "stop" then
		if fight == nil or workspace:GetAttribute("EventSite") ~= siteId then
			return false
		end
		fight.stopped = true
		return true
	end
	return light(siteId)
end

function WorldEvent.start()
	setState("Idle")
	due = os.clock() + between(C.FIRST)
	Journal.onSighting(sighted)
	while true do
		task.wait(1)
		local forced = workspace:GetAttribute("EventForce")
		if RunService:IsStudio() and type(forced) == "string" and not running then
			workspace:SetAttribute("EventForce", nil)
			light(forced)
		end
		-- neither may end this loop: an eclipse would then never end and no rally come again
		local stepped, dark: any = pcall(Eclipse.step)
		if not stepped then
			warn(`[WorldEvent] eclipse: {dark}`)
		elseif dark and not running then
			due = math.max(due, os.clock() + dark + between(C.GAP)) -- it takes one rally's place
		end
		if not running and os.clock() >= due and not Journal.onTrail() then
			local ran, err: any = pcall(rally)
			if not ran then
				warn(`[WorldEvent] rally: {err}`)
				due = os.clock() + C.RETRY
			end
		end
	end
end

return WorldEvent
