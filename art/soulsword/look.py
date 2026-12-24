"""Pictures of the finished soul sword: the light game mesh with its baked textures, nothing else.
Run: Blender -b <out>/soulsword.blend -P art/soulsword/look.py -- <out folder> <samples> <view> ..."""
import bpy, sys, os, math
from mathutils import Vector

OUT, SAMPLES, *VIEWS = sys.argv[sys.argv.index("--") + 1:]
OUT = os.path.abspath(OUT)
S = bpy.context.scene
sword = bpy.data.objects["SoulSword"]
m = bpy.data.materials["soulsword"]
N, L = m.node_tree.nodes, m.node_tree.links
b = next(n for n in N if n.type == "BSDF_PRINCIPLED")


def tex(name, data=True):
    n = N.new("ShaderNodeTexImage")
    n.image = bpy.data.images.load(os.path.join(OUT, name + ".png"))
    n.image.colorspace_settings.name = "Non-Color" if data else "sRGB"
    return n.outputs[0]


L.new(tex("color", False), b.inputs["Base Color"])
L.new(tex("roughness"), b.inputs["Roughness"])
L.new(tex("metalness"), b.inputs["Metallic"])
nm = N.new("ShaderNodeNormalMap")
L.new(tex("normal"), nm.inputs["Color"])
L.new(nm.outputs[0], b.inputs["Normal"])
b.inputs["Emission Color"].default_value = (.04, .72, .6, 1)
gain = N.new("ShaderNodeMath")
gain.operation, gain.inputs[1].default_value = "MULTIPLY", 2.4
L.new(tex("emissive"), gain.inputs[0])
L.new(gain.outputs[0], b.inputs["Emission Strength"])

W = S.world = bpy.data.worlds.new("w")
W.use_nodes = True
W.node_tree.nodes["Background"].inputs[0].default_value = (.055, .075, .1, 1)
W.node_tree.nodes["Background"].inputs[1].default_value = 1


def light(at, size, power, colour, target=(0, 0, .35)):
    d = bpy.data.lights.new("l", "AREA")
    d.size, d.energy, d.color = size, power, colour
    o = bpy.data.objects.new("l", d)
    S.collection.objects.link(o)
    o.location = at
    o.rotation_euler = (Vector(target) - Vector(at)).to_track_quat("-Z", "Y").to_euler()


light((-1.6, -2.0, 1.7), 1.2, 70, (1, .97, .92))
light((1.9, -1.1, .5), .8, 38, (.6, .85, 1))
light((.6, 1.9, 1.3), 1.0, 60, (.55, .95, 1))
light((0, 2.2, -.3), 1.0, 25, (.8, .9, 1))

cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
S.collection.objects.link(cam)
S.camera = cam
S.render.engine = "CYCLES"
S.cycles.device, S.cycles.samples, S.cycles.use_denoising = "CPU", int(SAMPLES), True
S.view_settings.view_transform = "AgX"
S.view_settings.look = "AgX - Medium High Contrast"

# name: camera place, looked-at point, width of the picture in metres, pixels
SHOTS = {
    "front": ((0, -4, .27), (0, 0, .36), .55, (700, 1960)),
    "turned": ((-2.2, -3.3, .5), (0, 0, .36), .55, (700, 1960)),
    "side": ((-4, -.25, .27), (0, 0, .36), .55, (700, 1960)),
    "back": ((0, 4, .27), (0, 0, .36), .55, (700, 1960)),
    "hilt": ((-1.3, -3.6, .5), (0, 0, .03), .5, (1300, 1000)),
    "cross": ((1.3, -3.4, .3), (0, 0, -.2), .45, (1300, 1000)),
    "middle": ((-1.0, -3.6, .6), (-.02, 0, .45), .4, (1300, 1000)),
    "small": ((-1.2, -4, .8), (0, 0, .27), .9, (170, 330)),
}
for v in VIEWS:
    at, to, width, (w, h) = SHOTS[v]
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = width*max(1, h/w)
    cam.location = at
    cam.rotation_euler = (Vector(to) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
    S.render.resolution_x, S.render.resolution_y = w, h
    S.render.filepath = os.path.join(OUT, "view-" + v + ".png")
    bpy.ops.render.render(write_still=True)
