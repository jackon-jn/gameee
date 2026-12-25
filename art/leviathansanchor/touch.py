"""Last touches on baked game files, without a new bake (needs numpy, pillow).
  touch.py whirl <water.glb> <out.glb>                 the arms of the eddy run out to points
  touch.py belly <beast.glb> <colour.png> <out.png>    printed lines on the pale throat and belly of the beast
"""
import json, struct, sys
import numpy as np


def load(path):
    raw = bytearray(open(path, "rb").read())
    n = struct.unpack_from("<I", raw, 12)[0]
    return raw, json.loads(raw[20:20 + n]), 20 + n + 8


def view(raw, doc, base, index):  # one accessor as an array that writes into raw
    a = doc["accessors"][index]; b = doc["bufferViews"][a["bufferView"]]
    kind = {5126: "<f4", 5125: "<u4", 5123: "<u2", 5121: "u1"}[a["componentType"]]
    wide = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
    size = np.dtype(kind).itemsize
    assert b.get("byteStride", wide*size) == wide*size
    start = base + b.get("byteOffset", 0) + a.get("byteOffset", 0)
    return np.frombuffer(raw, kind, a["count"]*wide, start).reshape(-1, wide)


def pieces(doc, name):
    return [p for m in doc["meshes"] if m["name"].split(".")[0] == name for p in m["primitives"]]


def whirl(path, out):
    raw, doc, base = load(path)
    prims = pieces(doc, "Whirl"); assert prims, [m["name"] for m in doc["meshes"]]
    for p in prims:
        at = view(raw, doc, base, p["attributes"]["POSITION"])
        x, y = at[:, 0].astype(float), at[:, 1].astype(float)
        r = np.hypot(x, y); unit = r.max()/3.0 if r.max() > 4 else 1.
        r = r/unit; five = 2*np.pi/5
        lead = np.arctan2(y, x) + 1.25*np.log(r + .3)
        k = (lead - .93 + five/2) % five - five/2 + .93  # an arm lies from .35 (foam) to 1.4, its end at .72
        thin = 1 - np.clip((r - 1.2)/(r.max() - 1.2), 0, 1)**2.2
        turn = (k - .72)*(thin - 1)
        at[:, 0] = x*np.cos(turn) - y*np.sin(turn); at[:, 1] = x*np.sin(turn) + y*np.cos(turn)
        a = doc["accessors"][p["attributes"]["POSITION"]]
        print("box", at.min(0), at.max(0), "was", a["min"], a["max"])
        a["min"], a["max"] = at.min(0).tolist(), at.max(0).tolist()
    body = raw[base - 8:]; text = json.dumps(doc, separators=(",", ":")).encode(); text += b" "*(-len(text) % 4)
    open(out, "wb").write(raw[:8] + struct.pack("<III", 20 + len(text) + len(body), len(text), 0x4E4F534A) + text + body)


def belly(path, picture, out):
    from PIL import Image
    raw, doc, base = load(path); im = np.asarray(Image.open(picture).convert("RGB")).astype(np.float32)/255
    H, W = im.shape[:2]; new = im.copy(); done = 0
    teal = np.array([.10, .33, .42])
    for name in ("Head", "Jaw", "Body"):
        for p in pieces(doc, name):
            at = view(raw, doc, base, p["attributes"]["POSITION"]).astype(float); uv = view(raw, doc, base, p["attributes"]["TEXCOORD_0"]).astype(float)
            tri = view(raw, doc, base, p["indices"]).reshape(-1, 3)
            print(name, at.min(0).round(2), at.max(0).round(2), len(tri))
            for t in tri:
                q = uv[t]*[W, H] - .5; lo = np.maximum(np.floor(q.min(0)).astype(int) - 2, 0); hi = np.minimum(np.ceil(q.max(0)).astype(int) + 3, [W, H])
                if (hi <= lo).any(): continue
                X, Y = np.meshgrid(np.arange(lo[0], hi[0]), np.arange(lo[1], hi[1]))
                (ax, ay), (bx, by), (cx, cy) = q; D = (by - cy)*(ax - cx) + (cx - bx)*(ay - cy)
                if abs(D) < 1e-6: continue
                u = ((by - cy)*(X - cx) + (cx - bx)*(Y - cy))/D; v = ((cy - ay)*(X - cx) + (ax - cx)*(Y - cy))/D; w = 1 - u - v
                pad = 1.5/np.sqrt(abs(D)); hit = (u > -pad) & (v > -pad) & (w > -pad)
                if not hit.any(): continue
                P = u[hit][:, None]*at[t[0]] + v[hit][:, None]*at[t[1]] + w[hit][:, None]*at[t[2]]
                yield_lines(new, im, Y[hit], X[hit], P, name, teal); done += hit.sum()
    print("pixels", done, "changed", float((np.abs(new - im).max(2) > .02).mean()))
    Image.fromarray((np.clip(new, 0, 1)*255 + .5).astype(np.uint8)).save(out)


def yield_lines(new, im, Y, X, P, name, teal):
    c = im[Y, X]; pale = np.clip((c.min(1) - .55)/.2, 0, 1)  # only what is white now
    if name == "Body":
        across, along = P[:, 0], P[:, 1]; pale *= np.abs(across) < 2.6  # not the rims of the fins
    else:
        across, along = P[:, 0], P[:, 2]
    wave = across + .10*np.sin(along*2.1) + .05*np.sin(along*5.3 + across*3)
    step = .34; k = np.abs((wave/step) % 1 - .5)*2  # 1 on a line
    thick = .30 + .14*np.sin(along*1.3 + np.floor(wave/step)*2.4)
    line = np.clip((k - (1 - thick))/.10, 0, 1)*pale*.85
    new[Y, X] = c*(1 - line[:, None]) + teal*line[:, None]


if __name__ == "__main__":
    {"whirl": whirl, "belly": belly}[sys.argv[1]](*sys.argv[2:])
