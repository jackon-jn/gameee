--!strict
-- One thunder drum (art/raijin/build.py): its hoop with the crown of flames, its two skins and the three commas on
-- them, which are the only part that gives light.
local AssetService = game:GetService("AssetService")

local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)

local Drums = {}

-- At scale 1 the skin is 1.5 studs wide and looks along Z; the crown stands along Y. `middle` as built.
type Row = { mesh: number, middle: Vector3 }
local ROWS: { [string]: Row } = {
	Hoop = { mesh = 0, middle = Vector3.new(0, 0.62, 0) },
	Skin = { mesh = 0, middle = Vector3.zero },
	Sign = { mesh = 0, middle = Vector3.new(0.016, -0.012, 0) },
}
local TURN = CFrame.Angles(0, math.pi, 0) -- the import turns a model half round
local DULL, LIT = Color3.fromRGB(122, 66, 34), Color3.fromRGB(255, 214, 122)

Drums.FACE = 0.42 -- from the middle to the light on its skin, at scale 1

export type Drum = { [string]: MeshPart }

local templates: { [string]: MeshPart } = {}

-- Unseen until it is placed. Empty while the models still load.
function Drums.new(host: Instance): Drum
	local drum = {}
	for name, template in templates do
		local part = template:Clone()
		part.Transparency = 1
		part.Parent = host
		drum[name] = part
	end
	return drum
end

export type Look = {
	clear: number?, -- 0 is fully there, 1 is gone
	skin: number?, -- the same for its skins and commas alone
	lit: number?, -- how brightly the commas shine, 0 to 1
	swell: number?, -- how far the skins are bent out, -1 to 1
}

-- `at`: the middle, a skin looking along -Z and the crown up.
function Drums.place(drum: Drum, at: CFrame, scale: number, look: Look)
	local clear = look.clear or 0
	local lit = look.lit or 0
	for name, part in drum do
		local deep = if name == "Hoop" then 1 else 1 + 0.45 * (look.swell or 0)
		part.Size = part.MeshSize * Vector3.new(scale, scale, scale * deep)
		part.CFrame = at * CFrame.new(ROWS[name].middle * scale) * TURN
		part.Transparency = if name == "Hoop" then clear else math.max(clear, look.skin or 0)
		if name == "Sign" then
			part.Color = DULL:Lerp(LIT, math.clamp(lit, 0, 1))
		end
	end
end

local function load(name: string, row: Row)
	local ok, part = pcall(AssetService.CreateMeshPartAsync, AssetService, Content.fromAssetId(row.mesh))
	if not ok then
		warn(`[Raijin] {name}: {part}`)
		return
	end
	part.Name = name
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
	part.CastShadow = name == "Hoop"
	if name == "Sign" then
		part.Material = Enum.Material.Neon
	else
		local skin = script.Parent:WaitForChild("Skins"):FindFirstChild(name)
		if skin then
			skin:Clone().Parent = part
		end
	end
	templates[name] = part
end

-- Loads the three models side by side and shows a drum once, tiny and almost unseen, so that it has its skin when it
-- is needed.
function Drums.warm()
	local left = 0
	for name, row in ROWS do
		left += 1
		task.spawn(function()
			load(name, row)
			left -= 1
		end)
	end
	while left > 0 do
		task.wait(0.1)
	end
	local host = Kit.part("DrumWarm")
	local small = Drums.new(host)
	for _ = 1, 200 do
		Drums.place(small, workspace.CurrentCamera.CFrame * CFrame.new(1, 1, -9), 0.1, { clear = 0.98 })
		task.wait(0.1)
	end
	host:Destroy()
end

return Drums
