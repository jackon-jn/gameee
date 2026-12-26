--!strict
-- The uploaded pieces of Inkdragon (art/inkdragon, WeaponModels.Piece): blade, the ink channel in it, hilt, and the
-- brush of black hair that hangs from the pommel on its own bones. This list is first read when the sword starts to load:
-- the brush strokes and the dragon start then too, so that they are there for the first draw.
task.spawn((require :: any)(script.Parent.Ink).warm)
task.spawn((require :: any)(script.Parent.Dragon).load)

return {
	{ name = "Blade", mesh = 133617670994635, middle = Vector3.new(-0.1894, 3.32, 0), veil = 0 },
	{ name = "Ink", mesh = 81373333908262, middle = Vector3.new(-0.2103, 2.895, 0), veil = 0 },
	{ name = "Hilt", mesh = 75363555647849, middle = Vector3.new(-0.13, -0.1072, 0), veil = 0 },
	{ name = "Tassel", mesh = 83009169181938, middle = Vector3.new(0.0054, -1.54, 0), veil = 0, bones = 6 },
}
