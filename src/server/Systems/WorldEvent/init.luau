--!strict
-- The world event (docs/MVP-SPEC.md "World event"): once every WorldClock.CYCLE seconds of server time (the same moment
-- on every server, so hopping finds no extra events) a beacon is lit at one beacon site (WorldLayout.WILD_SITES, in
-- turn) and GATHER seconds later its mini-boss stands up there (Boss). Reaching the arena finds the site's waystone.
-- Everyone who stays in the arena while the boss stands takes part, and its health follows the number of players in the
-- arena now. When it falls, each contributor gets gold, the boss's own item and one item roll as personal loot (Loot),
-- plus a warden's first aid and gear from the limbs broken on it (Limbs). The state is on workspace attributes, which
-- every client reads: EventSite (a site id), EventAt (server time the boss comes) and EventState ("Idle" | "Gathering"
-- | "Active" | "Won" | "Lost"), written in that order. In Studio, setting the workspace attribute EventForce to a
-- beacon site id starts one there at once.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Bosses = require(ReplicatedStorage.Shared.Bosses)
local C = require(ReplicatedStorage.Shared.WorldEventConfig)
local WorldClock = require(ReplicatedStorage.Shared.WorldClock)
local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)
local Frontier = require(script.Parent.Frontier)
local Limbs = require(script.Parent.Limbs)
local Loot = require(script.Parent.Loot)
local Waystones = require(script.Parent.Waystones)
local Boss = require(script.Boss)

type Fight = {
	home: Vector3,
	presence: { [Player]: number },
	damage: { [Player]: number },
	seen: { [Player]: number },
	scaled: number,
	base: number,
	up: number, -- studs above the boss (or the site) a player may stand and still be in reach: its swipe's height
	stoodAt: number?,
	model: Model?,
	humanoid: Humanoid?,
	stopped: boolean?, -- by an admin: it ends as lost and pays nobody
}

local FORCED_GATHER = 5 -- seconds from a forced beacon to its boss
local PRESENT_FOR = 5 -- seconds since a player was last in the arena that they still count toward its health

local beacons: { WorldLayout.Site } = {}
for _, site in WorldLayout.WILD_SITES do
	if site.beacon then
		table.insert(beacons, site)
	end
end
local beaconIds: { string } = {}
for _, site in beacons do
	table.insert(beaconIds, site.id)
end

local fight: Fight? = nil
local running = false

local WorldEvent = {}

-- Damage a player dealt to the event boss (a model whose WorldEvent attribute is true). Combat calls this
-- (contract in docs/MVP-SPEC.md, owner omivie); until it does, every contributor gets the floor share. Only a player
-- seen in the boss's reach in the last PRESENT_FOR seconds is credited: one who never stood in reach earns nothing,
-- and one who steps out keeps earning for at most that long.
function WorldEvent.credit(player: Player, amount: number)
	local seen = if fight then fight.seen[player] else nil
	if fight and seen and os.clock() - seen <= PRESENT_FOR and amount > 0 and amount < math.huge then
		fight.damage[player] = (fight.damage[player] or 0) + amount
	end
end

local function siteById(id: string): WorldLayout.Site?
	for _, site in beacons do
		if site.id == id then
			return site
		end
	end
	return nil
end

-- Site and time first, so a client reading the state on its change already has both.
local function setState(state: string, site: WorldLayout.Site?, bossAt: number?)
	workspace:SetAttribute("EventSite", if site then site.id else nil)
	workspace:SetAttribute("EventAt", bossAt)
	workspace:SetAttribute("EventState", state)
end

local function maxHealth(f: Fight): number
	return if f.humanoid then f.humanoid.MaxHealth else f.base
end

local function contributes(f: Fight, player: Player, minPresence: number): boolean
	return (f.presence[player] or 0) >= minPresence or (f.damage[player] or 0) >= C.MIN_DAMAGE_SHARE * maxHealth(f)
end

-- More health for each player in the arena past the first (up to SCALE_CAP), less again when they leave, keeping the
-- share of health left.
local function rescale(f: Fight)
	local humanoid = f.humanoid
	local now = os.clock()
	local present = 0
	for player, at in f.seen do
		if player.Parent and now - at <= PRESENT_FOR then
			present += 1
		end
	end
	local want = math.clamp(present, 1, C.SCALE_CAP)
	if not humanoid or humanoid.Health <= 0 or want == f.scaled then
		return
	end
	local left = humanoid.Health / humanoid.MaxHealth
	humanoid.MaxHealth = f.base * (1 + C.SCALE_PER * (want - 1))
	humanoid.Health = humanoid.MaxHealth * left
	f.scaled = want
end

-- Once a second from the beacon to the end: who is in the boss's reach (the arena and its LEASH), within ARENA_HEIGHT
-- of the site's ground or of the boss and no higher above it than its swipe reaches (a perch the boss cannot hit earns
-- nothing). Being there finds the site's waystone; presence counts toward the reward only while the boss stands.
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
					if f.stoodAt then
						f.presence[player] = (f.presence[player] or 0) + 1
					end
				end
			end
		end
		rescale(f)
		task.wait(1)
	end
end

local function payOut(f: Fight, site: WorldLayout.Site, spec: Bosses.Mini, at: Vector3)
	-- a fight shorter than twice MIN_PRESENCE asks for half its length, at least 5 s
	local length = os.clock() - (f.stoodAt or os.clock())
	local minPresence = math.min(C.MIN_PRESENCE, math.max(5, length / 2))
	local top = 0
	for _, n in f.damage do
		top = math.max(top, n)
	end
	local i = 0
	for _, player in Players:GetPlayers() do
		if contributes(f, player, minPresence) then
			i += 1
			local share = if top > 0 then (f.damage[player] or 0) / top else 0
			local items: { [string]: number } = { [spec.item] = spec.itemCount }
			local rolled = C.roll(math.random())
			items[rolled] = (items[rolled] or 0) + 1
			local a = i * 2.4
			Loot.drop(player, Boss.floor(at + Vector3.new(math.cos(a), 0, math.sin(a)) * 7), {
				gold = C.reward(share, site.tier),
				items = items,
			})
			if f.model then
				Limbs.bossFelled(player, "Warden", f.model)
			end
		end
	end
end

-- One event at `site`: the beacon burns for `gather` seconds, then the boss stands for at most `limit`.
local function run(site: WorldLayout.Site, gather: number, limit: number)
	running = true
	local bossId = C.BOSS[site.id]
	local spec = Bosses.MINI[bossId]
	local f: Fight = {
		home = Boss.ground(site.at),
		presence = {},
		damage = {},
		seen = {},
		scaled = 1,
		base = spec.health,
		up = spec.height,
	}
	fight = f
	setState("Gathering", site, workspace:GetServerTimeNow() + gather)
	task.spawn(track, f, site.id)
	local bossAt = os.clock() + gather
	while os.clock() < bossAt and not f.stopped do
		task.wait(math.min(0.5, bossAt - os.clock()))
	end
	local ok, defeated, at = true, false, f.home
	if not f.stopped then
		setState("Active", site, workspace:GetServerTimeNow())
		local ends = os.clock() + limit
		ok, defeated, at = pcall(Boss.fight, bossId, f.home, C.ARENA_RADIUS + C.LEASH, function()
			return f.stopped or os.clock() >= ends
		end, function(model: Model, humanoid: Humanoid)
			f.model, f.humanoid, f.stoodAt = model, humanoid, os.clock()
			model:SetAttribute("EventSite", site.id)
			rescale(f)
		end)
	end
	if not ok then
		warn(`[WorldEvent] {site.id}: {defeated}`)
	elseif defeated then
		local paid, err: any = pcall(payOut, f, site, spec, at)
		if not paid then
			warn(`[WorldEvent] {site.id} pay-out: {err}`)
		end
	end
	fight = nil
	setState(if ok and defeated then "Won" else "Lost", site)
	task.wait(10)
	setState("Idle")
	running = false
end

-- For the admin command `event`. "start" lights the beacon at a beacon site now, "stop" ends the event there: lost, and
-- nobody is paid. False when an event still runs (start) or none runs at that site (stop).
function WorldEvent.force(siteId: string, action: string): boolean
	local site = siteById(siteId)
	if action == "stop" then
		if fight == nil or workspace:GetAttribute("EventSite") ~= siteId then
			return false
		end
		fight.stopped = true
		return true
	end
	if site == nil or running then
		return false
	end
	task.spawn(run, site, FORCED_GATHER, C.LIMIT)
	return true
end

function WorldEvent.start()
	setState("Idle")
	local lastCycle = -1
	while true do
		task.wait(1)
		local forced = workspace:GetAttribute("EventForce")
		if RunService:IsStudio() and type(forced) == "string" and not running then
			workspace:SetAttribute("EventForce", nil)
			local site = siteById(forced)
			if site then
				task.spawn(run, site, FORCED_GATHER, C.LIMIT)
			end
		end
		if not running and #beacons > 0 then
			local now = workspace:GetServerTimeNow()
			local cycle = math.floor(now / WorldClock.CYCLE)
			local t = now % WorldClock.CYCLE
			-- start inside the gathering window only, so a server that boots mid-fight waits for the next cycle
			if cycle ~= lastCycle and C.phase(t) == "Gathering" then
				lastCycle = cycle
				local site = siteById(C.siteFor(cycle, beaconIds)) :: WorldLayout.Site
				task.spawn(run, site, C.START + C.GATHER - t, C.LIMIT)
			end
		end
	end
end

return WorldEvent
