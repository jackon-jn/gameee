"""Bow shots for the R6 body: scripts/retarget.py, plus what a bow needs and a sword does not.

    <python with numpy> -I art/heavensharp/motion.py art/heavensharp/clips.json <motion-packs folder> <out.luau>

The archers of the source aim to their left. Extra keys of a clip, each a list of [second, value...] with smooth steps
between (seconds of the finished clip):
    "yaw"    degrees the whole body is turned to its left (negative: to its right), so that the shot goes ahead
    "point"  [second, weight 0..1, pitch]: how far the left arm is brought to point straight ahead, at this pitch
    "aside"  how far to the side the bow arm points in this clip, in place of ASIDE
    "pull"   [second, weight 0..1, right, up, back]: the same for the right arm, toward a direction
    "gaze"   weight 0..1 with which the head looks ahead
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "scripts"))
import retarget as R  # noqa: E402

ASIDE = -0.2  # the bow arm points this much to the left, so that the body does not hide the bow from behind


def keys(rows, t):
    rows = np.array(rows, float)
    i = int(np.clip(np.searchsorted(rows[:, 0], t, "right") - 1, 0, max(len(rows) - 2, 0)))
    a, b = rows[i], rows[min(i + 1, len(rows) - 1)]
    f = 0 if b[0] <= a[0] else np.clip((t - a[0]) / (b[0] - a[0]), 0, 1)
    return a[1:] + (b[1:] - a[1:]) * (f * f * (3 - 2 * f))


def spin(degrees):
    a = np.radians(degrees)
    return np.array([[np.cos(a), 0, np.sin(a)], [0, 1, 0], [-np.sin(a), 0, np.cos(a)]])


def part(m, weight):
    return R.rotation(R.axis_angle(m) * weight)


def arm(pose, torso, side, want, weight):
    """Turns an arm about its own top toward a direction of the world."""
    m, slid = pose
    top = np.array([0.5 * side, 0, 0])
    way = m @ np.array([0, -1.0, 0])
    slide = slid - (top - m @ top)
    turn = part(R.swing(way, torso.T @ R.unit(np.array(want, float))), weight)
    return turn @ m, top - turn @ m @ top + turn @ slide


def hand(pose):
    """The middle of the right hand in the space of the torso."""
    m, slid = pose
    return np.array([1, 0.5, 0]) + slid + m @ np.array([0.5, -1.5, 0])


def inside(at):
    return abs(at[0]) < 1.3 and -1.3 < at[1] < 2.4 and abs(at[2]) < 0.95


def round_the_body(rows, reach=2):
    """Swings the right arm forward round chest and head wherever its hand would pass through them."""
    ahead, one = np.array([0.55, 0, -1]), np.eye(3)
    need = np.zeros(len(rows))
    for i, pose in enumerate(rows):
        while need[i] < 1 and inside(hand(arm(pose, one, 1, ahead, need[i]))):
            need[i] += 0.05
    wide = [need[max(i - reach, 0) : i + reach + 1].max() for i in range(len(need))]
    soft = np.convolve(np.pad(wide, reach, "edge"), np.ones(2 * reach + 1) / (2 * reach + 1), "valid")
    for i, pose in enumerate(rows):
        rows[i] = arm(pose, one, 1, ahead, min(max(soft[i], need[i]), 1))


def build(c, packs, plain=R.build):
    times, tips, out = plain(c, packs)
    for i, t in enumerate(times):
        torso, middle = out["Root"][i]
        look = torso @ out["Neck"][i][0]
        if "yaw" in c:
            s = spin(keys(c["yaw"], t)[0])
            torso, middle, look = s @ torso, s @ middle, s @ look
            tips[i] = s @ tips[i]
            out["Root"][i] = (torso, middle)
        if "point" in c:
            weight, pitch = keys(c["point"], t)
            a = np.radians(pitch)
            out["LeftShoulder"][i] = arm(out["LeftShoulder"][i], torso, -1, (c.get("aside", ASIDE), np.sin(a), -np.cos(a)), weight)
        if "pull" in c:
            weight, *want = keys(c["pull"], t)
            out["RightShoulder"][i] = arm(out["RightShoulder"][i], torso, 1, want, weight)
        if "gaze" in c:
            look = part(look, 1 - keys(c["gaze"], t)[0])  # toward no turn at all: straight ahead
            out["Neck"][i] = (torso.T @ look, out["Neck"][i][1])
    if "pull" in c:
        round_the_body(out["RightShoulder"])
    return times, tips, out


if __name__ == "__main__":
    R.build = build
    R.main(*sys.argv[1:4])
