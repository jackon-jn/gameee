--!strict
-- What a ranged weapon throws (Weapon.shots, worked out by Shared.StyleMoves): how it is aimed and how it flies. The
-- server flies every shot itself and owns its damage; clients fly the same one to draw it. A shot leaves from the
-- middle of the body, so walls and foes close by count, and it goes straight on until it meets a target or a wall.
local Weapons = require(script.Parent.Weapons)

local Shots = {}

Shots.CLOSE = 4 -- studs beside its way that a wide shot strikes at once
Shots.PULL = math.cos(math.rad(5)) -- how far off the pointer a foe may be and still be aimed at

-- Which of `points` (seen from `eye`) the pointer means: the one nearest to its line, not further than `far`.
function Shots.pick(eye: Vector3, way: Vector3, points: { Vector3 }, far: number): Vector3?
	local best, most = nil, Shots.PULL
	for _, point in points do
		local to = point - eye
		local near = if to.Magnitude > 1e-3 then to.Unit:Dot(way) else -1
		if near > most and to.Magnitude < far then
			best, most = point, near
		end
	end
	return best
end

-- How far beside its way a shot of `radius` still strikes after `gone` studs. A thrower aims at where the foe was half a
-- second ago, so a wide shot needs its whole width far out; close by it stays narrow, or whoever stands next to the
-- thrower would stop it.
function Shots.width(radius: number, gone: number): number
	return math.min(radius, math.max(Shots.CLOSE, gone * 0.3))
end

-- Roblox only -----------------------------------------------------------------------------------------------------------

export type Flight = {
	moved: ((at: Vector3) -> ())?, -- each frame
	-- at the end: where, whom it struck, and whether it met anything at all
	done: (at: Vector3, targets: { Model }, met: boolean) -> (),
}

-- Throws `shot` from the body of `character` along `way` (unit). `players`: they can be struck (else it passes them).
function Shots.fly(character: Model, shot: Weapons.Shot, way: Vector3, players: boolean, flight: Flight)
	local root = character:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return
	end
	local from, gone = root.Position, 0
	local passed: { Instance } = { character }
	if not players then
		for _, player in game:GetService("Players"):GetPlayers() do
			if player.Character then
				table.insert(passed, player.Character)
			end
		end
	end
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = passed
	params.RespectCanCollide = true -- not a trigger or the glow of an effect
	local connection: RBXScriptConnection
	connection = game:GetService("RunService").Heartbeat:Connect(function(dt: number)
		local length = math.min(shot.speed * dt, shot.range - gone)
		local start = from + way * gone
		local wall = workspace:Raycast(start, way * length, params)
		local clear = if wall then wall.Distance else length
		local middle = CFrame.lookAlong(start + way * (clear / 2), way)
		local wide = Shots.width(shot.radius, gone + clear) * 2
		local targets = Weapons.inBox(character, middle, Vector3.new(wide, wide, clear + 1), players)
		if #targets > 0 then -- the first on its way, and the shot ends at it: one slow frame carries it many studs past
			local function along(model: Model): number
				return (model:GetPivot().Position - start):Dot(way)
			end
			table.sort(targets, function(a, b)
				return along(a) < along(b)
			end)
			targets = { targets[1] }
			clear = math.clamp(along(targets[1]), 0, clear)
		end
		gone += clear
		local at = from + way * gone
		local met = wall ~= nil or #targets > 0
		if met or gone >= shot.range - 1e-3 then
			connection:Disconnect()
			if shot.blast then
				targets = Weapons.inBox(character, CFrame.new(at), Vector3.one * shot.blast * 2, players)
			end
			flight.done(at, targets, met)
		elseif flight.moved then
			flight.moved(at)
		end
	end)
end

return Shots
