--!strict
-- Code-driven body poses for R15 and R6 (no uploaded animation assets). A clip is a list of timed key poses; the
-- player blends between them and writes each joint's Transform after the Animator has run, so a pose overrides the
-- default walk/idle only on the joints it names. Two layers per character: "base" (a looping stance) and "action"
-- (one-shots such as a swing or a dash); action wins where both name a joint. Only the local client sees them.
--
-- Joint keys: Root, Waist, Neck, RA/LA (shoulders), RE/LE (elbows), RW/LW (wrists), RL/LL (hips), RK/LK (knees),
-- RF/LF (ankles). R6 has only Root, Neck, RA, LA, RL, LL and skips the rest. A clip that names a limb but not the
-- joints below it holds those at rest (a straight arm or leg), so the default walk does not leak into the pose.
-- On the ground the knees bend by themselves so a foot never sinks below the floor, and a planted foot stays flat.
--
-- Pose numbers, in degrees and studs:
--   joints: { raise, yaw, side, twist } in the parent part's axes. raise lifts the limb forward (a knee bends the
--     shin back with a negative raise, an elbow bends the forearm forward with a positive one), side lifts it out to
--     the right (use negative for the left limbs), yaw turns it about the vertical, twist rolls it about its own
--     length first (twist 0 holds the sword pointing forward from the fist, -90 to the right).
--   Root: { pitch, yaw, roll, x, y, z }: the hips against the root (pitch < 0 leans forward), then a move in studs.
--   Waist: { pitch, yaw, roll }: the chest against the hips (R15 only).
--
-- Targets (R15 only), solved each frame by two-bone IK so elbows and knees bend like real joints. All in the
-- HumanoidRootPart's space (studs; -Z forward, +X right, +Y up); a clip that names one must name it in every key.
--   HandR / HandL: { x, y, z } where the fist grips (the sword grip for the right hand, the wrist for the left).
--   Blade: { yaw, pitch, roll } degrees, which way the right hand's sword points: yaw 0 forward, +90 left;
--     pitch up (past 90 leans back over the head); roll turns the edge about the blade: 0 up, 90 left, 180 down.
--   ElbowR / ElbowL: { x, y, z } a direction the elbow points to (default out, down and a little back).
--   FootR / FootL: { x, y, z, yaw }: the ankle, y above its rest height (0 = on the floor), yaw turns the foot.
-- Clip options: spline = true moves through the keys on a smooth curve (no stop at each key; a key with
-- stop = true still stops); steadyHead = true keeps the head level and facing the root's front.

local RunService = game:GetService("RunService")

export type Pose = { [string]: { number } }
export type Key = { t: number, pose: Pose, ease: string?, stop: boolean? } -- ease: "out" (default), "in", "linear", "smooth"
export type Clip = {
	keys: { Key },
	fadeIn: number?,
	fadeOut: number?,
	loop: boolean?,
	spline: boolean?,
	steadyHead: boolean?,
}

local R6_JOINTS: { [string]: string } = {
	Root = "RootJoint",
	Neck = "Neck",
	RA = "Right Shoulder",
	LA = "Left Shoulder",
	RL = "Right Hip",
	LL = "Left Hip",
}
local R15_JOINTS: { [string]: string } = {
	Root = "Root",
	Waist = "Waist",
	Neck = "Neck",
	RA = "RightShoulder",
	LA = "LeftShoulder",
	RE = "RightElbow",
	LE = "LeftElbow",
	RW = "RightWrist",
	LW = "LeftWrist",
	RL = "RightHip",
	LL = "LeftHip",
	RK = "RightKnee",
	LK = "LeftKnee",
	RF = "RightAnkle",
	LF = "LeftAnkle",
}
-- a joint the clip leaves out sits at rest when its parent limb is posed
local PARENT: { [string]: string } = {
	Waist = "Root",
	RE = "RA",
	LE = "LA",
	RW = "RA",
	LW = "LA",
	RK = "RL",
	LK = "LL",
	RF = "RL",
	LF = "LL",
}
local LEGS = { { hip = "RL", knee = "RK", ankle = "RF" }, { hip = "LL", knee = "LK", ankle = "LF" } }
local MAX_KNEE = math.rad(150)
local ARMS = {
	{ hand = "HandR", pole = "ElbowR", upper = "RA", mid = "RE", low = "RW", poleRest = Vector3.new(0.8, -1, 0.4) },
	{ hand = "HandL", pole = "ElbowL", upper = "LA", mid = "LE", low = "LW", poleRest = Vector3.new(-0.8, -1, 0.4) },
}
local FEET = {
	{ foot = "FootR", upper = "RL", mid = "RK", low = "RF" },
	{ foot = "FootL", upper = "LL", mid = "LK", low = "LF" },
}
local HEAD_STEADY = 0.75 -- share of the chest's turn and lean the neck takes back out

-- a Motor6D (R6) or an AnimationConstraint (R15): c0/c1 are its two pivot frames, get/set its Transform
type Joint = { c0: CFrame, c1: CFrame, get: () -> CFrame, set: (CFrame) -> () }

-- from: the clip this one replaced, held at its own weight while this one fades in (no snap between clips)
type Playing = { clip: Clip, started: number, speed: number, stopAt: number?, from: Playing?, fromWeight: number? }
type Rig = {
	character: Model,
	humanoid: Humanoid,
	joints: { [string]: Joint },
	ground: { [string]: number }, -- per hip key: the ankle height at rest, in root space (the floor under a foot)
	layers: { [string]: Playing? },
	written: { [string]: CFrame },
	connection: RBXScriptConnection?,
}

local rigs: { [Model]: Rig } = {}

local BodyPose = {}

local function eased(kind: string?, x: number): number
	if kind == "linear" then
		return x
	elseif kind == "in" then
		return x * x
	elseif kind == "smooth" then
		return x * x * (3 - 2 * x)
	end
	return 1 - (1 - x) * (1 - x)
end

local function clipLength(clip: Clip): number
	return clip.keys[#clip.keys].t
end

local function names(clip: Clip, key: string): boolean
	for _, k in clip.keys do
		if k.pose[key] then
			return true
		end
	end
	return false
end

-- Joint numbers at time t (seconds into the clip); a key that leaves a joint out holds it at rest.
local function sample(clip: Clip, key: string, t: number): { number }?
	if not names(clip, key) then
		local parent = PARENT[key]
		return if parent and names(clip, parent) then {} else nil
	end
	local keys = clip.keys
	local rest = {}
	local function at(i: number): { number }
		return keys[i].pose[key] or rest
	end
	if t <= keys[1].t then
		return at(1)
	end
	for i = 2, #keys do
		if t <= keys[i].t then
			local a, b = at(i - 1), at(i)
			local span = keys[i].t - keys[i - 1].t
			local x = if span > 0 then (t - keys[i - 1].t) / span else 1
			local out = table.create(math.max(#a, #b), 0)
			if clip.spline then
				-- cubic Hermite with Catmull-Rom slopes: the motion keeps its speed through a key
				local x2, x3 = x * x, x * x * x
				local h00, h10, h01, h11 = 2 * x3 - 3 * x2 + 1, x3 - 2 * x2 + x, -2 * x3 + 3 * x2, x3 - x2
				local function slope(k: number): { number }
					if k == 1 or k == #keys or keys[k].stop then
						return rest
					end
					local p, q = at(k - 1), at(k + 1)
					local dt = keys[k + 1].t - keys[k - 1].t
					local m = table.create(#out, 0)
					for j = 1, #out do
						m[j] = ((q[j] or 0) - (p[j] or 0)) / dt
					end
					return m
				end
				local ma, mb = slope(i - 1), slope(i)
				for j = 1, #out do
					out[j] = h00 * (a[j] or 0)
						+ h10 * span * (ma[j] or 0)
						+ h01 * (b[j] or 0)
						+ h11 * span * (mb[j] or 0)
				end
				return out
			end
			x = eased(keys[i].ease, x)
			for j = 1, #out do
				local va, vb = a[j] or 0, b[j] or 0
				out[j] = va + (vb - va) * x
			end
			return out
		end
	end
	return at(#keys)
end

-- The Transform that puts Part1 where the pose wants it: rotate about the joint's pivot in Part0's axes.
local function transformFor(joint: Joint, key: string, v: { number }): CFrame
	local r = math.rad
	local rotation, move
	if key == "Root" or key == "Waist" then
		rotation = CFrame.fromEulerAnglesYXZ(r(v[1] or 0), r(v[2] or 0), r(v[3] or 0))
		move = Vector3.new(v[4] or 0, v[5] or 0, v[6] or 0)
	else
		rotation = CFrame.fromEulerAnglesYXZ(r(v[1] or 0), r(v[2] or 0), r(v[3] or 0)) -- yaw * raise * side
			* CFrame.Angles(0, r(v[4] or 0), 0) -- twist first
		move = Vector3.zero
	end
	local c0, c1 = joint.c0, joint.c1
	local pivot = CFrame.new(c0.Position + move)
	local offset = pivot * rotation * CFrame.new(-c0.Position) * c0 * c1:Inverse()
	return c0:Inverse() * offset * c1
end

local function weightOf(playing: Playing, now: number): (number, number)
	local clip = playing.clip
	local t = (now - playing.started) * playing.speed
	local length = clipLength(clip)
	if clip.loop and length > 0 then
		t %= length
	end
	local w = 1
	local fadeIn = clip.fadeIn or 0.05
	local age = now - playing.started
	if fadeIn > 0 then
		w = math.min(w, age / fadeIn)
	end
	if playing.stopAt then
		w = math.min(w, 1 - (now - playing.stopAt) / (clip.fadeOut or 0.12))
	elseif not clip.loop then
		local fadeOut = clip.fadeOut or 0.12
		w = math.min(w, (length / playing.speed - age) / fadeOut + 1)
	end
	return t, math.clamp(w, 0, 1)
end

local function yawOnly(cf: CFrame): CFrame
	local look = cf.LookVector
	return CFrame.Angles(0, math.atan2(-look.X, -look.Z), 0)
end

-- On the ground, bend each knee just enough that the ankle stays at or above its rest height, and lay a planted foot
-- flat. Solves y(k) = ground for the knee angle k about its X axis: A cos k + B sin k = C.
local function plantFeet(rig: Rig, out: { [string]: CFrame })
	local j = rig.joints
	local root = j.Root
	local hips = root.c0 * out.Root * root.c1:Inverse()
	for _, leg in LEGS do
		local hip, knee, ankle = j[leg.hip], j[leg.knee], j[leg.ankle]
		if not (hip and knee and ankle and out[leg.hip]) then
			continue
		end
		local frame = hips * hip.c0 * out[leg.hip] * hip.c1:Inverse() * knee.c0
		local d = (knee.c1:Inverse() * ankle.c0).Position
		local ground = rig.ground[leg.hip]
		if (frame * out[leg.knee] * d).Y >= ground - 0.01 then
			continue
		end
		local gx, gy, gz = frame.XVector.Y, frame.YVector.Y, frame.ZVector.Y
		local a = d.Y * gy + d.Z * gz
		local b = d.Y * gz - d.Z * gy
		local c = ground - frame.Y - d.X * gx
		local r = math.sqrt(a * a + b * b)
		local phi = math.atan2(b, a)
		local spread = math.acos(math.clamp(c / math.max(r, 1e-6), -1, 1))
		local best = nil
		for _, k in { phi + spread, phi - spread } do
			k = (k + math.pi) % (2 * math.pi) - math.pi
			if k <= 0.02 and k >= -MAX_KNEE and (best == nil or k > best) then
				best = k
			end
		end
		local bend = CFrame.Angles(best or math.clamp(phi, -MAX_KNEE, 0), 0, 0)
		out[leg.knee] = bend
		local ankleFrame = frame * bend * knee.c1:Inverse() * ankle.c0
		out[leg.ankle] = ankleFrame.Rotation:Inverse() * yawOnly(hips) * ankle.c1.Rotation
	end
end

-- Two-bone IK: the transforms of the upper and middle joint that bring the end joint's pivot to `target`, with the
-- middle joint pushed toward `pole`. `hinge` is the axis (+1 or -1 times the part's X) the middle joint bends about:
-- +1 for an elbow (forearm forward), -1 for a knee (shin back). Returns the two transforms and the lower part's frame.
local function solveLimb(
	parent: CFrame,
	upper: Joint,
	mid: Joint,
	low: Joint,
	target: Vector3,
	pole: Vector3,
	hinge: number
): (CFrame, CFrame, CFrame)
	local top, knee = upper.c1.Position, mid.c0.Position
	local midTop, bottom = mid.c1.Position, low.c0.Position
	local l1, l2 = (top - knee).Magnitude, (midTop - bottom).Magnitude
	local s = parent * upper.c0.Position
	local toTarget = target - s
	local d = math.clamp(toTarget.Magnitude, math.abs(l1 - l2) + 0.01, l1 + l2 - 0.002)
	local dir = if toTarget.Magnitude > 1e-4 then toTarget.Unit else -Vector3.yAxis
	local a = (l1 * l1 - l2 * l2 + d * d) / (2 * d)
	local h = math.sqrt(math.max(l1 * l1 - a * a, 0))
	local p = pole - dir * pole:Dot(dir)
	if p.Magnitude < 1e-3 then
		p = dir:Cross(if math.abs(dir.X) < 0.9 then Vector3.xAxis else Vector3.zAxis)
	end
	p = p.Unit
	local e = s + dir * a + p * h
	local u, f = (e - s).Unit, (s + dir * d - e).Unit
	local x = u:Cross(f)
	x = (if x.Magnitude > 1e-4 then x else p:Cross(dir)).Unit
	local axis = Vector3.xAxis * hinge
	local function turn(worldY: Vector3, localY: Vector3): CFrame
		local localX = (axis - localY * axis:Dot(localY)).Unit
		return CFrame.fromMatrix(Vector3.zero, x, worldY) * CFrame.fromMatrix(Vector3.zero, localX, localY):Inverse()
	end
	local upperCF = CFrame.new(s) * turn(-u, (top - knee).Unit) * CFrame.new(-top)
	local lowerCF = CFrame.new(e) * turn(-f, (midTop - bottom).Unit) * CFrame.new(-midTop)
	return upper.c0:Inverse() * parent:Inverse() * upperCF * upper.c1,
		mid.c0:Inverse() * upperCF:Inverse() * lowerCF * mid.c1,
		lowerCF
end

-- The end joint's transform that gives the end part rotation `rotation` (root space) at the pivot the limb reached.
local function endTransform(low: Joint, lowerCF: CFrame, rotation: CFrame): CFrame
	local endCF = CFrame.new(lowerCF * low.c0.Position) * rotation * CFrame.new(-low.c1.Position)
	return low.c0:Inverse() * lowerCF:Inverse() * endCF * low.c1
end

local function vec(v: { number }): Vector3
	return Vector3.new(v[1] or 0, v[2] or 0, v[3] or 0)
end

-- The sword's grip weld (RightHand.RightGrip): C0 in the hand, C1 in the handle.
local function gripOf(character: Model): (CFrame?, CFrame?)
	local hand = character:FindFirstChild("RightHand")
	local weld = hand and hand:FindFirstChild("RightGrip")
	if weld and weld:IsA("JointInstance") then
		return weld.C0, weld.C1
	end
	return nil, nil
end

-- One layer's transforms at clip time t: joint keys first, then the IK targets on top. Also says whether the layer
-- posed the legs by joint angles (those get their knees bent by plantFeet).
local function layerPose(rig: Rig, clip: Clip, t: number): ({ [string]: CFrame }, boolean)
	local res: { [string]: CFrame } = {}
	for key, joint in rig.joints do
		local v = sample(clip, key, t)
		if v then
			res[key] = transformFor(joint, key, v)
		end
	end
	local plant = sample(clip, "RL", t) ~= nil or sample(clip, "LL", t) ~= nil
	local j = rig.joints
	if j.Waist == nil then
		return res, plant
	end
	local hips = j.Root.c0 * (res.Root or CFrame.identity) * j.Root.c1:Inverse()
	local chest = hips * j.Waist.c0 * (res.Waist or CFrame.identity) * j.Waist.c1:Inverse()
	local r = math.rad
	for _, arm in ARMS do
		local upper, mid, low = j[arm.upper], j[arm.mid], j[arm.low]
		local at = sample(clip, arm.hand, t)
		if not (at and upper and mid and low) then
			continue
		end
		local grip = vec(at)
		local pole = sample(clip, arm.pole, t)
		local rotation: CFrame? = nil
		local target = grip
		local blade = if arm.hand == "HandR" then sample(clip, "Blade", t) else nil
		local c0, c1 = gripOf(rig.character)
		if blade and c0 and c1 then
			-- handle axes: Y runs from the blade tip to the pommel, X along the edge
			local aim = CFrame.fromEulerAnglesYXZ(r(blade[2] or 0), r(blade[1] or 0), r(blade[3] or 0))
			local handle = CFrame.fromMatrix(Vector3.zero, aim.UpVector, -aim.LookVector)
			rotation = (handle * c1 * c0:Inverse()).Rotation
			local hand = CFrame.new(grip) * (rotation :: CFrame) * CFrame.new(-c0.Position)
			target = hand * low.c1.Position
		end
		local tUpper, tMid, lowerCF =
			solveLimb(chest, upper, mid, low, target, if pole then vec(pole) else arm.poleRest, 1)
		res[arm.upper], res[arm.mid] = tUpper, tMid
		res[arm.low] = if rotation then endTransform(low, lowerCF, rotation) else CFrame.identity
	end
	for _, leg in FEET do
		local upper, mid, low = j[leg.upper], j[leg.mid], j[leg.low]
		local at = sample(clip, leg.foot, t)
		local ground = rig.ground[leg.upper]
		if not (at and upper and mid and low and ground) then
			continue
		end
		local yaw = CFrame.Angles(0, r(at[4] or 0), 0)
		local out = if leg.upper == "RL" then 0.25 else -0.25
		local target = Vector3.new(at[1] or 0, ground + (at[2] or 0), at[3] or 0)
		local tUpper, tMid, lowerCF = solveLimb(hips, upper, mid, low, target, yaw * Vector3.new(out, 0, -1), -1)
		res[leg.upper], res[leg.mid] = tUpper, tMid
		res[leg.low] = endTransform(low, lowerCF, yaw)
	end
	return res, plant
end

local function step(rig: Rig)
	local now = os.clock()
	for name, playing in rig.layers do
		if playing == nil then
			continue
		end
		local _, w = weightOf(playing, now)
		local over = if playing.stopAt
			then w <= 0
			else (
				not playing.clip.loop
				and now - playing.started
					> clipLength(playing.clip) / playing.speed + (playing.clip.fadeOut or 0.12)
			)
		if over then
			rig.layers[name] = nil
		end
	end
	local out: { [string]: CFrame } = {}
	for key, joint in rig.joints do
		-- the Animator rewrites Transform each frame on joints it animates; one it leaves alone (the R6 root) still
		-- holds our last pose, which must not carry over
		out[key] = if joint.get() == rig.written[key] then CFrame.identity else joint.get()
	end
	local legsPosed, steady = false, 0
	for _, layer in { "base", "action" } do
		local playing = rig.layers[layer]
		if playing then
			local t, w = weightOf(playing, now)
			local from = playing.from
			if from and w < 1 then
				local res = layerPose(rig, from.clip, (weightOf(from, now)))
				for key, cf in res do
					out[key] = out[key]:Lerp(cf, playing.fromWeight or 0)
				end
			elseif from then
				playing.from = nil
			end
			if w > 0 then
				local res, plant = layerPose(rig, playing.clip, t)
				for key, cf in res do
					out[key] = out[key]:Lerp(cf, w)
				end
				legsPosed = legsPosed or plant
				if playing.clip.steadyHead then
					steady = math.max(steady, w)
				end
			end
		end
	end
	if legsPosed and rig.humanoid.FloorMaterial ~= Enum.Material.Air then
		plantFeet(rig, out)
	end
	local j = rig.joints
	if steady > 0 and j.Neck and j.Waist then
		-- take most of the chest's turn and lean back out at the neck, so the eyes stay on the target
		local chest = (j.Root.c0 * out.Root * j.Root.c1:Inverse() * j.Waist.c0 * out.Waist * j.Waist.c1:Inverse()).Rotation
		local n0 = j.Neck.c0.Rotation
		local undo = n0:Inverse() * chest:Inverse() * chest:Lerp(CFrame.identity, HEAD_STEADY) * n0
		out.Neck = CFrame.new():Lerp(undo, steady) * out.Neck
	end
	for key, cf in out do
		(rig.joints[key] :: Joint).set(cf)
		rig.written[key] = cf
	end
end

local function jointOf(character: Model, name: string): Joint?
	local found = character:FindFirstChild(name, true)
	if found and found:IsA("Motor6D") then
		return {
			c0 = found.C0,
			c1 = found.C1,
			get = function()
				return found.Transform
			end,
			set = function(cf)
				found.Transform = cf
			end,
		}
	elseif found and found:IsA("AnimationConstraint") then
		local a0, a1 = found.Attachment0, found.Attachment1
		if a0 and a1 then
			return {
				c0 = a0.CFrame,
				c1 = a1.CFrame,
				get = function()
					return found.Transform
				end,
				set = function(cf)
					found.Transform = cf
				end,
			}
		end
	end
	return nil
end

local function newRig(character: Model): Rig?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil then
		return nil
	end
	local map: { [string]: string } = if humanoid.RigType == Enum.HumanoidRigType.R15 then R15_JOINTS else R6_JOINTS
	local joints: { [string]: Joint } = {}
	for key, name in map do
		local joint = jointOf(character, name)
		if joint then
			joints[key] = joint
		end
	end
	if joints.Root == nil then
		return nil
	end
	local ground = {}
	for _, leg in LEGS do
		local hip, knee, ankle = joints[leg.hip], joints[leg.knee], joints[leg.ankle]
		if hip and knee and ankle then
			local chain = joints.Root.c0 * joints.Root.c1:Inverse() * hip.c0 * hip.c1:Inverse() * knee.c0
			ground[leg.hip] = (chain * knee.c1:Inverse() * ankle.c0).Y
		end
	end
	return { character = character, humanoid = humanoid, joints = joints, ground = ground, layers = {}, written = {} }
end

local function rigOf(character: Model): Rig?
	local existing = rigs[character]
	if existing then
		return existing
	end
	local rig = newRig(character)
	if rig == nil then
		return nil
	end
	local live: Rig = rig
	local connection: RBXScriptConnection
	connection = RunService.PreSimulation:Connect(function()
		if character.Parent == nil then
			connection:Disconnect()
			rigs[character] = nil
			return
		end
		step(live)
	end)
	live.connection = connection
	rigs[character] = live
	return live
end

-- The joint transforms `clip` gives at time t on this body, without playing it (for pose checks).
function BodyPose.solve(character: Model, clip: Clip, t: number): { [string]: CFrame }?
	local rig = newRig(character)
	return if rig then (layerPose(rig, clip, t)) else nil
end

-- Plays `clip` on a layer ("base" or "action"), replacing what was there. Returns false on a body it cannot pose.
function BodyPose.play(character: Model, clip: Clip, layer: string?, speed: number?): boolean
	local rig = rigOf(character)
	if rig == nil then
		return false
	end
	local now = os.clock()
	local old = rig.layers[layer or "action"]
	local playing: Playing = { clip = clip, started = now, speed = speed or 1 }
	if old then
		local _, w = weightOf(old, now)
		if w > 0 then
			old.from = nil
			playing.from, playing.fromWeight = old, w
		end
	end
	rig.layers[layer or "action"] = playing
	return true
end

-- Fades a layer out.
function BodyPose.stop(character: Model, layer: string?)
	local rig = rigs[character]
	local playing = rig and rig.layers[layer or "action"]
	if playing and not playing.stopAt then
		playing.stopAt = os.clock()
	end
end

return BodyPose
