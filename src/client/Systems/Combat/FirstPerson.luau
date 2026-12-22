--!strict
-- The weapon as its own holder sees it in first person: low in the corner, pointing away, small enough to see past. A
-- swing crosses the lower part of the view and never comes up to the eye. Only this client sees it so.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local WeaponAnims = require(game:GetService("ReplicatedStorage").Shared.WeaponAnims)

local ViewAngle = require(script.Parent.Parent.Parent.ViewAngle)

local FirstPerson = {}

-- In front of the eye (-Z is ahead), for the right hand; the left one mirrors it.
local REST = Vector3.new(2.7, -2.35, -4.2)
local AIM = Vector3.new(-0.16, 0.36, -0.92)
local BOW_AIM = Vector3.new(-0.55, 0.6, -0.58)
local BROAD = Vector3.new(0.8, 0, 0.6) -- where the broad side of a resting blade looks
local HAND_REST = Vector3.new(1.4, -0.7, -0.6) -- the usual hand, root space: how far it strays moves the weapon
local TOP, NEAR = -1.35, -3.4 -- the hand never comes higher or closer
local LOOK_DOWN = math.rad(-18) -- looking further down leaves the weapon behind, so it stays off the floor
local EASE = 26

type Held =
	{ weld: Weld, arm: BasePart, side: number, at: CFrame, place: CFrame?, aim: Vector3, grip: CFrame, w: number }
local shown: { [number]: Held? } = {}
local stamp = 0

-- Called after the weapon is placed for everybody else; `torso` is in root space.
function FirstPerson.keep(
	torso: CFrame,
	rig: any,
	tool: Tool,
	set: WeaponAnims.Set,
	w: number,
	right: Weld?,
	left: Weld?
)
	stamp = os.clock()
	for side = -1, 1, 2 do
		local weld = if side == 1 then right else left
		local joint: Motor6D = if side == 1 then rig.RightShoulder else rig.LeftShoulder
		local arm = joint.Part1
		if not (arm and weld) then
			shown[side] = nil
			continue
		end
		local at = torso * joint.C0 * joint.Transform * joint.C1:Inverse() * weld.C0
		local old = shown[side]
		shown[side] = {
			weld = weld,
			arm = arm,
			side = side,
			at = at,
			place = if old and old.weld == weld then old.place else nil,
			aim = if set.leftOnly then BOW_AIM else AIM,
			grip = if set.hold.float then tool.Grip else CFrame.new(),
			w = w,
		}
	end
end

local function step(dt: number)
	if os.clock() - stamp > 0.1 or not ViewAngle.first() then
		table.clear(shown)
		return
	end
	local camera = workspace.CurrentCamera.CFrame
	local pitch, yaw = camera:ToEulerAnglesYXZ()
	local view = CFrame.new(camera.Position) * CFrame.fromEulerAnglesYXZ(math.max(pitch, LOOK_DOWN), yaw, 0)
	for side, held in shown do
		if not (held and held.weld.Parent) then
			continue
		end
		local mirror = Vector3.new(side, 1, 1)
		local hand = (REST + (held.at.Position * mirror - HAND_REST) * 0.55 * held.w)
		hand = Vector3.new(math.clamp(hand.X, -0.6, 3.2), math.min(hand.Y, TOP), math.min(hand.Z, NEAR)) * mirror
		local up = (held.aim * mirror):Lerp(held.at.UpVector, held.w * 0.8)
		up = Vector3.new(up.X, math.min(up.Y, 0.4), math.min(up.Z, -0.45)).Unit
		local broad = (BROAD * mirror):Lerp(held.at.RightVector, held.w)
		if held.grip ~= CFrame.new() then -- a book: its page to the eye
			up, broad = Vector3.new(0, 0.9, -0.45).Unit, Vector3.new(1, 0, 0.15)
		end
		broad -= up * broad:Dot(up)
		broad = if broad.Magnitude > 0.05 then broad.Unit else up:Cross(Vector3.zAxis).Unit
		local goal = CFrame.fromMatrix(hand, broad, up)
		local place = if held.place then held.place:Lerp(goal, 1 - math.exp(-EASE * dt)) else goal
		held.place = place
		held.weld.C0 = held.arm.CFrame:Inverse() * view * place * held.grip
	end
end

function FirstPerson.start()
	-- after the camera and its shakes (CameraFeel)
	RunService:BindToRenderStep("WeaponFirstPerson", Enum.RenderPriority.Camera.Value + 5, step)
	Players.LocalPlayer.CharacterAdded:Connect(function()
		table.clear(shown)
	end)
end

return FirstPerson
