--!strict
-- The people of the hub (docs/MVP-SPEC.md "Civilians and guards"). This file walks the townspeople from corner to
-- corner through their day (the same plan as the villagers') and hears who strikes whom; Village.luau, Guards.luau and Lost.luau run the other two kinds, Body.luau is what all three
-- are made of. The server draws nobody: it writes where each person is going and every client draws the figure.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")

local Body = require(script.Body)
local Config = require(ReplicatedStorage.Shared.CivilianConfig)
local Guards = require(script.Guards)
local Keepers = require(script.Keepers)
local Meeting = require(script.Meeting)
local Lost = require(script.Lost)
local Net = require(ReplicatedStorage.Shared.Net)
local PartBreaks = require(script.Parent.PartBreaks)
local Races = require(ReplicatedStorage.Shared.Races)
local Reputation = require(script.Parent.Reputation)
local Village = require(script.Village)

local FEET = Vector3.new(0, 3, 0) -- from an R6 root down to the feet
local CHEST = Vector3.new(0, 3, 0)
local STEP_BACK = 8 -- studs a wary witness backs off
local STARE = 4 -- seconds a witness stands before going on
local LANE = 2 -- studs beside the corner each person keeps to, so two on one path do not overlap
local TALK_TIME = 8 -- seconds a townsperson at least stands and faces whoever spoke to them
local TALK_MAX = 60 -- seconds they stay at most while that player is still close
local ACTIONS = { Follow = true, Carry = true, Stay = true }

type Townsperson = {
	body: Body.Person,
	i: number,
	lane: Vector3,
	node: string, -- the corner they stand at or last left
	came: string?, -- the corner before that
	heading: string?, -- the corner they are walking to
	nextAt: number, -- when they arrive, or walk on
	talker: Player?, -- who spoke to them last, until they walk on
	talkEnds: number,
	fleeUntil: number,
	threat: Player?,
	threatAt: Vector3,
}

local rng = Random.new()
local people: { Townsperson } = {}
local walkers: { [Player]: Body.Walker } = {} -- every living player, made anew each tick
-- who has had a blow on someone accepted this session: "IntroDone" is only the client's word
local struckHere: { [Player]: true } = setmetatable({}, { __mode = "k" }) :: any

local function rootOf(character: Model?): BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then root else nil
end

local function walkerOf(player: Player): Body.Walker?
	local character = player.Character
	local root = rootOf(character)
	if character == nil or root == nil then
		return nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid") :: Humanoid
	return {
		player = player,
		character = character,
		root = root,
		feet = root.Position - FEET,
		busy = root.Anchored
			or humanoid.Sit
			or player:GetAttribute("Surfing") ~= nil
			or player:GetAttribute("Travelling") ~= nil
			or Config.sheltered(player:GetAttribute("IntroDone"), struckHere[player] ~= nil)
			or character:GetAttribute("OnVine") ~= nil
			or character:FindFirstChildOfClass("ForceField") ~= nil,
	}
end

local function spot(t: Townsperson, node: string): Vector3
	return Config.NODES[node] + t.lane
end

local function walk(t: Townsperson, node: string, speed: number, state: string, now: number)
	t.heading = node
	Body.go(t.body, spot(t, node), speed, state, now)
	t.nextAt = now + (t.body.to - t.body.from).Magnitude / speed
end

local function arrive(t: Townsperson)
	if t.heading then
		t.came, t.node, t.heading = t.node, t.heading, nil
	end
end

local function taken(node: string): boolean
	for _, t in people do
		if (t.heading or t.node) == node then
			return true
		end
	end
	return false
end

-- Whoever spoke to them is still beside them. Walking off would close the dialogue box in the middle of a line.
local function inTalk(t: Townsperson, now: number): boolean
	local w: Body.Walker? = if t.talker then walkers[t.talker] else nil
	return w ~= nil and now < t.talkEnds and (Body.at(t.body, now) - w.feet).Magnitude <= Config.SERVER_RANGE
end

local function indoors(t: Townsperson, inside: boolean)
	t.body.prompt.Enabled = not inside
	t.body.root.CanQuery = not inside
end

-- A step off the corner and back, so the town keeps moving. Nobody drops in at a stranger's door.
local function potter(t: Townsperson, now: number)
	local free = {}
	for _, node in Config.neighbours(t.node) do
		if not taken(node) and not table.find(Config.HOMES, node) then
			table.insert(free, node)
		end
	end
	local back = if #free > 1 and t.came then table.find(free, t.came) else nil
	if back then
		table.remove(free, back)
	end
	if #free > 0 then
		walk(t, free[rng:NextInteger(1, #free)], Config.WALK, "Walk", now)
	else
		t.nextAt = now + Config.PAUSE.min
	end
end

-- `place` is what the day's plan says (Config.plan); `urgent` sends them in past a talk and without stopping.
local function stroll(t: Townsperson, place: Config.Place, urgent: boolean, now: number)
	local moving = t.heading ~= nil and t.body.speed > 0
	if now < t.nextAt and (moving or not urgent) or not urgent and inTalk(t, now) then
		return
	end
	t.talker = nil
	local gone = t.body.state == "Gone" -- read before the branches narrow the state's type
	if t.heading and t.body.speed > 0 and t.body.state ~= "Back" then
		arrive(t)
		Body.stand(t.body, "Idle", now)
		t.nextAt = now + if place == "Home" then 0 else rng:NextNumber(Config.PAUSE.min, Config.PAUSE.max)
	elseif t.heading then -- a talk stopped them on the way
		walk(t, t.heading, Config.WALK, "Walk", now)
	else
		local goal = Config.anchor(place, t.i)
		if t.node ~= goal then
			if gone then
				indoors(t, false)
			end
			walk(t, Config.step(t.node, goal), Config.WALK, "Walk", now)
		elseif place == "Home" then
			if not gone then
				Body.stand(t.body, "Gone", now)
				indoors(t, true)
			end
		else
			if gone then
				Body.stand(t.body, "Idle", now)
				indoors(t, false)
			end
			if place == "Door" then
				t.nextAt = now + Config.PAUSE.min
			else
				potter(t, now)
			end
		end
	end
end

-- Runs to the next corner that leads away from the attacker, or cowers where every way leads back to them.
local function flee(t: Townsperson, now: number)
	if t.body.state == "Flee" and t.body.speed > 0 then
		if now < t.nextAt then
			return
		end
		arrive(t)
	end
	local threat: Body.Walker? = if t.threat then walkers[t.threat] else nil
	if threat then
		t.threatAt = threat.feet
	end
	local here = Body.at(t.body, now)
	local away = here - t.threatAt
	local options: { string } = if t.heading then { t.node, t.heading } else Config.neighbours(t.node)
	local best: string? = nil
	local bestTurn = -0.3 -- a way back past the attacker is no way out
	for _, node in options do
		local way = spot(t, node) - here
		local turn = if way.Magnitude > 0.1 and away.Magnitude > 0.1 then way.Unit:Dot(away.Unit) else 0
		if turn > bestTurn then
			best, bestTurn = node, turn
		end
	end
	if best == nil then
		if t.body.state ~= "Flee" or t.body.speed > 0 then
			Body.stand(t.body, "Flee", now)
		end
		return
	end
	if best == t.node then -- turned back on the way: the corner ahead is now the one behind
		t.node = t.heading or t.node
	end
	walk(t, best, Config.FLEE, "Flee", now)
end

local function think(t: Townsperson, place: Config.Place, urgent: boolean, now: number)
	if now < t.fleeUntil then
		flee(t, now)
	elseif t.body.state == "Flee" then
		t.body.prompt.Enabled = true
		if t.heading and now < t.nextAt then
			walk(t, t.heading, Config.WALK, "Walk", now)
		else
			arrive(t)
			Body.stand(t.body, "Idle", now)
			t.nextAt = now + Config.PAUSE.max
		end
	else
		stroll(t, place, urgent, now)
	end
end

local function watched(at: Vector3): boolean
	for _, w in walkers do
		if (w.feet - at).Magnitude <= Config.DRAW then
			return true
		end
	end
	return false
end

-- Nobody can see them, here or where they are bound: the day has simply gone on.
local function skip(t: Townsperson, place: Config.Place, now: number)
	local goal = Config.anchor(place, t.i)
	local inside = place == "Home"
	if now < t.fleeUntil or (t.node == goal and t.heading == nil and (t.body.state == "Gone") == inside) then
		return
	end
	t.node, t.heading, t.came, t.talker = goal, nil, nil, nil
	Body.place(t.body, spot(t, goal), if inside then "Gone" else "Idle", now)
	indoors(t, inside)
end

-- The player whose blow came from `from`: Combat passes the attacker's own root position, so the nearest one.
local function strikerAt(from: Vector3): Player?
	local striker: Player?, nearest = nil, 1
	for _, player in Players:GetPlayers() do
		local root = rootOf(player.Character)
		local distance = if root then (root.Position - from).Magnitude else math.huge
		if distance <= nearest then
			striker, nearest = player, distance
		end
	end
	return striker
end

-- What one witness does; `player` struck someone at `at`.
local function answer(t: Townsperson, reaction: Races.Reaction, player: Player, at: Vector3)
	local now = workspace:GetServerTimeNow()
	if now < t.fleeUntil or t.body.state == "Gone" then
		return
	end
	t.talker = nil
	local here = Body.at(t.body, now)
	if reaction == "Home" then
		t.threat, t.threatAt, t.fleeUntil = player, at, now + Config.FLEE_TIME
		t.body.prompt.Enabled = false
		flee(t, now)
		return
	end
	t.nextAt = now + STARE
	local away = Vector3.new(here.X - at.X, 0, here.Z - at.Z)
	if reaction == "Back" and away.Magnitude > 0.1 then
		local hit = workspace:Raycast(here + CHEST, away.Unit * STEP_BACK, Body.mapRays())
		local far = if hit then math.max(0, hit.Distance - 2) else STEP_BACK
		local goal = here + away.Unit * far
		local ground = Body.ground(goal.X, goal.Y, goal.Z)
		if far > 1 and ground then
			Body.go(t.body, ground, Config.WALK, "Back", now)
			-- from where they end up they walk on to their corner, never off to the next one across country
			t.heading, t.nextAt = t.heading or t.node, now + far / Config.WALK + STARE
			return
		end
	end
	Body.stand(t.body, if reaction == "Shout" then "Shout" else "Freeze", now, Body.yawTo(here, at))
end

-- Everyone near enough with a clear line saw it: each answers in their own way and remembers who it was.
local function witness(player: Player, at: Vector3, victim: Body.Person?)
	local now = workspace:GetServerTimeNow()
	for i, t in people do
		local here = Body.at(t.body, now)
		local isVictim = t.body == victim
		if t.body.state ~= "Gone" and (isVictim or Body.sees(here, at)) then
			Body.wary(t.body, player)
			if not isVictim then
				local reaction: Races.Reaction, delay = Races.react("humans", i)
				task.delay(delay, function()
					answer(t, reaction, player, at)
				end)
			end
		end
	end
end

local function struck(from: Vector3, victim: Body.Person?): Player?
	local player = strikerAt(from)
	if player then
		struckHere[player] = true
		local news = Reputation.struck(player)
		if news then
			Net.fire("Civilians.News", player, news, Reputation.bounty(player))
		end
		witness(player, from - FEET, victim)
		Village.witness(player, from - FEET, victim)
	end
	return player
end

local function addPerson(i: number, node: string, folder: Folder, now: number)
	local look = Config.PEOPLE[(i - 1) % #Config.PEOPLE + 1]
	local angle = i / Config.COUNT * 2 * math.pi
	local lane = Vector3.new(math.cos(angle), 0, math.sin(angle)) * LANE
	local at = Config.NODES[node] + lane
	local t: Townsperson = {
		body = Body.new(`Person{i}`, "Townsperson", look.name, (i - 1) % #Config.PEOPLE + 1, at, angle, now),
		i = i,
		lane = lane,
		node = node,
		came = nil,
		heading = nil,
		nextAt = now + rng:NextNumber(0, Config.PAUSE.max),
		talker = nil,
		talkEnds = 0,
		fleeUntil = 0,
		threat = nil,
		threatAt = at,
	}
	table.insert(people, t)
	PartBreaks.watch(t.body.model, function(from)
		if t.body.state == "Gone" then
			return
		end
		local player = struck(from, t.body)
		if player then
			local hitAt = workspace:GetServerTimeNow()
			t.threat, t.threatAt = player, from - FEET
			t.fleeUntil = hitAt + Config.FLEE_TIME
			t.talker = nil
			t.body.prompt.Enabled = false
			flee(t, hitAt)
		end
	end)
	t.body.prompt.Triggered:Connect(function(player)
		local w = walkers[player]
		local talkAt = workspace:GetServerTimeNow()
		local here = Body.at(t.body, talkAt)
		local out = t.body.state ~= "Gone"
		if w and out and talkAt >= t.fleeUntil and (here - w.feet).Magnitude <= Config.SERVER_RANGE then
			Body.stand(t.body, "Talk", talkAt, Body.yawTo(here, w.feet))
			t.nextAt = talkAt + TALK_TIME
			t.talker, t.talkEnds = player, talkAt + TALK_MAX
		end
	end)
	t.body.model.Parent = folder
end

-- The rig every client builds the figures from: StarterCharacter without its scripts and clothes, once.
local function shareRig()
	local template = StarterPlayer:FindFirstChild("StarterCharacter")
	if template == nil or not template:IsA("Model") then
		warn("Civilians: no StarterCharacter rig, so nobody in town can be drawn")
		return
	end
	local rig = template:Clone()
	rig.Name = "CivilianRig"
	for _, d in rig:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("Shirt") or d:IsA("Pants") or d:IsA("ShirtGraphic") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = d.Name == "HumanoidRootPart"
			d.CanCollide, d.CanTouch, d.CanQuery = false, false, false
			d.CastShadow = false
		end
	end
	rig.Parent = ReplicatedStorage
end

local function tick()
	local now = workspace:GetServerTimeNow()
	table.clear(walkers)
	for _, player in Players:GetPlayers() do
		walkers[player] = walkerOf(player) :: any
	end
	local hour, wet, foul = Village.sky()
	local danger = foul or Village.bossNear(Vector2.zero)
	for _, t in people do
		local place: Config.Place = if danger
			then "Home"
			elseif hour then Config.plan(hour, Config.HOURS, t.i, wet)
			else "Work"
		-- someone bound for a place in sight walks there, so they do not stand frozen out of it
		if watched((Body.at(t.body, now))) or watched((spot(t, Config.anchor(place, t.i)))) then
			think(t, place, danger, now)
		else
			skip(t, place, now)
		end
		Body.step(t.body, now)
	end
	Village.step(walkers, now)
	Guards.step(walkers, now)
	Lost.step(walkers, now)
end

local Civilians = {}

function Civilians.start()
	Net.declare("Civilians.News")
	shareRig()
	local folder = Instance.new("Folder")
	folder.Name = "Civilians"
	folder.Parent = workspace

	local now = workspace:GetServerTimeNow()
	for i = 1, Config.COUNT do
		addPerson(i, Config.anchor("Home", i), folder, now) -- the first tick moves them to where the hour says
	end
	local posts = Village.start(folder, now, struck)
	Keepers.start(folder, now, struck)
	Meeting.start(folder)
	for _, body in Guards.start(folder, now, posts) do
		PartBreaks.watch(body.model, function(from)
			struck(from)
		end)
	end
	Lost.start(folder, now)

	Net.on("Civilians.Ask", {
		perSecond = 3,
		check = function(_player, id, action)
			return type(id) == "string" and type(action) == "string" and (ACTIONS :: any)[action] == true
		end,
	}, function(player, id: string, action: string)
		local w = walkerOf(player)
		if w then
			Lost.ask(w, id, action, workspace:GetServerTimeNow())
		end
	end)
	Net.on("Civilians.PayFine", {
		perSecond = 2,
		check = function()
			return true
		end,
	}, function(player)
		local w = walkerOf(player)
		if w and not Guards.holds(player) and Guards.near(w.feet, workspace:GetServerTimeNow()) then
			local gold = Reputation.payFine(player)
			if gold then
				Net.fire("Civilians.News", player, "Paid", gold)
			end
		end
	end)

	while true do
		task.wait(Config.TICK)
		local began = os.clock()
		xpcall(tick, function(err)
			warn(`Civilians: {err}\n{debug.traceback()}`)
		end)
		if RunService:IsStudio() then
			folder:SetAttribute("TickMs", (os.clock() - began) * 1000)
		end
	end
end

return Civilians
