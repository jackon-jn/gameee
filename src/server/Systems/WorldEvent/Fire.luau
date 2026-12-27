--!strict
-- The beacon's own fire while the event boss stands (docs/MVP-SPEC.md "World event"): the boss smothers it now and
-- then, and a player who holds the prompt at the bowl lights it again. The fire is the one the map already has at the
-- site: the bowl with the AmbientLoop "FireLoop" nearest its centre, and the flame whose TorchFlicker light is nearest
-- that bowl. While it is out, workspace.EventFire holds its position, which every client reads.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local C = require(ReplicatedStorage.Shared.WorldEventConfig)
local Boss = require(script.Parent.Boss)

local OVER_BOWL = 8 -- studs from the top of a bowl within which a flame is its own

local Fire = {}

-- The part nearest `from` (within `reach`) that `pick` finds for an instance with this tag. Only the wild sites' own
-- count: a player's campfire carries the same tags.
local function nearest(tag: string, from: Vector3, reach: number, pick: (Instance) -> Instance?): BasePart?
	local sites = Boss.sites()
	local best: BasePart? = nil
	for _, inst in CollectionService:GetTagged(tag) do
		local part = if sites and inst:IsDescendantOf(sites) then pick(inst) else nil
		if part and part:IsA("BasePart") then
			local away = (part.Position - from).Magnitude
			if away <= reach then
				best, reach = part, away
			end
		end
	end
	return best
end

local function flameOf(home: Vector3): BasePart?
	local bowl = nearest("AmbientLoop", home, C.ARENA_RADIUS, function(inst)
		return if inst:GetAttribute("Loop") == "FireLoop" then inst else nil
	end)
	if not bowl then
		return nil
	end
	-- from its top: the map sinks a bowl into the ground, however far that is
	local top = bowl.Position + Vector3.new(0, bowl.Size.Y / 2, 0)
	return nearest("TorchFlicker", top, OVER_BOWL, function(light)
		return light.Parent
	end)
end

-- Puts a flame out and returns what lights it again just as it was.
local function smother(flame: BasePart): () -> ()
	local core = flame.Transparency
	local burning: { any } = {}
	for _, inst: any in flame:GetDescendants() do
		if (inst:IsA("ParticleEmitter") or inst:IsA("Light")) and inst.Enabled then
			inst.Enabled = false
			table.insert(burning, inst)
		end
	end
	flame.Transparency = 1
	return function()
		flame.Transparency = core
		for _, inst in burning do
			inst.Enabled = true
		end
	end
end

-- Lets the fire of the site at `home` go out and be lit again until the function it returns is called, which leaves it
-- burning. `may` says who is in the fight; `relit` gets each player who lit it.
function Fire.tend(siteId: string, home: Vector3, may: (Player) -> boolean, relit: (Player) -> ()): () -> ()
	local flame = flameOf(home)
	if not flame then
		warn(`[WorldEvent] {siteId}: no beacon fire on the map, so none goes out`)
		return function() end
	end
	local light: (() -> ())? = nil -- set while the fire is out
	local ended = false

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Relight"
	prompt.ObjectText = C.FIRES[siteId]
	prompt.HoldDuration = C.FIRE.hold
	prompt.KeyboardKeyCode = Enum.KeyCode.T -- E is an ability
	prompt.MaxActivationDistance = C.FIRE.range
	prompt.RequiresLineOfSight = false
	prompt.Enabled = false

	local function burn()
		if light then
			light()
			light = nil
		end
		prompt.Enabled = false
		workspace:SetAttribute("EventFire", nil)
	end
	local function goOutIn(seconds: number)
		task.delay(seconds, function()
			if ended then
				return
			end
			light = smother(flame)
			prompt.Enabled = true
			workspace:SetAttribute("EventFire", flame.Position)
		end)
	end

	-- the hold is timed on the client, so the server keeps only what it can see: a fire that is out, and a player in the
	-- fight who stands at it and could be hit
	prompt.Triggered:Connect(function(player: Player)
		local root = Boss.target(player)
		if not light or not root or not may(player) then
			return
		end
		if (root.Position - flame.Position).Magnitude > C.FIRE.range + C.FIRE.slack then
			return
		end
		burn()
		goOutIn(C.FIRE.again)
		relit(player)
	end)
	prompt.Parent = flame
	goOutIn(C.FIRE.first)

	return function()
		ended = true
		burn()
		prompt:Destroy()
	end
end

return Fire
