"""Rays that miss the thin foam fingers of the water leave black in the baked colour: clean.py <in.png> <out.png> paints it as foam."""
import sys
import numpy as np
from PIL import Image
c = np.asarray(Image.open(sys.argv[1]).convert("RGB")).astype(np.float32) / 255
top = c.max(2); grey = top - c.min(2) < 0.22 * np.maximum(top, 0.02)
foam = np.median(c[grey & (top > 0.85)], 0)
dark = np.clip(0.27 / np.maximum(top, 0.02), 1, 4)[..., None]  # the deepest blue of the water is no darker than this
c = np.where(grey[..., None], np.maximum(c, foam), np.minimum(c * dark, 1))
Image.fromarray((c * 255).astype(np.uint8)).save(sys.argv[2], optimize=True)
print("foam", foam, "painted", round(float((grey & (top < 0.8)).mean()), 3))
