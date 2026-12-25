--!strict
-- Damage to a boss's arms and legs (docs/MVP-SPEC.md "Part breaks"). Weapon scripts call `hit` right after TakeDamage
-- with the body parts their hit box touched; the boss loops read the result from the model's attributes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Eco = require(ReplicatedStorage.Shared.Ecosystem)
local Rules = require(ReplicatedStorage.Shared.PartBreaks)

local PartBreaks = {}

-- The limb of an ecosystem creature that a blow from `from` lands on; nil for anything else.
local function creatureLimb(model: Model, from: Vector3): Rules.Limb?
	local root, id, yaw = model.PrimaryPart, model:GetAttribute("EcoSpecies"), model:GetAttribute("EcoYaw")
	local species = if type(id) == "string" then (Eco.SPECIES :: any)[id] else nil
	if root == nil or species == nil then
		return nil
	end
	local feet = CFrame.new(root.Position - Vector3.new(0, species.height / 2, 0))
		* CFrame.Angles(0, if type(yaw) == "number" then yaw else 0, 0)
	return Rules.struck(model, id == "Wolf", feet:PointToObjectSpace(from), species.height)
end

-- A fallen arm stops nothing: swords and bolts go through where it was.
local function refreshQuery(model: Model)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part:GetAttribute(Rules.PART_ATTRIBUTE) then
			part.CanQuery = not Rules.gone(model, part)
		end
	end
end

local watchers: { [Model]: (from: Vector3) -> () } = {}

-- Calls `fn` with where the blow came from each time one lands on this living model. Returns a function that stops it.
function PartBreaks.watch(model: Model, fn: (from: Vector3) -> ()): () -> ()
	watchers[model] = fn
	return function()
		watchers[model] = nil
	end
end

-- Puts `amount` on the unbroken limb nearest to `from` among `parts`. Parts that belong to no limb are ignored.
function PartBreaks.hit(model: Model, parts: { BasePart }, amount: number, from: Vector3)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid == nil or humanoid.Health <= 0 then
		return
	end
	local watcher = watchers[model]
	if watcher then
		task.spawn(watcher, from)
	end
	local limb: Rules.Limb? = creatureLimb(model, from)
	local best = math.huge
	for _, part in parts do
		local named: any = part:GetAttribute(Rules.PART_ATTRIBUTE)
		if named and not Rules.broken(model, named) then
			local distance = (part:GetClosestPointOnSurface(from) - from).Magnitude
			if distance < best then
				limb, best = named, distance
			end
		end
	end
	if limb == nil then
		return
	end
	local id = model:GetAttribute("BossId")
	local left = Rules.damage(
		Rules.read(model, limb),
		if type(id) == "string" then id else nil,
		limb,
		humanoid.MaxHealth,
		amount
	)
	model:SetAttribute(Rules.attribute(limb), left)
	if left <= 0 then
		model:SetAttribute(Rules.BROKE_AT, os.clock())
		refreshQuery(model)
	end
end

-- Seconds since the last break (huge if none).
function PartBreaks.sinceBreak(model: Model): number
	local at = model:GetAttribute(Rules.BROKE_AT)
	return if type(at) == "number" then os.clock() - at else math.huge
end

-- Whole again: a boss that went home and healed.
function PartBreaks.reset(model: Model)
	for _, limb: Rules.Limb in Rules.ORDER do
		model:SetAttribute(Rules.attribute(limb), nil)
	end
	if model:GetAttribute(Rules.BROKE_AT) ~= nil then
		model:SetAttribute(Rules.BROKE_AT, nil)
		refreshQuery(model)
	end
end

-- How a mini-boss stands (after its position and heading): bowed while stunned, leaning to a broken leg.
function PartBreaks.posture(model: Model): CFrame
	local bow = if PartBreaks.sinceBreak(model) < Rules.STUN_TIME then -Rules.BOW else 0
	local lean = (if Rules.broken(model, "LeftLeg") then Rules.LEAN else 0)
		- (if Rules.broken(model, "RightLeg") then Rules.LEAN else 0)
	return CFrame.Angles(bow, 0, lean)
end

return PartBreaks
