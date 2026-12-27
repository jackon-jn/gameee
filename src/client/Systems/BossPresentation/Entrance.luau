--!strict
-- A boss's entrance (docs/MVP-SPEC.md, "Shots, cards and narrator lines"): the first time this session that an awake
-- boss stands in sight of a player at peace, two seconds of film. The boss stands dark over a low camera that moves in a
-- little, a footnote is written, and the camera goes back to the player. A boss that is near enough to strike during the
-- film is met without one, but a mini-boss seen waking up makes a shorter one that ends before it has risen (ShotRules).
-- `BossShot` is true on the local player meanwhile (for the sound). With another player near there is no film, only thin
-- bars and the footnote: that player could strike one who stands still. The theme comes by itself (Soundscape).
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Data = require(ReplicatedStorage.Shared.BossPhases)
local Chronicle = require(ReplicatedStorage.Shared.Chronicle)
local Net = require(ReplicatedStorage.Shared.Net)
local ShotRules = require(ReplicatedStorage.Shared.ShotRules)
local Banners = require(script.Parent.Parent.Banners)
local CameraShot = require(script.Parent.Parent.Parent.CameraShot)
local Chronicler = require(script.Parent.Parent.Chronicler)
local Sounds = require(script.Parent.Parent.Parent.Sounds)
local ViewAngle = require(script.Parent.Parent.Parent.ViewAngle)

local EVERY = 0.1 -- s: a mini-boss's rise is short, and its film must begin within the first 0.3 s of it
local PUSH_FROM = 0.4
local BACK = 0.3 -- s of the camera's way home, at the end
local PUSH = 4 -- studs
local EYE_UP = 6 -- studs over the ground
local HEAD_UP = 1.5 -- studs from the root to the eyes
local AIM = 0.45 -- of its height
local PROBE = 20 -- studs over the ground where the search for the camera's footing starts
local LINE_AT = 0.7
local DARK = -0.25

local player = Players.LocalPlayer
local seen: { [string]: boolean } = {}
local blowAt = -math.huge -- when this player last struck, cast or was struck
local promptAt = -math.huge -- when this player last used a prompt
local naps: { [string]: { from: number, till: number } } = {} -- by `seen` key: when the watch saw the boss asleep

local Entrance = {}

local function body(): (Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return humanoid, if root and root:IsA("BasePart") then root else nil
end

-- The player's hands are full: a trip, whatever a prompt opened or began, a forge strike or a build, a pick, a rod.
-- shortcut: a prompt's panel is known by its prompt only, so one read for longer than PROMPT_CALM closes for the shot; ask
-- Theme once it can tell that a panel is open.
local function busy(): boolean
	if
		player:GetAttribute("Travelling")
		or player:GetAttribute("KeysTaken")
		or os.clock() - promptAt < ShotRules.PROMPT_CALM
	then
		return true
	end
	local swungAt = player.Character and player.Character:GetAttribute("MineSwingAt") -- in server time
	if type(swungAt) == "number" and workspace:GetServerTimeNow() - swungAt < ShotRules.CALM then
		return true
	end
	for _, part in workspace:GetChildren() do -- the server puts every float there (Fishing)
		if part.Name == "Bobber" and part:GetAttribute("UserId") == player.UserId then
			return true
		end
	end
	return false
end

-- Nothing else has the player's eyes or hands: no fight, window, card, other shot, work, ride, swim, fall or death.
local function atPeace(humanoid: Humanoid): boolean
	local camera = workspace.CurrentCamera
	return humanoid.Health > 0
		and humanoid.FloorMaterial ~= Enum.Material.Air
		and humanoid.FloorMaterial ~= Enum.Material.Water
		and camera ~= nil
		and camera.CameraType == Enum.CameraType.Custom
		and player:GetAttribute("Riding") ~= true
		and player:GetAttribute("Surfing") == nil
		and not GuiService.MenuIsOpen
		and Banners.cardFree()
		and not Chronicler.covered()
		and not busy()
end

local function rayParams(model: Model): RaycastParams
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { model, player.Character :: Instance }
	params.IgnoreWater = true
	return params
end

local function aimAt(model: Model, height: number): Vector3
	return model:GetPivot().Position + Vector3.yAxis * height * AIM
end

-- Nothing stands between the player's head and the boss.
local function inSight(model: Model, height: number, root: BasePart): boolean
	local head = root.Position + Vector3.yAxis * HEAD_UP
	return workspace:Raycast(head, aimAt(model, height) - head, rayParams(model)) == nil
end

-- Where the shot stands and looks, on the player's side of the boss; nil where something hides the boss from there.
local function framing(model: Model, height: number, root: BasePart): CFrame?
	local foot = model:GetPivot().Position
	local flat = (root.Position - foot) * Vector3.new(1, 0, 1)
	local away = ShotRules.cameraAway(height, flat.Magnitude)
	if not away then
		return nil
	end
	local params = rayParams(model)
	local over = foot + flat.Unit * away
	over = Vector3.new(over.X, math.max(foot.Y, root.Position.Y) + PROBE, over.Z)
	local ground = workspace:Raycast(over, Vector3.yAxis * -4 * PROBE, params)
	local eye = Vector3.new(over.X, (if ground then ground.Position.Y else foot.Y) + EYE_UP, over.Z)
	local aim = aimAt(model, height)
	if workspace:Raycast(aim, eye - aim, params) then
		return nil
	end
	return CFrame.lookAt(eye, aim)
end

local function flatDistance(model: Model, root: BasePart): number
	return ((model:GetPivot().Position - root.Position) * Vector3.new(1, 0, 1)).Magnitude
end

local function awake(model: Model, alive: (Model) -> boolean): boolean
	return model:GetAttribute("Awake") ~= false and model:IsDescendantOf(workspace) and alive(model)
end

-- Every other enemy and player on this client, for ShotRules.staging.
local function others(boss: Model, root: BasePart, alive: (Model) -> boolean): { ShotRules.Other }
	local list: { ShotRules.Other } = {}
	local function add(model: Model, isPlayer: boolean)
		table.insert(list, {
			distance = (model:GetPivot().Position - root.Position).Magnitude,
			alive = awake(model, alive),
			player = isPlayer,
			bossId = model:GetAttribute("BossId") :: string?,
		})
	end
	for _, enemy in CollectionService:GetTagged("Enemy") do
		if enemy ~= boss and enemy:IsA("Model") then
			add(enemy, false)
		end
	end
	for _, other in Players:GetPlayers() do
		if other ~= player and other.Character then
			add(other.Character, true)
		end
	end
	return list
end

-- Written also after a cut: the player has seen the boss. But not over a trip that began meanwhile.
local function footnote(line: string)
	task.delay(LINE_AT, function()
		if not player:GetAttribute("Travelling") then
			Chronicler.say(line)
		end
	end)
end

-- Films it. False: another script has the camera, so it may still come. `reach` is how far the boss strikes.
local function film(
	seconds: number,
	from: CFrame,
	model: Model,
	root: BasePart,
	line: string,
	reach: number,
	alive: (Model) -> boolean
): boolean
	local camera = workspace.CurrentCamera :: Camera
	local playAt, stoodAt, fov = camera.CFrame, root.Position, ViewAngle.base()
	local function home(): CFrame?
		return if root.Parent then playAt + (root.Position - stoodAt) else nil
	end
	local running = true
	local pushTo = seconds - BACK
	local dark: ColorCorrectionEffect? = nil
	if not GuiService.ReducedMotionEnabled then
		local effect = Instance.new("ColorCorrectionEffect")
		effect.Name = "BossEntrance"
		effect.Parent = Lighting
		TweenService:Create(effect, TweenInfo.new(PUSH_FROM), { Brightness = DARK }):Play()
		dark = effect
	end
	local function lighten()
		local effect = dark
		dark = nil
		if effect then
			local back = TweenService:Create(effect, TweenInfo.new(BACK), { Brightness = 0 })
			back.Completed:Once(function()
				effect:Destroy()
			end)
			back:Play()
		end
	end
	task.delay(PUSH_FROM, function()
		local cue = Data.cue(model:GetAttribute("BossId") :: string, 2) -- the voice it changes phase with
		if running and cue then
			Sounds.play(cue.stinger)
		end
	end)
	footnote(line)
	task.delay(pushTo, lighten)

	player:SetAttribute("BossShot", true)
	local played = CameraShot.play({
		name = "Boss",
		seconds = seconds,
		still = true,
		view = function(at: number): (CFrame, number)
			local push = math.clamp((at - PUSH_FROM) / (pushTo - PUSH_FROM), 0, 1)
			push = TweenService:GetValue(push, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			local back = math.clamp((at - pushTo) / BACK, 0, 1)
			back = TweenService:GetValue(back, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
			return (from * CFrame.new(0, 0, -PUSH * push)):Lerp(home() or from, back), fov
		end,
		home = home,
		over = function(at: number): boolean
			return not model:IsDescendantOf(workspace)
				or not alive(model)
				or not root.Parent
				or Chronicler.sinceHurt() < at
				or player:GetAttribute("Travelling") == true
				or flatDistance(model, root) < reach
				or ShotRules.staging(others(model, root, alive)) ~= "full" -- somebody came near, or woke
		end,
	})
	running = false
	player:SetAttribute("BossShot", nil)
	lighten()
	return played
end

-- Notes a boss that sleeps. Only what the watch sees without a gap counts as one sleep.
local function noteNap(key: string)
	local now = os.clock()
	local nap = naps[key]
	if nap and now - nap.till < 3 * EVERY then
		nap.till = now
	else
		naps[key] = { from = now, till = now }
	end
end

-- Seconds of film left in the rise of a boss that this client saw wake, else 0.
local function riseLeft(key: string, boss: ShotRules.Boss): number
	local nap = naps[key]
	if not nap then
		return 0
	end
	-- The last look at the sleeping boss, not the first at the waking one, and the way of the news: rather too long.
	local risen = os.clock() - nap.till + player:GetNetworkPing()
	return ShotRules.riseLeft(boss, nap.till - nap.from, risen)
end

-- `bosses` is BossPresentation's own table of the bosses on this client, `heightOf` and `alive` its helpers.
function Entrance.watch(bosses: { [Model]: number }, heightOf: (string) -> number, alive: (Model) -> boolean)
	while not player:GetAttribute("IntroDone") do
		player:GetAttributeChangedSignal("IntroDone"):Wait()
	end
	-- Only now, so the events that wait at join still go to the systems that draw them.
	Net.onClient("Combat.Hit", function(attacker: Instance?, target: Instance?)
		if player.Character and (attacker == player.Character or target == player.Character) then
			blowAt = os.clock()
		end
	end)
	Net.onClient("Abilities.Fx", function(caster: Instance?, _name: string, look: string)
		if caster and caster == player.Character and look ~= "end" then
			blowAt = os.clock()
		end
	end)
	ProximityPromptService.PromptTriggered:Connect(function(_prompt: ProximityPrompt, who: Player)
		if who == player then
			promptAt = os.clock()
		end
	end)
	while true do
		task.wait(EVERY)
		local humanoid, root = body()
		if not (humanoid and root) then
			continue
		end
		for model in bosses do
			local bossId = model:GetAttribute("BossId") :: string
			local event = model:GetAttribute("WorldEvent") == true
			local key = if event then "event:" .. bossId else bossId
			local boss = ShotRules.BOSSES[bossId]
			if not boss or seen[key] then
				continue
			elseif model:GetAttribute("Awake") == false then
				noteNap(key)
				continue
			elseif not awake(model, alive) then
				continue
			end
			local distance = (model:GetPivot().Position - root.Position).Magnitude
			local calm = math.min(os.clock() - blowAt, Chronicler.sinceHurt())
			local seconds = ShotRules.entrance(boss, distance, flatDistance(model, root), calm, riseLeft(key, boss))
			local height = heightOf(bossId)
			if not seconds or not inSight(model, height, root) then
				continue
			elseif seconds == 0 then
				seen[key] = true
			elseif atPeace(humanoid) then
				local staging = ShotRules.staging(others(model, root, alive))
				local from = if staging == "full" then framing(model, height, root) else nil
				local line = if event then "eventSeen" else Chronicle.SEEN[bossId]
				if from then
					seen[key] = film(seconds, from, model, root, line, boss.reach, alive)
					break -- the table may have changed during the shot
				elseif staging == "soft" then
					seen[key] = true
					footnote(line)
					CameraShot.thinBars()
					break
				end
			end
		end
	end
end

return Entrance
