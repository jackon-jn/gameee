--!strict
-- The town guards on the server (docs/MVP-SPEC.md "Civilians and guards"): they stand at their posts, run down a
-- wanted player they can see inside the hub, hold them on their knees, lead them to the nearest post and take the
-- fine. They watch and follow a debtor. A guard only ever acts on a bounty or a debt, never on what one player does to
-- another.
local CollectionService = game:GetService("CollectionService")
local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Body = require(script.Parent.Body)
local Chronicle = require(script.Parent.Parent.Chronicle)
local Config = require(ReplicatedStorage.Shared.CivilianConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local Reputation = require(script.Parent.Parent.Reputation)
local ReputationConfig = require(ReplicatedStorage.Shared.ReputationConfig)
local SurfConfig = require(ReplicatedStorage.Shared.SurfConfig)
local Villages = require(ReplicatedStorage.Shared.Villages)

local CHASERS = 2 -- guards after one player
local AIM_EVERY = 0.5 -- seconds between two looks at where to run
local CHEST = Vector3.new(0, 3, 0)
local STEEP = 6 -- studs of height, over what the hub's slopes give, at which a clear line is no walk (someone on a roof)
local SLOPE = 0.2
local PATH = { AgentRadius = 2, AgentHeight = 5, AgentCanJump = false, AgentCanClimb = false, WaypointSpacing = 12 }
local WALK_BACK = 90 -- seconds after which a guard still on its way back is put at its post
local STREAM_TIMEOUT = 5 -- seconds the arrested player waits for the post to load, at most
local OUT = 6 -- studs in front of a post where someone taken there is set down
local FALL = Vector3.new(0, -6, 0) -- an R6 root has ground this close unless it falls or jumps

type Guard = {
	body: Body.Person,
	post: Config.Post,
	yaw: number, -- the way they face at the post
	target: Player?,
	route: { Vector3 }?, -- corners still to pass when the straight way is blocked
	corner: number,
	aimAt: number,
	searchAt: number,
	searching: boolean,
	backBy: number,
	holdUntil: number, -- stands over someone on their knees
	seenAt: Vector3, -- where they last got somewhere, and when
	movedAt: number,
	detoured: boolean,
}

local Guards = {}

local guards: { Guard } = {}
local calmUntil: { [Player]: number } = {}
local held: { [Player]: boolean } = {} -- being taken down; the Kneeling attribute is only for drawing

local function clear(from: Vector3, to: Vector3): boolean
	return math.abs(to.Y - from.Y) < STEEP + SLOPE * (to - from).Magnitude
		and workspace:Raycast(from + CHEST, to - from, Body.mapRays()) == nil
end

-- Looks for a way round. The search yields, so its answer counts only if the guard is still after the same goal.
local function search(g: Guard, from: Vector3, goal: Vector3, now: number)
	g.searchAt = now + Config.REPATH
	g.searching = true
	local target = g.target
	task.spawn(function()
		local corners: { Vector3 }? = nil
		pcall(function()
			local path = PathfindingService:CreatePath(PATH)
			path:ComputeAsync(from, Body.ground(goal.X, goal.Y, goal.Z) or goal)
			if path.Status == Enum.PathStatus.Success then
				local found = {}
				for _, waypoint in path:GetWaypoints() do
					table.insert(found, waypoint.Position)
				end
				corners = found
			end
		end)
		g.searching = false
		if corners and g.target == target and g.body.state ~= "Idle" then
			-- the guard ran on meanwhile: join the route after the corner nearest to it
			local here = Body.at(g.body, workspace:GetServerTimeNow())
			local nearest, best = 1, math.huge
			for i, corner in corners do
				local distance = (corner - here).Magnitude
				if distance < best then
					nearest, best = i, distance
				end
			end
			g.route, g.corner = corners, nearest + 1
		end
	end)
end

-- One tick of getting to `goal`: straight when the way is clear, else along the last route found.
local function travel(g: Guard, here: Vector3, goal: Vector3, speed: number, state: string, now: number)
	local body = g.body
	local route = g.route
	if now >= g.aimAt then
		g.aimAt = now + AIM_EVERY
		if clear(here, goal) and Body.toward(body, Vector3.new(goal.X, here.Y, goal.Z), speed, state, now) then
			g.route = nil
			return
		end
		if now >= g.searchAt and not g.searching and (route == nil or g.target) then -- the post does not move
			search(g, here, goal, now)
		end
	end
	if route == nil then
		local _, moving = Body.at(body, now)
		if body.speed > 0 and not moving then
			Body.stand(body, state, now)
		end
		return
	end
	-- On to the next corner a tick early, so the guard never stops between two.
	while route[g.corner] and (route[g.corner] - here).Magnitude < speed * Config.TICK do
		g.corner += 1
	end
	local corner: Vector3? = route[g.corner]
	if corner == nil then
		g.route = nil
	elseif corner ~= body.to or body.speed ~= speed then
		Body.go(body, corner, speed, state, now)
	end
end

local function setTarget(g: Guard, target: Player?, now: number)
	g.target, g.route, g.aimAt = target, nil, now
	if target == nil then
		g.backBy = now + WALK_BACK
	end
end

-- Sets the player down at `at`, as TrapTeleporter does: held still until the ground there has loaded.
local function moveTo(w: Body.Walker, at: CFrame)
	local player, character, root = w.player, w.character, w.root
	local streamed = false
	task.spawn(function()
		pcall(player.RequestStreamAroundAsync, player, at.Position, STREAM_TIMEOUT)
		streamed = true
	end)
	local deadline = os.clock() + STREAM_TIMEOUT
	while not streamed and os.clock() < deadline do
		task.wait(0.1)
	end
	if player.Character == character and root.Parent then
		character:PivotTo(at)
		root.AssemblyLinearVelocity = Vector3.zero
	end
end

-- Just in front of the post nearest to `feet`, facing away from it.
local function nearestPost(feet: Vector3): CFrame
	local best = guards[1]
	for _, g in guards do
		if (g.post.at - feet).Magnitude < (best.post.at - feet).Magnitude then
			best = g
		end
	end
	local way = Vector3.new(best.post.face.X, 0, best.post.face.Z).Unit
	local at = best.post.at + way * OUT
	at = (Body.ground(at.X, at.Y, at.Z) or at) + CHEST
	return CFrame.lookAt(at, at + way)
end

local function bossNear(at: Vector3): boolean
	for _, model in CollectionService:GetTagged("Enemy") do
		if
			model:IsA("Model")
			and (model:GetAttribute("BossId") ~= nil or model:HasTag("MiniBoss"))
			and (model:GetPivot().Position - at).Magnitude <= Config.BOSS_NEAR
		then
			return true
		end
	end
	return false
end

-- Never out of the air, out of water, off a fast mount or in a boss fight (`busy` covers the rest).
local function canGrab(w: Body.Walker): boolean
	local velocity = w.root.AssemblyLinearVelocity
	if w.player:GetAttribute("Riding") and Vector3.new(velocity.X, 0, velocity.Z).Magnitude > Config.GRAB_SPEED then
		return false
	end
	local humanoid = w.character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil or humanoid:GetState() == Enum.HumanoidStateType.Swimming then
		return false
	end
	local params = RaycastParams.new() -- anything one can stand on, not only the map
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { w.character }
	params.RespectCanCollide = true
	local under = workspace:Raycast(w.root.Position, FALL, params)
	return under ~= nil and under.Material ~= Enum.Material.Water and not bossNear(w.root.Position)
end

-- The place id of the town someone is taken down in: a village, else the hub (nobody is wanted anywhere else).
local function town(at: Vector3): string
	for id, village in Villages do
		if (Vector2.new(at.X, at.Z) - village.centre).Magnitude <= village.radius then
			return id
		end
	end
	return "Hub"
end

-- Holds the player on their knees, then takes them to a post and fines them. Whoever dies or leaves first is let go
-- with the bounty still on them. The player gets control back on every path.
local function grab(w: Body.Walker)
	local player, character, root = w.player, w.character, w.root
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	held[player] = true
	root.Anchored = true
	root.AssemblyLinearVelocity = Vector3.zero
	player:SetAttribute("Riding", nil) -- off the saddle; Mount ends the ride on this
	player:SetAttribute("Kneeling", true)
	local shield = Instance.new("ForceField") -- nobody cuts down someone who cannot move
	shield.Visible = false
	shield.Parent = character
	local function there(): boolean
		return player.Parent ~= nil and player.Character == character and humanoid ~= nil and humanoid.Health > 0
	end
	task.spawn(function()
		local ok, err = pcall(function()
			local untilAt = os.clock() + Config.KNEEL
			while os.clock() < untilAt and there() do
				task.wait(0.1)
			end
			if there() then
				moveTo(w, nearestPost(w.feet))
				if there() then
					Chronicle.note("guardDowned", { who = player.UserId, place = town(w.feet) })
					Net.fire("Civilians.News", player, "Arrested", Reputation.arrest(player))
				end
			end
		end)
		if not ok then
			warn(`Civilians: arrest of {player.Name}: {err}`)
		end
		held[player] = nil
		shield:Destroy()
		if player.Parent then
			calmUntil[player] = os.clock() + Config.CALM_AFTER_ARREST
		end
		player:SetAttribute("Kneeling", nil)
		if root.Parent then
			root.Anchored = false
		end
	end)
end

function Guards.holds(player: Player): boolean
	return held[player] == true
end

-- Whether any living player could see someone standing at `at`.
local function seen(walkers: { [Player]: Body.Walker }, at: Vector3): boolean
	for _, w in walkers do
		local from = w.feet + CHEST
		local way = at + CHEST - from
		if way.Magnitude <= Config.DRAW and workspace:Raycast(from, way, Body.mapRays()) == nil then
			return true
		end
	end
	return false
end

-- A guard getting nowhere tries a new path; still nowhere, they are put back at the post once nobody sees either end.
local function unstick(g: Guard, walkers: { [Player]: Body.Walker }, here: Vector3, now: number)
	local state = g.body.state
	if (here - g.seenAt).Magnitude > 1 or (state ~= "Chase" and state ~= "Return") then
		g.seenAt, g.movedAt, g.detoured = here, now, false
	elseif now - g.movedAt < Config.STUCK then
		return
	elseif not g.detoured then
		g.route, g.searchAt, g.aimAt, g.movedAt, g.detoured = nil, 0, 0, now, true
	elseif not seen(walkers, here) and not seen(walkers, g.post.at) then
		setTarget(g, nil, now)
		Body.place(g.body, g.post.at, "Idle", now, g.yaw)
	end
end

-- An idle guard keeps an eye on a debtor near the post and walks after them a little way. False without one.
local function watch(
	g: Guard,
	walkers: { [Player]: Body.Walker },
	taken: { [Player]: boolean },
	here: Vector3,
	now: number
): boolean
	local reach = Config.DEBT_WATCH
	for player, w in walkers do
		if
			not taken[player]
			and not w.busy
			and Reputation.debt(player) > 0
			and (w.feet - here).Magnitude <= reach.sees
			and (w.feet - g.post.at).Magnitude <= reach.leash + reach.keep
		then
			taken[player] = true
			local body = g.body
			if (w.feet - here).Magnitude > reach.keep and (here - g.post.at).Magnitude < reach.leash then
				Body.toward(body, w.feet, Config.WALK, "Watch", now)
			elseif body.speed > 0 or body.state ~= "Watch" then
				Body.stand(body, "Watch", now, Body.yawTo(here, w.feet))
			end
			return true
		end
	end
	return false
end

local function wanted(w: Body.Walker): boolean
	return not w.busy
		and (SurfConfig.inHub(w.feet) or Config.inVillage(w.feet))
		and ReputationConfig.standing(0, Reputation.bounty(w.player)) == "Wanted"
end

-- Sends the nearest guards who can see a wanted player after them, up to CHASERS.
local function alarm(w: Body.Walker, now: number)
	local free: { { guard: Guard, distance: number } } = {}
	local chasers = 0
	for _, g in guards do
		local here = Body.at(g.body, now)
		local distance = (w.feet - here).Magnitude
		if g.target == w.player then
			chasers += 1
		elseif
			g.target == nil
			and distance <= Config.SIGHT
			and (w.feet - g.post.at).Magnitude <= Config.SIGHT -- not again right after giving up
			and workspace:Raycast(here + CHEST, w.feet - here, Body.mapRays()) == nil
		then
			table.insert(free, { guard = g, distance = distance })
		end
	end
	table.sort(free, function(a, b)
		return a.distance < b.distance
	end)
	for i = 1, math.min(#free, CHASERS - chasers) do
		setTarget(free[i].guard, w.player, now)
	end
end

function Guards.step(walkers: { [Player]: Body.Walker }, now: number)
	local hunted: { [Player]: Body.Walker } = {}
	for player, w in walkers do
		if wanted(w) then
			hunted[player] = w
			alarm(w, now)
		end
	end
	local watched: { [Player]: boolean } = {}
	for _, g in guards do
		local body = g.body
		local here = Body.at(body, now)
		if now < g.holdUntil then
			Body.step(body, now)
			continue
		end
		local target = g.target
		local prey: Body.Walker? = if target then hunted[target] else nil
		if
			target
			and (
				prey == nil
				or (prey.feet - here).Magnitude > Config.SIGHT
				or (here - g.post.at).Magnitude > Config.GIVE_UP
			)
		then
			setTarget(g, nil, now)
			prey = nil
		end
		if prey then
			if (prey.feet - here).Magnitude <= Config.ARREST_RANGE then
				Body.stand(body, "Chase", now, Body.yawTo(here, prey.feet))
				g.movedAt = now
				if not held[prey.player] and os.clock() >= (calmUntil[prey.player] or 0) and canGrab(prey) then
					g.holdUntil = now + Config.KNEEL
					grab(prey)
				end
			else
				travel(g, here, prey.feet, Config.CHASE, "Chase", now)
			end
		elseif watch(g, walkers, watched, here, now) then
			g.backBy = now + WALK_BACK
		elseif body.state ~= "Idle" then
			if (here - g.post.at).Magnitude < 1 or now > g.backBy then
				Body.place(body, g.post.at, "Idle", now, g.yaw)
			else
				travel(g, here, g.post.at, Config.WALK, "Return", now)
			end
		end
		unstick(g, walkers, Body.at(body, now), now)
		Body.step(body, now)
	end
end

-- A guard near enough to take a fine from someone standing at `feet`.
function Guards.near(feet: Vector3, now: number): boolean
	for _, g in guards do
		if (Body.at(g.body, now) - feet).Magnitude <= Config.SERVER_RANGE then
			return true
		end
	end
	return false
end

-- Builds the guards at their posts and returns their bodies.
function Guards.start(folder: Folder, now: number, more: { Config.Post }): { Body.Person }
	local bodies = {}
	local posts = table.clone(Config.POSTS)
	table.move(more, 1, #more, #posts + 1, posts)
	for i, post in posts do
		local yaw = Body.yawTo(Vector3.zero, post.face)
		local at = Body.ground(post.at.X, post.at.Y, post.at.Z) or post.at
		local body = Body.new(`Guard{i}`, "Guard", Config.GUARD_LOOK.name, 1, at, yaw, now)
		body.model.Parent = folder
		table.insert(bodies, body)
		table.insert(guards, {
			body = body,
			post = { at = at, face = post.face },
			yaw = yaw,
			target = nil,
			route = nil,
			corner = 1,
			aimAt = 0,
			searchAt = 0,
			searching = false,
			backBy = 0,
			holdUntil = 0,
			seenAt = at,
			movedAt = now,
			detoured = false,
		})
	end
	Players.PlayerRemoving:Connect(function(player)
		calmUntil[player] = nil
	end)
	return bodies
end

return Guards
