# The end of build.py: a picture of the pieces, or their export with the baked skin.
def export(name):
    """All pieces are baked as one, so that they share one set of pictures; then they part again."""
    {"scythe": scythe, "gate": gate, "effects": effects}[name]()
    dg = bpy.context.evaluated_depsgraph_get()
    bm = bmesh.new(); mats = []; names = list(PIECE); layer = None
    for i, obs in enumerate(PIECE.values()):
        for o in obs:
            m = o.modifiers.new("d", "DECIMATE"); m.decimate_type = "DISSOLVE"; m.angle_limit = math.radians(3 if o.data.materials[0] is EDGE else 6.5); m.delimit = {"SHARP", "MATERIAL"}
    dg = bpy.context.evaluated_depsgraph_get()
    for i, obs in enumerate(PIECE.values()):
        for o in obs:
            me = bpy.data.meshes.new_from_object(o.evaluated_get(dg)); me.transform(Matrix.Rotation(math.pi, 4, "Z"))  # the import turns everything half round
            if me.materials[0] not in mats:
                mats.append(me.materials[0])
            me.polygons.foreach_set("material_index", [mats.index(me.materials[0])]*len(me.polygons))
            me.attributes.new("piece", "INT", "FACE").data.foreach_set("value", [i]*len(me.polygons)); bm.from_mesh(me)
    layer = bm.faces.layers.int["piece"]
    if "Blade" in names:  # cut the blade into six
        for f in bm.faces:
            f[layer] = f[layer] if names[f[layer]] != "Blade" else 100
        for mid_, _, way in borders():
            fs = [f for f in bm.faces if f[layer] == 100]
            geom = list({e for f in fs for e in (*f.edges, *f.verts)}) + fs
            bmesh.ops.bisect_plane(bm, geom=geom, dist=1e-5, plane_co=(-mid_.x, 0, mid_.y), plane_no=(-way.x, 0, way.y))
        names += [f"Blade{n + 1}" for n in range(6)]; first = names.index("Blade1"); marks = list(borders())
        for f in bm.faces:
            if f[layer] == 100:
                c = f.calc_center_median(); p = V((-c.x, c.z)); f[layer] = first + sum((p - m_).dot(way) > 0 for m_, _, way in marks)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    for m in mats:
        me.materials.append(m)
    for obs in PIECE.values():
        for o in obs:
            bpy.data.objects.remove(o)
    one = bpy.data.objects.new(name, me); scene.collection.objects.link(one)
    if name != "effects" and len(more) < 3:  # a third word: only the shapes, no pictures
        bake(one, name)
    me.materials.clear(); which = np.empty(len(me.polygons), int); me.attributes["piece"].data.foreach_get("value", which)
    for i, piece in enumerate(names):
        if not (which == i).any():
            continue
        o = one.copy(); o.data = me.copy(); o.name = o.data.name = piece; scene.collection.objects.link(o)
        bm = bmesh.new(); bm.from_mesh(o.data); layer = bm.faces.layers.int["piece"]
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f[layer] != i], context="FACES"); bm.to_mesh(o.data); bm.free()
        box = np.array([v.co for v in o.data.vertices])
        print("GAME", piece, sum(len(p.vertices) - 2 for p in o.data.polygons), "size", (box.max(0) - box.min(0)).round(3))
    bpy.data.objects.remove(one)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", export_yup=True, export_materials="NONE", export_animations=False)


def bake(o, name):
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
    for channel, field in (("colour", "Base Color"), ("metal", "Metallic"), ("rough", "Roughness"), ("glow", "Glow"), ("normal", None)):
        img = bpy.data.images.new(channel, px, px); img.colorspace_settings.name = "sRGB" if channel == "colour" else "Non-Color"; undo = []
        for m in o.data.materials:
            t = m.node_tree; b = t.nodes["Principled BSDF"]; tex = t.nodes.new("ShaderNodeTexImage"); tex.image = img; t.nodes.active = tex; undo.append((t, tex))
            if field:
                e = t.nodes.new("ShaderNodeEmission")
                if field == "Glow":  # how strongly it shines by itself
                    s = b.inputs["Emission Strength"]
                    if s.links:
                        t.links.new(s.links[0].from_socket, e.inputs[0])
                    else:
                        e.inputs[0].default_value = (0, 0, 0, 1)
                elif b.inputs[field].links:
                    t.links.new(b.inputs[field].links[0].from_socket, e.inputs[0])
                else:
                    v = b.inputs[field].default_value; e.inputs[0].default_value = (v, v, v, 1)
                t.links.new(e.outputs[0], t.nodes["Material Output"].inputs[0]); undo.append((t, e))
        bpy.ops.object.bake(type="EMIT" if field else "NORMAL")
        img.filepath_raw = os.path.join(OUT, f"{name}-{channel}.png"); img.file_format = "PNG"; img.save(); print("BAKED", channel, flush=True)
        for t, n in undo:
            t.nodes.remove(n)
        for m in o.data.materials:
            m.node_tree.links.new(m.node_tree.nodes["Principled BSDF"].outputs[0], m.node_tree.nodes["Material Output"].inputs[0])


if VIEW in ("scythe", "gate", "effects") and os.path.isdir(OUT):
    export(VIEW); sys.exit()

mid, eye = (.7, 0, 1.4), (.7, 0, 4.1)
VIEWS = {"front": ((.7, -14, 1.6), mid, 9.6, 1000, 1500), "back": ((3, 13, 3), mid, 9.6, 1000, 1500), "three": ((-6, -11, 4), mid, 9.6, 1000, 1500), "side": ((14, -3, 1.6), mid, 9.6, 500, 1500),
         "head": ((-1, -12, 5), eye, 5.2, 1500, 1200), "blade": ((4, -9, 6), (1.6, 0, 4.2), 3.6, 1300, 1300), "eye": ((-2, -8, 5), (.1, 0, 4.1), 2.6, 1300, 1300), "effects": ((0, -14, 7), (0, 0, -.1), 8, 1300, 1150), "gate": ((-1.2, -9, 1), (.4, 0, 0), 3.6, 1300, 1000), "small": ((-3, -13, 3), mid, 9.6, 130, 200)}
if VIEW == "gate":
    gate(); PIECE["Band"] and [setattr(o, "location", (1.6, 0, 0)) for o in PIECE["Band"]]
elif VIEW == "effects":
    effects()
    for j, piece in enumerate(("Cut1", "Cut2", "Cut3", "Cut4", "Cut6", "Ring3", "Door1", "Sky", "Splinter")):
        for o in PIECE[piece]:
            o.rotation_euler = (0, 0, .7 if piece[0] in "DS" and piece != "Splinter" else 0); o.location = ((j % 3 - 1)*2.6, 0, (1 - j//3)*2.3 + (.0 if j != 7 else 0))
            if piece == "Sky":  # stands in the door beside it, and once alone
                o.location = (0, 0, -2.3); c = o.copy(); scene.collection.objects.link(c); c.location = (-2.6, 0, -2.3)
    for k, obs in PIECE.items():
        for o in obs:
            o.hide_render = k not in ("Cut1", "Cut2", "Cut3", "Cut4", "Cut6", "Ring3", "Door1", "Sky", "Splinter"); o.data.materials[0].use_backface_culling = True
else:
    scythe()
eye, look, size, w, h = VIEWS[VIEW]
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); scene.collection.objects.link(cam); scene.camera = cam
cam.data.type = "ORTHO"; cam.data.ortho_scale = size; cam.location = eye; cam.rotation_euler = (V(look) - V(eye)).to_track_quat("-Z", "Y").to_euler()
turn = math.atan2(eye[0], -eye[1])  # the lights go round with the camera
for loc, wide, power, col in (((-4, -5, 6), 3, 700, (1, .95, .88)), ((5, -2, 2), 2, 260, (.8, .8, 1)), ((2, 5, 5), 3, 700, (.7, .8, 1)), ((-5, 1, -1), 3, 120, (.8, .7, 1))):
    l = bpy.data.lights.new("a", "AREA"); l.size, l.energy, l.color = wide, power, col
    o = bpy.data.objects.new("a", l); scene.collection.objects.link(o); x, y, z = loc
    o.location = (x*math.cos(turn) - y*math.sin(turn), x*math.sin(turn) + y*math.cos(turn), z + 2.5); o.rotation_euler = (V((0, 0, 3)) - o.location).to_track_quat("-Z", "Y").to_euler()
world = bpy.data.worlds.new("w"); scene.world = world; world.use_nodes = True; t = world.node_tree
co, sep, ramp, half = (t.nodes.new("ShaderNode" + k) for k in ("TexCoord", "SeparateXYZ", "ValToRGB", "MapRange")); half.inputs[1].default_value = -1
t.links.new(co.outputs["Generated"], sep.inputs[0]); t.links.new(sep.outputs[2], half.inputs[0]); t.links.new(half.outputs[0], ramp.inputs[0]); t.links.new(ramp.outputs[0], t.nodes["Background"].inputs[0])
e = ramp.color_ramp.elements; e[0].color, e[1].color = (.05, .06, .04, 1), (.6, .78, 1, 1); e.new(.44).color = (.1, .12, .07, 1); e.new(.52).color = (.8, .82, .8, 1)
t.nodes["Background"].inputs[1].default_value = .8
r = scene.render; r.engine = "CYCLES"; scene.cycles.device = "CPU"; scene.cycles.samples = SAMPLES; scene.cycles.use_denoising = True
r.threads_mode = "FIXED"; r.threads = THREADS; r.film_transparent = True; scene.view_settings.view_transform = "Standard"
r.resolution_x, r.resolution_y, r.filepath = w, h, OUT
bpy.ops.render.render(write_still=True)
