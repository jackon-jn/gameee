--!strict
-- The people of the four villages on the server (docs/MVP-SPEC.md "Civilians and guards"): six to a village, who go
-- from door to work to the meeting place by their village's hours, go indoors for weather and danger, and see what is
-- done in front of them. A village is simulated only while a player is near it; else its people are put where the hour
-- says when someone comes. Everyone's feet are on the ground found by a ray.
local CollectionService = game:GetService("CollectionService")
local PathfindingService = game:GetService("PathfindingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Body = require(script.Parent.Body)
local Config = require(ReplicatedStorage.Shared.CivilianConfig)
local PartBreaks = require(script.Parent.Parent.PartBreaks)
local Races = require(ReplicatedStorage.Shared.Races)
local Villages = require(ReplicatedStorage.Shared.Villages)
local WorldClock = require(ReplicatedStorage.Shared.WorldClock)

local CHEST = Vector3.new(0, 3, 0)
local PATH = { AgentRadius = 2, AgentHeight = 5, AgentCanJump = false, AgentCanClimb = false, WaypointSpacing = 8 }
local SKY = 500 -- studs from which the ground under a spot is looked for
local RETRY = 2 -- seconds before a path that was not found is asked once more
local UNSEEN = 5 -- seconds out of sight before someone with no way through stands at their goal
local LANE = 2.5 -- studs beside a shared spot each person keeps to
local STARE = 4
local STEP_BACK = 8
local TALK_TIME = 8
local TALK_MAX = 60 -- seconds someone stays at most while the player who spoke to them is still close

type Villager = {
	body: Body.Person,
	village: Villages.Village,
	i: number,
	place: Config.Place?, -- where they are bound; nil asks again
	goal: Vector3,
	route: { Vector3 }?,
	corner: number,
	unchecked: boolean, -- the straight way to the goal has not been looked at
	searching: boolean,
	retryAt: number,
	failed: boolean, -- one search for this walk found nothing
	stood: Config.Place?, -- the last place they got to
	paths: { [string]: { Vector3 } }, -- ways already found, kept for the trip back
	blocked: boolean, -- a step toward the goal found no ground; only a path will do
	holdUntil: number, -- stands and stares, or talks
	talker: Player?,
	talkEnds: number,
	fleeUntil: number,
}
type Home = { village: Villages.Village, people: { Villager }, live: boolean }

local villages: { Home } = {}
local searched = false -- at most one path a tick for all of them together

local Village = {}

-- The ground at a village spot: found from above the terrain, so a roof or a canopy over it does not count.
local function ground(spot: Vector2): Vector3?
	local land = RaycastParams.new()
	land.FilterType = Enum.RaycastFilterType.Include
	land.FilterDescendantsInstances = { workspace.Terrain }
	local down = Vector3.new(0, -2 * SKY, 0)
	local terrain = workspace:Raycast(Vector3.new(spot.X, SKY, spot.Y), down, land)
	local from = if terrain then terrain.Position.Y + 10 else SKY
	local hit = workspace:Raycast(Vector3.new(spot.X, from, spot.Y), down, Body.mapRays())
	return if hit then hit.Position else nil
end

local function spotOf(v: Villager, place: Config.Place): Vector3?
	local village, i = v.village, v.i
	local function nth(list: { Vector2 }): Vector2
		return list[(i - 1) % #list + 1]
	end
	if place == "Home" or place == "Door" then
		return ground(nth(village.homes))
	end
	local spot = if place == "Work"
		then nth(village.work)
		elseif place == "Stall" then nth(village.stalls)
		else village.meeting
	local angle = i / 6 * 2 * math.pi
	local far = if place == "Meet" then 2 * LANE else LANE
	return ground(spot + Vector2.new(math.cos(angle), math.sin(angle)) * far)
end

local function show(v: Villager, inside: boolean)
	v.body.prompt.Enabled = not inside
	v.body.root.CanQuery = not inside
end

local function rest(v: Villager, now: number)
	v.stood = v.place
	local inside = v.place == "Home"
	local state = if inside then "Gone" else "Idle"
	if v.body.state ~= state or v.body.speed > 0 then
		Body.stand(v.body, state, now)
		show(v, inside)
	end
end

-- No way through: gone from here, and at the goal a moment later.
-- shortcut: a figure can be seen to vanish; give the village a clear way if that shows
local function giveUp(v: Villager)
	local later = workspace:GetServerTimeNow()
	v.route, v.blocked, v.unchecked = nil, false, false
	Body.place(v.body, v.goal, "Gone", later)
	show(v, true)
	v.holdUntil = later + UNSEEN
end

local function search(v: Villager, from: Vector3, now: number)
	searched, v.searching = true, true
	local goal = v.goal
	task.spawn(function()
		local corners: { Vector3 }? = nil
		pcall(function()
			local path = PathfindingService:CreatePath(PATH)
			path:ComputeAsync(from, goal)
			if path.Status == Enum.PathStatus.Success then
				local found = {}
				for _, waypoint in path:GetWaypoints() do
					table.insert(found, waypoint.Position)
				end
				corners = found
			end
		end)
		v.searching = false
		if v.goal ~= goal then
			return
		end
		if corners then
			v.route, v.corner, v.unchecked = corners, 2, false -- the first is where they stand
			local stood, place = v.stood, v.place
			if stood and place then
				v.paths[`{stood}>{place}`] = corners
				local back = table.create(#corners)
				for i = #corners, 1, -1 do
					table.insert(back, corners[i])
				end
				v.paths[`{place}>{stood}`] = back
			end
		elseif not v.failed then
			v.failed, v.retryAt = true, now + RETRY
		else
			giveUp(v)
		end
	end)
end

local function walk(v: Villager, now: number)
	local body = v.body
	local speed = if now < v.fleeUntil then Config.FLEE else Config.WALK
	local state = if now < v.fleeUntil then "Flee" else "Walk"
	local here, moving = Body.at(body, now)
	if moving and body.state == state and (body.to - here).Magnitude > speed * Config.TICK then
		return
	end
	local route = v.route
	while route and route[v.corner] and (route[v.corner] - here).Magnitude < speed * Config.TICK do
		v.corner += 1
	end
	local goal = (route and route[v.corner]) or v.goal
	if Vector3.new(goal.X - here.X, 0, goal.Z - here.Z).Magnitude < 1 then
		rest(v, now)
		return
	end
	if v.unchecked then
		if now < v.retryAt or v.blocked or workspace:Raycast(here + CHEST, v.goal - here, Body.mapRays()) then
			if body.speed > 0 then
				Body.stand(body, "Idle", now)
			end
			if now >= v.retryAt and not searched and not v.searching then
				search(v, here, now)
			end
			return
		end
		v.unchecked = false
	end
	show(v, false)
	if state == "Flee" then
		body.prompt.Enabled = false -- nobody running stops to talk
	end
	if not Body.toward(body, goal, speed, state, now) then
		v.paths = {} -- a way that no longer holds
		if v.blocked then
			giveUp(v)
		else
			v.route, v.unchecked, v.blocked = nil, true, true
		end
	end
end

-- Sends them where the hour and the sky say; `jump` puts them there at once.
local function send(v: Villager, hour: number, wet: boolean, danger: boolean, now: number, jump: boolean)
	local place: Config.Place = if danger or now < v.fleeUntil
		then "Home"
		else Config.plan(hour, v.village.hours, v.i, wet)
	if place == v.place and not jump then
		return
	end
	local goal = spotOf(v, place)
	if goal == nil then
		return
	end
	v.place, v.goal, v.route, v.unchecked, v.retryAt, v.failed = place, goal, nil, true, 0, false
	v.blocked = false
	local known = v.paths[`{v.stood}>{place}`]
	if known and not jump and (Body.at(v.body, now) - known[1]).Magnitude < 2 * LANE then -- only from where it starts
		v.route, v.corner, v.unchecked = known, 2, false
	end
	if jump then
		v.holdUntil, v.fleeUntil = 0, 0
		Body.place(v.body, goal, "Walk", now)
		rest(v, now)
	end
end

-- Whoever spoke to them is still beside them: walking off would close the box in the middle of a line.
local function inTalk(v: Villager, walkers: { [Player]: Body.Walker }, now: number): boolean
	local w: Body.Walker? = if v.talker then walkers[v.talker] else nil
	return w ~= nil and now < v.talkEnds and (Body.at(v.body, now) - w.feet).Magnitude <= Config.SERVER_RANGE
end

local function bossNear(centre: Vector2): boolean
	for _, model in CollectionService:GetTagged("Enemy") do
		if model:IsA("Model") and (model:GetAttribute("BossId") ~= nil or model:HasTag("MiniBoss")) then
			local at = model:GetPivot().Position
			if (Vector2.new(at.X, at.Z) - centre).Magnitude <= Config.VILLAGE_BOSS then
				return true
			end
		end
	end
	return false
end

function Village.step(walkers: { [Player]: Body.Walker }, now: number)
	local start = workspace:GetAttribute("CycleStart")
	if type(start) ~= "number" then
		return
	end
	local hour = WorldClock.phaseAt(now - start)
	local weather = workspace:GetAttribute("Weather")
	local wet = Config.WET[tostring(weather)] == true
	local foul = Config.FOUL[tostring(weather)] == true or workspace:GetAttribute("Eclipse") == 1
	searched = false
	for _, home in villages do
		local live = false
		for _, w in walkers do
			if (Vector2.new(w.feet.X, w.feet.Z) - home.village.centre).Magnitude <= Config.VILLAGE_LIVE then
				live = true
				break
			end
		end
		local woke = live and not home.live
		home.live = live
		if not live then
			continue
		end
		local danger = foul or bossNear(home.village.centre)
		for _, v in home.people do
			if now >= v.holdUntil and (danger or not inTalk(v, walkers, now)) then
				v.talker = nil
				send(v, hour, wet, danger, now, woke)
				walk(v, now)
			end
			Body.step(v.body, now)
		end
	end
end

local function answer(v: Villager, reaction: Races.Reaction, at: Vector3)
	local now = workspace:GetServerTimeNow()
	if now < v.fleeUntil or v.body.state == "Gone" then
		return
	end
	local here = Body.at(v.body, now)
	v.stood, v.talker = nil, nil
	v.place = nil -- whatever happens, they pick their way again afterwards
	if reaction == "Home" then
		v.fleeUntil, v.holdUntil = now + Config.FLEE_TIME, 0
		v.body.prompt.Enabled = false
		return
	end
	v.holdUntil = now + STARE
	local away = Vector3.new(here.X - at.X, 0, here.Z - at.Z)
	if reaction == "Back" and away.Magnitude > 0.1 then
		local hit = workspace:Raycast(here + CHEST, away.Unit * STEP_BACK, Body.mapRays())
		local far = if hit then math.max(0, hit.Distance - 2) else STEP_BACK
		local goal = here + away.Unit * far
		local to = Body.ground(goal.X, goal.Y, goal.Z)
		if far > 1 and to then
			Body.go(v.body, to, Config.WALK, "Back", now)
			return
		end
	end
	Body.stand(v.body, if reaction == "Shout" then "Shout" else "Freeze", now, Body.yawTo(here, at))
end

-- Each who saw it answers in their people's way and remembers who it was.
function Village.witness(player: Player, at: Vector3, victim: Body.Person?)
	local now = workspace:GetServerTimeNow()
	for _, home in villages do
		if not home.live then
			continue
		end
		for _, v in home.people do
			local isVictim = v.body == victim
			if v.body.state ~= "Gone" and (isVictim or Body.sees(Body.at(v.body, now), at)) then
				Body.wary(v.body, player)
				if not isVictim then
					local reaction: Races.Reaction, delay = Races.react(home.village.race, v.i)
					task.delay(delay, function()
						answer(v, reaction, at)
					end)
				end
			end
		end
	end
end

local function add(
	home: Home,
	id: string,
	i: number,
	at: Vector3,
	folder: Folder,
	now: number,
	struck: (Vector3, Body.Person?) -> Player?
)
	local race = home.village.race
	local body = Body.new(`{id}{i}`, "Villager", Config.NAMES[race][i], (i - 1) % #Config.PEOPLE + 1, at, 0, now)
	body.model:SetAttribute("Race", race)
	body.model:SetAttribute("Village", id)
	local v: Villager = {
		body = body,
		village = home.village,
		i = i,
		place = nil,
		goal = at,
		route = nil,
		corner = 1,
		unchecked = true,
		searching = false,
		retryAt = 0,
		failed = false,
		stood = nil,
		paths = {},
		blocked = false,
		holdUntil = 0,
		talker = nil,
		talkEnds = 0,
		fleeUntil = 0,
	}
	table.insert(home.people, v)
	PartBreaks.watch(body.model, function(from)
		if struck(from, body) then
			v.fleeUntil, v.holdUntil = workspace:GetServerTimeNow() + Config.FLEE_TIME, 0
			v.place, v.stood, v.talker = nil, nil, nil
			body.prompt.Enabled = false
		end
	end)
	body.prompt.Triggered:Connect(function(player)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local talkAt = workspace:GetServerTimeNow()
		local here = Body.at(body, talkAt)
		if
			root
			and root:IsA("BasePart")
			and talkAt >= v.fleeUntil
			and body.state ~= "Gone"
			and (here - root.Position).Magnitude <= Config.SERVER_RANGE
		then
			Body.stand(body, "Talk", talkAt, Body.yawTo(here, root.Position))
			v.holdUntil = talkAt + TALK_TIME
			v.talker, v.talkEnds = player, talkAt + TALK_MAX
		end
	end)
	body.model.Parent = folder
end

-- Makes the villagers and returns the posts their guards stand at.
function Village.start(folder: Folder, now: number, struck: (Vector3, Body.Person?) -> Player?): { Config.Post }
	local posts: { Config.Post } = {}
	for id, village in Villages do
		local home: Home = { village = village, people = {}, live = false }
		table.insert(villages, home)
		for i = 1, #Config.NAMES[village.race] do
			local at = ground(village.homes[(i - 1) % #village.homes + 1])
			if at then
				add(home, id, i, at, folder, now, struck)
			end
		end
		for _, spot in village.guards do
			local at = ground(spot)
			if at then
				local out = spot - village.centre
				table.insert(posts, { at = at, face = Vector3.new(out.X, 0, out.Y).Unit })
			end
		end
	end
	return posts
end

return Village
