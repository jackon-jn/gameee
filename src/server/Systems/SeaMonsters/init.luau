--!strict
-- Sea monsters (docs/MVP-SPEC.md "The Inkdeep and sea monsters"): one shared body per SeaMonsterData.SPAWNS entry. It
-- wanders round its home, hunts swimmers inside its leash and bites a marked sphere after a windup. When it dies
-- everyone who fought it is paid by their part (WorldEvent/Credit), and it returns after `respawn`. The server owns
-- movement, damage and pay.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BossCredit = require(ReplicatedStorage.Shared.BossCredit)
local Data = require(ReplicatedStorage.Shared.SeaMonsterData)
local Body = require(script.Body)
local BodyGear = require(script.Parent.BodyGear)
local Harm = require(script.Parent.Combat.Harm)
local Inventory = require(script.Parent.Inventory)
local MemoryBook = require(script.Parent.MemoryBook)
local Credit = require(script.Parent.WorldEvent.Credit)
local Told = require(script.Parent.WorldEvent.Told)

local SENSE_PERIOD = 0.3 -- seconds between target checks
local SLEEP_PERIOD = 1
local LUNGE_TIME = 0.4 -- seconds it darts at the mark as the bite lands
local LUNGE_SPEED = 3 -- times its chase speed

local function living(player: Player): (BasePart?, Humanoid?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then
		return root, humanoid
	end
	return nil, nil
end

local function anyoneNear(p: Vector3): boolean
	for _, player in Players:GetPlayers() do
		local root = living(player)
		if root and (root.Position - p).Magnitude <= Data.WAKE then
			return true
		end
	end
	return false
end

-- The nearest swimmer within `range` of `p` that this monster may go after.
local function nearestSwimmer(kind: Data.Kind, home: Vector3, p: Vector3, range: number): BasePart?
	local best: BasePart?, bestDistance = nil, range
	for _, player in Players:GetPlayers() do
		local root = living(player)
		if root and Data.reaches(kind, home, root.Position) then
			local d = (root.Position - p).Magnitude
			if d <= bestDistance then
				best, bestDistance = root, d
			end
		end
	end
	return best
end

-- Everyone who earned it gets a reward of their own; nothing lies in the water to be taken by another. The server's book
-- hears of a boss.
local function pay(kind: Data.Kind, ledger: BossCredit.Ledger, p: Vector3)
	Credit.pay(ledger, p, kind.name, function(player, part)
		BodyGear.winGold(player, math.round(kind.gold * part))
		if kind.item then
			Inventory.add(player, kind.item, 1)
		end
		if kind.boss then
			MemoryBook.record(player, "mini:" .. kind.name, kind.name)
		end
	end)
	if kind.boss then
		Told.fell(kind.name, p, ledger)
	end
end

local function bite(kind: Data.Kind, mark: Vector3)
	for _, player in Players:GetPlayers() do
		local root, humanoid = living(player)
		if root and humanoid and Data.swims(root.Position) and (root.Position - mark).Magnitude <= kind.radius then
			Harm.deal(nil, humanoid.Parent :: Model, kind.damage, "weapon")
		end
	end
end

-- One life, from its first swim to its pay.
local function live(model: Model, kind: Data.Kind, home: Vector3, seed: number)
	local root = model.PrimaryPart :: BasePart
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	model:PivotTo(CFrame.new(home))
	-- Combat, BossPhases, PartBreaks, the boss bar and the music tell a boss by it.
	model:SetAttribute("BossId", if kind.boss then kind.name else nil)
	model:SetAttribute("Alive", true)
	model:SetAttribute("StrikeRadius", kind.radius)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model:AddTag("SeaMonster")
	model:AddTag("Enemy")
	if kind.boss then
		model:AddTag("MiniBoss")
	end
	model.Parent = workspace
	-- A rider on the surface or a player on a shelf it cannot enter does not fight it: it cannot bite them.
	local ledger = Credit.open(model, function(player)
		local theirs = living(player)
		return theirs ~= nil and Data.reaches(kind, home, theirs.Position)
	end)

	local clock, nextSense, nextBite, calmSince = 0, 0, 0, 0
	local target: BasePart? = nil
	local mark: Vector3? = nil
	local biteAt, lungeUntil = 0, 0
	local facing = Vector3.new(0, 0, -1)
	while humanoid.Health > 0 do -- anchored bodies never fire Died
		if not mark and clock >= nextSense and not anyoneNear(root.Position) then
			humanoid.Health = humanoid.MaxHealth
			target = nil
			task.wait(SLEEP_PERIOD)
			continue
		end
		local dt = math.min(RunService.Heartbeat:Wait(), 0.1)
		clock += dt
		local p = root.Position

		if clock >= nextSense then
			nextSense = clock + SENSE_PERIOD
			target = nearestSwimmer(kind, home, p, if target then kind.giveUp else kind.sense)
			if not target and clock - calmSince > Data.CALM and humanoid.Health > 0 then
				humanoid.Health = humanoid.MaxHealth
			end
		end

		if mark and clock >= biteAt then
			bite(kind, mark)
			mark = nil
			lungeUntil = clock + LUNGE_TIME
		elseif not mark and target and clock >= nextBite and (target.Position - p).Magnitude <= kind.strikeRange then
			mark = target.Position
			calmSince = clock -- only a fight in its reach keeps it hurt
			biteAt = clock + kind.windup
			nextBite = clock + kind.cooldown
			model:SetAttribute("StrikeCenter", target.Position)
			model:SetAttribute("StrikeAt", workspace:GetServerTimeNow() + kind.windup)
		end

		local goal = if mark then mark elseif target then target.Position else Data.wander(kind, home, seed, clock)
		local speed = if mark
			then 0
			elseif clock < lungeUntil then kind.chase * LUNGE_SPEED
			elseif target then kind.chase
			else kind.speed
		local to = goal - p
		if to.Magnitude > 1 then
			local turned = facing:Lerp(to.Unit, math.min(1, kind.turn * dt))
			facing = if turned.Magnitude > 0.05 then turned.Unit else to.Unit
		end
		if target and to.Magnitude < kind.girth * 1.5 then
			speed = 0 -- close enough: it does not swim through its prey
		end
		local stepTo = Data.keep(kind, p + facing * speed * dt)
		if not stepTo or not Data.inLeash(kind, home, stepTo) then
			stepTo = p
			local back = home - p
			facing = if back.Magnitude > 1 then back.Unit else facing -- shallows or the leash: turn for home
		end
		local up = if math.abs(facing.Y) > 0.98 then Vector3.xAxis else Vector3.yAxis
		root.CFrame = CFrame.lookAt(stepTo :: Vector3, (stepTo :: Vector3) + facing, up)
	end

	model:SetAttribute("Alive", false)
	pay(kind, ledger, root.Position)
	task.wait(0.5) -- the clients' death burst
end

local SeaMonsters = {}

function SeaMonsters.start()
	for i, spawn in Data.SPAWNS do
		local kind = Data.KINDS[spawn.kind]
		task.spawn(function()
			while true do
				local model: Model? = nil
				local ok, err: any = pcall(function()
					local body = Body.build(kind)
					model = body
					live(body, kind, spawn.home, i)
				end)
				if not ok then
					warn(`[SeaMonsters] {kind.name}: {err}`)
				end
				if model then
					model:Destroy()
				end
				task.wait(kind.respawn)
			end
		end)
	end
end

return SeaMonsters
