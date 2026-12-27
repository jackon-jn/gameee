--!strict
-- One lighthouse for every coast (WorldCoast, WorldDeep): a stepped rock foot, a tower that narrows in painted bands,
-- a railed gallery, a lamp room and a pointed slate cap. Flat colours in three values, no photo texture and no gold.
-- `at` is the lowest ground under it (the door is on its +Z side), `tall` the height of the tower's shaft. `near`: a
-- second model for the pieces nobody sees from afar (rails, posts, slits, door), where `model` itself is always loaded.
local rgb = Color3.fromRGB
local PLASTER, BAND, STONE, SLATE, IRON =
	rgb(214, 204, 186), rgb(150, 78, 64), rgb(92, 94, 104), rgb(72, 80, 104), rgb(52, 50, 56)
local LIGHT_RANGE = 28

return function(Kit: any, model: Model, at: CFrame, tall: number, near: Model?)
	local CapitalParts = (require :: any)(script.Parent.CapitalParts)
	local glow: Color3 = Kit.shared("GlowConfig").NIGHT_LAMP
	local function put(p: BasePart, name: string, size: Vector3, cf: CFrame, color: Color3, hit: boolean)
		p.Name, p.Size, p.CFrame, p.Color, p.Anchored = name, size, cf, color, true
		p.Material, p.CanCollide, p.CanTouch, p.CanQuery = Enum.Material.SmoothPlastic, hit, false, hit
		p.CastShadow = size.Magnitude > 10 and math.min(size.X, size.Y, size.Z) > 1.5
		p.Parent = if near and size.Magnitude < 10 then near else model
		return p
	end
	local function block(name: string, size: Vector3, cf: CFrame, color: Color3, hit: boolean?)
		return put(Instance.new("Part"), name, size, cf, color, hit == true)
	end
	local function drum(name: string, y: number, high: number, wide: number, color: Color3, hit: boolean?)
		local p = Instance.new("Part")
		p.Shape = Enum.PartType.Cylinder
		local cf = at * CFrame.new(0, y + high / 2, 0) * CFrame.Angles(0, 0, math.pi / 2)
		return put(p, name, Vector3.new(high, wide, wide), cf, color, hit == true)
	end

	-- the foot: two square steps an eighth of a turn apart, so the outline is eight-sided
	block("Plinth", Vector3.new(26, 8, 26), at * CFrame.new(0, 2, 0), STONE, true)
	block("Plinth", Vector3.new(25, 6, 25), at * CFrame.new(0, 1.4, 0) * CFrame.Angles(0, math.pi / 4, 0), STONE, true)
	drum("PlinthRim", 5.6, 1.2, 21, rgb(126, 126, 132), true)
	local BANDS = 5
	for i = 1, BANDS do
		local y, wide = 6 + (i - 1) * tall / BANDS, 17 - i * 1.1
		drum("Tower", y, tall / BANDS, wide, if i % 2 == 1 then PLASTER else BAND, true)
		drum("Band", y - 0.5, 1, wide + 1.3, STONE)
		if i < BANDS then
			local side = at * CFrame.Angles(0, i * 2.2, 0) * CFrame.new(0, y + tall / BANDS * 0.55, wide / 2 - 0.1)
			block("Slit", Vector3.new(1.3, 3.6, 0.6), side, IRON)
		end
	end
	local face = at * CFrame.new(0, 6, 8.1)
	block("Door", Vector3.new(5, 8.4, 1), face * CFrame.new(0, 4.2, -0.2), STONE)
	block("Door", Vector3.new(3.4, 7, 1), face * CFrame.new(0, 3.5, 0.1), rgb(78, 56, 46))

	local top = 6 + tall
	drum("Gallery", top, 2, 15.5, STONE)
	drum("Gallery", top + 2, 0.8, 19, rgb(126, 126, 132))
	for i = 0, 7 do
		local post = at * CFrame.Angles(0, i * math.pi / 4, 0) * CFrame.new(0, 0, 9)
		block("Rail", Vector3.new(0.5, 3.4, 0.5), post * CFrame.new(0, top + 4.5, 0), IRON)
		block("Rail", Vector3.new(7.2, 0.4, 0.4), post * CFrame.Angles(0, 0, 0) * CFrame.new(0, top + 6, -0.6), IRON)
	end
	-- the lamp room: a dim cloth-coloured drum by day, lit at night, between four dark posts
	local lamp = drum("Lantern", top + 2.8, 8, 8, rgb(224, 190, 132))
	Kit.tag(lamp, "NightGlow", { GlowColor = glow })
	Kit.light(lamp, glow, LIGHT_RANGE, 2)
	for i = 0, 3 do
		local post = at * CFrame.Angles(0, i * math.pi / 2, 0) * CFrame.new(3.2, top + 6.8, 3.2)
		block("LanternPost", Vector3.new(0.8, 8.2, 0.8), post, IRON)
	end
	drum("Dome", top + 10.8, 1.2, 12.5, STONE)
	for _, p in CapitalParts.spire(model, "Dome", at * CFrame.new(0, top + 12, 0), 11, 13) do
		put(p, "Dome", p.Size, p.CFrame, SLATE, false)
	end
end
