--!strict
-- What a player can look like: skin, face, hair and starter outfit (docs/MVP-SPEC.md "Tome menu"). Data only;
-- Shared.Dress puts a look on a rig. The server accepts only ids from these lists (`valid`).
export type Look = { skin: string, face: string, hair: string, outfit: string }
export type Skin = { id: string, color: Color3 }
export type Face = { id: string, image: string }
-- `asset` is the catalog item (its thumbnail is the menu's swatch); `at` is the mesh's HairAttachment.
export type Hair = { id: string, asset: number?, mesh: string, texture: string, scale: Vector3, at: Vector3 }
export type Outfit = { id: string, shirt: Color3, trousers: Color3, trim: Color3, sash: boolean }

local Looks = {}

local rgb = Color3.fromRGB
local v3 = Vector3.new

Looks.KINDS = { "skin", "face", "hair", "outfit" }

Looks.DEFAULT = { skin = "Sand", face = "Calm", hair = "Messy", outfit = "Scribe" } :: Look

Looks.skin = {
	{ id = "Ivory", color = rgb(250, 224, 200) },
	{ id = "Sand", color = rgb(234, 184, 146) },
	{ id = "Honey", color = rgb(214, 160, 112) },
	{ id = "Amber", color = rgb(186, 128, 84) },
	{ id = "Umber", color = rgb(150, 98, 64) },
	{ id = "Walnut", color = rgb(112, 72, 48) },
	{ id = "Ebony", color = rgb(74, 48, 36) },
	{ id = "Ash", color = rgb(176, 178, 184) },
} :: { Skin }

-- Roblox's own classic faces (their image ids).
Looks.face = {
	{ id = "Calm", image = "rbxasset://textures/face.png" },
	{ id = "Smile", image = "rbxassetid://144080495" },
	{ id = "Freckles", image = "rbxassetid://12145059" },
	{ id = "Skeptic", image = "rbxassetid://31117192" },
	{ id = "Uneasy", image = "rbxassetid://23931977" },
	{ id = "Wry", image = "rbxassetid://25165947" },
	{ id = "Sly", image = "rbxassetid://15431991" },
	{ id = "Stitched", image = "rbxassetid://8329438" },
} :: { Face }

local function hair(id: string, asset: number, mesh: number, texture: number, scale: Vector3, at: Vector3): Hair
	return {
		id = id,
		asset = asset,
		mesh = `rbxassetid://{mesh}`,
		texture = `rbxassetid://{texture}`,
		scale = scale,
		at = at,
	}
end

-- Hair made by Roblox (catalog type Hair Accessory).
Looks.hair = {
	{ id = "None", mesh = "", texture = "", scale = Vector3.one, at = Vector3.zero },
	hair("Messy", 26658141, 26400959, 26400954, v3(1, 1, 1.03), v3(0, 0.25, 0)),
	hair("Swept", 62743701, 82348216, 82348279, v3(1.05, 1.1, 1.1), v3(0, 0.22, 0.13)),
	hair("Short", 63690008, 83293901, 6858317867, v3(1, 1.05, 1), v3(0, 0.35, 0.25)),
	hair("Charmer", 376548738, 74878559, 382682502, v3(1.05, 1, 1.05), v3(0, 0.175, 0.05)),
	hair("Bun", 62724852, 81642452, 6858317942, v3(1.15, 1.2, 1.1), v3(0, 0.2, 0)),
	hair("Long", 376526888, 319354652, 376186990, v3(0.5, 0.5, 0.5), v3(0, 0.9, -0.02)),
	hair("Waves", 62234425, 81504052, 81504106, v3(1, 1.1, 1), v3(0, 0.2, 0.2)),
} :: { Hair }

Looks.outfit = {
	{ id = "Scribe", shirt = rgb(33, 55, 110), trousers = rgb(45, 40, 38), trim = rgb(201, 164, 92), sash = false },
	{ id = "Wayfarer", shirt = rgb(142, 104, 66), trousers = rgb(74, 56, 42), trim = rgb(64, 42, 26), sash = true },
	{ id = "Warden", shirt = rgb(62, 92, 58), trousers = rgb(52, 44, 36), trim = rgb(120, 88, 50), sash = true },
	{ id = "Smith", shirt = rgb(112, 46, 34), trousers = rgb(40, 34, 32), trim = rgb(96, 58, 36), sash = false },
} :: { Outfit }

function Looks.find(kind: string, id: any): any
	for _, entry in (Looks :: any)[kind] do
		if entry.id == id then
			return entry
		end
	end
	return nil
end

-- True when every part of `look` names something in the lists.
function Looks.valid(look: any): boolean
	if type(look) ~= "table" then
		return false
	end
	for _, kind in Looks.KINDS do
		if type(look[kind]) ~= "string" or not Looks.find(kind, look[kind]) then
			return false
		end
	end
	return true
end

return Looks
