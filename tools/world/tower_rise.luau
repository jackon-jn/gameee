--!strict
-- Book Tower rise (2026-12-20): the spawn tower loses its Sky Lift, grows to about twice its height and hides its top
-- in a bank of cloud, with the gold beacon beam rising out of the cloud top.
-- Lift: SkyLift goes to ServerStorage.MapArchive without its WellElevator tags (kept in a Tags attribute), since
-- WellElevator would also build a tagged lift it finds in ServerStorage.
-- Rise: six copies of the upper shaft stand on the drum; the crown, the floating pages and the beacon move up on top
-- of them. Nothing above the drum casts a shadow: the cloud hides it and does not cast one itself. The old crown's
-- hidden greybox parts move to the archive, so the tower's far copy (Ambience/Skyline) ends at the drum.
-- Clouds: a Model "CloudCrown" of opaque billows round the tower from just under the crown to above the spire (raised
-- from the drum top on 2026-12-21: low down it filled the spawn view as a white blob), tagged Skyline
-- itself so low graphics quality draws its own flat copy far away (SkylineFloating: no hill under that copy). It is
-- rebuilt each time the section runs.
-- Run through Studio MCP execute_luau in Edit:
--   return require(game.ServerStorage.WorldTools.tower_rise:Clone())
-- Each section sets an attribute on Workspace.Map.SpawnHub.LandmarkGreybox and is skipped once set; to rebuild the
-- cloud, clear RiseClouds and run with RUN = { "Clouds" }.

local CS = game:GetService("CollectionService")
local SS = game:GetService("ServerStorage")

local RUN = { "Lift", "Rise", "Clouds" }

local COPIES = 6 -- upper shaft copies stacked on the drum (450 studs each)
local OVERLAP = 2 -- studs each copy sinks into the one below, so no seam shows
local SINK = 6 -- studs the first copy sinks into the drum top
local SEED = 20261220
-- Neon draws each billow at its own colour, so the shading below is painted in: lit plastic this far up only took the
-- haze's blue-grey (Play captures 2026-12-20). At night the haze darkens Neon to a black mass like everything else.
local CLOUD_MATERIAL = Enum.Material.Neon
local SHADE = Color3.fromRGB(122, 128, 150) -- the shaded underside, blue-grey
local SUNLIT = Color3.fromRGB(250, 228, 188) -- the sunlit top, golden cream
local TINT = 0.07 -- random tone spread between billows, so overlapping ones still read apart

local map: any = (workspace :: any).Map
assert(map.SpawnHub:GetAttribute("Owner") == "jackon-jn", "SpawnHub is not ours to change")
local root: Instance = map.SpawnHub.LandmarkGreybox
local tower: Model = map.SpawnHub.LandmarkGreybox.TowerGreybox
local kit: Model = (tower :: any).Kit
local axis = Vector2.new(kit:GetPivot().X, kit:GetPivot().Z) -- the kit origin: the tower's centre line

local function archiveFolder(name: string, from: Instance): Folder
	local archive: Instance = SS:FindFirstChild("MapArchive") or Instance.new("Folder")
	archive.Name = "MapArchive"
	archive.Parent = SS
	local box = Instance.new("Folder")
	box.Name = name
	box:SetAttribute("From", from:GetFullName())
	box.Parent = archive
	return box
end

local function span(m: Model): (number, number)
	local cf, size = m:GetBoundingBox()
	return cf.Y - size.Y / 2, cf.Y + size.Y / 2
end

local function noShadow(inst: Instance)
	for _, p in inst:GetDescendants() do
		if p:IsA("BasePart") then
			p.CastShadow = false
		end
	end
end

local sections: { [string]: () -> string } = {}

function sections.Lift(): string
	local lift = tower:FindFirstChild("SkyLift")
	if not lift then
		return "lift: no SkyLift"
	end
	local stripped = 0
	for _, inst in { lift, table.unpack(lift:GetDescendants()) } do
		local tags = {}
		for _, tag in CS:GetTags(inst) do
			if tag == "WellElevator" or tag == "WellElevatorGate" then
				table.insert(tags, tag)
				CS:RemoveTag(inst, tag)
				stripped += 1
			end
		end
		if #tags > 0 then
			inst:SetAttribute("Tags", table.concat(tags, ","))
		end
	end
	lift.Parent = archiveFolder("BookTowerSkyLift", tower)
	return `lift: SkyLift archived, {stripped} tags kept in Tags attributes`
end

function sections.Rise(): string
	local shaft: Model = (kit :: any).LmTowerShaft3
	local _, drumTop = span((kit :: any).LmTowerDrum)
	local shaftBottom, shaftTop = span(shaft)
	local period = shaftTop - shaftBottom - OVERLAP
	local top = drumTop
	for i = 1, COPIES do
		local copy = shaft:Clone()
		copy.Name = `LmTowerShaftRise{i}`
		local bottom = drumTop - SINK + (i - 1) * period
		copy:PivotTo(shaft:GetPivot() + Vector3.yAxis * (bottom - shaftBottom))
		noShadow(copy)
		copy.Parent = kit
		top = bottom + shaftTop - shaftBottom
	end
	local rise = top - drumTop -- the crown keeps the overlap it had on the drum
	local moved = {}
	for _, inst in
		{ (kit :: any).LmTowerCrown, (kit :: any).LmTowerPages, (tower :: any).Beacon, (tower :: any).BeaconBeam }
	do
		inst:PivotTo(inst:GetPivot() + Vector3.yAxis * rise)
		noShadow(inst)
		if inst:IsA("BasePart") then
			inst.CastShadow = false
		end
		table.insert(moved, inst.Name)
	end
	local upper = {}
	for _, inst in (tower :: any).Impostor:GetChildren() do
		local y = if inst:IsA("BasePart") then inst.Position.Y elseif inst:IsA("Model") then inst:GetPivot().Y else nil
		if y and y > drumTop - 1 then
			table.insert(upper, inst)
		end
	end
	local box = archiveFolder("BookTowerCrownImpostor", (tower :: any).Impostor)
	for _, inst in upper do
		inst.Parent = box
	end
	local _, tip = span((kit :: any).LmTowerCrown)
	local names = table.concat(moved, ", ")
	return `rise: {COPIES} shaft copies from {math.round(drumTop)} to {math.round(top)}, up {math.round(rise)}: {names}; spire tip {math.round(
		tip
	)}; {#upper} crown greybox parts archived`
end

-- Opaque billows (blocks drawn as ellipsoids by a Sphere SpecialMesh, as the World Tree's crown lobes are): a column of
-- big round core billows round the centre line hides everything above the cloud base from every side and from below;
-- a shell of squashed billows gives a cumulus outline, a flat bank closes the underside and three ledges break the
-- column with layers sticking out sideways. Nothing floats loose: a lone ball reads as a ball, not as cloud. Colours run
-- from a blue-grey shaded underside to golden cream at the top; flat ledge bottoms sit in the shade.
function sections.Clouds(): string
	local old = tower:FindFirstChild("CloudCrown")
	if old then
		old:Destroy() -- the cloud is rebuilt, not stacked
	end
	local crownBottom, tip = span((kit :: any).LmTowerCrown)
	local rng = Random.new(SEED)
	local cloud = Instance.new("Model")
	cloud.Name = "CloudCrown"
	cloud.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local count = 0
	-- w across, h tall, turned to a random heading; tone is 0 (shaded underside) .. 1 (sunlit top)
	local function billow(x: number, y: number, z: number, w: number, h: number, tone: number)
		local tint = rng:NextNumber(-TINT, TINT)
		local t = math.clamp(tone + tint, 0, 1)
		local p = Instance.new("Part")
		p.Name = "Puff"
		p.Size = Vector3.new(w, h, w * rng:NextNumber(0.8, 1))
		p.CFrame = CFrame.new(axis.X + x, y, axis.Y + z) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0)
		p.Color = SHADE:Lerp(SUNLIT, t)
		p.Material = CLOUD_MATERIAL
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = false
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
		p.Parent = cloud
		count += 1
	end
	local base = crownBottom - 30 -- the shaft's top edge disappears into the cloud base; the crown and spire stay hidden
	local crest = tip + 380 -- the beam leaves the cloud a little above the beacon
	local function toneAt(y: number): number
		return 0.35 + 0.65 * math.clamp((y - base) / (crest - base), 0, 1) ^ 0.6
	end
	-- core: round billows on the centre line; with 280 between centres and 330 radius they cover 290 studs round it
	local y = base + 330
	while y < crest - 330 do
		local d = rng:NextNumber(640, 700)
		billow(rng:NextNumber(-30, 30), y, rng:NextNumber(-30, 30), d, d, toneAt(y))
		y += 280
	end
	billow(0, crest - 330, 0, 660, 660, 1)
	-- envelope radius at a height: wide in the body, a dome at the top
	local function envelope(h: number): number
		local t = (h - base) / (crest - base)
		local body = 470 + 60 * math.sin(h / 310) + 40 * math.sin(h / 137 + 1.3)
		if t > 0.8 then
			return body * math.sqrt(math.max(0, 1 - ((t - 0.8) / 0.2) ^ 2)) + 140
		end
		return body
	end
	-- shell: squashed billows ring by ring, rounder towards the top like cumulus heads
	y = base + 150
	while y < crest - 80 do
		local r = envelope(y)
		local n = math.max(5, math.round(2 * math.pi * r / 290))
		local turn = rng:NextNumber(0, 2 * math.pi)
		local round = 0.55 + 0.35 * (y - base) / (crest - base)
		for k = 1, n do
			local a = turn + (k + rng:NextNumber(-0.3, 0.3)) * 2 * math.pi / n
			local at = r * rng:NextNumber(0.72, 0.92)
			local w = rng:NextNumber(380, 560)
			billow(math.cos(a) * at, y + rng:NextNumber(-40, 40), math.sin(a) * at, w, w * round, toneAt(y))
		end
		y += 170
	end
	-- underside: a flat bank just round the tower, so the cloud has a flat shaded base and no balls hang under it
	for k = 1, 16 do
		local a = (k + rng:NextNumber(-0.4, 0.4)) * 2 * math.pi / 16
		local at = rng:NextNumber(180, 520)
		billow(math.cos(a) * at, base + rng:NextNumber(40, 90), math.sin(a) * at, rng:NextNumber(560, 760), 190, 0.1)
	end
	-- ledges: three flat layers sticking out of the column, each an arc of wide thin billows with a flat shaded bottom
	for _, ledge in { { 0.18, 0.45 }, { 0.42, 0.75 }, { 0.63, 0.55 } } do
		local ly = base + ledge[1] * (crest - base)
		local from = rng:NextNumber(0, 2 * math.pi)
		local arc = ledge[2] * 2 * math.pi
		local n = math.round(arc * 760 / 300)
		for k = 0, n - 1 do
			local a = from + arc * (k + rng:NextNumber(-0.25, 0.25)) / math.max(1, n - 1)
			local at = rng:NextNumber(560, 780)
			local w = rng:NextNumber(480, 680)
			billow(math.cos(a) * at, ly + rng:NextNumber(-20, 30), math.sin(a) * at, w, w * 0.34, toneAt(ly) - 0.25)
			billow(math.cos(a) * at * 0.92, ly + 80, math.sin(a) * at * 0.92, w * 0.62, w * 0.42, toneAt(ly) + 0.05)
		end
	end
	cloud:SetAttribute("SkylineFloating", true) -- its far copy gets no hill under it
	cloud.Parent = tower
	cloud:AddTag("Skyline")
	local _, size = cloud:GetBoundingBox()
	return `clouds: {count} billows from {math.round(base)} to {math.round(crest)}, {math.round(size.X)} wide`
end

local report = {}
for _, name in RUN do
	if root:GetAttribute("Rise" .. name) then
		table.insert(report, name .. ": already done")
		continue
	end
	table.insert(report, sections[name]())
	root:SetAttribute("Rise" .. name, true)
	task.wait()
end
game:GetService("ChangeHistoryService"):SetWaypoint("Book Tower rise")
return table.concat(report, "\n")
