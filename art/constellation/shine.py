"""Lets a baked skin show at night: every pixel gives back a share of its own colour, the bright clouds the most.
python3 shine.py <folder with colour.png and glow.png> <share> -> glow2.png there. Needs numpy and Pillow."""
import sys
import numpy as np
from PIL import Image

Image.MAX_IMAGE_PIXELS = None
folder, share = sys.argv[1], float(sys.argv[2])
colour = np.asarray(Image.open(folder + "/colour.png").convert("RGB"), dtype=np.float32).max(2)/255
glow = np.asarray(Image.open(folder + "/glow.png").convert("L"), dtype=np.float32)/255
lit = np.maximum(glow, share*(.35 + .65*colour/max(np.percentile(colour, 98), .01)).clip(0, 1))
Image.fromarray((lit.clip(0, 1)*255).astype(np.uint8)).save(folder + "/glow2.png")
