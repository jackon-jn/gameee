"""Prints the WeaponGuard OUTLINE rows of the given weapons, measured from src/client/WeaponModels: python3 scripts/outline.py doji ..."""
import base64, pathlib, re, struct, sys

for id_ in sys.argv[1:]:
    text = pathlib.Path(f"src/client/WeaponModels/{id_}.luau").read_text()
    lo, size = (list(map(float, re.search(k + r" = Vector3\.new\(([^)]*)\)", text)[1].split(","))) for k in ("low", "size"))
    more = [p.read_text() for p in pathlib.Path("src/client/WeaponModels").glob(f"{id_}_[0-9].luau")]
    data = "".join(re.search(r'data = "([^"]*)"', t)[1] for t in [text, *more])
    tris = []
    for piece in re.findall(r"\w+:([A-Za-z0-9+/=]+)", data):
        raw = base64.b64decode(piece)
        nv, nf = struct.unpack_from("<HH", raw)
        assert len(raw) == 4 + nv * 12 + nf * 6, (id_, len(raw), nv, nf)
        v = [[lo[i] + x / 65535 * size[i] for i, x in enumerate(struct.unpack_from("<2H", raw, 4 + 12 * n))] for n in range(nv)]
        tris += [[v[i] for i in struct.unpack_from("<3H", raw, 4 + 12 * nv + 6 * n)] for n in range(nf)]
    ys = [p[1] for t in tris for p in t]
    a, b = min(ys), max(ys)
    row = [a, b]
    for s in range(6):
        y0, y1 = a + (b - a) * s / 6, a + (b - a) * (s + 1) / 6
        xs = []
        for t in tris:  # corners inside the slice, and where edges cross its borders
            xs += [x for x, y in t if y0 <= y <= y1]
            for (x1, q1), (x2, q2) in zip(t, t[1:] + t[:1]):
                xs += [x1 + (x2 - x1) * (y - q1) / (q2 - q1) for y in (y0, y1) if (q1 - y) * (q2 - y) < 0]
        row += [min(xs), max(xs)]
    print(f"\t{id_} = {{ {', '.join(f'{x:.2f}'.rstrip('0').rstrip('.') for x in row)} }},")
