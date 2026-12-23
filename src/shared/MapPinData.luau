--!strict
-- Custom map pins as text: the server writes the player attribute MapPins as "x,z,c,icon,note" joined with ";"
-- (whole studs, colour index, icon index), the client maps read it back. The note comes last, so it may hold commas.
local MapPinData = {}

export type Pin = { x: number, z: number, c: number, i: number?, n: string? }

MapPinData.MAX_NOTE = 24 -- characters
-- MapArt glyphs a pin can use; a pin stores its index. The first one draws the ink cross.
MapPinData.ICONS = { "cross", "flag", "boss", "mine", "town" }

function MapPinData.cleanNote(text: string): string
	local flat = string.gsub(text, "[%c;]", " ")
	local note = string.match(flat, "^%s*(.-)%s*$") or ""
	local length = utf8.len(note)
	if not length then
		return "" -- broken UTF-8
	end
	if length > MapPinData.MAX_NOTE then
		note = string.sub(note, 1, (utf8.offset(note, MapPinData.MAX_NOTE + 1) :: number) - 1)
	end
	return note
end

function MapPinData.encode(list: { Pin }): string
	local parts = table.create(#list)
	for i, pin in list do
		parts[i] = `{pin.x},{pin.z},{pin.c},{pin.i or 1},{pin.n or ""}`
	end
	return table.concat(parts, ";")
end

function MapPinData.decode(text: any): { Pin }
	local list: { Pin } = {}
	if type(text) ~= "string" then
		return list
	end
	for _, part in string.split(text, ";") do
		local x, z, c, icon, note = string.match(part, "^(%-?%d+),(%-?%d+),(%d),?(%d*),?(.*)$")
		if x and z and c then
			table.insert(list, {
				x = tonumber(x) :: number,
				z = tonumber(z) :: number,
				c = tonumber(c) :: number,
				i = tonumber(icon) or 1,
				n = note or "",
			})
		end
	end
	return list
end

return MapPinData
