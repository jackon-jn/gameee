--!strict
-- Game-feel helper: decaying camera shake, animation hit-stop and one-call hit feedback; numbers in shared/FeelConfig.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FeelConfig = require(ReplicatedStorage.Shared.FeelConfig)
local Sounds = require(script.Parent.Sounds)

local STEP_NAME = "FeelShake"

local Feel = {}

local trauma = 0
local lastClock = 0
local bound = false
local frozen: { [AnimationTrack]: number } = {} -- track -> speed before the freeze
local until_: { [AnimationTrack]: number } = {} -- track -> os.clock() when it may thaw

local function step()
	local now = os.clock()
	local dt = math.min(now - lastClock, 0.1)
	lastClock = now
	trauma = math.max(trauma - FeelConfig.SHAKE.decay * dt, 0)
	if trauma <= 0 then
		RunService:UnbindFromRenderStep(STEP_NAME)
		bound = false
		return
	end
	local camera = workspace.CurrentCamera
	-- a scripted view (held map, waystone travel, title) owns the camera: a write reads to HeldPaper as "taken"
	if not camera or camera.CameraType ~= Enum.CameraType.Custom then
		return
	end
	local amount = trauma * trauma * FeelConfig.SCALE
	local t = now * FeelConfig.SHAKE.frequency
	local offset = FeelConfig.SHAKE.maxOffset * amount
	-- Relative to this frame's CFrame (the camera scripts reset it each frame), so nothing drifts.
	camera.CFrame = camera.CFrame
		* CFrame.new(math.noise(t, 1) * offset, math.noise(t, 2) * offset, 0)
		* CFrame.Angles(0, 0, math.rad(FeelConfig.SHAKE.maxRollDeg) * amount * math.noise(t, 3))
end

-- Adds trauma (0..1), never above `cap` (default 1). With `at` and `range`, it fades to nothing at `range` studs from
-- the camera; the sqrt keeps the visible offset (trauma^2) falling off linearly, not as distance squared.
function Feel.shake(amount: number, at: Vector3?, range: number?, cap: number?)
	if at and range then
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		amount *= math.sqrt(math.clamp(1 - (camera.CFrame.Position - at).Magnitude / range, 0, 1))
	end
	if amount <= 0 or FeelConfig.SCALE <= 0 then
		return
	end
	if not bound then
		bound = true
		lastClock = os.clock()
		RunService:BindToRenderStep(STEP_NAME, Enum.RenderPriority.Camera.Value + 1, step)
	end
	trauma = math.max(trauma, math.min(trauma + amount, cap or 1))
end

-- Freezes the playing animations of `models` for `seconds`; a second call extends, input and physics are untouched.
function Feel.hitstop(seconds: number, models: { Model })
	if seconds <= 0 then
		return
	end
	local deadline = os.clock() + seconds
	for _, model in models do
		local animator = model:FindFirstChildWhichIsA("Animator", true)
		if animator then
			for _, track in animator:GetPlayingAnimationTracks() do
				if frozen[track] == nil then
					frozen[track] = track.Speed
					track:AdjustSpeed(0)
				end
				until_[track] = math.max(until_[track] or 0, deadline)
				task.delay(seconds, function()
					local base = frozen[track]
					if base == nil or os.clock() < (until_[track] or 0) - 0.001 then
						return -- a later call owns the thaw
					end
					frozen[track], until_[track] = nil, nil
					pcall(track.AdjustSpeed, track, base) -- the track may be gone
				end)
			end
		end
	end
end

-- One call per impact: shake, hit-stop and the "Hit" sound for the tier named in FeelConfig.TIERS.
function Feel.hit(tier: string, at: Vector3?, models: { Model }?)
	local spec = FeelConfig.TIERS[tier]
	if not spec then
		return
	end
	-- capped at the tier, so a flurry of hits (several players, damage ticks) never stacks into a violent shake
	Feel.shake(spec.trauma, at, FeelConfig.HIT_RADIUS * 3, spec.trauma)
	if models then
		Feel.hitstop(spec.hitstop, models)
	end
	Sounds.play("Hit", at)
end

return Feel
