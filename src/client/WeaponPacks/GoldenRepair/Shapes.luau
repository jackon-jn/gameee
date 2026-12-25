--!strict
-- The loose pieces of art/goldenrepair/effects.py, read from the uploaded models (docs/anims/goldenrepair.md): mesh, size
-- and middle measured from the piece's own origin.
export type Shape = { id: number, size: Vector3, middle: Vector3 }
local function shape(id: number, x: number, y: number, z: number, mx: number, my: number, mz: number): Shape
	return { id = id, size = Vector3.new(x, y, z), middle = Vector3.new(mx, my, mz) }
end
return { Crumb1 = shape(0, 1, 1, 1, 0, 0, 0) } :: { [string]: Shape }
