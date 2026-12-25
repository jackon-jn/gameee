--!strict
-- Where a weapon lies on its owner's back, and the copy of it that is worn there while its Tool is in the Backpack (the
-- server says which with the character attribute `BackWeapon`). Cosmetic, on this client only; Systems/Combat owns it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WeaponAnims = require(ReplicatedStorage.Shared.WeaponAnims)
local WeaponGuard = require(ReplicatedStorage.Shared.WeaponGuard)

local Client = script.Parent.Parent.Parent
local SandKit = require(Client.WeaponFx.SandKit)
local SoulKit = require(Client.WeaponFx.SoulKit)
local WeaponModels = require(Client.WeaponModels)

local Back = {}

type Worn = {
	id: string,
	folder: Folder,
	weld: Weld,
	parts: { BasePart },
	from: CFrame?, -- Torso space: where it comes from
	axis: Vector3?, -- what it turns about on the way
	t: number, -- seconds since it came
	aura: SoulKit.Worn?, -- the staff's sand and ribbons move here too
}

local TRAVEL = 0.24 -- seconds from the hand to the back
local HALF = 0.2 -- half of a weapon's thickness
local HIGH = Vector3.new(0, 0.15, 0) -- the middle of the back

local worn: { [Model]: Worn } = setmetatable({}, { __mode = "k" }) :: any
local ways: { [Model]: Vector2 } = setmetatable({}, { __mode = "k" }) :: any -- how far each one gave way last frame

-- In Torso space, +Y is the blade: flat on the back, the hilt over the right shoulder. A staff stands the other way up,
-- its head over that shoulder, its front to whoever walks behind.
local STAFF = Vector3.new(0.545, 0.839, 0)
local function mount(id: string): CFrame
	if (WeaponGuard.butt(id) or 0) > 2 then
		return CFrame.fromMatrix(
			Vector3.new(-0.38, 0.32, 0.54 + HALF),
			STAFF:Cross(-Vector3.zAxis),
			STAFF,
			-Vector3.zAxis
		)
	end
	local reach = WeaponAnims.SETS[id].length or 4
	local flat = Vector3.zAxis -- the broad side lies on the back
	local steep = math.acos(math.clamp(3.3 / reach, 0.45, 0.82))
	local blade = Vector3.new(-math.sin(steep), -math.cos(steep), 0)
	local down = math.max(reach * 0.42, reach - 3.6)
	return CFrame.fromMatrix(HIGH + flat * (0.54 + HALF) - blade * down, blade:Cross(flat), blade, flat)
end

-- It gives way to the head and to legs that swing back: it moves off the back or its lower end tips out and settles
-- again, both too slowly to be seen as a jolt.
local TOP = CFrame.new(0, 1, 0.5)
local WAY_RATE = Vector2.new(3, 110) -- studs and degrees a second
local WAY_MOST = 34 -- degrees
function Back.at(char: Model, id: string, blocks: { WeaponGuard.Block }, dt: number): CFrame
	local at, points = mount(id), WeaponGuard.points(id)
	if not points then
		return at
	end
	local way = ways[char] or Vector2.zero
	local upper = { blocks[1], blocks[2] }
	local ease = math.exp(-0.7 * dt)
	local off, tip = way.X * ease, way.Y * ease
	local function placed(): CFrame
		return CFrame.new(0, 0, off) * TOP * CFrame.Angles(math.rad(-tip), 0, 0) * TOP:Inverse() * at
	end
	for _ = 1, 40 do
		local cf = placed()
		if not WeaponGuard.clear(cf, points, upper, nil, HALF) then
			off += 0.04
		elseif tip < WAY_MOST and not WeaponGuard.clear(cf, points, blocks, nil, HALF) then
			tip += 2
		else
			break
		end
	end
	off, tip = math.min(off, way.X + WAY_RATE.X * dt), math.min(tip, way.Y + WAY_RATE.Y * dt)
	ways[char] = Vector2.new(off, tip)
	return placed()
end

-- Between the hand and the back (`k` 0..1) it goes around the right shoulder, not through it.
-- `axis` is what the last frame of the same way returned.
function Back.between(hand: CFrame, back: CFrame, k: number, axis: Vector3?): (CFrame, Vector3)
	local s = k * k * (3 - 2 * k)
	local turn, about = WeaponGuard.sweep(hand, back, s, axis)
	local at = hand.Position:Lerp(back.Position, s) + Vector3.new(0.9, 0.5, 0.5) * math.sin(math.pi * s)
	return CFrame.new(at) * turn, about
end

local function dress(char: Model, id: string, torso: BasePart): Worn?
	if not WeaponModels.ready(id) then
		task.spawn(WeaponModels.load, id) -- it is there a moment later
		return nil
	end
	local folder = Instance.new("Folder")
	folder.Name = "BackWeapon"
	local root = Instance.new("Part")
	root.Size, root.Transparency = Vector3.one * 0.2, 1
	root.CanCollide, root.CanQuery, root.CanTouch, root.Massless = false, false, false, true
	root.CFrame = torso.CFrame
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1 = torso, root
	weld.Parent = root
	root.Parent = folder
	local model = WeaponModels.attach(id, root, CFrame.new(), folder)
	local parts: { BasePart } = {}
	local pieces: { Instance } = if model then model:GetChildren() else {}
	for _, part in pieces do
		if part:IsA("BasePart") then
			table.insert(parts, part)
		end
	end
	folder.Parent = char
	local new: Worn = { id = id, folder = folder, weld = weld, parts = parts, t = 0 }
	if model and id == SandKit.ID then
		new.aura = SandKit.wear(model, root)
	end
	return new
end

-- One frame of the copy: `id` is the weapon to wear (nil: none), `from` where it was held, as it leaves the hand,
-- `poseOf` says where a weapon that lies there (Torso space) and its owner are. True
-- in the frame in which it is put there from the hand.
function Back.step(
	char: Model,
	id: string?,
	blocks: () -> { WeaponGuard.Block },
	dt: number,
	near: boolean,
	from: CFrame?,
	poseOf: (CFrame) -> SoulKit.Pose
): boolean
	local last: Worn? = worn[char]
	if last and (last.id ~= id or not last.folder.Parent) then
		last.folder:Destroy()
		worn[char] = nil
	end
	if not id then
		return false
	end
	local fresh = not worn[char]
	if fresh then
		local torso = char:FindFirstChild("Torso")
		if not (torso and torso:IsA("BasePart")) then
			return false
		end
		local new = dress(char, id, torso)
		if not new then
			return false
		end
		new.from = from
		worn[char] = new
	end
	local now = worn[char]
	now.t += dt
	local at = Back.at(char, id, blocks(), dt)
	local held = now.from
	if held and now.t < TRAVEL then
		at, now.axis = Back.between(held, at, now.t / TRAVEL, now.axis)
	end
	local solid = WeaponGuard.solid(id)
	if solid and now.t < TRAVEL * 2 then -- on its way it goes round the body
		at = WeaponGuard.out(at, solid, blocks())
	end
	now.weld.C0 = at
	for _, part in now.parts do
		part.LocalTransparencyModifier = if near then 1 else 0
	end
	if now.aura then
		now.aura.step(dt, 0, 0, poseOf(at))
	end
	return fresh and from ~= nil
end

return Back
