--!strict
-- What tells the villages' four peoples apart at a distance: size and outline first, then one piece in the village's
-- colour and something in the hand. A handful of plain parts on the townsfolk figure, no textures.
export type Add = (
	on: BasePart,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	material: Enum.Material,
	class: string?
) -> BasePart

export type Body = { scale: number, hover: number? }

local WOOD = Color3.fromRGB(112, 84, 56)
local IRON = Color3.fromRGB(70, 72, 78)
local STRAW = Color3.fromRGB(206, 176, 106)
local WICKER = Color3.fromRGB(150, 112, 68)
local FLOUR = Color3.fromRGB(222, 214, 198)
local HIDE = Color3.fromRGB(104, 72, 48)
local ROPE = Color3.fromRGB(170, 148, 108)
local LEAF = Color3.fromRGB(96, 128, 74)
local FUR = { Color3.fromRGB(184, 96, 48), Color3.fromRGB(168, 148, 126), Color3.fromRGB(92, 68, 52) } -- fox, hare, bear

local v3, at, turn = Vector3.new, CFrame.new, CFrame.Angles

local Kin = {}

-- ±6% so no two of a village stand alike.
local function jitter(i: number): number
	return 1 + ((i * 7) % 13 - 6) / 100
end

function Kin.body(race: string, i: number): Body
	if race == "elves and fairies" then
		if i > 4 then
			return { scale = 0.6 * jitter(i), hover = 1.6 } -- the two fairies
		end
		return { scale = 1.12 * jitter(i) }
	end
	return { scale = (if race == "dwarves" then 0.76 else 1) * jitter(i) }
end

local function round(part: BasePart, shape: Enum.PartType)
	if part:IsA("Part") then
		part.Shape = shape
	end
end

-- What each people carries in the right hand, so they read apart from afar. Two things per people.
local CARRY: { [string]: { (add: Add, hand: BasePart) -> () } } = {
	humans = {
		function(add, hand) -- basket
			round(
				add(hand, v3(0.6, 1, 1), at(0, -1.35, 0) * turn(0, 0, math.pi / 2), WICKER, Enum.Material.Wood),
				Enum.PartType.Cylinder
			)
			add(hand, v3(0.12, 0.5, 0.8), at(0, -0.95, 0), WICKER, Enum.Material.Wood)
		end,
		function(add, hand) -- broom
			add(hand, v3(0.18, 3.4, 0.18), at(0, -0.9, -0.55), WOOD, Enum.Material.Wood)
			add(hand, v3(0.7, 0.9, 0.3), at(0, -2.7, -0.55), STRAW, Enum.Material.Fabric)
		end,
	},
	dwarves = {
		function(add, hand) -- hammer
			add(hand, v3(0.18, 0.18, 1.5), at(0, -0.95, -0.55), WOOD, Enum.Material.Wood)
			add(hand, v3(0.4, 0.8, 0.45), at(0, -0.95, -1.3), IRON, Enum.Material.Metal)
		end,
		function(add, hand) -- tongs
			for side = -1, 1, 2 do
				add(
					hand,
					v3(0.12, 0.12, 2),
					at(side * 0.12, -0.95, -0.85) * turn(0, side * 0.09, 0),
					IRON,
					Enum.Material.Metal
				)
			end
		end,
	},
	beastfolk = {
		function(add, hand) -- net
			local net = add(hand, v3(0.15, 1.5, 1.3), at(0.1, -1.3, 0) * turn(0.15, 0, 0.1), ROPE, Enum.Material.Fabric)
			net.Transparency = 0.45
		end,
		function(add, hand) -- a coil of rope
			round(add(hand, v3(0.35, 1.3, 1.3), at(0.15, -1.3, 0), ROPE, Enum.Material.Fabric), Enum.PartType.Cylinder)
			add(hand, v3(0.18, 0.7, 0.18), at(0.15, -2.1, 0.3), ROPE, Enum.Material.Fabric)
		end,
	},
	["elves and fairies"] = {
		function(add, hand) -- herbs
			add(hand, v3(0.16, 0.9, 0.16), at(0, -1.2, -0.3), WOOD, Enum.Material.Wood)
			round(add(hand, v3(0.8, 0.8, 0.8), at(0, -0.6, -0.3), LEAF, Enum.Material.Grass), Enum.PartType.Ball)
		end,
		function(add, hand) -- lantern
			add(hand, v3(0.55, 0.14, 0.55), at(0, -1.15, -0.2), IRON, Enum.Material.Metal)
			local glass = add(hand, v3(0.45, 0.6, 0.45), at(0, -1.52, -0.2), FLOUR, Enum.Material.Glass)
			glass.Transparency = 0.3
			add(hand, v3(0.55, 0.14, 0.55), at(0, -1.89, -0.2), IRON, Enum.Material.Metal)
		end,
	},
}

local function human(add: Add, torso: BasePart, head: BasePart, accent: Color3, i: number)
	if i % 2 == 0 then -- a straw hat
		round(
			add(head, v3(0.16, 2.4, 2.4), at(0, 0.62, 0) * turn(0, 0, math.pi / 2), STRAW, Enum.Material.Fabric),
			Enum.PartType.Cylinder
		)
		round(
			add(head, v3(0.5, 1.3, 1.3), at(0, 0.9, 0) * turn(0, 0, math.pi / 2), STRAW, Enum.Material.Fabric),
			Enum.PartType.Cylinder
		)
	end
	add(torso, v3(1.5, 0.35, 1.2), at(0, 0.9, 0), accent, Enum.Material.Fabric) -- the scarf
	if i % 3 ~= 0 then
		add(torso, v3(1.4, 2, 0.1), at(0, -0.75, -0.6), FLOUR, Enum.Material.Fabric) -- the apron
	end
end

local function elf(add: Add, torso: BasePart, head: BasePart, skin: Color3, accent: Color3, fairy: boolean)
	for side = -1, 1, 2 do
		local ear = add(
			head,
			v3(0.14, 0.3, 0.9),
			at(side * 0.68, 0.22, 0.15) * turn(0.5, side * 0.45, 0),
			skin,
			Enum.Material.SmoothPlastic,
			"WedgePart"
		)
		ear.CastShadow = false
	end
	if fairy then
		for side = -1, 1, 2 do
			local wing = add(
				torso,
				v3(1.7, 2.4, 0.06),
				at(side * 1.1, 0.7, 0.75) * turn(0, side * -0.4, side * -0.5),
				accent,
				Enum.Material.Glass
			)
			wing.Transparency = 0.45
		end
	else
		add(torso, v3(2.1, 2.2, 0.2), at(0, -1.55, 0.62) * turn(-0.08, 0, 0), accent, Enum.Material.Fabric) -- the long coat's tail
	end
end

local function dwarf(add: Add, torso: BasePart, head: BasePart, hair: Color3, accent: Color3)
	add(torso, v3(2.8, 0.7, 1.35), at(0, 0.7, 0), HIDE, Enum.Material.Leather) -- broad shoulders
	add(torso, v3(1.7, 2.1, 0.14), at(0, -0.8, -0.66), HIDE, Enum.Material.Leather) -- the apron
	add(head, v3(1.3, 1.2, 0.45), at(0, -0.65, -0.62), hair, Enum.Material.Fabric) -- the beard
	add(head, v3(0.7, 0.8, 0.35), at(0, -1.5, -0.66), hair, Enum.Material.Fabric)
	add(head, v3(1.45, 0.45, 1.45), at(0, 0.72, 0), accent, Enum.Material.Fabric) -- the cap
end

local function beast(add: Add, torso: BasePart, head: BasePart, accent: Color3, i: number)
	local animal = i % 3 + 1
	local fur, cloth = FUR[animal], Enum.Material.Fabric
	for side = -1, 1, 2 do
		if animal == 1 then -- fox: tall points
			add(
				head,
				v3(0.2, 0.85, 0.5),
				at(side * 0.45, 1.05, 0) * turn(0, side * math.pi / 2, 0),
				fur,
				cloth,
				"WedgePart"
			)
		elseif animal == 2 then -- hare: long and leaning out
			add(head, v3(0.34, 1.7, 0.2), at(side * 0.42, 1.45, 0.1) * turn(0, 0, side * -0.18), fur, cloth)
		else -- bear: round
			round(add(head, v3(0.62, 0.62, 0.62), at(side * 0.55, 0.78, 0), fur, cloth), Enum.PartType.Ball)
		end
	end
	if animal == 1 then
		add(torso, v3(0.6, 0.6, 2), at(0, -1.1, 1.3) * turn(-0.4, 0, 0), fur, cloth)
		add(torso, v3(0.5, 0.5, 0.6), at(0, -0.6, 2.35) * turn(-0.4, 0, 0), FLOUR, cloth)
	else
		local size = if animal == 2 then 0.8 else 0.55
		round(
			add(torso, v3(size, size, size), at(0, -0.95, 0.75), if animal == 2 then FLOUR else fur, cloth),
			Enum.PartType.Ball
		)
	end
	add(torso, v3(2.5, 0.28, 0.2), at(0, 0, -0.58) * turn(0, 0, 0.75), ROPE, cloth) -- the rope across the chest
	add(torso, v3(2.12, 0.3, 1.14), at(0, -0.5, 0), accent, cloth) -- the sash
end

-- Adds the people's shapes to a figure already dressed. `add` welds one part on.
function Kin.dress(add: Add, model: Model, race: string, i: number, skin: Color3, hair: Color3, accent: Color3)
	local torso, head = model:FindFirstChild("Torso"), model:FindFirstChild("Head")
	local hand = model:FindFirstChild("Right Arm")
	if not torso or not torso:IsA("BasePart") or not head or not head:IsA("BasePart") then
		return
	end
	if race == "dwarves" then
		dwarf(add, torso, head, hair, accent)
	elseif race == "beastfolk" then
		beast(add, torso, head, accent, i)
	elseif race == "elves and fairies" then
		elf(add, torso, head, skin, accent, Kin.body(race, i).hover ~= nil)
	else
		human(add, torso, head, accent, i)
	end
	local carried = CARRY[race]
	if hand and hand:IsA("BasePart") and carried and Kin.body(race, i).hover == nil then -- fairies carry nothing
		carried[i % 2 + 1](add, hand)
	end
end

return Kin
