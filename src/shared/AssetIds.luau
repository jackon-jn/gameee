--!strict
-- Published animation ids for the field systems (docs/MVP-SPEC.md "Field systems"). An empty id means "not made yet":
-- the client then moves the R6 joints itself (src/client/R6Pose), so nothing waits for an upload. To use a published
-- R6 animation, paste its "rbxassetid://..." here; no other file changes. The game's group or owner must own it.
local AssetIds = {}

AssetIds.ANIMATIONS = {
	MineSwing = "", -- one swing, MiningConfig.SWING_TIME long
	RideTrot = "", -- looped, sitting
	RideGallop = "", -- looped, leaning forward
	RideRear = "", -- once, MountConfig.REAR_TIME long, holding on
	SwimIdle = "", -- looped, upright in the water
	SwimStroke = "", -- looped, lying forward
	SpinDash = "", -- one spin, SwimConfig.SPIN_TIME long
	BoatSit = "", -- looped, hands on the tiller
	CarryHold = "", -- looped, both arms forward
	Carried = "", -- looped, lying in someone's arms
	CivilianIdle = "", -- looped
	CivilianWalk = "", -- looped, one cycle a second
	CivilianSalute = "", -- one salute
}

-- The id to play, or nil while it is empty or unknown.
function AssetIds.animation(name: string): string?
	local id = (AssetIds.ANIMATIONS :: { [string]: string })[name]
	return if id and id ~= "" then id else nil
end

return AssetIds
