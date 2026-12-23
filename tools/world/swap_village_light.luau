--!strict
-- Light village meshes (gameee #71): swaps the village kit meshes in place for the light build of
-- tools/blender_village_kit.py (VILLAGE_LIGHT=1; assets VillageHousesLight 120785826982079 and VillageTerraceLight
-- 132625007757081). Only the mesh changes: ApplyMesh keeps each part's Size, CFrame, look, collision flags, tags and
-- children, and the source is made with the part's own fidelities. The 30 kit meshes the light build left as they were
-- are not listed. All sources load before the first part changes, so a failed load changes nothing.
-- MODE = "Revert" puts the old meshes back. Run through Studio MCP execute_luau in Edit, with Studio signed in.
-- ServerStorage.VillageKitRaw keeps the full meshes: run this again after a rebuild from it.

local MODE = "Apply" -- "Apply" or "Revert"

local AssetService = game:GetService("AssetService")
local SS = game:GetService("ServerStorage")

local HUB = (workspace :: any).Map.SpawnHub
local WORLD = (workspace :: any).Map.OpenWorld
local ROOTS: { Instance } = { HUB.Houses, HUB.Terraces, WORLD.KitDress, SS:WaitForChild("HubHeroKit") }

-- full mesh id -> light mesh id
local LIGHT: { [string]: string } = {
	["70920264860358"] = "86205502069236", -- Fence12_Timber
	["77910922685474"] = "91144135806767", -- Fence12_Wood
	["73094391166173"] = "133249409281906", -- Footbridge_Iron
	["72364109545298"] = "73007553348506", -- Footbridge_Paving
	["85012822476039"] = "84311693762058", -- Footbridge_Stone
	["95952943796664"] = "77644806361017", -- Footbridge_Timber
	["118297398520550"] = "103225394174186", -- Gate_DarkStone
	["75801448843104"] = "126317055025014", -- Gate_Iron
	["101882395242473"] = "100005948603379", -- Gate_Timber
	["123778633137917"] = "92943425648111", -- HouseA_Brick
	["109728613222658"] = "93353186591219", -- HouseA_DarkStone
	["124510733689972"] = "70370540869769", -- HouseA_Iron
	["76700907756323"] = "118685049272262", -- HouseA_Plaster
	["114515695962945"] = "109912009497509", -- HouseA_Roof
	["115018256037105"] = "90503926100904", -- HouseA_Stone
	["86211374483111"] = "99156768536250", -- HouseA_Timber
	["133042550482650"] = "121391711409183", -- HouseA_Wood
	["132355819284554"] = "79340047899489", -- HouseB_Brick
	["86332462437086"] = "121239025756066", -- HouseB_DarkStone
	["93172474296830"] = "97522058897245", -- HouseB_Iron
	["109846593946140"] = "84095479050149", -- HouseB_Plaster
	["102719743667909"] = "100414262829438", -- HouseB_RoofRed
	["123425380603685"] = "131278500910722", -- HouseB_Stone
	["132908634311865"] = "107037728275314", -- HouseB_Timber
	["104655602685133"] = "108849480781534", -- HouseB_Wood
	["78174064305801"] = "139983285705207", -- HouseC_DarkStone
	["120863327038742"] = "135707173325402", -- HouseC_Iron
	["80763039482997"] = "136254916265176", -- HouseC_Plaster
	["101312250906374"] = "134696768774830", -- HouseC_Stone
	["117294153269475"] = "82042125401245", -- HouseC_Thatch
	["75067105619041"] = "136641577501306", -- HouseC_Timber
	["100650175001352"] = "128127505324912", -- HouseC_Wood
	["92954371788446"] = "88877245670805", -- HouseD_Bark
	["126565300396761"] = "81389021074365", -- HouseD_DarkStone
	["94121086170403"] = "129291902400464", -- HouseD_Iron
	["135310008263120"] = "88547811925648", -- HouseD_Plaster
	["94687553466748"] = "110588485967568", -- HouseD_RoofBlue
	["104572790809254"] = "130693869549429", -- HouseD_Stone
	["88136709280772"] = "84423791560708", -- HouseD_Timber
	["89358680316223"] = "100870954145048", -- HouseD_Wood
	["103118051878472"] = "70664106793912", -- StairWall16_DarkStone
	["110213342778595"] = "128924244963194", -- StairWall16_Iron
	["128173459762254"] = "120208459344808", -- StairWall16_Moss
	["94402633299599"] = "79873030404268", -- StairWall16_Paving
	["121194599116996"] = "115448316804847", -- StairWall16_Stone
	["78097796523350"] = "95931090180392", -- StairWall8_DarkStone
	["125565486035937"] = "85253000739855", -- StairWall8_Iron
	["103223683817243"] = "75381682970439", -- StairWall8_Moss
	["76807731549010"] = "107431252863302", -- StairWall8_Paving
	["75698229874926"] = "126902096499028", -- StairWall8_Stone
	["127716018607919"] = "77136060375292", -- TowerA_DarkStone
	["140021019173414"] = "88485697206324", -- TowerA_Iron
	["80051580531769"] = "131925225456420", -- TowerA_Roof
	["91071397137692"] = "74392056631420", -- TowerA_Stone
	["95522989562585"] = "113141159037977", -- TowerA_Timber
	["140023418267142"] = "126926133362845", -- TowerB_DarkStone
	["105773387631255"] = "97624063019363", -- TowerB_Iron
	["122935581908540"] = "127609359918903", -- TowerB_RoofBlue
	["100343874065203"] = "130650055486538", -- TowerB_Stone
	["124545745837509"] = "70936290629287", -- TowerB_Timber
	["78008616028194"] = "119522131591116", -- TowerB_Wood
	["138181486906923"] = "135889252840880", -- WallInner16_DarkStone
	["128458338371422"] = "123663545909523", -- WallInner16_Iron
	["120089772746617"] = "84728171339810", -- WallInner16_Moss
	["124024832740255"] = "105370817382530", -- WallInner16_Paving
	["95477762848053"] = "125551456203491", -- WallInner16_Stone
	["85942145386563"] = "94380148192129", -- WallInner8_DarkStone
	["100407329743206"] = "137827965201645", -- WallInner8_Iron
	["111079407512662"] = "130208765066345", -- WallInner8_Moss
	["132931032680586"] = "86502102757441", -- WallInner8_Paving
	["138759819677312"] = "132500156536259", -- WallInner8_Stone
	["102935315987875"] = "99210269700899", -- WallOuter16_DarkStone
	["100074675488554"] = "82204469609956", -- WallOuter16_Iron
	["139767041724288"] = "129896350884775", -- WallOuter16_Moss
	["129935021946406"] = "134496122169644", -- WallOuter16_Paving
	["109767426583916"] = "120760035678150", -- WallOuter16_Stone
	["84434352218675"] = "132056302381917", -- WallOuter8_Bark
	["90864889135518"] = "114887810819366", -- WallOuter8_DarkStone
	["118655239430035"] = "133596463852825", -- WallOuter8_Iron
	["77526097740497"] = "74200881150636", -- WallOuter8_Moss
	["129910437105123"] = "139484738536960", -- WallOuter8_Paving
	["78209840678644"] = "109344256136341", -- WallOuter8_Stone
	["128748212749832"] = "96025690104028", -- WallStraight16_Bark
	["125205237495621"] = "130630272251031", -- WallStraight16_DarkStone
	["121696965860286"] = "130535629518406", -- WallStraight16_Iron
	["71464038478168"] = "70725904328720", -- WallStraight16_Moss
	["138363518776480"] = "110801626382080", -- WallStraight16_Paving
	["73528048199822"] = "79758401703865", -- WallStraight16_Stone
	["127492932791652"] = "138903308458639", -- WallStraight8_DarkStone
	["122541702458053"] = "134205193699835", -- WallStraight8_Iron
	["130173997159132"] = "135625070496559", -- WallStraight8_Moss
	["108850136913258"] = "88805554642634", -- WallStraight8_Paving
	["84226760037191"] = "91435600606729", -- WallStraight8_Stone
}

for _, area in { HUB, WORLD } do
	assert(area:GetAttribute("Owner") == "jackon-jn", `swap_village_light: {area.Name} belongs to someone else`)
end

local map: { [string]: string } = {}
for full, light in LIGHT do
	if MODE == "Revert" then
		map[light] = full
	else
		map[full] = light
	end
end

type Job = { part: MeshPart, key: string }
local jobs: { Job } = {}
local sources: { [string]: MeshPart } = {}
local waiting, failed = 0, {}
for _, root in ROOTS do
	for _, d in root:GetDescendants() do
		local id = if d:IsA("MeshPart") then map[string.match(d.MeshId, "%d+") or ""] else nil
		if not id then
			continue
		end
		local part = d :: MeshPart
		local options = {
			CollisionFidelity = part.CollisionFidelity,
			RenderFidelity = part.RenderFidelity,
			FluidFidelity = part.FluidFidelity,
		}
		local key = `{id} {options.CollisionFidelity.Name} {options.RenderFidelity.Name} {options.FluidFidelity.Name}`
		table.insert(jobs, { part = part, key = key })
		if sources[key] then
			continue
		end
		sources[key] = part -- holds the place until the load below replaces it
		waiting += 1
		task.spawn(function()
			local ok, made = pcall(function()
				return AssetService:CreateMeshPartAsync(Content.fromUri("rbxassetid://" .. id), options)
			end)
			if ok then
				sources[key] = made
			else
				table.insert(failed, `{key}: {made}`)
			end
			waiting -= 1
		end)
	end
end
while waiting > 0 do
	task.wait()
end
assert(#failed == 0, `swap_village_light: nothing changed, {#failed} meshes did not load: {table.concat(failed, "; ")}`)

local resized = 0
for i, job in jobs do
	local size = job.part.Size
	job.part:ApplyMesh(sources[job.key])
	if not job.part.Size:FuzzyEq(size, 1e-3) then
		job.part.Size = size
		resized += 1
	end
	if i % 200 == 0 then
		task.wait()
	end
end
return `{MODE}: {#jobs} parts swapped, {resized} sizes put back`
