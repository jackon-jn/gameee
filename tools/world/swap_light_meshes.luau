--!strict
-- Light meshes: swaps kit meshes in place for a lighter build of the same shapes. SET picks which:
--   village (gameee #71): tools/blender_village_kit.py with VILLAGE_LIGHT=1; assets VillageHousesLight 120785826982079 and
--     VillageTerraceLight 132625007757081. The 30 kit meshes the light build left as they were are not listed.
--   trees (gameee #148): tools/blender_light_trees.py; asset TreesLight 104079888232160.
--   phone (gameee #148), after village: VILLAGE_LIGHT=2 builds VillageHousesPhone 138564873857907, VillageTerracePhone
--     124291489371224, VillagePropsPhone 90738599311479 and VillageBuildingsPhone 75163095462032, plus the bushes and
--     grass tufts of tools/blender_light_trees.py, PlantsLight 114653795264344. The 51 meshes it did not make lighter are
--     not listed. Revert puts the village set's meshes back.
-- Only the mesh changes: ApplyMesh keeps each part's Size, CFrame, look, collision flags, tags and children, and the
-- source is made with the part's own fidelities. All sources load before the first part changes, so a failed load changes
-- nothing. MODE = "Revert" puts the old meshes back. Run through Studio MCP execute_luau in Edit, with Studio signed in.
-- The raw imports (VillageKitRaw, FoliageKitRaw, GameeeKitRaw) keep the full meshes: run this again after a rebuild from
-- them.

local SET = "trees" -- "village", "trees" or "phone"
local MODE = "Apply" -- "Apply" or "Revert"

local AssetService = game:GetService("AssetService")
local SS = game:GetService("ServerStorage")

local HUB = (workspace :: any).Map.SpawnHub
local WORLD = (workspace :: any).Map.OpenWorld
local VALE = (workspace :: any).Map.GoldenVale
local ROOTS: { [string]: { Instance } } = {
	village = { HUB.Houses, HUB.Terraces, WORLD.KitDress, SS:WaitForChild("HubHeroKit") },
	trees = { HUB, WORLD, VALE, SS:WaitForChild("GameeeKit"), SS:WaitForChild("FoliageKit") },
	phone = { HUB, WORLD, SS:WaitForChild("HubHeroKit"), SS:WaitForChild("GameeeKit") },
}

-- full mesh id -> light mesh id
local VILLAGE: { [string]: string } = {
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
local TREES: { [string]: string } = {
	["100463911373722"] = "126118556804381", -- Autumn_A_Bark
	["77740070352387"] = "113478513061540", -- Autumn_A_LeafAutumn
	["74637104015980"] = "89389057411305", -- DeadTree_A_Bark
	["75042118475767"] = "138004070945150", -- GnarledOak_A_Bark
	["121040207605443"] = "84889417290380", -- GnarledOak_A_Leaf
	["122329376775044"] = "89342442193788", -- GnarledOak_B_Bark
	["93139896251205"] = "84978254420618", -- GnarledOak_B_Leaf
	["125682996484916"] = "97280314172203", -- GoldenMaple_L_Bark
	["79134040855776"] = "129293445817400", -- GoldenMaple_L_GoldLeaf
	["127433047227616"] = "127012887375315", -- GoldenMaple_M_Bark
	["83653897541476"] = "119450120369577", -- GoldenMaple_M_GoldLeaf
	["114544409412524"] = "90948347089578", -- Oak_A_Bark
	["80085273909068"] = "95545889974202", -- Oak_A_Leaf
	["108971405881849"] = "116878041651210", -- Oak_A_LeafDark
	["89912574480156"] = "70866104150171", -- Oak_B_Bark
	["119616732909427"] = "75042315228815", -- Oak_B_Leaf
	["118133325829243"] = "76248180525498", -- Oak_B_LeafDark
	["97907114944406"] = "89283979426057", -- Oak_C_Bark
	["125255087122195"] = "92112492173653", -- Oak_C_Leaf
	["127206372777940"] = "72675856907880", -- Oak_C_LeafDark
	["121497705598918"] = "103671678004178", -- WindsweptPine_Bark
	["87218345934275"] = "131530065472364", -- WindsweptPine_Leaf
}
-- mesh id in the game after the village set -> phone mesh id
local PHONE: { [string]: string } = {
	["111384342964100"] = "122082254851801", -- AlchemyInt_Canvas
	["98440840733558"] = "137273119153445", -- AlchemyInt_Cloth
	["84170673112628"] = "136266650940262", -- AlchemyInt_DarkStone
	["136425063110489"] = "92860741036252", -- AlchemyInt_Glow
	["95739303895245"] = "131922552595592", -- AlchemyInt_Gold
	["119332968417928"] = "83073542062889", -- AlchemyInt_Iron
	["130428126703611"] = "99846451922694", -- AlchemyInt_Paper
	["128213651115187"] = "91731000142552", -- AlchemyInt_Path
	["120506175629105"] = "86391625412439", -- AlchemyInt_Paving
	["75775636602745"] = "98045161521454", -- AlchemyInt_Stone
	["99214874917989"] = "127663683924690", -- AlchemyInt_Timber
	["115052653026479"] = "117896202713095", -- AlchemyInt_Wood
	["136924401332299"] = "93207043765715", -- Alchemy_Bark
	["75455386636723"] = "129491912822443", -- Alchemy_DarkStone
	["119440339376239"] = "97095167748232", -- Alchemy_Glow
	["112718685496076"] = "74536556944918", -- Alchemy_Iron
	["107005476230553"] = "104281672676847", -- Alchemy_Paving
	["106247103621591"] = "104766256356469", -- Alchemy_Plaster
	["100325371068100"] = "134332296400679", -- Alchemy_RoofBlue
	["114226299359026"] = "97300859011766", -- Alchemy_Stone
	["103664888754489"] = "120011337976896", -- Alchemy_Timber
	["112032215960998"] = "76438962561912", -- Alchemy_Wood
	["99537448585438"] = "126370814615999", -- Barrel_Iron
	["126107491273162"] = "80491944445652", -- Barrel_Wood
	["129490192919623"] = "76991211920215", -- Bench_Timber
	["84499777437865"] = "109995084595410", -- Bench_Wood
	["111122856382008"] = "111535774094723", -- BlacksmithInt_Bark
	["97254769026225"] = "123502239963416", -- BlacksmithInt_Canvas
	["82251198109910"] = "78134763734928", -- BlacksmithInt_Cloth
	["130371102231014"] = "93345358457020", -- BlacksmithInt_Crystal
	["134323265114913"] = "99762827498155", -- BlacksmithInt_DarkStone
	["106438312863433"] = "106528117959945", -- BlacksmithInt_Glow
	["94228696435318"] = "135244816130098", -- BlacksmithInt_Gold
	["87441614242894"] = "138750610790362", -- BlacksmithInt_Iron
	["78671356743185"] = "125240948009158", -- BlacksmithInt_Paper
	["110730906159561"] = "77497549871941", -- BlacksmithInt_Paving
	["108047862119999"] = "138782053492376", -- BlacksmithInt_Rune
	["133235987519614"] = "87651423844965", -- BlacksmithInt_Stone
	["96602212132736"] = "134660199180650", -- BlacksmithInt_Timber
	["140223620817252"] = "77969174685000", -- BlacksmithInt_Wood
	["126308477176011"] = "138765403176107", -- Blacksmith_Brick
	["137684710572376"] = "90941453411107", -- Blacksmith_Cobble
	["71819629506286"] = "116131656709126", -- Blacksmith_DarkStone
	["91509692802430"] = "76372536113797", -- Blacksmith_Glow
	["127164182987653"] = "102639488144549", -- Blacksmith_Iron
	["104498450060742"] = "91915429979546", -- Blacksmith_Lava
	["77575138983528"] = "83954760966963", -- Blacksmith_Plaster
	["87497084753843"] = "92537034102570", -- Blacksmith_Roof
	["119409058537951"] = "140609140406940", -- Blacksmith_Stone
	["86995854544028"] = "96226328370554", -- Blacksmith_Timber
	["107663174508857"] = "87776600794719", -- Blacksmith_Wood
	["82906958148294"] = "120689766643114", -- Bush_A_Leaf
	["104971180483957"] = "94726662200366", -- Bush_A_LeafDark
	["74596181774162"] = "96031253558398", -- Cart_Iron
	["93603737673969"] = "91968758785401", -- Cart_Timber
	["78656827771434"] = "126180388278672", -- Cart_Wood
	["140291147268407"] = "103359576145048", -- Crate_Timber
	["117459048896809"] = "128631300168821", -- Crate_Wood
	["96030050624365"] = "137662563802480", -- Dummy_Wood
	["125543446225698"] = "115201936225485", -- Fence12_DarkStone
	["86205502069236"] = "71008055275375", -- Fence12_Timber
	["91144135806767"] = "74400961882526", -- Fence12_Wood
	["113318336005875"] = "121043985694783", -- Footbridge_DarkStone
	["117296666719849"] = "77266211189768", -- Footbridge_Glow
	["133249409281906"] = "83908180684287", -- Footbridge_Iron
	["73007553348506"] = "124938234761557", -- Footbridge_Paving
	["84311693762058"] = "97483487198485", -- Footbridge_Stone
	["77644806361017"] = "130206580184581", -- Footbridge_Timber
	["92594944427636"] = "115913015599742", -- Footbridge_Wood
	["103225394174186"] = "127680074822143", -- Gate_DarkStone
	["87744642732636"] = "108950055634898", -- Gate_Glow
	["126317055025014"] = "136697672979940", -- Gate_Iron
	["110069853238720"] = "98963231655122", -- Gate_Paving
	["132013748197176"] = "122032582850642", -- Gate_Stone
	["100005948603379"] = "121220057050674", -- Gate_Timber
	["124200941297051"] = "128721562993536", -- Gate_Wood
	["105339361050624"] = "90766376191535", -- GrassTuft_A_Grass
	["106056449540340"] = "84463946268074", -- GrassTuft_B_Grass
	["120931600674445"] = "86867086099751", -- GuildHallInt_ClothBlue
	["79220626535711"] = "120185228127523", -- GuildHallInt_DarkStone
	["117631527825048"] = "89209935208671", -- GuildHallInt_Glow
	["131599544554455"] = "106174335272280", -- GuildHallInt_Gold
	["110129233444406"] = "84971701223504", -- GuildHallInt_Iron
	["111219192761052"] = "100141304659231", -- GuildHallInt_Paving
	["76426796947577"] = "119673004846557", -- GuildHallInt_Roof
	["94071891982352"] = "104450920931009", -- GuildHallInt_Stone
	["125317040626186"] = "97407250033946", -- GuildHallInt_Timber
	["104859998173252"] = "138064904562446", -- GuildHallInt_Wood
	["134199647422534"] = "72556210381629", -- GuildHall_DarkStone
	["73634521021168"] = "76353272207295", -- GuildHall_Glow
	["123978423475208"] = "77368076111177", -- GuildHall_Gold
	["78919103485017"] = "73718368532900", -- GuildHall_Iron
	["118336293846746"] = "95342523877238", -- GuildHall_Paving
	["106516958583203"] = "111066559328228", -- GuildHall_Plaster
	["79575747472691"] = "80995962486139", -- GuildHall_Roof
	["129766222988806"] = "131773961185877", -- GuildHall_Rune
	["88985357444249"] = "106998210243535", -- GuildHall_Stone
	["89614610475860"] = "137226704151434", -- GuildHall_Timber
	["72724335402796"] = "116749648793330", -- GuildHall_Wood
	["92943425648111"] = "121191348871177", -- HouseA_Brick
	["93353186591219"] = "89416851658510", -- HouseA_DarkStone
	["108717142275304"] = "127433565383059", -- HouseA_Glow
	["70370540869769"] = "75989473315811", -- HouseA_Iron
	["118685049272262"] = "125917183023619", -- HouseA_Plaster
	["109912009497509"] = "136196046524511", -- HouseA_Roof
	["90503926100904"] = "104094167396467", -- HouseA_Stone
	["99156768536250"] = "99445893989146", -- HouseA_Timber
	["121391711409183"] = "92246800832529", -- HouseA_Wood
	["79340047899489"] = "122573441129133", -- HouseB_Brick
	["121239025756066"] = "86959575752499", -- HouseB_DarkStone
	["73253837063379"] = "100451475664932", -- HouseB_Glow
	["97522058897245"] = "80024227941391", -- HouseB_Iron
	["84095479050149"] = "130112766108386", -- HouseB_Plaster
	["100414262829438"] = "71720749696212", -- HouseB_RoofRed
	["131278500910722"] = "138641144212292", -- HouseB_Stone
	["107037728275314"] = "125560440039438", -- HouseB_Timber
	["108849480781534"] = "71225293679521", -- HouseB_Wood
	["139983285705207"] = "139084547787835", -- HouseC_DarkStone
	["113551783977918"] = "107481496818095", -- HouseC_Glow
	["135707173325402"] = "75343622091156", -- HouseC_Iron
	["136254916265176"] = "128747807595110", -- HouseC_Plaster
	["134696768774830"] = "95497483939269", -- HouseC_Stone
	["82042125401245"] = "95985197555105", -- HouseC_Thatch
	["136641577501306"] = "104016172960712", -- HouseC_Timber
	["128127505324912"] = "74672746050705", -- HouseC_Wood
	["88877245670805"] = "135700682781578", -- HouseD_Bark
	["81389021074365"] = "117577761315183", -- HouseD_DarkStone
	["85097160771670"] = "134349769752924", -- HouseD_Glow
	["129291902400464"] = "115059594437751", -- HouseD_Iron
	["88547811925648"] = "72132997130939", -- HouseD_Plaster
	["110588485967568"] = "78381275772021", -- HouseD_RoofBlue
	["130693869549429"] = "131560635473605", -- HouseD_Stone
	["84423791560708"] = "94029947084206", -- HouseD_Timber
	["100870954145048"] = "89694589729540", -- HouseD_Wood
	["87767813561381"] = "87029919804629", -- InnInt_Bark
	["138323314585907"] = "132771316548721", -- InnInt_Canvas
	["72409285311901"] = "107858057250474", -- InnInt_Cloth
	["78785164928827"] = "139514268794465", -- InnInt_ClothBlue
	["103528428983123"] = "91751094931826", -- InnInt_DarkStone
	["137033643895548"] = "84828078355318", -- InnInt_Glow
	["122764503340761"] = "103766755107601", -- InnInt_Gold
	["104286788267009"] = "130173629463879", -- InnInt_Iron
	["95460105906037"] = "82874191793712", -- InnInt_Paper
	["80951274157722"] = "127824148142691", -- InnInt_Stone
	["121779900683851"] = "79678619072985", -- InnInt_Timber
	["99623590662648"] = "92889137979835", -- InnInt_Wood
	["74381048066051"] = "84817256096089", -- Inn_Cobble
	["101145168952222"] = "97723239936476", -- Inn_DarkStone
	["72169909475951"] = "77778479197016", -- Inn_Glow
	["127475789857685"] = "84795628463838", -- Inn_Iron
	["107981726444292"] = "103621678096462", -- Inn_Plaster
	["136087671710091"] = "90155745800697", -- Inn_RoofRed
	["121465219440499"] = "117825194427116", -- Inn_Stone
	["105243828995241"] = "113696178833076", -- Inn_Timber
	["72030643930333"] = "105762790679826", -- Inn_Wood
	["135978416597883"] = "128941229522684", -- LanternPost_Glow
	["104749591362911"] = "118250970623977", -- LanternPost_Iron
	["140255018681783"] = "88371352716069", -- LanternPost_Stone
	["136495527150061"] = "86431431419779", -- Signpost_Stone
	["73609016167718"] = "127625464364456", -- Signpost_Wood
	["121243667167744"] = "127160693832656", -- StableInt_Canvas
	["140544384786245"] = "104887346298072", -- StableInt_Glow
	["88476391815196"] = "94141997079061", -- StableInt_Gold
	["97658476268731"] = "78685578334262", -- StableInt_Iron
	["108286324808840"] = "132816442811981", -- StableInt_Path
	["73172172122792"] = "109091398711981", -- StableInt_Thatch
	["122654852233777"] = "106406838676712", -- StableInt_Timber
	["116034370907253"] = "130886270306737", -- StableInt_Wood
	["133885946052954"] = "128763460804297", -- Stable_DarkStone
	["103358925595996"] = "105871391737242", -- Stable_Glow
	["73058060408050"] = "98915353818848", -- Stable_Path
	["123002613207284"] = "114667873486316", -- Stable_Plaster
	["118778564747350"] = "91287629872040", -- Stable_Roof
	["95083162646516"] = "74682169297955", -- Stable_Thatch
	["114649982826819"] = "80310993635554", -- Stable_Timber
	["128164672232965"] = "126030929526843", -- Stable_Wood
	["70664106793912"] = "98985556364090", -- StairWall16_DarkStone
	["124830572638709"] = "95375190375950", -- StairWall16_Glow
	["128924244963194"] = "86627083613226", -- StairWall16_Iron
	["79873030404268"] = "94699231436721", -- StairWall16_Paving
	["115448316804847"] = "110927682085531", -- StairWall16_Stone
	["95931090180392"] = "94734096059568", -- StairWall8_DarkStone
	["105062918722669"] = "84746250878885", -- StairWall8_Glow
	["85253000739855"] = "113322270213139", -- StairWall8_Iron
	["107431252863302"] = "111709397111078", -- StairWall8_Paving
	["126902096499028"] = "101991225952148", -- StairWall8_Stone
	["76837437796168"] = "96655112541089", -- Target_Gold
	["122832266018934"] = "70397684684136", -- Target_Wood
	["77136060375292"] = "101142657165605", -- TowerA_DarkStone
	["85175073953848"] = "111379027134283", -- TowerA_Glow
	["88485697206324"] = "81564228628940", -- TowerA_Iron
	["122481740325635"] = "127849758895278", -- TowerA_Paving
	["131925225456420"] = "87747911088101", -- TowerA_Roof
	["74392056631420"] = "73055588036294", -- TowerA_Stone
	["113141159037977"] = "110181882913277", -- TowerA_Timber
	["87067071276458"] = "132298078236159", -- TowerA_Wood
	["126926133362845"] = "117568115919603", -- TowerB_DarkStone
	["127131031901856"] = "112021743849386", -- TowerB_Glow
	["97624063019363"] = "77530412519851", -- TowerB_Iron
	["107369815043082"] = "82849258537639", -- TowerB_Paving
	["86487616350172"] = "92994007818388", -- TowerB_Plaster
	["127609359918903"] = "76618484231888", -- TowerB_RoofBlue
	["130650055486538"] = "81657222637967", -- TowerB_Stone
	["70936290629287"] = "78584637312006", -- TowerB_Timber
	["119522131591116"] = "91357577177232", -- TowerB_Wood
	["135889252840880"] = "86519761546559", -- WallInner16_DarkStone
	["105370817382530"] = "116292564626418", -- WallInner16_Paving
	["125551456203491"] = "109632056839941", -- WallInner16_Stone
	["94380148192129"] = "77077487287531", -- WallInner8_DarkStone
	["86502102757441"] = "113758000752348", -- WallInner8_Paving
	["132500156536259"] = "133338425089236", -- WallInner8_Stone
	["99210269700899"] = "82440116650275", -- WallOuter16_DarkStone
	["134496122169644"] = "107618292922156", -- WallOuter16_Paving
	["120760035678150"] = "135320301034547", -- WallOuter16_Stone
	["132056302381917"] = "119397685775095", -- WallOuter8_Bark
	["114887810819366"] = "108524047335963", -- WallOuter8_DarkStone
	["139484738536960"] = "75795322085178", -- WallOuter8_Paving
	["109344256136341"] = "74380739416929", -- WallOuter8_Stone
	["96025690104028"] = "77335129120974", -- WallStraight16_Bark
	["130630272251031"] = "93478183014558", -- WallStraight16_DarkStone
	["110801626382080"] = "121637005250011", -- WallStraight16_Paving
	["79758401703865"] = "106753787110481", -- WallStraight16_Stone
	["138903308458639"] = "100643191017662", -- WallStraight8_DarkStone
	["88805554642634"] = "75737464622387", -- WallStraight8_Paving
	["91435600606729"] = "84287715476313", -- WallStraight8_Stone
	["113872170493880"] = "105721680760242", -- WindShrine_Rune
	["80993004101074"] = "103891347273636", -- WindShrine_Stone
}
local LIGHT = assert(({ village = VILLAGE, trees = TREES, phone = PHONE })[SET], `swap_light_meshes: no set {SET}`)

for _, area in { HUB, WORLD, VALE } do
	assert(area:GetAttribute("Owner") == "jackon-jn", `swap_light_meshes: {area.Name} belongs to someone else`)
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
for _, root in ROOTS[SET] do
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
assert(#failed == 0, `swap_light_meshes: nothing changed, {#failed} meshes did not load: {table.concat(failed, "; ")}`)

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
return `{SET} {MODE}: {#jobs} parts swapped, {resized} sizes put back`
