--!strict
-- First person: the hand holds the sword below the view or right before the eye, so while the owner blocks, and at the end
-- of the first draw, the sword is drawn at a place of its own before the camera. Only the pieces move, never the handle.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local ViewAngle = require(script.Parent.Parent.Parent.ViewAngle)

local STEP = "InkdragonSight"
local RISE, FALL = 0.14, 0.3 -- seconds up to its place and down again

type Pose = () -> CFrame -- in the space of the camera
type Now = { root: BasePart, pose: Pose, on: () -> boolean, level: number, rel: CFrame, rests: { [Weld]: { CFrame } } }

local Sight = {}
local now: Now? = nil
local knock, knockedAt = 0, 0

-- Whether `char` is the one whose eyes the camera looks through.
function Sight.own(char: Model): boolean
	return char == Players.LocalPlayer.Character and ViewAngle.first()
end

-- Where the handle of `root` is drawn.
function Sight.at(root: BasePart): CFrame
	local it = now
	if not (it and it.root == root) then
		return root.CFrame
	end
	local s = it.level * it.level * (3 - 2 * it.level)
	-- it comes up from under the view and sinks out of it; the way through the hand would lead past the eye
	return workspace.CurrentCamera.CFrame * CFrame.new(0, -7 * (1 - s), 0) * it.rel
end

-- Back to the hand at once.
function Sight.drop()
	local it = now
	if it then
		now = nil
		RunService:UnbindFromRenderStep(STEP)
		for weld, rest in it.rests do
			if weld.C0 == rest[2] then
				weld.C0 = rest[1]
			end
		end
	end
end

local function step(dt: number)
	local it = now
	if not it then
		return
	end
	local on = it.on()
	it.level = math.clamp(it.level + (if on then dt / RISE else -dt / FALL), 0, 1)
	if not it.root.Parent or not ViewAngle.first() or (it.level == 0 and not on) then
		Sight.drop()
		return
	end
	it.rel = it.rel:Lerp(it.pose(), 1 - math.exp(-dt * 16))
	-- a blow drives it back and down, and it swings home again
	local since = os.clock() - knockedAt
	local give = knock * math.exp(-since * 7) * math.cos(since * 12)
	local shift = it.root.CFrame:ToObjectSpace(Sight.at(it.root) * CFrame.Angles(give * 0.5, 0, give * 0.35))
		+ it.root.CFrame:VectorToObjectSpace(
			workspace.CurrentCamera.CFrame:VectorToWorldSpace(Vector3.new(0, -give, give * 0.6))
		)
	for _, weld in (it.root.Parent :: Instance):GetDescendants() do
		if weld:IsA("Weld") and weld.Part0 == it.root then
			local old = it.rests[weld]
			-- new, or moved by the one who forms it
			local rest = if old and weld.C0 == old[2] then old else { weld.C0, weld.C0 }
			it.rests[weld] = rest
			weld.C0 = shift * rest[1]
			rest[2] = weld.C0
		end
	end
end

-- Draws the sword of `root` at `pose` for as long as `on` says so.
function Sight.hold(root: BasePart, pose: Pose, on: () -> boolean)
	local it = now
	if it and it.root == root then
		it.pose, it.on = pose, on
		return
	end
	Sight.drop()
	now = { root = root, pose = pose, on = on, level = 0, rel = pose(), rests = {} }
	RunService:BindToRenderStep(STEP, Enum.RenderPriority.Last.Value, step)
end

function Sight.knock(strength: number)
	knock, knockedAt = strength, os.clock()
end

return Sight
