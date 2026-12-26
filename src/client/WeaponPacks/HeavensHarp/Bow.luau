--!strict
-- The bow as a thing with strings: how it stands in the arm that holds it, the five harp strings between its pegs, how they
-- are drawn, let go and ring on. Used for the one in the hand and the one on the back.
local Bow = {}

local SIZE = 1.18 -- `scale` of the pieces of the bow
local THICK = 0.034
local COLOR = Color3.fromRGB(20, 176, 220) -- deeper than the glow: paler strings turn yellow over grass

-- Both ends of every string in the space of the bow: Y along it, +X toward the one who draws it.
local STRINGS: { { Vector3 } } = {}
for _, side in { -1, 1 } do
	table.insert(STRINGS, { Vector3.new(0.4227, 1.266, 0.4199 * side), Vector3.new(0.4738, -0.99, 0.2254 * side) })
	table.insert(STRINGS, { Vector3.new(0.2298, 0.9001, 0.3341 * side), Vector3.new(0.2825, -1.06, 0.1669 * side) })
end
table.insert(STRINGS, { Vector3.new(-0.0243, 0.7158, 0), Vector3.new(0.08, -1.02, 0) })

type Joint = { weld: Weld, middle: CFrame, name: string }
type Cord = { top: Vector3, low: Vector3, upper: Part, lower: Part, upperWeld: Weld, lowerWeld: Weld, tone: number }
export type Bow = {
	carrier: BasePart,
	joints: { Joint },
	cords: { Cord },
	folder: Folder,
	at: CFrame, -- in the space of the carrier
	ring: number, -- how strongly the strings still sound, 1 right after a shot
	time: number,
}

local function strand(carrier: BasePart, folder: Folder): (Part, Weld)
	local part = Instance.new("Part")
	part.Name = "String"
	part.Material, part.Color = Enum.Material.Neon, COLOR
	part.CanCollide, part.CanQuery, part.CanTouch, part.Massless, part.CastShadow = false, false, false, true, false
	part.Size, part.Transparency = Vector3.new(THICK, THICK, 1), 1
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1 = carrier, part
	weld.Parent = part
	part.Parent = folder
	return part, weld
end

-- Strings the bow whose pieces are in `model`, welded to the unseen part `carrier`.
function Bow.new(model: Instance, carrier: BasePart): Bow
	local folder = Instance.new("Folder")
	folder.Name = "Strings"
	local new: Bow =
		{ carrier = carrier, joints = {}, cords = {}, folder = folder, at = CFrame.identity, ring = 0, time = 0 }
	for _, part in model:GetChildren() do
		local weld = part:FindFirstChildOfClass("Weld")
		if weld then
			local middle = CFrame.new(part:GetAttribute("Middle") :: Vector3)
			table.insert(new.joints, { weld = weld, middle = middle, name = part.Name })
		end
	end
	for i, ends in STRINGS do
		local upper, upperWeld = strand(carrier, folder)
		local lower, lowerWeld = strand(carrier, folder)
		table.insert(new.cords, {
			top = ends[1] * SIZE,
			low = ends[2] * SIZE,
			upper = upper,
			lower = lower,
			upperWeld = upperWeld,
			lowerWeld = lowerWeld,
			tone = 46 + i * 7,
		})
	end
	folder.Parent = carrier.Parent
	return new
end

-- How the bow stands on an arm whose handle is at `handle` (body space, its up axis along the arm): square to the arm, the
-- upper limb over the left shoulder and the lower one by the right hip, the strings toward the shooter.
function Bow.onArm(handle: CFrame, open: number): CFrame
	local ahead = handle.UpVector
	local lean = Vector3.new(-0.6, 1, -0.3)
	local up = lean - ahead * lean:Dot(ahead)
	up = if up.Magnitude > 0.05 then up.Unit else handle.RightVector
	return CFrame.fromMatrix(handle.Position, -ahead, up) * CFrame.Angles(0, open, 0)
end

local function lay(part: Part, weld: Weld, from: Vector3, to: Vector3, at: CFrame, thick: number)
	local long = (to - from).Magnitude
	part.Size = Vector3.new(thick, thick, long)
	weld.C0 = at * CFrame.lookAt((from + to) / 2, to, Vector3.xAxis)
end

-- One frame. `at` is where the bow is in the space of its carrier, `pull` where the hand holds the strings (same space) with
-- `weight` 0..1, `shown` 0..1 how much of the strings is to be seen.
function Bow.step(bow: Bow, dt: number, at: CFrame, pull: Vector3?, weight: number, shown: number)
	bow.at = at
	bow.time += dt
	bow.ring *= math.exp(-dt * 4.5)
	local ring = bow.ring
	for _, joint in bow.joints do
		local place = at * joint.middle
		if ring > 0.02 and (joint.name == "GlassTop" or joint.name == "GlassLow") then -- the glass bars dance to the note
			local sway = math.sin(bow.time * 38 + (if joint.name == "GlassTop" then 0 else 1.4)) * ring
			place *= CFrame.new(0.05 * sway, 0, 0) * CFrame.Angles(0, 0, math.rad(3.5) * sway)
		end
		joint.weld.C0 = place
	end
	local hand = pull and at:PointToObjectSpace(pull)
	for _, cord in bow.cords do
		local middle = cord.top:Lerp(cord.low, 0.5)
		if hand and weight > 0 then
			middle = middle:Lerp(hand, weight)
		end
		local swing = math.sin(bow.time * cord.tone) * ring * 0.26
		middle += Vector3.new(swing * 0.6, 0, swing)
		local thick = THICK * (1 + ring * 0.5 + weight * 0.2)
		lay(cord.upper, cord.upperWeld, cord.top, middle, at, thick)
		lay(cord.lower, cord.lowerWeld, cord.low, middle, at, thick)
		local clear = 1 - shown * (0.6 + 0.3 * math.max(ring, weight))
		cord.upper.Transparency, cord.lower.Transparency = clear, clear
	end
end

function Bow.drop(bow: Bow)
	bow.folder:Destroy()
end

return Bow
