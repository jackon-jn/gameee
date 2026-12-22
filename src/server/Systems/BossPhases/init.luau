--!strict
-- Boss phases: watches every Enemy model with a BossId, keeps its BossPhase attribute in step with its health, runs
-- phase listeners, and fires the telegraph ring that warns clients before a delayed attack (docs/MVP-SPEC.md).
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Data = require(ReplicatedStorage.Shared.BossPhases)
local Net = require(ReplicatedStorage.Shared.Net)

Net.declare("BossPhases.Telegraph")

local POLL = 0.25 -- seconds; anchored bodies fire neither Died nor reliably HealthChanged, so health is polled

local BossPhases = {}

local listeners: { (model: Model, bossId: string, phase: number) -> () } = {}
local watched: { [Model]: boolean } = {}

-- Usage (combat): BossPhases.onPhase(function(model, bossId, phase) ... end) runs when a boss enters a later phase.
-- BossPhases.telegraph(position, radius, delay) shows the warning ring; the caller deals the damage after `delay`.
-- Model attribute BossPhase (1 = start) is always current; read it instead of keeping your own copy.
function BossPhases.onPhase(fn: (model: Model, bossId: string, phase: number) -> ())
	table.insert(listeners, fn)
end

-- Warning ring for every client near `position`. No damage here: the caller deals it after `delay` seconds.
function BossPhases.telegraph(position: Vector3, radius: number, delay: number)
	local r, d = Data.clampTelegraph(radius, delay)
	if r == nil or d == nil then
		return
	end
	Net.fireAll("BossPhases.Telegraph", position, r, d)
end

local function update(model: Model, bossId: string, humanoid: Humanoid)
	local max = humanoid.MaxHealth
	local phase = 1
	if max > 0 and humanoid.Health < max then
		phase = Data.phaseAt(bossId, humanoid.Health / max)
	end
	local old = model:GetAttribute("BossPhase")
	if old == phase then
		return
	end
	model:SetAttribute("BossPhase", phase)
	if type(old) == "number" and phase > old then
		for _, fn in listeners do
			task.spawn(fn, model, bossId, phase)
		end
	end
end

local function watch(model: Instance)
	if not model:IsA("Model") or watched[model] then
		return
	end
	local bossId = model:GetAttribute("BossId")
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if type(bossId) ~= "string" or humanoid == nil then
		return
	end
	watched[model] = true
	model:SetAttribute("BossPhase", 1)
	task.spawn(function()
		while watched[model] and model:IsDescendantOf(workspace) and humanoid.Parent ~= nil do
			update(model, bossId, humanoid)
			task.wait(POLL)
		end
		watched[model] = nil
	end)
end

function BossPhases.start()
	CollectionService:GetInstanceAddedSignal("Enemy"):Connect(function(instance)
		-- BossId and the Humanoid exist before the tag in the boss systems; wait a frame in case a caller tags first.
		task.defer(watch, instance)
	end)
	for _, instance in CollectionService:GetTagged("Enemy") do
		watch(instance)
	end
end

return BossPhases
