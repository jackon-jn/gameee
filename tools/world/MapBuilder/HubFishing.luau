--!strict
-- The fishing corner at the foot of the pond dock: a canvas fish stall with the fishmonger's post (`FishMerchant`) and
-- a cooking fire with a pot (`CookingFire`). World coordinates: the grass here lies at y 12, so HubAll and its lift do
-- not run it. Builds Workspace.Map.SpawnHub.FishingCorner.
local P = require(script.Parent.HubParts)
local V3 = Vector3.new

local GROUND = 12
local STALL = P.cf(246, GROUND, 417, 0) -- its front faces the path to the dock
local FIRE = P.cf(247, GROUND, 382, 0)

local function stall(Kit: any, f: Instance)
	local m = Kit.model(f, "FishStall")
	local function rel(name: string, off: Vector3, size: Vector3, look: string, collide: boolean?): Part
		return P.rel(Kit, m, name, STALL, off, size, look, collide)
	end
	P.counter(Kit, m, STALL * CFrame.new(0, 0, -2.5), 12, 2.4, 3.4, "Wood")
	for _, x in { -6.6, 6.6 } do
		rel("Post", V3(x, 4.6, -3.4), V3(0.7, 9.2, 0.7), "Timber")
		rel("Post", V3(x, 5.6, 4), V3(0.7, 11.2, 0.7), "Timber")
	end
	-- the canvas slopes to the front in strips of two colours
	for k = 0, 6 do
		local strip = rel("Canvas", V3(), V3(2.1, 0.25, 10), if k % 2 == 0 then "ClothBlue" else "Canvas", false)
		strip.CFrame = STALL * CFrame.new(-6.3 + k * 2.1, 10.1, 0) * CFrame.Angles(-math.rad(14), 0, 0)
	end
	local sign = rel("Sign", V3(0, 7.6, -5), V3(7, 1.5, 0.35), "Wood", false)
	P.signText(sign, "Fresh Fish")
	-- fish laid out on the counter, two baskets and a line of drying fish at the back
	for k = 1, 6 do
		local fish = rel("ShownFish", V3(), V3(0.55, 0.3, 1.5), "Iron", false)
		fish.CFrame = STALL * CFrame.new(-5.6 + k * 1.6, 3.6, -2.6) * CFrame.Angles(0, math.rad(12 * (k % 3 - 1)), 0)
		fish.Color = Color3.fromHSV(0.52 + 0.02 * (k % 3), 0.28, 0.72)
	end
	rel("DryingLine", V3(0, 7.4, 3.8), V3(13, 0.12, 0.12), "Canvas", false)
	for k = 1, 5 do
		rel("DryingFish", V3(-6 + k * 2, 6.5, 3.8), V3(0.7, 1.7, 0.25), "Bark", false)
	end
	P.barrel(Kit, m, STALL * CFrame.new(8.6, 0, -2), 3, 2.4)
	P.crate(Kit, m, STALL * CFrame.new(-8.8, 0, -2) * CFrame.Angles(0, 0.3, 0), 2.4)
	P.lantern(Kit, m, (STALL * CFrame.new(5.4, 7.6, -3.4)).Position, 26)

	local post = rel("FishmongerPost", V3(0, 3, 1), V3(1, 6, 1), "Wood", false)
	post.Transparency = 1
	post.CastShadow = false
	Kit.tag(post, "FishMerchant")
end

local function fire(Kit: any, f: Instance)
	local m = Kit.model(f, "CookingFire")
	for k = 0, 7 do
		local turn = FIRE * CFrame.Angles(0, math.rad(k * 45), 0)
		P.rel(Kit, m, "RingStone", turn, V3(0, 0.35, -2.3), V3(1.5, 0.9, 1), "Stone")
	end
	for k = 0, 2 do
		local turn = FIRE * CFrame.Angles(0, math.rad(k * 60), 0)
		P.rel(Kit, m, "Log", turn, V3(0, 0.4, 0), V3(0.55, 0.55, 3.2), "Bark", false)
	end
	local ember = P.rel(Kit, m, "Embers", FIRE, V3(0, 0.6, 0), V3(1.8, 0.3, 1.8), "Lava", false)
	P.fire(ember, 4)
	Kit.light(ember, Color3.fromRGB(255, 150, 70), 24, 1.3)
	-- two forked posts and a bar carry the pot
	for _, x in { -3, 3 } do
		P.rel(Kit, m, "PotPost", FIRE, V3(x, 2.6, 0), V3(0.45, 5.2, 0.45), "Timber")
	end
	P.rel(Kit, m, "PotBar", FIRE, V3(0, 5.1, 0), V3(6.8, 0.35, 0.35), "Timber", false)
	P.rel(Kit, m, "PotHook", FIRE, V3(0, 4.5, 0), V3(0.15, 1.2, 0.15), "Iron", false)
	Kit.column(m, "Pot", (FIRE * CFrame.new(0, 2.5, 0)).Position, 1.5, 2.3, "Iron")
	for _, a in { 60, 180, 300 } do
		local seat = FIRE * CFrame.Angles(0, math.rad(a), 0)
		P.rel(Kit, m, "LogSeat", seat, V3(0, 0.7, -6.5), V3(4.6, 1.4, 1.5), "Bark")
	end
	Kit.tag(ember, "CookingFire")
end

return function(Kit: any): string
	local f = P.section(Kit, "FishingCorner")
	stall(Kit, f)
	fire(Kit, f)
	return `FishingCorner {P.countParts(f)} parts`
end
