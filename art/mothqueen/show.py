# The end of build.py: a picture of the pieces, or their export with the baked skin of the dagger.
def export(name):
    if name == "effects":
        cuts(); shrouds()
    else:
        dagger(); wings(); small_moth(); moth("Queen", 1., True)
    done = {}
    for piece, obs in PIECE.items():
        dg = bpy.context.evaluated_depsgraph_get()
        if piece in ("Dagger", "Stone"):
            for o in obs:
                m = o.modifiers.new("d", "DECIMATE"); m.decimate_type = "DISSOLVE"; m.angle_limit = math.radians(6.5); m.delimit = {"SHARP", "MATERIAL", "UV"}
            dg = bpy.context.evaluated_depsgraph_get()
        bm = bmesh.new(); mats = []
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
        box = np.array([v.co for v in me.vertices])
        print("GAME", piece, sum(len(p.vertices) - 2 for p in me.polygons), "size", (box.max(0) - box.min(0)).round(3))
    if name == "game":
        bake(done["Dagger"])
    for x in done.values():
        x.data.materials.clear()
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, {"game": "mothqueen", "effects": "effects"}[name] + ".glb"), export_format="GLB", export_yup=True, export_materials="NONE", export_animations=False)


def bake(o):
    for x in scene.objects:
        x.select_set(x is o); x.hide_render = x is not o
    bpy.context.view_layer.objects.active = o
    o.data.uv_layers.new(name="UVMap")
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=.002); bpy.ops.uv.select_all(action="SELECT"); bpy.ops.uv.pack_islands(margin=.002, rotate=True)
    bpy.ops.object.mode_set(mode="OBJECT")
    px = 2048
    scene.render.engine = "CYCLES"; scene.cycles.device = "CPU"; scene.cycles.samples = SAMPLES
    scene.render.threads_mode = "FIXED"; scene.render.threads = THREADS; scene.view_settings.view_transform = "Standard"; scene.render.bake.margin = 8
    for channel, field in (("colour", "Base Color"), ("metal", "Metallic"), ("rough", "Roughness"), ("normal", None)):
        img = bpy.data.images.new(channel, px, px); img.colorspace_settings.name = "sRGB" if channel == "colour" else "Non-Color"; undo = []
        for m in o.data.materials:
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
        for m in o.data.materials:
            m.node_tree.links.new(m.node_tree.nodes["Principled BSDF"].outputs[0], m.node_tree.nodes["Material Output"].inputs[0])


if VIEW in ("game", "effects"):
    export(VIEW); sys.exit()

mid = (.05, 0, .86)
VIEWS = {"front": ((0, -12, 1.4), mid, 5.7, 900, 1500), "back": ((3, 11, 2), mid, 5.7, 900, 1500), "side": ((12, -2, 1.2), mid, 5.7, 420, 1500), "three": ((-6, -9, 3), mid, 5.7, 900, 1500),
         "hilt": ((-3, -10, 1.6), (-.2, 0, .55), 2.3, 1300, 1300), "tip": ((-1, -10, 3), (.1, 0, 2.6), 2.1, 900, 1300), "small": ((-3, -11, 2.5), mid, 5.7, 120, 200),
         "wings": ((-4, 10, 2), (0, 0, -.4), 8.2, 1500, 1400), "moths": ((4, -10, 5), (.4, 0, -.2), 5.4, 1500, 1300), "slash": ((3.4, -9, -1.7), (3.4, 0, -1.7), 9.6, 1500, 1000), "shroud": ((-4, 10, 2), (0, 0, 0), 8, 1100, 1100)}
if VIEW == "wings":
    wings(); moth("Queen", 1., True)
elif VIEW == "moths":
    moth("Queen", 1., True)
    small_moth()
    for o in PIECE["Moth"]:
        o.location = (2.1, 0, 0); o.scale = (3, 3, 3)
    for o in PIECE["MothWing"]:
        o.location = (2.1, 0, 0); o.scale = (3, 3, 3); c = o.copy(); scene.collection.objects.link(c); c.rotation_euler = (0, 0, math.pi)
elif VIEW == "slash":
    cuts()
    for name, obs in PIECE.items():
        n = int(name[-1]) - 1
        for o in obs:
            o.location = (2.3*(n % 4), 0, -1.35*(n//4) - (3. if name.startswith("Dart") else 0)); o.rotation_euler = (1.1, 0, 0) if name.startswith("Slash") else (0, 0, 1.2)
elif VIEW == "shroud":
    shrouds()
else:
    dagger()
eye, look, size, w, h = VIEWS[VIEW]
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); scene.collection.objects.link(cam); scene.camera = cam
cam.data.type = "ORTHO"; cam.data.ortho_scale = size; cam.location = eye; cam.rotation_euler = (V(look) - V(eye)).to_track_quat("-Z", "Y").to_euler()
turn = math.atan2(eye[0], -eye[1])  # the lights go round with the camera
for loc, wide, power, col in (((-4, -5, 6), 3, 700, (1, .95, .88)), ((5, -2, 2), 2, 260, (.8, .8, 1)), ((2, 5, 5), 3, 700, (.7, .8, 1)), ((-5, 1, -1), 3, 120, (.8, .7, 1))):
    l = bpy.data.lights.new("a", "AREA"); l.size, l.energy, l.color = wide, power, col
    o = bpy.data.objects.new("a", l); scene.collection.objects.link(o); x, y, z = loc
    o.location = (x*math.cos(turn) - y*math.sin(turn), x*math.sin(turn) + y*math.cos(turn), z); o.rotation_euler = (V((0, 0, .9)) - o.location).to_track_quat("-Z", "Y").to_euler()
world = bpy.data.worlds.new("w"); scene.world = world; world.use_nodes = True; t = world.node_tree
co, sep, ramp, half = (t.nodes.new("ShaderNode" + k) for k in ("TexCoord", "SeparateXYZ", "ValToRGB", "MapRange")); half.inputs[1].default_value = -1
t.links.new(co.outputs["Generated"], sep.inputs[0]); t.links.new(sep.outputs[2], half.inputs[0]); t.links.new(half.outputs[0], ramp.inputs[0]); t.links.new(ramp.outputs[0], t.nodes["Background"].inputs[0])
e = ramp.color_ramp.elements; e[0].color, e[1].color = (.05, .06, .04, 1), (.6, .78, 1, 1); e.new(.44).color = (.1, .12, .07, 1); e.new(.52).color = (.8, .82, .8, 1)
t.nodes["Background"].inputs[1].default_value = .8
r = scene.render; r.engine = "CYCLES"; scene.cycles.device = "CPU"; scene.cycles.samples = SAMPLES; scene.cycles.use_denoising = True
r.threads_mode = "FIXED"; r.threads = THREADS; r.film_transparent = True; scene.view_settings.view_transform = "Standard"
r.resolution_x, r.resolution_y, r.filepath = w, h, OUT
bpy.ops.render.render(write_still=True)
