--!strict
-- Ragdoll for the sword crash: swaps a character's limb Motor6Ds (all but RootJoint, which keeps the root on the torso so
-- the camera follows) for limited BallSocketConstraints for `seconds`, with a hidden collider on each limb so it lands on
-- the ground, then puts the joints back; with no `seconds` it stays limp (a death, server Death). Sets the character attribute "Ragdolled" meanwhile; the owning client puts its
-- humanoid in the Physics state and back (client Surf). Server-side, so every client sees the same limp body.
-- ponytail: Motor6D rigs only (this game's R6 StarterCharacter); an R15 AnimationConstraint rig would need its own swap.
local Ragdoll = {}

local CONE = 70 -- degrees each limb may swing from its rest direction
local TWIST = 40 -- degrees of twist either way

type Socket = { a0: CFrame, a1: CFrame, cone: number, twist: number }

-- Joint frames and limits by joint name from Arczi's R6 movement pack (docs/CREDITS.md): each socket's axis points along
-- the limb, so the cone is centred on the hanging pose. A joint that is not listed uses its own C0/C1 with CONE and TWIST.
local NECK = { 0, 0, -1, 1, 0, 0, 0, -1, 0 }
local LEG = { 0, 0, 1, -1, 0, 0, 0, -1, 0 }

local function frame(x: number, y: number, r: { number }): CFrame
	return CFrame.new(x, y, 0, r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9])
end

local SOCKETS: { [string]: Socket } = {
	Neck = { a0 = frame(0, 1, NECK), a1 = frame(0, -0.5, NECK), cone = 60, twist = 45 },
	["Left Shoulder"] = {
		a0 = frame(-1, 1, { -1, 0, 0, 0, 1, 0, 0, 0, -1 }),
		a1 = frame(0.5, 1, { 0, -1, 0, -1, 0, 0, 0, 0, -1 }),
		cone = 90,
		twist = 90,
	},
	["Right Shoulder"] = {
		a0 = frame(1, 1, { 1, 0, 0, 0, 1, 0, 0, 0, 1 }),
		a1 = frame(-0.5, 1, { 0, 1, 0, -1, 0, 0, 0, 0, 1 }),
		cone = 90,
		twist = 90,
	},
	["Left Hip"] = { a0 = frame(-0.5, -1, LEG), a1 = frame(0, 1, LEG), cone = 90, twist = 45 },
	["Right Hip"] = { a0 = frame(0.5, -1, LEG), a1 = frame(0, 1, LEG), cone = 90, twist = 45 },
}
local COLLIDER_SCALE = 0.7 -- colliders sit inside the limb, so they never push against the torso at the shoulder

function Ragdoll.knock(char: Model, seconds: number?)
	if char:GetAttribute("Ragdolled") ~= nil then
		return
	end
	local made: { Instance } = {}
	local joints: { Motor6D } = {}
	for _, joint in char:GetDescendants() do
		if joint:IsA("Motor6D") and joint.Name ~= "RootJoint" and joint.Enabled then
			local p0, p1 = joint.Part0, joint.Part1
			if p0 and p1 then
				local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
				a0.Name, a1.Name = "RagdollA0", "RagdollA1"
				local limits = SOCKETS[joint.Name]
				a0.CFrame = if limits then limits.a0 else joint.C0
				a1.CFrame = if limits then limits.a1 else joint.C1
				a0.Parent, a1.Parent = p0, p1
				local socket = Instance.new("BallSocketConstraint")
				socket.Attachment0, socket.Attachment1 = a0, a1
				socket.LimitsEnabled = true
				socket.UpperAngle = if limits then limits.cone else CONE
				socket.TwistLimitsEnabled = true
				local twist = if limits then limits.twist else TWIST
				socket.TwistLowerAngle, socket.TwistUpperAngle = -twist, twist
				socket.Parent = p0
				local collider = Instance.new("Part")
				collider.Name = "RagdollCollider"
				collider.Size = p1.Size * COLLIDER_SCALE
				collider.CFrame = p1.CFrame
				collider.Transparency = 1
				collider.Massless = true
				collider.CanQuery, collider.CanTouch, collider.CastShadow = false, false, false
				local weld = Instance.new("WeldConstraint")
				weld.Part0, weld.Part1 = p1, collider
				weld.Parent = collider
				local apart = Instance.new("NoCollisionConstraint")
				apart.Part0, apart.Part1 = p0, collider
				apart.Parent = collider
				collider.Parent = p1
				table.insert(made, a0)
				table.insert(made, a1)
				table.insert(made, socket)
				table.insert(made, collider)
				joint.Enabled = false
				table.insert(joints, joint)
			end
		end
	end
	char:SetAttribute("Ragdolled", true)
	if seconds == nil then
		return
	end
	task.delay(seconds, function()
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health <= 0 then
			return -- died meanwhile: stay limp
		end
		for _, joint in joints do
			if joint.Parent then
				joint.Enabled = true
			end
		end
		for _, inst in made do
			inst:Destroy()
		end
		if char.Parent then
			char:SetAttribute("Ragdolled", nil)
		end
	end)
end

return Ragdoll
