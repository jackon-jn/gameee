# The end of build.py: a picture of the pieces, or their export.
SETS = {"book": lambda: (book(), block(), leaf(), brow()), "cards": cards, "great": great, "pieces": pieces}
if VIEW == "game":
    for name, make in SETS.items():
        PIECE.clear(); make(); out = []
        for piece, obs in PIECE.items():
            bm = bmesh.new()
            for o in obs:
                me = o.data; me.transform(Matrix.Rotation(math.pi, 4, "Z")); bm.from_mesh(me); bpy.data.objects.remove(o)  # the import turns everything half round
            bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4]); bm.normal_update()
            me = bpy.data.meshes.new(piece); bm.to_mesh(me); bm.free(); me.validate()
            one = bpy.data.objects.new(piece, me); one.name = piece; scene.collection.objects.link(one); out.append(one)
            box = np.array([v.co for v in me.vertices]); size, mid = box.max(0) - box.min(0), (box.max(0) + box.min(0))/2
            print("GAME", name, piece, sum(len(p.vertices) - 2 for p in me.polygons), "size", size.round(3), "middle", np.array((-mid[0], mid[2], mid[1])).round(4))
        for x in scene.objects: x.select_set(x in out)
        bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, f"{name}.glb"), use_selection=True, export_format="GLB", export_yup=True, export_materials="NONE", export_animations=False)
        for x in out: bpy.data.objects.remove(x)
    sys.exit()


def move(name, at=(0, 0, 0), turn=(0, 0, 0), k=1., copy=False):
    for o in list(PIECE[name]):
        if copy: o = o.copy(); scene.collection.objects.link(o)
        o.matrix_world = Matrix.Translation(at) @ Matrix.Rotation(turn[2], 4, "Z") @ Matrix.Rotation(turn[1], 4, "Y") @ Matrix.Rotation(turn[0], 4, "X") @ Matrix.Diagonal((k, k, k, 1))


def hinge(name, s, a):
    p = V((s*HINGE, 0, 0)); m = Matrix.Translation(p) @ Matrix.Rotation(-s*a, 4, "Y") @ Matrix.Translation(-p)
    for o in PIECE[name]: o.matrix_world = m


VIEWS = {  # camera from, looks at, width, pixels
    "open": ((0, -7, 6), (0, -.1, .1), 3.6, 1300, 1000), "under": ((-2.5, 4, -6), (0, 0, 0), 3.8, 1300, 1000), "closed": ((-6, 3, 2.4), (0, 0, .6), 3.2, 1000, 1100),
    "cards": ((0, 8, .4), (0, 0, 0), 5.9, 1800, 640), "backs": ((3, -8, 1), (0, 0, 0), 5.9, 1800, 640), "great": ((-1.6, 6, .5), (0, 0, 0), 2.1, 1000, 1400), "wide": ((1.8, 6, .4), (0, 0, 0), 2.1, 1000, 1400),
    "pieces": ((-1, 7, .5), (0, 0, 0), 3.6, 1400, 1000), "set": ((-1.5, 9, 3.2), (0, 0, .5), 6.2, 1700, 1200), "small": ((-1.5, 9, 3.2), (0, 0, .5), 6.2, 260, 180)}
if VIEW in ("open", "under"): book(); hinge("Front", -1, .3); hinge("PagesLeft", -1, .3); hinge("Rear", 1, .3); hinge("PagesRight", 1, .3)
elif VIEW == "closed": book(); block(); hinge("Front", -1, math.pi/2); hinge("Rear", 1, math.pi/2); [bpy.data.objects.remove(o) for k in ("PagesLeft", "PagesRight") for o in PIECE[k]]
elif VIEW in ("cards", "backs"):
    cards(); [move(n, (2.3 - 1.15*i, 0, 0)) for i, n in enumerate(FACES)]
elif VIEW in ("great", "wide"):
    great()
    if VIEW == "wide":
        for n, s in (("LidTop", 1), ("LidLow", -1)):
            for o in PIECE[n]: o.matrix_world = Matrix.Translation((0, 0, .1)) @ Matrix.Rotation(s*1.0, 4, "X") @ Matrix.Translation((0, 0, -.1))
elif VIEW == "pieces":
    pieces(); [move(f"Shard{i + 1}", tuple(V((x, 0, z))*.45)) for i, (x, z) in enumerate([(-.3, .6), (.22, .66), (-.33, .16), (.02, .2), (.36, .24), (-.2, -.22), (.25, -.2), (-.3, -.64), (.12, -.62)])]
    [move(f"Chip{i + 1}", (1.4 + x*.4, 0, z*1.4)) for i, (x, z) in enumerate([(-.22, .5), (.25, .3), (-.2, -.1), (.2, -.5)])]; brow(); move("Brow", (-1.4, 0, 0))
else:
    book(); cards()
    for n in ("Front", "PagesLeft", "Rear", "PagesRight"): hinge(n, -1 if n in ("Front", "PagesLeft") else 1, .35)
    for k in PIECE:
        if k not in FACES:
            for o in PIECE[k]: o.matrix_world = Matrix.Rotation(.9, 4, "X") @ o.matrix_world
    for i, n in enumerate(FACES): a = math.radians(150 - 30*i); move(n, (2.45*math.cos(a), .1, 2.1*math.sin(a) - .1), (.1, math.radians(60 - 30*i), 0), .8)
eye_, look, size, w, h = VIEWS[VIEW]
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); scene.collection.objects.link(cam); scene.camera = cam
cam.data.type = "ORTHO"; cam.data.ortho_scale = size; cam.location = eye_; cam.rotation_euler = (V(look) - V(eye_)).to_track_quat("-Z", "Y").to_euler()
turn = math.atan2(eye_[0], -eye_[1])
for loc, wide, power, col in (((-4, -5, 6), 3, 600, (1, .95, .88)), ((5, -2, 2), 2, 220, (.8, .8, 1)), ((2, 5, 5), 3, 500, (.7, .8, 1)), ((-3, -4, -5), 3, 200, (1, .9, .8))):
    l = bpy.data.lights.new("a", "AREA"); l.size, l.energy, l.color = wide, power, col
    o = bpy.data.objects.new("a", l); scene.collection.objects.link(o); x, y, z = loc
    o.location = (x*math.cos(turn) - y*math.sin(turn), x*math.sin(turn) + y*math.cos(turn), z); o.rotation_euler = (-o.location).to_track_quat("-Z", "Y").to_euler()
world = bpy.data.worlds.new("w"); scene.world = world; world.use_nodes = True; t = world.node_tree
co, sep, ramp, half = (t.nodes.new("ShaderNode" + k) for k in ("TexCoord", "SeparateXYZ", "ValToRGB", "MapRange")); half.inputs[1].default_value = -1
t.links.new(co.outputs["Generated"], sep.inputs[0]); t.links.new(sep.outputs[2], half.inputs[0]); t.links.new(half.outputs[0], ramp.inputs[0]); t.links.new(ramp.outputs[0], t.nodes["Background"].inputs[0])
e = ramp.color_ramp.elements; e[0].color, e[1].color = (.05, .06, .04, 1), (.6, .78, 1, 1); e.new(.44).color = (.1, .12, .07, 1); e.new(.52).color = (.8, .82, .8, 1)
t.nodes["Background"].inputs[1].default_value = .8
r = scene.render; r.engine = "CYCLES"; scene.cycles.device = "CPU"; scene.cycles.samples = SAMPLES; scene.cycles.use_denoising = True
r.threads_mode = "FIXED"; r.threads = THREADS; r.film_transparent = False; scene.view_settings.view_transform = "Standard"
r.resolution_x, r.resolution_y, r.filepath = w, h, OUT
bpy.ops.render.render(write_still=True)
