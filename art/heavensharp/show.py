# The end of build.py: a picture of the pieces, or their export with the baked skin.
SKINNED = ("Body", "WingR", "WingL", "Plectrum", "Post")  # these share one baked skin


def export(name):
    if name == "effects":
        waves()
    else:
        body(); eye(); wing("WingR", 1); wing("WingL", -1); post(); plectrum(); bars()
    done = {}
    for piece, obs in PIECE.items():
        if piece in SKINNED:
            for o in obs:
                m = o.modifiers.new("d", "DECIMATE"); m.decimate_type = "DISSOLVE"; m.angle_limit = math.radians(6.5); m.delimit = {"SHARP", "MATERIAL", "UV"}
        dg = bpy.context.evaluated_depsgraph_get(); bm = bmesh.new(); mats = []
        for o in obs:
            me = bpy.data.meshes.new_from_object(o.evaluated_get(dg)); me.transform(Matrix.Rotation(math.pi, 4, "Z"))  # the import turns everything half round
            if me.materials[0] not in mats:
                mats.append(me.materials[0])
            me.polygons.foreach_set("material_index", [mats.index(me.materials[0])]*len(me.polygons)); bm.from_mesh(me)
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
        me = bpy.data.meshes.new(piece); bm.to_mesh(me); bm.free()
        for m in mats:
            me.materials.append(m)
        for o in obs:
            bpy.data.objects.remove(o)
        one = bpy.data.objects.new(piece, me); one.name = piece; scene.collection.objects.link(one); done[piece] = one
        box = np.array([v.co for v in me.vertices]); low, high = box.min(0), box.max(0)
        print("GAME", piece, sum(len(p.vertices) - 2 for p in me.polygons), "size", (high - low).round(3), "middle", ((high + low)/2).round(3))
    if name == "game":
        bake([done[n] for n in SKINNED])
    for x in done.values():
        x.location = (0, 0, 0); x.data.materials.clear()
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, {"game": "heavensharp", "effects": "effects"}[name] + ".glb"), export_format="GLB", export_yup=True, export_materials="NONE", export_animations=False)


def bake(some):
    """All pieces on one skin; peg and plectrum stand aside, so that nothing darkens them."""
    for n, o in enumerate(some):
        o.location = (0, 0, 0) if n < 3 else (6*n, 0, 0)
    for x in scene.objects:
        x.select_set(x in some); x.hide_render = x not in some
    bpy.context.view_layer.objects.active = some[0]
    for o in some:
        o.data.uv_layers.new(name="UVMap")
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=.002); bpy.ops.uv.select_all(action="SELECT"); bpy.ops.uv.pack_islands(margin=.002, rotate=True)
    bpy.ops.object.mode_set(mode="OBJECT")
    px = 2048; mats = {m for o in some for m in o.data.materials}
    scene.render.engine = "CYCLES"; scene.cycles.device = "CPU"; scene.cycles.samples = SAMPLES
    scene.render.threads_mode = "FIXED"; scene.render.threads = THREADS; scene.view_settings.view_transform = "Standard"; scene.render.bake.margin = 8
    for channel, field in (("colour", "Base Color"), ("metal", "Metallic"), ("rough", "Roughness"), ("normal", None)):
        img = bpy.data.images.new(channel, px, px); img.colorspace_settings.name = "sRGB" if channel == "colour" else "Non-Color"; undo = []
        for m in mats:
            t = m.node_tree; b = t.nodes["Principled BSDF"]; tex = t.nodes.new("ShaderNodeTexImage"); tex.image = img; t.nodes.active = tex; undo.append((t, tex))
            if field:
                e = t.nodes.new("ShaderNodeEmission")
                if b.inputs[field].links:
                    t.links.new(b.inputs[field].links[0].from_socket, e.inputs[0])
                else:
                    v = b.inputs[field].default_value; e.inputs[0].default_value = (v, v, v, 1)
                t.links.new(e.outputs[0], t.nodes["Material Output"].inputs[0]); undo.append((t, e))
        bpy.ops.object.bake(type="EMIT" if field else "NORMAL")
        img.filepath_raw = os.path.join(OUT, channel + ".png"); img.file_format = "PNG"; img.save(); print("BAKED", channel, flush=True)
        for t, n in undo:
            t.nodes.remove(n)
        for m in mats:
            m.node_tree.links.new(m.node_tree.nodes["Principled BSDF"].outputs[0], m.node_tree.nodes["Material Output"].inputs[0])


def bars():
    for s in (-1, 1):
        glass("GlassTop", s, S.GLASS, S.HUB[0], math.radians(9), .1); glass("GlassLow", s, S.LOW_GLASS, -.1, LOW_OPEN*.8, .04)


if VIEW in ("game", "effects"):
    export(VIEW); sys.exit()


def strings(pull=0.):
    ends = []
    for s in (-1, 1):
        up, low = side(s, S.HUB[0], OPEN, WING_OUT), side(s, -.1, LOW_OPEN, LOW_OUT)
        ends += [(up(V((p[0], 0, p[1] - .1))), low(V((q[0], 0, q[1] + .08)))) for p, q in zip(S.PINS, S.LOW_PINS)]
    ends.append((V((S.MIDDLE_PIN[0], 0, S.MIDDLE_PIN[1] - .04)), V((S.LOW_MIDDLE[0], 0, S.LOW_MIDDLE[1] + .04))))
    for a, b in ends:
        print("STRING", a, b)
        m = (a + b)/2; m = m.lerp(V((2.1, 0, 0)), pull)
        tube("String", [a, m, b], .011, CYAN, 5)


def everything(pull=0.):
    body(); eye(); wing("WingR", 1); wing("WingL", -1); bars(); strings(pull)


mid = (.25, 0, .15)
VIEWS = {"side": ((0, -12, .15), mid, 5.7, 800, 1300), "behind": ((12, -1, 1.5), mid, 5.7, 700, 1300), "ahead": ((-12, 3, 1), mid, 5.7, 700, 1300), "three": ((9, -8, 3), mid, 5.7, 900, 1300),
         "hub": ((3, -10, 2.4), (.05, 0, 1.25), 2.1, 1300, 1300), "low": ((4, -10, -.4), (.1, 0, -1.2), 2.2, 900, 1300), "waves": ((3, -12, 5), (4.8, 0, -2.4), 12.5, 1700, 1300), "small": ((7, -9, 2.5), mid, 5.6, 130, 200)}
if VIEW == "waves":
    waves(); post(); plectrum()
    for k, n in enumerate(("Belly", "Fork", "Crown1", "Crown2", "Crown3", "Crown4", "Post", "Plectrum", "Wall", "Chords")):
        for o in PIECE[n]:
            o.location = ((k % 5)*2.4, 0, 0) if k < 8 and k < 5 else ((k - 5)*2.4, 0, -2.2) if k < 8 else (4.6, 0, -5.6)
            o.scale = (2.6,)*3 if k > 7 else (1.7,)*3 if n in ("Belly", "Fork", "Post", "Plectrum") else (1,)*3
            o.rotation_euler = (math.radians(65), 0, .5) if n not in ("Wall", "Chords", "Post") else (0, 0, .35)
else:
    everything(.0 if VIEW != "three" else .8)
for n, obs in PIECE.items():
    print("PIECE", n, sum(len(p.vertices) - 2 for o in obs for p in o.data.polygons))
eye_, look, size, w, h = VIEWS[VIEW]
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); scene.collection.objects.link(cam); scene.camera = cam
cam.data.type = "ORTHO"; cam.data.ortho_scale = size; cam.location = eye_; cam.rotation_euler = (V(look) - V(eye_)).to_track_quat("-Z", "Y").to_euler()
turn = math.atan2(eye_[0], -eye_[1])  # the lights go round with the camera
for loc, wide, power, col in (((-4, -5, 6), 3, 620, (1, .95, .88)), ((5, -2, 2), 2, 200, (.8, .8, 1)), ((2, 5, 5), 3, 600, (.7, .8, 1)), ((-5, 1, -1), 3, 120, (.8, .7, 1))):
    l = bpy.data.lights.new("a", "AREA"); l.size, l.energy, l.color = wide, power, col
    o = bpy.data.objects.new("a", l); scene.collection.objects.link(o); x, y, z = loc
    o.location = (x*math.cos(turn) - y*math.sin(turn), x*math.sin(turn) + y*math.cos(turn), z); o.rotation_euler = (V((0, 0, .3)) - o.location).to_track_quat("-Z", "Y").to_euler()
world = bpy.data.worlds.new("w"); scene.world = world; world.use_nodes = True
bg = world.node_tree.nodes["Background"]; bg.inputs[0].default_value = (.3, .36, .44, 1); bg.inputs[1].default_value = .9
r = scene.render; r.engine = "CYCLES"; scene.cycles.device = "CPU"; scene.cycles.samples = SAMPLES; scene.cycles.use_denoising = True
r.threads_mode = "FIXED"; r.threads = THREADS; scene.view_settings.view_transform = "Standard"
r.resolution_x, r.resolution_y, r.filepath = w, h, OUT
bpy.ops.render.render(write_still=True)
