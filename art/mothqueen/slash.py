"""Paints the pictures of the cut and of the dust into art/renders/mothqueen: slash.png with slash-glow.png (8 moments of one cut,
2 columns, 4 rows, the front edge at the top, the start of the cut at the left), flake.png (16 wing scales, 4 by 4) and coat.png
(a tile of scales that lies on a body)."""
import sys
sys.dont_write_bytecode = True
import shapes as S
from scipy.spatial import cKDTree
from brush import *

W, H = 1024, 512
u, v = np.meshgrid((np.arange(W) + .5)/W, (np.arange(H) + .5)/H)
deep = np.array([S.depth(q) for q in u[0]])*np.ones_like(u)
along = u*S.LONG; down = v*deep  # in studs of a cut with radius 1, so that nothing is drawn stretched
soft = blur(rng.standard_normal((H, W)), (22, 9)); soft /= soft.std()

# the ribs leave the front edge and sweep back to the start of the cut; between them the rear edge hangs in scallops
RIBS = 11
lean = along + 1.05*down + .5*down**2
place = lean/S.LONG*RIBS + .35 + .16*np.sin(lean*5.3)
cell, part = np.floor(place), place % 1
arch = np.sin(np.pi*part)**.55  # 0 on a rib, 1 between two
rear = .8 + .17*(1 - arch) - .1*np.abs(part - .5)
gap = np.minimum(part, 1 - part)*S.LONG/RIBS  # studs to the next rib

EYE = (S.LONG*.6, .235, .068)
ex, ed, er = EYE; eye = np.hypot(along - ex, (down - ed)*1.05)/er; crescent = np.hypot(along - ex + er*.34, down - ed - er*.3)/er

# the scales it falls into, each with its own moment to leave: the rear first, the front edge last
spots = rng.random((1500, 2))*(S.LONG + .1, .56) - (.05, .03)
near, who = cKDTree(spots).query(np.dstack((along, down)), 2)
border = (near[..., 1] - near[..., 0])/2; chance = rng.random(len(spots))[who[..., 0]]
sx, sy = spots[who[..., 0]].transpose(2, 0, 1); sv = np.clip(sy/np.interp(sx/S.LONG, u[0], deep[0]), 0, 1)
torn = np.clip(1 - sv*.62, 0, 1)*.6 + sx/S.LONG*.16 + chance*.3


def moment(head, age, light):
    """One moment of the cut. head: how far it has been drawn; age: 0 whole to 1 gone; light: how white it still is."""
    limit = rear*step(head, head - .42, u)**.8 if head < 1 else rear
    inside = limit - v
    c = lerp(PALE, PERI, step(.06, .3, v)); c = lerp(c, PERI*.62 + LILAC*.3, step(.28, .7, v))
    c = lerp(c, PALE, step(.02, .07, gap)*step(.6, .2, v)*.35)                     # light in the middle of a cell
    fan = np.sin(place*np.pi*14)*.5 + .5; c = lerp(c, INDIGO, fan**3*.3*step(.12, .4, v))
    band = step(.3, .16, inside); c = lerp(c, INDIGO, band*.95)
    moon = step(.055, .035, np.abs(inside - .13))*step(.022, .05, gap); c = lerp(c, PALE, moon)
    rib = step(.011, .005, gap - .006*(1 - v))*step(.06, .14, v); c = lerp(c, NIGHT*1.4, rib*.85)
    ring = step(1.45, 1.32, eye); c = lerp(c, NIGHT, ring); c = lerp(c, GOLD, step(1.24, 1.18, eye)*step(1.02, 1.08, eye))
    iris = step(.94, .86, eye)*step(.74, .9, crescent); c = lerp(c, lerp(PERI, WHITE, step(.8, 1.25, crescent)), iris)
    # the front edge: one white line without a break; it is as thin as the cut is there
    line = step(.15, .07, v); c = lerp(c, WHITE, np.maximum(line, light*step(.7, .1, v)*.55*(1 - ring)))
    a = .86 - .22*step(.12, .5, v) + .3*band + .3*moon; a = np.maximum(a, np.maximum(line, np.maximum(ring, rib*.95)))
    a = a*step(-.012, .012, inside)*step(0, .02, v)
    g = np.maximum(line, np.maximum(moon*.8, iris))*(1 - .4*age) + (.3 + .5*light)*step(.7, .1, v)*(1 - band)*(1 - ring)*(1 - rib)
    if age > 0:  # the scales let go: each shrinks to its middle before it is gone
        left = np.clip((torn - age*1.02 + .1)/.1, 0, 1)
        a = a*np.where(left >= 1, 1, (left > 0)*step(0, .003, border - (1 - left)*.016))
        c = lerp(c, WHITE, step(1, .5, left)*step(.1, .4, left)*.5); g = np.maximum(g, step(1, .5, left)*.8*(left > 0))
    return c, a, g


MOMENTS = [(.5, 0, 1), (.82, 0, .8), (1.01, 0, .55), (1.01, .3, .2), (1.01, .48, 0), (1.01, .64, 0), (1.01, .8, 0), (1.01, .93, 0)]
sheet, clear, glow = np.zeros((2048, 2048, 3)), np.zeros((2048, 2048)), np.zeros((2048, 2048))
for i, m in enumerate(MOMENTS):
    x, y = i % 2*W, i//2*H; c, a, g = moment(*m)
    a[:2] = a[-2:] = 0; a[:, :2] = a[:, -2:] = 0
    sheet[y:y + H, x:x + W], clear[y:y + H, x:x + W], glow[y:y + H, x:x + W] = c, a, g
save("slash", sheet, clear); save("slash-glow", glow)


def flake(n, turn, wide, ragged):
    """One scale of a wing: a blunt fan with a stem, ribbed, with two or three teeth at its end."""
    y, x = np.mgrid[:n, :n]/(n - 1)*2 - 1
    x, y = x*np.cos(turn) - y*np.sin(turn), x*np.sin(turn) + y*np.cos(turn)
    t = np.clip((y + .72)/1.4, 0, 1); half = wide*(.12 + .88*np.sin(np.pi*min(1, .5)*t**.7))
    end = .62 + .12*np.cos(x/wide*ragged*np.pi) - .25*(x/wide)**2
    a = step(0, .05, half - np.abs(x))*step(0, .05, end - y)*step(0, .06, y + .72)
    rib = np.sin(x/wide*np.pi*5)*.5 + .5
    return a, np.clip(.62 + .3*rib*step(-.6, .1, y) + .25*step(.3, .6, y), 0, 1)


N = 256; page, mask = np.zeros((4*N, 4*N)), np.zeros((4*N, 4*N))
for i in range(16):
    a, light = flake(N, rng.uniform(0, 6.28), rng.uniform(.26, .5)*(1 if i % 4 else .45), rng.integers(2, 4))
    y, x = i//4*N, i % 4*N; mask[y:y + N, x:x + N], page[y:y + N, x:x + N] = a, light
save("flake", np.repeat(page[..., None]*255, 3, 2), mask)

n = 1024; page, mask = np.zeros((n, n, 3)), np.zeros((n, n))
for i in range(620):  # laid over each other and over the rim, so that the tile has no seam
    k = int(rng.uniform(46, 104)); a, light = flake(k, rng.uniform(0, 6.28), rng.uniform(.3, .5), rng.integers(2, 4))
    hue = lerp(PERI, LILAC, rng.random()) if rng.random() < .72 else lerp(PALE, WHITE, rng.random())
    yy, xx = np.ix_((np.arange(k) + rng.integers(n)) % n, (np.arange(k) + rng.integers(n)) % n)
    page[yy, xx] = lerp(page[yy, xx], hue*light[..., None], a); mask[yy, xx] = np.maximum(mask[yy, xx], a)
save("coat", page, mask)
