--!strict
-- The town guards on the server (docs/MVP-SPEC.md "Civilians and guards"): they stand at their posts, run down a
-- wanted player they can see inside the hub, take them to the south gate and walk back. A guard only ever acts on a
-- bounty, never on what one player does to another.
local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Body = require(script.Parent.Body)
local Config = require(ReplicatedStorage.Shared.CivilianConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local Reputation = require(script.Parent.Parent.Reputation)
local ReputationConfig = require(ReplicatedStorage.Shared.ReputationConfig)
local SurfConfig = require(ReplicatedStorage.Shared.SurfConfig)

local CHASERS = 2 -- guards after one player
local AIM_EVERY = 0.5 -- seconds between two looks at where to run
local CHEST = Vector3.new(0, 3, 0)
local STEEP = 6 -- studs of height, over what the hub's slopes give, at which a clear line is no walk (someone on a roof)
local SLOPE = 0.2
local PATH = { AgentRadius = 2, AgentHeight = 5, AgentCanJump = false, AgentCanClimb = false, WaypointSpacing = 12 }
local WALK_BACK = 90 -- seconds after which a guard still on its way back is put at its post
local STREAM_TIMEOUT = 5 -- seconds the arrested player waits for the gate to load, at most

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
}

local Guards = {}

local guards: { Guard } = {}
local calmUntil: { [Player]: number } = {}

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

-- Sets the player down at the south gate, as TrapTeleporter does: held still until the ground there has loaded.
local function moveToGate(w: Body.Walker)
	local player, character, root = w.player, w.character, w.root
	root.Anchored = true
	local streamed = false
	task.spawn(function()
		pcall(player.RequestStreamAroundAsync, player, Config.ARREST_AT, STREAM_TIMEOUT)
		streamed = true
	end)
	local deadline = os.clock() + STREAM_TIMEOUT
	while not streamed and os.clock() < deadline do
		task.wait(0.1)
	end
	if player.Character == character and root.Parent then
		character:PivotTo(CFrame.new(Config.ARREST_AT + CHEST) * CFrame.Angles(0, math.pi, 0)) -- facing the road out
		root.AssemblyLinearVelocity = Vector3.zero
		root.Anchored = false
	end
end

local function arrest(w: Body.Walker, now: number)
	local player = w.player
	if now < (calmUntil[player] or 0) then
		return
	end
	calmUntil[player] = now + Config.CALM_AFTER_ARREST
	Net.fire("Civilians.News", player, "Arrested", Reputation.arrest(player))
	task.spawn(moveToGate, w)
end

local function wanted(w: Body.Walker): boolean
	return not w.busy
		and SurfConfig.inHub(w.feet)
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
	for _, g in guards do
		local body = g.body
		local here = Body.at(body, now)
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
				arrest(prey, now)
			else
				travel(g, here, prey.feet, Config.CHASE, "Chase", now)
			end
		elseif body.state ~= "Idle" then
			if (here - g.post.at).Magnitude < 1 or now > g.backBy then
				Body.place(body, g.post.at, "Idle", now, g.yaw)
			else
				travel(g, here, g.post.at, Config.WALK, "Return", now)
			end
		end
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
function Guards.start(folder: Folder, now: number): { Body.Person }
	local bodies = {}
	for i, post in Config.POSTS do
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
		})
	end
	Players.PlayerRemoving:Connect(function(player)
		calmUntil[player] = nil
	end)
	return bodies
end

return Guards
