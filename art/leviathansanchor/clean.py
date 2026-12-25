"""Rays that miss the thin foam fingers of the water leave black in the baked pictures: clean.py <baked folder> <out folder> <prefix>
paints it as foam, and fills the empty ground of the normal and roughness pictures, which would bleed into the thin tips from far away."""
import sys
import cv2
import numpy as np

src, out, name = sys.argv[1:4]
load = lambda f: cv2.imread(f"{src}/{f}.png")[..., :3].astype(np.float32)  # blue, green, red
raw = load("colour")
top = raw.max(2)
grey = top - raw.min(2) < 0.22 * np.maximum(top, 5)
foam = np.median(raw[grey & (top > 217)], 0)
water = (~grey & (top > 0)).astype(np.uint8)
# a patch of water that is nearly black everywhere or small, is a miss on a claw, not water
count, label, stats, _ = cv2.connectedComponentsWithStats(water, connectivity=4)
bright = np.bincount(label.ravel(), (top > 85).ravel(), count) / stats[:, 4]
miss = (bright < 0.12) | (stats[:, 4] < 9000)
miss[0] = True
miss = miss[label]
c = np.where(miss[..., None], np.where(grey[..., None], np.maximum(raw, foam), foam), raw * np.clip(69 / np.maximum(top, 5), 1, 4)[..., None])
low = c.max(2) < 66  # what is still darker than the deepest blue: the seam between a miss and water
c[low] = foam
cv2.imwrite(f"{out}/{name}_colour.png", np.clip(c, 0, 255).astype(np.uint8))
n = load("normal")
flat = (n.max(2) < 20) | (n[..., 0] < 150) | (abs(np.linalg.norm(n / 127.5 - 1, axis=2) - 1) > 0.2)
n[flat] = (255, 128, 128)
cv2.imwrite(f"{out}/{name}_normal.png", n.astype(np.uint8))
r = load("rough")
r[r.max(2) < 20] = np.median(r[r.max(2) >= 20])
cv2.imwrite(f"{out}/{name}_rough.png", r.astype(np.uint8))
print("foam", foam, "patches painted", int(((bright < 0.12) & (stats[:, 4] >= 9000)).sum()), "of", count, "seam", round(float(low.mean()), 5), "flat normals", round(float(flat.mean()), 3))
