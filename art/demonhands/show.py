# The end of build.py: a picture of a piece, or the thin pieces with their baked skins.
# Every piece: triangles, picture size (0 = no skin, the game colours it), is a mirrored one for the left needed too.
GAME = {"Gauntlet": (gauntlet, 9800, 1024, True), "Arm": (forearm, 6000, 1024, True), "Digit": (digit, 700, 512, False), "Talon": (talon, 700, 512, False), "Fist": (fist, 3200, 1024, True),
        "Gust": (gust, 1500, 0, False), "Wave": (wave, 2600, 0, False), "Fangs": (fangs, 1800, 512, False), "Shard": (shard, 8, 0, False), "Tail": (tail, 2600, 0, False)}


def threads():
    scene.render.engine = "CYCLES"; scene.cycles.device = "CPU"; scene.cycles.samples = SAMPLES; scene.render.threads_mode = "FIXED"; scene.render.threads = THREADS; scene.view_settings.view_transform = "Standard"


def thin(high, count, name):
    """One closed skin over everything (what lies inside is gone), with few triangles."""
    o = high.copy(); o.data = high.data.copy(); o.name = o.data.name = name; scene.collection.objects.link(o)
    if count > 100:
        if name in ("Gauntlet", "Arm", "Fist", "Digit", "Talon"):
            m = o.modifiers.new("r", "REMESH"); m.mode = "VOXEL"; m.voxel_size = {"Digit": .008, "Talon": .008, "Gauntlet": .01}.get(name, .014); apply(o)
        o.data.calc_loop_triangles(); m = o.modifiers.new("d", "DECIMATE"); m.ratio = min(1, count/len(o.data.loop_triangles)); apply(o)
    o.data.polygons.foreach_set("use_smooth", [count > 100]*len(o.data.polygons)); return o


def bake(high, low, px, name):
    for x in scene.objects:
        x.select_set(x in (high, low)); x.hide_render = x not in (high, low)
    bpy.context.view_layer.objects.active = low; low.data.materials.clear(); pic = bpy.data.materials.new(name); pic.use_nodes = True; low.data.materials.append(pic); low.data.uv_layers.new(name="UVMap")
    high.select_set(False); bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=R(66), island_margin=.003); bpy.ops.uv.select_all(action="SELECT"); bpy.ops.uv.pack_islands(margin=.003, rotate=True); bpy.ops.object.mode_set(mode="OBJECT"); high.select_set(True)
    threads(); k = scene.render.bake; k.margin = 8; k.use_selected_to_active = True; k.cage_extrusion = .03; k.max_ray_distance = .09
    tex = pic.node_tree.nodes.new("ShaderNodeTexImage"); pic.node_tree.nodes.active = tex
    for channel, field in (("colour", "Base Color"), ("metal", "Metallic"), ("rough", "Roughness"), ("glow", "Emission Strength"), ("normal", None)):
        img = bpy.data.images.new(channel, px, px); img.colorspace_settings.name = "sRGB" if channel == "colour" else "Non-Color"; tex.image = img; undo = []
        for m in high.data.materials:
            t = m.node_tree; b = t.nodes["Principled BSDF"]
            if field:
                e = t.nodes.new("ShaderNodeEmission")
                if field == "Emission Strength" and m not in (KNUCKLE, LIGHT):
                    e.inputs[0].default_value = (0, 0, 0, 1)
                elif b.inputs[field].links:
                    t.links.new(b.inputs[field].links[0].from_socket, e.inputs[0])
                else:
                    v = min(b.inputs[field].default_value, 1); e.inputs[0].default_value = (v, v, v, 1)
                t.links.new(e.outputs[0], t.nodes["Material Output"].inputs[0]); undo.append((t, e))
        bpy.ops.object.bake(type="EMIT" if field else "NORMAL")
        img.filepath_raw = os.path.join(OUT, f"{name}-{channel}.png"); img.file_format = "PNG"; img.save()
        for t, n in undo:
            t.links.new(t.nodes["Principled BSDF"].outputs[0], t.nodes["Material Output"].inputs[0]); t.nodes.remove(n)


def export(o):
    """Roblox turns an imported file half round, so it is turned here first. Prints what Pieces.luau needs."""
    me = o.data; me.calc_loop_triangles(); c = np.array([v.co for v in me.vertices]); lo, hi = c.min(0), c.max(0); mid, size = (lo + hi)/2, hi - lo
    print(f"GAME {o.name} middle ({mid[0]:.4f}, {mid[2]:.4f}, {-mid[1]:.4f}) size ({size[0]:.3f}, {size[2]:.3f}, {size[1]:.3f}) triangles {len(me.loop_triangles)}", flush=True)
    o.data.transform(Matrix.Rotation(math.pi, 4, "Z")); bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); me.materials.clear()
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, o.name + ".glb"), export_format="GLB", export_yup=True, export_materials="NONE", export_animations=False, use_selection=True)


def render(eye, look, size, w, h, out):
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); scene.collection.objects.link(cam); scene.camera = cam
    cam.data.type = "ORTHO"; cam.data.ortho_scale = size; cam.location = eye; cam.rotation_euler = (V(look) - V(eye)).to_track_quat("-Z", "Y").to_euler()
    turn = math.atan2(eye[0], -eye[1])
    for loc, wide, power, col in (((-4, -5, 6), 3, 700, (1, .95, .88)), ((5, -2, 2), 2, 240, (.8, .8, 1)), ((2, 5, 5), 3, 800, (.7, .8, 1))):
        l = bpy.data.lights.new("a", "AREA"); l.size, l.energy, l.color = wide, power, col; o = bpy.data.objects.new("a", l); scene.collection.objects.link(o); x, y, z = loc
        o.location = (x*math.cos(turn) - y*math.sin(turn), x*math.sin(turn) + y*math.cos(turn), z); o.rotation_euler = (V(look) - o.location).to_track_quat("-Z", "Y").to_euler()
    world = bpy.data.worlds.new("w"); scene.world = world; world.use_nodes = True; b = world.node_tree.nodes["Background"]; b.inputs[0].default_value = (.55, .62, .75, 1); b.inputs[1].default_value = .7
    threads(); r = scene.render; scene.cycles.use_denoising = True; r.resolution_x, r.resolution_y, r.filepath = w, h, out
    bpy.ops.render.render(write_still=True)


if VIEW in GAME:  # the thin piece, its pictures, and a look at it with them on
    make, count, px, both = GAME[VIEW]; high = join(make()); low = thin(high, count, VIEW)
    if px:
        bake(high, low, px, VIEW)
        t = low.data.materials[0].node_tree; b = t.nodes["Principled BSDF"]
        for channel, field in (("colour", "Base Color"), ("metal", "Metallic"), ("rough", "Roughness"), ("glow", "Emission Strength"), ("normal", "Normal")):
            n = t.nodes.new("ShaderNodeTexImage"); n.image = bpy.data.images[channel]; out = n.outputs[0]
            if field == "Normal":
                k = t.nodes.new("ShaderNodeNormalMap"); t.links.new(out, k.inputs["Color"]); out = k.outputs[0]
            t.links.new(out, b.inputs[field])
        t.links.new(b.inputs["Base Color"].links[0].from_socket, b.inputs["Emission Color"])
    high.hide_render = True; low.hide_render = False; SAMPLES = 12; z = {"Digit": .3, "Talon": .5, "Gust": -1.4, "Wave": 0, "Fangs": .6, "Shard": 0, "Tail": -1.9}.get(VIEW, -.45)
    render((-3, -11, 3) if VIEW != "Wave" else (-3, -8, 9), (0, 0, z), {"Digit": 1.4, "Talon": 2., "Gauntlet": 3.8, "Shard": 2}.get(VIEW, 5.6), 480, 640, os.path.join(OUT, VIEW + "-look.png"))
    left = None
    if both:
        left = low.copy(); left.data = low.data.copy(); scene.collection.objects.link(left); left.data.transform(Matrix.Diagonal((-1, 1, 1, 1))); left.data.flip_normals(); left.name = VIEW + "L"
    [export(o) for o in (low, left) if o]; sys.exit()

WHAT, CAM = VIEW.split("-"); mid, size = (0, 0, -.45), 5.6
if WHAT == "claw":
    forearm(); [finger(i, *CLAW[i]) for i in range(5)]
else:
    globals()[WHAT]()
if WHAT == "gauntlet":
    size = 3.8
render({"back": (-3, -11, 3), "palm": (3, 11, 2), "side": (12, -2, 1), "tip": (-3, -6, 9)}[CAM], mid, size, 640, 900, OUT)
