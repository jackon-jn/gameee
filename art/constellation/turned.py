"""Writes a copy of a .glb whose whole scene is turned about its up axis: python3 turned.py <in> <out> <degrees>.
A Kimodo lunge goes where the words did not say; this makes it go ahead."""
import json, math, struct, sys

source, target, degrees = sys.argv[1], sys.argv[2], float(sys.argv[3])
data = open(source, "rb").read()
size = struct.unpack("<I", data[12:16])[0]
g = json.loads(data[20 : 20 + size])
half = math.radians(degrees) / 2
for scene in g["scenes"]:
    g["nodes"].append({"name": "Turned", "rotation": [0, math.sin(half), 0, math.cos(half)], "children": scene["nodes"]})
    scene["nodes"] = [len(g["nodes"]) - 1]
text = json.dumps(g).encode()
text += b" " * (-len(text) % 4)
rest = data[20 + size :]
with open(target, "wb") as f:
    f.write(struct.pack("<4sII", b"glTF", 2, 20 + len(text) + len(rest)) + struct.pack("<I4s", len(text), b"JSON") + text + rest)
