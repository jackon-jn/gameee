--!strict
-- The weapon as its own holder sees it in first person: low in the corner, pointing away, small enough to see past. A
-- swing crosses the lower part of the view and never comes up to the eye. Only this client sees it so.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local WeaponGuard = require(ReplicatedStorage.Shared.WeaponGuard)

local ViewAngle = require(script.Parent.Parent.Parent.ViewAngle)

local FirstPerson = {}

-- In front of the eye (-Z is ahead).
local REST = Vector3.new(2.7, -2.35, -4.2)
local AIM = Vector3.new(-0.16, 0.36, -0.92)
local BROAD = Vector3.new(0.8, 0, 0.6) -- where the broad side of a resting blade looks
local HAND_REST = Vector3.new(1.4, -0.7, -0.6) -- the usual hand, root space: how far it strays moves the weapon
local TOP, NEAR = -1.35, -3.4 -- the hand never comes higher or closer
local WIDE = Vector3.new(0.3, -0.45, -1.7) -- a weapon with a wide guard is held further out, or the guard fills the view
local LOOK_DOWN = math.rad(-18) -- looking further down leaves the weapon behind, so it stays off the floor
local EASE = 26

type Held = {
	weld: Weld,
	arm: BasePart,
	at: CFrame,
	place: CFrame?,
	w: number,
	points: { number }?,
	floor: WeaponGuard.Floor?,
}
local shown: Held? = nil
local stamp = 0

-- Called after the weapon is placed for everybody else; `torso` is in root space, `points` the weapon's outline and
-- `floor` the ground under it in the world.
function FirstPerson.keep(
	torso: CFrame,
	rig: any,
	w: number,
	weld: Weld,
	points: { number }?,
	floor: WeaponGuard.Floor?
)
	stamp = os.clock()
	local joint: Motor6D = rig.RightShoulder
	local arm = joint.Part1
	if not arm then
		shown = nil
		return
	end
	shown = {
		weld = weld,
		arm = arm,
		at = torso * joint.C0 * joint.Transform * joint.C1:Inverse() * weld.C0,
		place = if shown and shown.weld == weld then shown.place else nil,
		w = w,
		points = points,
		floor = floor,
	}
end

local function step(dt: number)
	if os.clock() - stamp > 0.1 or not ViewAngle.first() then
		shown = nil
		return
	end
	local camera = workspace.CurrentCamera.CFrame
	local pitch, yaw = camera:ToEulerAnglesYXZ()
	local view = CFrame.new(camera.Position) * CFrame.fromEulerAnglesYXZ(math.max(pitch, LOOK_DOWN), yaw, 0)
	local held = shown
	if not (held and held.weld.Parent) then
		return
	end
	local hand = REST + (held.at.Position - HAND_REST) * 0.55 * held.w
	hand = Vector3.new(math.clamp(hand.X, -0.6, 3.2), math.min(hand.Y, TOP), math.min(hand.Z, NEAR))
	if held.points then
		hand += WIDE
	end
	local up = AIM:Lerp(held.at.UpVector, held.w * 0.8)
	up = Vector3.new(up.X, math.min(up.Y, 0.4), math.min(up.Z, -0.45)).Unit
	local broad = BROAD:Lerp(held.at.RightVector, held.w)
	broad -= up * broad:Dot(up)
	broad = if broad.Magnitude > 0.05 then broad.Unit else up:Cross(Vector3.zAxis).Unit
	local goal = CFrame.fromMatrix(hand, broad, up)
	local place = if held.place then held.place:Lerp(goal, 1 - math.exp(-EASE * dt)) else goal
	held.place = place
	local world = view * place
	if held.points and held.floor then -- a low swing slides along the ground
		local turn = WeaponGuard.lift(world, held.points, held.floor, 0)
		world = CFrame.new(world.Position) * turn * world.Rotation
	end
	held.weld.C0 = held.arm.CFrame:Inverse() * world
end

function FirstPerson.start()
	-- after the camera and its shakes (CameraFeel)
	RunService:BindToRenderStep("WeaponFirstPerson", Enum.RenderPriority.Camera.Value + 5, step)
	Players.LocalPlayer.CharacterAdded:Connect(function()
		shown = nil
	end)
end

return FirstPerson
