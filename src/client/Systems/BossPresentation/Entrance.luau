--!strict
-- A boss's entrance (docs/MVP-SPEC.md, "Shots, cards and narrator lines"): the first time this session that an awake
-- boss is in reach of a player at peace, two seconds of film. The boss stands dark over a low camera that moves in a
-- little, a footnote is written, and the camera goes back to the player. `BossShot` is true on the local player
-- meanwhile (for the sound).
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Data = require(ReplicatedStorage.Shared.BossPhases)
local Net = require(ReplicatedStorage.Shared.Net)
local ShotRules = require(ReplicatedStorage.Shared.ShotRules)
local Banners = require(script.Parent.Parent.Banners)
local CameraShot = require(script.Parent.Parent.Parent.CameraShot)
local Chronicler = require(script.Parent.Parent.Chronicler)
local Sounds = require(script.Parent.Parent.Parent.Sounds)

local EVERY = 0.25 -- s: a mini-boss wakes at 60 studs, and nothing starts once it is within ShotRules.ENTRANCE_NEAR
local SECONDS = 2
local PUSH_FROM, PUSH_TO = 0.4, 1.7
local PUSH = 4 -- studs
local EYE_UP = 6 -- studs over the ground
local AWAY, AWAY_HEIGHTS = 45, 1.2 -- the camera stands this many studs from the boss, or heights of a taller one ...
local BEHIND = 8 -- ... but this many studs nearer to it than the player
local AIM = 0.45 -- of its height
local PROBE = 20 -- studs over the ground where the search for the camera's footing starts
local LINE_AT = 0.7
local DARK = -0.25

local player = Players.LocalPlayer
local seen: { [string]: boolean } = {}
local blowAt = -math.huge -- when this player last struck, cast or was struck

local Entrance = {}

local function body(): (Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return humanoid, if root and root:IsA("BasePart") then root else nil
end

-- Nothing else has the player's eyes or hands: no fight, window, card, other shot, ride, swim, fall or death.
-- shortcut: a panel at a world object (a waystone, an altar) is not seen here and closes for the shot, as for any other;
-- ask Theme once it can tell that a panel is open.
local function atPeace(humanoid: Humanoid): boolean
	local camera = workspace.CurrentCamera
	return humanoid.Health > 0
		and humanoid.FloorMaterial ~= Enum.Material.Air
		and camera ~= nil
		and camera.CameraType == Enum.CameraType.Custom
		and player:GetAttribute("Riding") ~= true
		and player:GetAttribute("Surfing") == nil
		and not GuiService.MenuIsOpen
		and Banners.cardFree()
		and not Chronicler.covered()
end

-- Where the shot stands and looks, on the player's side of the boss; nil where something hides the boss from there.
local function framing(model: Model, height: number, root: BasePart): CFrame?
	local foot = model:GetPivot().Position
	local flat = (root.Position - foot) * Vector3.new(1, 0, 1)
	local away = math.min(math.max(AWAY, height * AWAY_HEIGHTS), flat.Magnitude - BEHIND)
	if away <= 0 then
		return nil -- straight above or below it
	end
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { model, player.Character :: Instance }
	params.IgnoreWater = true
	local over = foot + flat.Unit * away
	over = Vector3.new(over.X, math.max(foot.Y, root.Position.Y) + PROBE, over.Z)
	local ground = workspace:Raycast(over, Vector3.yAxis * -4 * PROBE, params)
	local eye = Vector3.new(over.X, (if ground then ground.Position.Y else foot.Y) + EYE_UP, over.Z)
	local aim = foot + Vector3.yAxis * height * AIM
	if workspace:Raycast(aim, eye - aim, params) then
		return nil
	end
	return CFrame.lookAt(eye, aim)
end

-- Films it. False: another script has the camera, so it may still come.
local function film(from: CFrame, model: Model, root: BasePart, line: string, alive: (Model) -> boolean): boolean
	local camera = workspace.CurrentCamera :: Camera
	local playAt, stoodAt, fov = camera.CFrame, root.Position, camera.FieldOfView
	local function home(): CFrame?
		return if root.Parent then playAt + (root.Position - stoodAt) else nil
	end
	local running = true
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
			local back = TweenService:Create(effect, TweenInfo.new(SECONDS - PUSH_TO), { Brightness = 0 })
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
	task.delay(LINE_AT, Chronicler.say, line) -- also after a cut: the player has seen the boss
	task.delay(PUSH_TO, lighten)

	player:SetAttribute("BossShot", true)
	local played = CameraShot.play({
		name = "Boss",
		seconds = SECONDS,
		still = true,
		view = function(at: number): (CFrame, number)
			local push = math.clamp((at - PUSH_FROM) / (PUSH_TO - PUSH_FROM), 0, 1)
			push = TweenService:GetValue(push, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			local back = math.clamp((at - PUSH_TO) / (SECONDS - PUSH_TO), 0, 1)
			back = TweenService:GetValue(back, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
			return (from * CFrame.new(0, 0, -PUSH * push)):Lerp(home() or from, back), fov
		end,
		home = home,
		over = function(at: number): boolean
			return not model:IsDescendantOf(workspace)
				or not alive(model)
				or not root.Parent
				or Chronicler.sinceHurt() < at
				or (model:GetPivot().Position - root.Position).Magnitude < ShotRules.ENTRANCE_NEAR / 2
		end,
	})
	running = false
	player:SetAttribute("BossShot", nil)
	lighten()
	return played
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
			local distance = (model:GetPivot().Position - root.Position).Magnitude
			local calm = math.min(os.clock() - blowAt, Chronicler.sinceHurt())
			local awake = model:GetAttribute("Awake") ~= false and model:IsDescendantOf(workspace) and alive(model)
			if
				ShotRules.entrance(seen[key] == true, awake, distance, Data.PRESENT_RANGE, calm)
				and atPeace(humanoid)
			then
				local from = framing(model, heightOf(bossId), root)
				if from then
					seen[key] = film(from, model, root, if event then "eventSeen" else "bossSeen", alive)
					break -- the table may have changed during the shot
				end
			end
		end
	end
end

return Entrance
