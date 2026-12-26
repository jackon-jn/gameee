--!strict
-- Pure rules of the camera shots and the place cards (docs/MVP-SPEC.md, "Shots, cards and narrator lines"): who holds
-- the screen (client CameraShot), when a boss makes its entrance (client BossPresentation), which place a player
-- stands in and whether it gets a card (client ZoneDiscovery).
local ZoneDiscovery = require(script.Parent.ZoneDiscovery)

local ShotRules = {}

-- Adds or removes one named holder; true while anybody still holds. The HUD comes back only when the last one lets go.
function ShotRules.hold(holders: { [string]: true }, name: string, on: boolean): boolean
	if on then
		holders[name] = true
	else
		holders[name] = nil
	end
	return next(holders) ~= nil
end

ShotRules.ENTRANCE_NEAR = 40 -- studs: closer than this the fight has begun, so nothing takes the camera
ShotRules.CALM = 8 -- seconds since the last blow, given or taken, before a boss may take the camera

-- Whether a boss `distance` studs away makes its entrance now. `sinceBlow`: seconds since the player last hit or was hit.
function ShotRules.entrance(seen: boolean, awake: boolean, distance: number, range: number, sinceBlow: number): boolean
	return not seen
		and awake
		and distance > ShotRules.ENTRANCE_NEAR
		and distance <= range
		and sinceBlow >= ShotRules.CALM
end

ShotRules.CARD_AGAIN = 180 -- seconds before the same place may show a card again
ShotRules.CARD_GAP = 10 -- seconds between two cards: a run along a border does not flash a card per step

-- The card for entering a place: "full" the first time, a quiet one on later entries, or none. `sinceSame` is the
-- seconds since this place last showed a card (nil: not yet this session).
function ShotRules.card(first: boolean, sinceSame: number?): ("full" | "quiet")?
	if sinceSame and sinceSame < ShotRules.CARD_AGAIN then
		return nil
	end
	return if first then "full" else "quiet"
end

-- The named place at `position`: a zone, or a card-only place (WorldLayout.PLACES) where its box is the smaller one, so
-- a village stays a village inside its vale and a waterfall is itself inside a castle's grounds.
function ShotRules.placeAt(zones: { any }, places: { any }, position: Vector3): any?
	local zone = ZoneDiscovery.zoneAt(zones, position)
	local place = ZoneDiscovery.zoneAt(places, position)
	if zone and place then
		return if place.max.X - place.min.X < zone.max.X - zone.min.X then place else zone
	end
	return place or zone
end

return ShotRules
