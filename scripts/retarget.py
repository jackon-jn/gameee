"""Turns sword clips of a UE-style skeleton (glTF/GLB, CC0 packs in docs/CREDITS.md) into whole-body R6 clips.

    PY=/Applications/Blender.app/Contents/Resources/*/python/bin/python3.*   (any Python with numpy)
    $PY -I scripts/retarget.py <clips.json> <folder of the packs> <out.luau>

clips.json lists each clip: {"name", "file", "clip"?, "from"?, "to"?, "speed"?, "loop"?, "travel"?, "aim"?, "toward"?, "hop"?, "hilt"?,
"weapon"?, "then"?}. weapon: whose outline is kept out of the body (OUTLINES, "sword" if not given). then: more parts that go on where this one ends, each with its own file, from, to, speed and aim; "blend" is
the seconds it lies over the end of the part before. hop: [from, to, studs], seconds of the part as it plays: carries
the body up and down again in a leap, for a flip that would turn over on the floor. travel: the clip runs through the world; its path is taken out of
the Root and printed. aim: how far (0 to 1) the blade is turned to point straight ahead, for a stab,
or along "toward" [right, up, back]. R6 has no elbows or knees, so an arm points
from the shoulder to the source hand, a leg from the hip to the source ankle, both slide a little along themselves
where the source bends them, and the blade follows the source fist. A weapon pack has art/<id>/clips.json = {"outline": [14 numbers], "deep"?: [6 numbers], "clips": [...]}, the same numbers
as `guard` in its pack, and writes src/shared/WeaponPacks/<Id>/Motion.luau. Output format: src/shared/MoveClips.luau, plus a
Grip track (the weapon's handle in the Right Arm's space, rotation only; Y along the blade, X along the edge).
"""
import json, struct, sys, os, base64
from multiprocessing import get_context

import numpy as np

FPS = 60
MAX_STUDS, MAX_DEG = 0.012, 0.6  # key reduction
LEG_SLIDE, ARM_SLIDE = 0.55, 0.45  # studs a limb may slide into the body where the source bends it
FLIP = np.diag([-1.0, 1.0, -1.0])  # glTF looks along +Z, Roblox along -Z
BLADE_TILT = 20  # degrees the blade leans from the knuckle line toward the fingertips


def unit(v):
    return v / max(np.linalg.norm(v), 1e-9)


def quat(q):
    x, y, z, w = q / np.linalg.norm(q)
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                     [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


def axis_angle(r):
    """Rotation matrix to axis times angle."""
    c = np.clip((np.trace(r) - 1) / 2, -1, 1)
    a = np.arccos(c)
    v = np.array([r[2, 1] - r[1, 2], r[0, 2] - r[2, 0], r[1, 0] - r[0, 1]])
    if a < 1e-6:
        return np.zeros(3)
    if np.pi - a < 1e-3:  # half a turn: the axis is the largest column of r + 1
        m = r + np.eye(3)
        k = np.argmax(np.diag(m))
        axis = unit(m[:, k])
        return axis * a * (1 if axis @ v >= 0 else -1)
    return v / (2 * np.sin(a)) * a


def rotation(v):
    a = np.linalg.norm(v)
    if a < 1e-9:
        return np.eye(3)
    x, y, z = v / a
    k = np.array([[0, -z, y], [z, 0, -x], [-y, x, 0]])
    return np.eye(3) + np.sin(a) * k + (1 - np.cos(a)) * k @ k


def meshopt(data, count, stride, how):
    """Bytes of a buffer view packed with EXT_meshopt_compression (ATTRIBUTES mode, format 0)."""
    assert data[0] == 0xA0, "unknown meshopt format"
    last = np.frombuffer(data[len(data) - stride:], np.uint8).copy()
    out, at = np.zeros((count, stride), np.uint8), 1
    block = min((8192 // stride) & ~15, 256)
    for start in range(0, count, block):
        n = min(block, count - start)
        groups = (n + 15) // 16
        for k in range(stride):
            modes, at = data[at:at + (groups + 3) // 4], at + (groups + 3) // 4
            values = np.zeros(groups * 16, np.uint8)
            for i in range(groups):
                bits = (0, 2, 4, 8)[modes[i // 4] >> (i % 4 * 2) & 3]
                if bits == 8:
                    values[i * 16:i * 16 + 16] = np.frombuffer(data[at:at + 16], np.uint8)
                    at += 16
                elif bits:
                    packed, at, full = data[at:at + bits * 2], at + bits * 2, (1 << bits) - 1
                    for m in range(16):
                        per = 8 // bits
                        v = packed[m // per] >> (8 - bits - m % per * bits) & full
                        if v == full:  # did not fit: the whole byte follows the group
                            v, at = data[at], at + 1
                        values[i * 16 + m] = v
            values = (values >> 1) ^ (-(values & 1).astype(np.int8)).astype(np.uint8)
            column = (np.cumsum(values[:n].astype(np.uint32)) + last[k]).astype(np.uint8)
            out[start:start + n, k] = column
            last[k] = column[-1]
    raw = out.tobytes()
    if how == "QUATERNION":
        v = np.frombuffer(raw, "<i2").reshape(-1, 4)
        xyz = v[:, :3] / np.sqrt(2) / (v[:, 3:] | 3)
        q, biggest = np.zeros((count, 4)), v[:, 3] & 3
        for i in range(3):
            q[np.arange(count), (biggest + 1 + i) & 3] = xyz[:, i]
        q[np.arange(count), biggest] = np.sqrt(np.maximum(0, 1 - (xyz ** 2).sum(1)))
        return np.round(q * 32767).astype("<i2").tobytes()
    if how == "EXPONENTIAL":
        v = np.frombuffer(raw, "<i4")
        return np.ldexp((v << 8 >> 8).astype(float), v >> 24).astype("<f4").tobytes()
    assert how in (None, "NONE"), how
    return raw


class Gltf:
    TYPES = {"SCALAR": 1, "VEC3": 3, "VEC4": 4, "MAT4": 16}

    def __init__(self, path):
        raw = open(path, "rb").read()
        if raw[:4] == b"glTF":
            n = struct.unpack("<I", raw[12:16])[0]
            self.j = json.loads(raw[20:20 + n])
            self.bins = [raw[28 + n:]]
        else:
            self.j = json.loads(raw)
            here = os.path.dirname(path)
            self.bins = []
            for b in self.j["buffers"]:
                uri = b["uri"]
                if uri.startswith("data:"):
                    self.bins.append(base64.b64decode(uri.split(",", 1)[1]))
                else:
                    self.bins.append(open(os.path.join(here, os.path.basename(uri)), "rb").read())
        self.views = {}
        self.nodes = self.j["nodes"]
        self.parent = {c: i for i, n in enumerate(self.nodes) for c in n.get("children", [])}
        self.index = {n.get("name", ""): i for i, n in enumerate(self.nodes)}
        self.order = []
        todo = [i for i in range(len(self.nodes)) if i not in self.parent]
        while todo:
            i = todo.pop()
            self.order.append(i)
            todo += self.nodes[i].get("children", [])

    def view(self, i):
        v = self.j["bufferViews"][i]
        packed = v.get("extensions", {}).get("EXT_meshopt_compression")
        if not packed:
            at = v.get("byteOffset", 0)
            return self.bins[v["buffer"]][at:at + v["byteLength"]]
        if i not in self.views:
            at = packed.get("byteOffset", 0)
            self.views[i] = meshopt(self.bins[packed["buffer"]][at:at + packed["byteLength"]], packed["count"],
                                    packed["byteStride"], packed.get("filter"))
        return self.views[i]

    def read(self, i):
        a = self.j["accessors"][i]
        kind, top = {5126: ("<f4", 1), 5122: ("<i2", 32767), 5120: ("i1", 127)}[a["componentType"]]
        w = self.TYPES[a["type"]]
        size = np.dtype(kind).itemsize * w
        stride = self.j["bufferViews"][a["bufferView"]].get("byteStride", size)
        data = np.frombuffer(self.view(a["bufferView"]), np.uint8, offset=a.get("byteOffset", 0))
        rows = np.stack([data[k * stride:k * stride + size] for k in range(a["count"])])
        return np.frombuffer(rows.tobytes(), kind).reshape(-1, w) / top

    def clip(self, name=None):
        a = next(a for a in self.j["animations"] if name is None or a["name"] == name)
        tracks = {}
        for c in a["channels"]:
            s = a["samplers"][c["sampler"]]
            tracks[c["target"].get("node"), c["target"]["path"]] = (
                self.read(s["input"])[:, 0], self.read(s["output"]), s.get("interpolation", "LINEAR"))
        return tracks, max(t[0][-1] for t in tracks.values())

    def world(self, tracks, t):
        """World (rotation, position) of every node at t; tracks = {} gives the bind pose."""
        rot, pos, size = {}, {}, {}
        for i in self.order:
            n = self.nodes[i]
            local = []
            for path, rest in (("translation", [0, 0, 0]), ("rotation", [0, 0, 0, 1]), ("scale", [1, 1, 1])):
                track = tracks.get((i, path))
                if track is None:
                    local.append(np.array(n.get(path, rest), float))
                    continue
                times, values, how = track
                k = int(np.clip(np.searchsorted(times, t, "right") - 1, 0, len(times) - 1))
                a, b = values[k], values[min(k + 1, len(times) - 1)]
                span = times[min(k + 1, len(times) - 1)] - times[k]
                f = 0 if how == "STEP" or span <= 0 else np.clip((t - times[k]) / span, 0, 1)
                if path == "rotation" and a @ b < 0:
                    b = -b
                local.append(a + (b - a) * f)
            p = self.parent.get(i)
            r0, p0, s0 = (rot[p], pos[p], size[p]) if p is not None else (np.eye(3), np.zeros(3), 1.0)
            rot[i] = r0 @ quat(local[1])
            pos[i] = p0 + r0 @ (local[0] * s0)
            size[i] = s0 * float(local[2].mean())
        return rot, pos


UE = dict(hipL="thigh_l", hipR="thigh_r", footL="foot_l", footR="foot_r", armL="upperarm_l", armR="upperarm_r",
          handL="hand_l", handR="hand_r", head="head", foreR="lowerarm_r")
KAYKIT = dict(hipL="upperleg.l", hipR="upperleg.r", footL="foot.l", footR="foot.r", armL="upperarm.l",
              armR="upperarm.r", handL="hand.l", handR="hand.r", head="head", foreR="lowerarm.r", slot="handslot.r")


def basis(up, right):
    """Rotation whose Y is up and X is close to right."""
    y = unit(up)
    x = unit(right - y * (right @ y))
    return np.stack([x, y, np.cross(x, y)], 1)


def swing(a, b):
    """Shortest turn from unit a to unit b."""
    v = np.cross(a, b)
    return rotation(unit(v) * np.arctan2(np.linalg.norm(v), a @ b)) if np.linalg.norm(v) > 1e-9 else np.eye(3)


def retarget(g, tracks, times, travel=False, aim=0, toward=(0, 0, -1)):
    names = UE if "thigh_l" in g.index else KAYKIT
    ids = {k: g.index[v] for k, v in names.items()}
    bind_r, bind_p = g.world({}, 0)
    P = lambda pos, k: FLIP @ pos[ids[k]]
    mid = lambda pos, a, b: (P(pos, a) + P(pos, b)) / 2
    floor = min(P(bind_p, "footL")[1], P(bind_p, "footR")[1])
    leg = mid(bind_p, "hipL", "hipR")[1] - floor
    scale = 2 / leg
    arm_len = np.linalg.norm(P(bind_p, "armR") - P(bind_p, "handR"))
    head0 = FLIP @ bind_r[ids["head"]]
    out = {k: [] for k in ("Root", "Neck", "LeftHip", "RightHip", "LeftShoulder", "RightShoulder", "Grip")}
    tips = []
    for t in times:
        rot, pos = g.world(tracks, t)
        hips, chest = mid(pos, "hipL", "hipR"), mid(pos, "armL", "armR")
        # chest: up along the spine, right along the shoulders
        T = basis(chest - hips, P(pos, "armR") - P(pos, "armL"))
        hip = (hips - [0, floor, 0]) * scale + [0, -3, 0]  # HumanoidRootPart space: the floor is 3 below
        feet = {}
        lift = 0.0
        for side, k in ((-1, "L"), (1, "R")):
            joint = hip + T @ np.array([0.5 * side, 0, 0])
            foot = (P(pos, "foot" + k) - [0, floor, 0]) * scale + [0, -3, 0]
            # the source's stance is narrower or wider than R6's hips: keep the foot's place under its own hip
            foot = foot + (joint - ((P(pos, "hip" + k) - [0, floor, 0]) * scale + [0, -3, 0])) * [1, 0, 1]
            feet[k] = foot
            short = 2 - np.linalg.norm(foot - joint)
            lift = max(lift, (short - LEG_SLIDE) * max(unit(joint - foot)[1], 0))
        hip = hip + [0, lift, 0]
        out["Root"].append((T, hip + T @ np.array([0, 1.0, 0])))
        for side, k, joint_name in ((-1, "L", "LeftHip"), (1, "R", "RightHip")):
            joint = hip + T @ np.array([0.5 * side, 0, 0])
            d = T.T @ (feet[k] - joint)
            R = swing(np.array([0, -1.0, 0]), unit(d))
            # the toes keep the source's heading: turn the leg about itself
            slide = unit(d) * (np.clip(np.linalg.norm(d), 2 - LEG_SLIDE, 2 + 0.25) - 2)
            v = np.array([-0.5 * side, 0, 0])
            out[joint_name].append((R, v - R @ v + slide))
        out["Neck"].append((T.T @ (FLIP @ rot[ids["head"]] @ head0.T), np.zeros(3)))
        arms = {}
        for side, k, joint_name in ((-1, "L", "LeftShoulder"), (1, "R", "RightShoulder")):
            d = T.T @ (P(pos, "hand" + k) - P(pos, "arm" + k))
            bent = np.clip(1 - np.linalg.norm(d) / arm_len, 0, 1)
            arms[k] = (unit(d), min(bent * 1.5, ARM_SLIDE))
        # the fist: blade across the knuckles toward the thumb, edge toward the fingertips
        if "slot" in ids:
            r = FLIP @ rot[ids["slot"]]
            blade, edge = r[:, 1], r[:, 0]
        else:
            q = lambda n: FLIP @ pos[g.index[n]]
            blade = unit(q("index_01_r") - q("pinky_01_r"))
            edge = unit((q("index_01_r") + q("pinky_01_r")) / 2 - q("hand_r"))
            edge = unit(edge - blade * (edge @ blade))
            a = np.radians(BLADE_TILT)
            blade, edge = blade * np.cos(a) + edge * np.sin(a), edge * np.cos(a) - blade * np.sin(a)
        if aim:
            blade = unit(blade * (1 - aim) + unit(np.array(toward, float)) * aim)
            edge = unit(edge - blade * (edge @ blade))
        B = np.stack([edge, blade, np.cross(edge, blade)], 1)  # X Y Z of the handle, world
        for side, k, joint_name in ((-1, "L", "LeftShoulder"), (1, "R", "RightShoulder")):
            d, slide = arms[k]
            R = swing(np.array([0, -1.0, 0]), d)
            v = np.array([0.5 * side, 0, 0])  # the arm hangs beside its pivot: turn it about its own top
            out[joint_name].append((R, v - R @ v - d * slide))
            if k == "R":
                out["Grip"].append((R.T @ T.T @ B, np.zeros(3)))
                hand = np.array([1.0, 0.5, 0]) + v - R @ v - d * slide + R @ np.array([0.5, -1.5, 0])
                tips.append(hip + T @ (np.array([0, 1.0, 0]) + hand) + blade * 4.5)
    if travel:
        path = np.array([p * [1, 0, 1] for _, p in out["Root"]])
        w = np.exp(-0.5 * (np.arange(-24, 25) / 8) ** 2)
        smooth = np.stack([np.convolve(np.pad(path[:, i], 24, "edge"), w / w.sum(), "valid") for i in range(3)], 1)
        smooth -= smooth[-1]  # ends where the next clip starts
        base = path[-1] * 1.0
        out["Root"] = [(T, p - q - base) for (T, p), q in zip(out["Root"], smooth)]
        print("  path ahead (studs, each 0.1 s):", " ".join(f"{-z:.1f}" for z in (smooth[:, 2] - smooth[0, 2])[::FPS // 10]))
    # A stiff R6 leg tips on its corner when it leans: carry the body so that no corner goes under the floor.
    corners = np.array([[x, -1.0, z] for x in (-0.5, 0.5) for z in (-0.5, 0.5)])
    under = []
    for i, (T, C) in enumerate(out["Root"]):
        low = 0.0
        for side, name in ((-1, "LeftHip"), (1, "RightHip")):
            R, v = out[name][i]
            leg = np.array([side, -1.0, 0]) + v + (np.array([-0.5 * side, -1.0, 0]) + corners) @ R.T
            low = min(low, (C + leg @ T.T)[:, 1].min() + 3)
        under.append(-low)
    under = np.pad(under, 12, "edge")
    peak = np.array([under[max(i - 4, 0) : i + 5].max() for i in range(len(under))])
    w = np.exp(-0.5 * (np.arange(-8, 9) / 3) ** 2)
    raised = np.convolve(peak, w / w.sum(), "same")[12:-12]
    out["Root"] = [(T, C + [0, up, 0]) for (T, C), up in zip(out["Root"], raised)]
    return out, np.array(tips) + np.stack([raised * 0, raised, raised * 0], 1)


# Outlines of the held weapons in the handle's space, as Shared.WeaponGuard's OUTLINE has them: X edge, Y length. Lowest
# and highest point, then the left and right edge of six even slices from bottom to top.
OUTLINES = {
    "sword": (-1.24, 5.74, ((-.75, .75), (-1.2, 1.1), (-.7, .65), (-.25, .25), (-.14, .14), (-.1, .1))),
    "staff": (-3.53, 4.91, ((-.33, .33), (-.1, .1), (-.12, .12), (-1.05, 1.07), (-1.09, 1.12), (-.5, .51))),
}
DEEP = {"staff": (.1, .08, .1, .16, .4, .1)}  # front and back of each slice, as in Shared.WeaponGuard


def outline(name):
    """Points of the outline, and which of them may brush the left arm and need less room (the hilt)."""
    low, high, slices = OUTLINES[name]
    points = np.array([[0, low, 0], [0, high, 0]] + [[x, low + (high - low) * (k + part) / 6, 0]
                      for k, (a, b) in enumerate(slices) for part in (0.2, 0.7) for x in (a, (a + b) / 2, b)]
                      + [[0, low + (high - low) * (k + part) / 6, z] for k, d in enumerate(DEEP.get(name, []))
                         for part in (0.1, 0.4, 0.7, 1) for z in (-d, d)], float)
    return points, (points[:, 1] < 0.5) & (points[:, 1] > -1.3)


ROOM = 0.14  # studs the blade keeps from the body and the floor


def clear(out, hilt=True, weapon="sword"):
    """Turns the wrist, smoothly over time, so the sword stays out of the body and the floor. The live guard in
    Shared.WeaponGuard looks at one frame at a time, so in a fast swing it would snap."""
    BLADE, HILT = outline(weapon)
    n = len(out["Root"])
    stack = lambda k: (np.array([r for r, _ in out[k]]), np.array([p for _, p in out[k]]))
    T, C = stack("Root")
    at = lambda A, a, v: a + np.einsum("nij,j->ni", A, np.array(v, float))

    def limb(joint, pivot, middle):
        R, p = stack(joint)
        W = T @ R
        return W, at(W, at(T, C, pivot) + np.einsum("nij,nj->ni", T, p), middle)

    arm, arm_at = limb("RightShoulder", (1, 0.5, 0), (0.5, -0.5, 0))
    hand = at(arm, arm_at, (0, -1, 0))
    held = arm @ stack("Grip")[0]
    N, _ = stack("Neck")
    head = T @ N
    boxes = [(T, C, (1, 1, 0.5)), (head, at(head, at(T, C, (0, 1, 0)), (0, 0.5, 0)), (0.6, 0.6, 0.6)),
             (*limb("LeftHip", (-1, -1, 0), (0.5, -1, 0)), (0.5, 1, 0.5)), (*limb("RightHip", (1, -1, 0), (-0.5, -1, 0)), (0.5, 1, 0.5)),
             (*limb("LeftShoulder", (-1, 0.5, 0), (-0.5, -0.5, 0)), (0.5, 1, 0.5))]
    if weapon in DEEP:  # a long shaft also swings back along the arm that holds it (WeaponGuard.sleeve)
        boxes.insert(0, (arm, at(arm, arm_at, (0, 0.45, 0)), (0.45, 0.5, 0.45)))
    w = np.exp(-0.5 * (np.arange(-9, 10) / 3) ** 2)
    w /= w.sum()

    def push(turn):
        """One step out for each frame, and how deep its worst point was."""
        B = np.array([rotation(v) for v in turn]) @ held
        reach = np.einsum("nij,kj->nki", B, BLADE)
        pts = hand[:, None] + reach
        depth, way = -3 + ROOM - pts[..., 1], np.zeros_like(pts)
        way[..., 1] = 1
        for A, a, half in boxes:
            q = np.einsum("nji,nkj->nki", A, pts - a[:, None])
            gap = np.array(half) + ROOM - np.abs(q)
            axis = gap.argmin(-1)
            d = gap.min(-1) - np.where(HILT, 9 if A is boxes[-1][0] or not hilt else ROOM - 0.06, 0)
            side = np.zeros_like(q)
            np.put_along_axis(side, axis[..., None], np.sign(np.take_along_axis(q, axis[..., None], -1)), -1)
            side = np.einsum("nij,nkj->nki", A, side)
            worse = d > depth
            depth, way = np.where(worse, d, depth), np.where(worse[..., None], side, way)
        k = depth.argmax(1)
        f = np.arange(n)
        d, r, u = depth[f, k], reach[f, k], way[f, k]
        c = np.cross(r, u)
        step = c / np.maximum((c * c).sum(1), 0.3)[:, None] * np.maximum(d, 0)[:, None]
        return np.array([axis_angle(rotation(s) @ rotation(v)) for s, v in zip(step, turn)]), d

    before = push(np.zeros((n, 3)))[1]
    if before.max() <= 0:
        return out
    smooth = lambda v: np.stack([np.convolve(np.pad(v[:, a], 9, "edge"), w, "valid") for a in range(3)], 1)
    rough = lambda v: np.degrees(np.linalg.norm(np.diff(v, 2, axis=0), axis=1).max())
    # The nearest way out can be a dead end (between the shoulder and the head), so it starts from several leans.
    ways = [np.zeros(3)] + [np.radians(a) * np.array([np.cos(b), 0, np.sin(b)]) for a in (35, 60) for b in np.arange(8) * np.pi / 4]
    ways += [np.array([0, np.radians(a), 0]) for a in (-50, 50)]
    where = smooth((before > 0)[:, None] * np.ones(3))
    where /= where.max()
    best = None
    for lean in ways:
        turn = where * np.einsum("nij,j->ni", T, lean)
        for i in range(240):
            turn, _ = push(turn)
            turn += (smooth(turn) - turn) * 0.35 * (1 - i / 240)
        for _ in range(4):
            turn, deep = push(turn)
        score = max(deep.max() - 0.05, 0) * 1000 + rough(turn)
        if best is None or score < best[0]:
            best = (score, turn, deep.max())
        if score < 13:
            break
    _, turn, deep = best
    print(f"  blade cleared: {before.max() - ROOM:.2f} studs deep before, {deep - ROOM:.2f} after; turned up to"
          f" {np.degrees(np.linalg.norm(turn, axis=1).max()):.0f} deg, roughness {rough(turn):.0f}")
    G = np.transpose(arm, (0, 2, 1)) @ np.array([rotation(v) for v in turn]) @ held
    out["Grip"] = [(g, np.zeros(3)) for g in G]
    return out


def key(t, pose):
    r, p = pose
    return [round(float(t), 4)] + [round(float(x), 3) + 0.0 for x in (*p, *axis_angle(r))]


def thin(times, poses):
    keep = {0, len(times) - 1}
    turns = [axis_angle(poses[0][0].T @ r) for r, _ in poses]

    def split(i, j):
        if j - i < 2:
            return
        (ra, pa), (rb, pb) = poses[i], poses[j]
        by = axis_angle(ra.T @ rb)
        top, at = 0, i
        for k in range(i + 1, j):
            f = (times[k] - times[i]) / (times[j] - times[i])
            r = ra @ rotation(by * f)
            e = max(np.linalg.norm(pa + (pb - pa) * f - poses[k][1]) / MAX_STUDS,
                    np.degrees(np.linalg.norm(axis_angle(r.T @ poses[k][0]))) / MAX_DEG)
            if e > top:
                top, at = e, k
        if top > 0.9:
            keep.add(at)
            split(i, at)
            split(at, j)

    split(0, len(times) - 1)
    return [key(times[k], poses[k]) for k in sorted(keep)]


HEAD = """--!strict
-- GENERATED by scripts/retarget.py from CC0 motion packs (docs/CREDITS.md): do not edit by hand. Shared.MoveAnims reads
-- it. Each track is a flat list of keys, 7 numbers each: time (s), position x y z (studs), rotation axis times angle
-- x y z (radians), in the joint's Part0 space; Grip is the weapon's handle in the Right Arm's space.
-- stylua: ignore
return {"""


def join(a, b, tips_a, tips_b, k):
    """Clip `b` after clip `a`: the first `k` frames of `b` lie over the last ones of `a` and fade in."""
    w = np.arange(k) / k
    w = w * w * (3 - 2 * w)
    out = {}
    for joint in a:
        mixed = []
        for f, (ra, pa), (rb, pb) in zip(w, a[joint][-k:], b[joint][:k]):
            mixed.append((ra @ rotation(axis_angle(ra.T @ rb) * f), pa + (pb - pa) * f))
        out[joint] = a[joint][:-k] + mixed + b[joint][k:]
    f = w[:, None]
    return out, np.concatenate([tips_a[:-k], tips_a[-k:] * (1 - f) + tips_b[:k] * f, tips_b[k:]])


def build(c, packs):
    """One row of clips.json with all its parts: seconds, tip of the blade, poses."""
    out = None
    for part in [c, *c.get("then", [])]:
        g = Gltf(os.path.join(packs, part["file"]))
        tracks, whole = g.clip(part.get("clip"))
        a, b, speed = part.get("from", 0), part.get("to", whole), part.get("speed", 1)
        long = (b - a) / speed
        more = np.linspace(0, long, max(round(long * FPS), 1) + 1) if out is None else np.arange(int(long * FPS) + 1) / FPS
        poses, ends = retarget(g, tracks, a + more * speed, part.get("travel", False), part.get("aim", 0),
                               part.get("toward", (0, 0, -1)))
        if "hop" in part:
            start, end, high = part["hop"]
            f = np.clip((more - start) / (end - start), 0, 1)
            up = np.stack([f * 0, 4 * high * f * (1 - f), f * 0], 1)
            poses["Root"] = [(r, p + u) for (r, p), u in zip(poses["Root"], up)]
            ends = ends + up
        if out is None:
            out, tips, times = poses, ends, more
        else:
            out, tips = join(out, poses, tips, ends, max(int(round(part.get("blend", 0) * FPS)), 1))
            times = np.arange(len(tips)) / FPS
    return times, tips, out


def main(spec, packs, target):
    lines, made = [HEAD], []
    clips = json.load(open(spec))
    if isinstance(clips, dict):  # a weapon pack: its own outline, for every clip
        low, high, *sides = clips["outline"]
        OUTLINES["pack"] = (low, high, tuple(zip(sides[::2], sides[1::2])))
        if clips.get("deep"):
            DEEP["pack"] = tuple(clips["deep"])
        clips = [{"weapon": "pack", **c} for c in clips["clips"]]
    for c in clips:
        made.append((c, *build(c, packs)))
    with get_context("fork").Pool(4) as pool:  # each clip on its own processor
        cleared = pool.starmap(clear, [(out, c.get("hilt", True), c.get("weapon", "sword")) for c, _, _, out in made])
    for (c, times, tips, _), out in zip(made, cleared):
        pace = np.linalg.norm(np.diff(tips, axis=0), axis=1) * FPS
        print(f'{c["name"]:16} {times[-1]:.2f}s  tip studs/s:', " ".join(str(int(pace[i:i + 3].max())) for i in range(0, len(pace), 3)))
        lines += [f'\t{c["name"]} = {{', f"\t\tlength = {times[-1]:.4f},", f'\t\tloop = {str(c.get("loop", False)).lower()},',
                  "\t\tleftFront = 0,", "\t\ttracks = {"]
        for joint, poses in out.items():
            lines.append(f"\t\t\t{joint} = {{")
            lines += ["\t\t\t\t" + ", ".join(f"{x:g}" for x in row) + "," for row in thin(times, poses)]
            lines.append("\t\t\t},")
        lines += ["\t\t},", "\t},"]
    lines.append("}\n")
    open(target, "w").write("\n".join(lines))


if __name__ == "__main__":
    for v in ([0, 0, 0], [0.3, -1, 2], [np.pi - 1e-5, 0, 0]):  # self-check: matrix and axis-angle agree
        assert np.allclose(rotation(axis_angle(rotation(np.array(v, float)))), rotation(np.array(v, float)), atol=1e-4)
    main(*sys.argv[1:4])
