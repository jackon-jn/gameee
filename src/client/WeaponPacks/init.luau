--!strict
-- What a weapon pack (Shared.WeaponPacks) shows on this client: one child module per weapon, named after its id, with
-- the hooks it wants. Systems/Combat calls them; without a hook the shared look is used. How to write one:
-- docs/WEAPON-PACKS.md.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WeaponAnims = require(ReplicatedStorage.Shared.WeaponAnims)
local Weapons = require(ReplicatedStorage.Shared.Weapons)

local Client = script.Parent
local SandBolt = require(Client.WeaponFx.SandBolt)
local SoulKit = require(Client.WeaponFx.SoulKit)

local WeaponPacks = {}

-- A weapon in someone's hands.
export type Held = {
	char: Model,
	root: BasePart, -- the handle in the right hand: +Y is the blade
	left: BasePart?, -- the same in the left hand, for a pair or a bow
	scale: number, -- share of the full number of particles, by quality tier
}
export type Voice = {
	swing: ((held: Held, step: number, clip: WeaponAnims.Clip, heavy: boolean, speed: number) -> ())?,
	hit: ((at: Vector3, step: number, heavy: boolean, last: boolean) -> ())?,
	reveal: ((held: Held) -> ())?,
	stow: ((root: BasePart, away: boolean) -> ())?, -- `away`: it goes to the back, else it comes off it
	raise: ((held: Held) -> ())?,
}
export type Pack = {
	left: CFrame?, -- a second one (pieces that are not `hand = "right"`) held in the left hand, offset from its grip
	form: Color3?, -- the light it forms from; its style's glow without it
	eyes: boolean?, -- what `wear` made stays on in first person
	rest: CFrame?, -- first person: its handle between blows, seen from the camera; without it the hand is out of view
	-- What lives on the weapon and its owner while it is held, and (`back`) while it is worn on the back.
	wear: ((held: Held, model: Model, second: Model?) -> SoulKit.Worn?)?,
	back: ((model: Model, root: BasePart, second: Model?) -> SoulKit.Worn?)?,
	reveal: ((held: Held) -> ())?, -- the first draw
	draw: ((held: Held) -> ())?, -- every later one
	swing: ((held: Held, step: number, clip: WeaponAnims.Clip, speed: number, full: boolean) -> ())?,
	-- `stab`: a stroke of the full blade before its last one.
	hit: ((held: Held, target: Model, at: Vector3, step: number, stab: boolean, heavy: boolean) -> ())?,
	-- The summon at the end of a full blade: `caught` in the order of StormLift, its middle at `at` on the ground.
	storm: ((held: Held, at: Vector3, caught: { Model }) -> ())?,
	head: Vector3?, -- where its shots start, in the space of the handle (of the left one, if it has one)
	throw: ((held: Held, head: CFrame, way: Vector3, shot: Weapons.Shot, step: number, full: boolean) -> SandBolt.Bolt)?,
	raise: ((held: Held) -> ())?, -- the block goes up
	block: ((held: Held, kind: string, mine: boolean) -> ())?, -- "blockHit", "parry" or "guardBreak"
	voice: Voice?,
}

local packs: { [string]: Pack } = {}
for _, module in script:GetChildren() do
	if module:IsA("ModuleScript") then
		packs[module.Name] = (require :: any)(module)
	end
end

-- The hooks of weapon `id`; nil when it is no pack.
function WeaponPacks.of(id: string?): Pack?
	return if id then packs[id] else nil
end

return WeaponPacks
