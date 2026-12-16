#!/usr/bin/env python3
"""Procedural SFX for Aevrathos: two themes (myth = Noctis/west, cyber = Cyber Zone/east), pure standard library.
Usage: py -3 scripts/sfx_engine.py --list | --cue X --theme Y [knobs] | --recipe f.json | --selftest"""
import argparse, json, math, os, random, struct, sys, tempfile, wave

FS = 48000
BELL = [(1, 1, 1), (2.76, 0.6, 0.6), (5.4, 0.4, 0.4), (8.93, 0.25, 0.3), (13.34, 0.15, 0.2)]  # inharmonic partials: ratio, amp, decay mult

# Theme palettes: EQ bands are [kind, Hz, dB, Q]; reverb mix/damp/size; max_tail in seconds at knob tail=1.
THEMES = {
    "myth": dict(
        eq=[["lowshelf", 180, 4, 0.7], ["peaking", 450, 1.5, 0.9], ["highshelf", 6000, -5, 0.7], ["lp", 14000, 0, 0.7]],
        reverb=dict(mix=0.45, damp=0.45, size=1.3, gate=False), chorus=dict(rate=0.35, depth_ms=3.0, mix=0.35),
        drive=0.03, bits=16, div=1, bits_grit=6, div_grit=1, glitch=0.0, max_tail=3.0),
    "cyber": dict(
        eq=[["hp", 50, 0, 0.7], ["peaking", 3500, 4, 1.2], ["highshelf", 9000, 2, 0.7]],
        reverb=dict(mix=0.3, damp=0.15, size=0.5, gate=True), chorus=None,
        drive=0.2, bits=11, div=2, bits_grit=7, div_grit=6, glitch=0.35, max_tail=0.6),
}

def N(hp=None, lp=None, g=1.0, decay=None, delay=0):
    return dict(type="noise", hp=hp, lp=lp, gain=g, decay=decay, delay=delay)
def O(wave_, ratio=1.0, g=1.0, ring=0, decay=None, delay=0):
    return dict(type="osc", wave=wave_, ratio=ratio, gain=g, ring=ring, decay=decay, delay=delay)
def F(ratio=1.0, mod=2.0, index=4.0, g=1.0, decay=None, delay=0):
    return dict(type="fm", ratio=ratio, mod=mod, index=index, gain=g, decay=decay, delay=delay)
def B(ratio=1.0, g=1.0, decay=1.0, delay=0):
    return dict(type="bell", ratio=ratio, gain=g, decay=decay, delay=delay)
def P(ratio=1.0, g=1.0, damp=0.996, delay=0):
    return dict(type="pluck", ratio=ratio, gain=g, damp=damp, delay=delay)

# Cue presets: dur = body seconds, f = base Hz, sweep = semitones over the body, env = ADSR seconds/level,
# tail = reverb tail factor, lp = cutoff multipliers (start, end).
CUES = {
    "weapon_impact": dict(dur=0.30, f=90, sweep=-10, env=(0.001, 0.10, 0, 0.12), tail=0.4, lp=(1, 0.5),
        myth=[O("sine"), N(150, 3000, 0.9, 0.05), B(3, 0.15, 0.3)],
        cyber=[O("square", 1, 0.7), N(2000, None, 0.8, 0.03), F(3, 1.41, 5, 0.5, 0.12)]),
    "boss_stomp": dict(dur=0.8, f=45, sweep=-14, env=(0.003, 0.35, 0, 0.3), tail=1.0, lp=(0.6, 0.3),
        myth=[O("sine"), O("tri", 2, 0.4), N(None, 400, 0.8, 0.25)],
        cyber=[O("saw", 1, 0.8), O("square", 0.5, 0.5), N(None, 800, 0.6, 0.15)]),
    "boss_roar": dict(dur=1.6, f=70, sweep=5, env=(0.15, 0.3, 0.7, 0.5), tail=0.8, lp=(0.5, 1.5),
        myth=[O("tri"), O("tri", 2, 0.6), O("tri", 3, 0.4), N(200, 900, 0.5)],
        cyber=[O("saw", 1, 0.7, ring=40), F(1, 0.5, 8, 0.6), N(1000, None, 0.3)]),
    "ability_cast": dict(dur=0.7, f=330, sweep=12, env=(0.03, 0.2, 0.4, 0.25), tail=0.8, lp=(0.4, 1.6),
        myth=[B(1, 0.7, 0.6), O("sine", 2, 0.5), N(3000, None, 0.25, 0.4)],
        cyber=[O("saw", 1, 0.5), F(2, 3, 3, 0.6), O("square", 1.5, 0.3, ring=200)]),
    "waystone_activate": dict(dur=1.4, f=220, sweep=7, env=(0.1, 0.4, 0.5, 0.5), tail=1.2, lp=(0.5, 1.5),
        myth=[B(1, 0.8, 1.2), B(1.5, 0.5, 1.0), O("sine", 0.5, 0.6), N(4000, None, 0.12, 0.8)],
        cyber=[F(1, 2, 4, 0.7), O("saw", 1, 0.4), O("square", 2, 0.3, ring=90), N(6000, None, 0.2, 0.3)]),
    "waystone_travel": dict(dur=2.2, f=110, sweep=24, env=(0.4, 0.5, 0.6, 0.7), tail=1.0, lp=(0.3, 2),
        myth=[O("tri", 1, 0.8), O("sine", 2, 0.5), N(300, 2000, 0.5), B(3, 0.2, 1.5)],
        cyber=[O("saw", 1, 0.6), F(1, 1.5, 6, 0.5), N(800, None, 0.5)]),
    "mount_call": dict(dur=0.9, f=200, sweep=-5, env=(0.02, 0.2, 0.5, 0.3), tail=0.8, lp=(1, 1),
        myth=[P(1, 1.0), P(1.5, 0.5), N(None, 1500, 0.2, 0.08)],
        cyber=[O("square", 1, 0.5), F(2, 1, 5, 0.6), O("saw", 0.5, 0.4)]),
    "beacon_ping": dict(dur=0.5, f=880, sweep=0, env=(0.002, 0.25, 0, 0.2), tail=0.6, lp=(1, 1),
        myth=[B(1, 1.0, 0.4), O("sine", 2, 0.3)],
        cyber=[O("sine", 1, 0.8), F(1, 3.01, 2, 0.5), O("square", 2, 0.2, ring=300)]),
    "zone_discover": dict(dur=1.8, f=262, sweep=0, env=(0.05, 0.3, 0.6, 0.6), tail=1.5, lp=(1, 1),
        myth=[B(1, 0.7, 1.2), B(1.5, 0.6, 1.3, delay=0.12), B(2, 0.6, 1.4, delay=0.24), O("sine", 0.5, 0.4)],
        cyber=[F(1, 2, 3, 0.6), F(1.5, 2, 3, 0.6, delay=0.1), F(2, 2, 3, 0.6, delay=0.2), O("saw", 0.5, 0.3)]),
    "ui_page_turn": dict(dur=0.35, f=1000, sweep=0, env=(0.02, 0.1, 0.2, 0.2), tail=0.15, lp=(1, 1),
        myth=[N(800, 5000, 1.0, 0.15), N(None, 300, 0.3, 0.05)],
        cyber=[N(3000, None, 0.8, 0.1), O("square", 1, 0.2, decay=0.03)]),
    "ui_pen_scratch": dict(dur=0.5, f=1500, sweep=0, env=(0.01, 0.15, 0.4, 0.2), tail=0.1, lp=(1, 1),
        myth=[N(2500, 6000, 1.0), O("tri", 0.5, 0.1, ring=45)],
        cyber=[N(4000, None, 0.7), O("square", 1, 0.3, ring=120)]),
    "chronicler_bell": dict(dur=2.5, f=330, sweep=0, env=(0.002, 1.2, 0.2, 1.0), tail=1.3, lp=(1, 1),
        myth=[B(1, 1.0, 2.2), B(2, 0.3, 1.2), O("sine", 0.5, 0.5, decay=2.0)],
        cyber=[F(1, 3.5, 6, 0.8, 1.0), O("sine", 1, 0.4, decay=1.5)]),
}

def clamp(x, lo, hi):
    return max(lo, min(hi, x))

def coefs(kind, f0, db, q):
    f0 = clamp(f0, 20, FS * 0.45)
    w = 2 * math.pi * f0 / FS
    cw, sw = math.cos(w), math.sin(w)
    A = 10 ** (db / 40)
    al = sw / (2 * q)
    if kind in ("lowshelf", "highshelf"):
        al = sw / 2 * math.sqrt(2)
        s = 2 * math.sqrt(A) * al
        if kind == "lowshelf":
            b = [A * ((A + 1) - (A - 1) * cw + s), 2 * A * ((A - 1) - (A + 1) * cw), A * ((A + 1) - (A - 1) * cw - s)]
            a = [(A + 1) + (A - 1) * cw + s, -2 * ((A - 1) + (A + 1) * cw), (A + 1) + (A - 1) * cw - s]
        else:
            b = [A * ((A + 1) + (A - 1) * cw + s), -2 * A * ((A - 1) + (A + 1) * cw), A * ((A + 1) + (A - 1) * cw - s)]
            a = [(A + 1) - (A - 1) * cw + s, 2 * ((A - 1) - (A + 1) * cw), (A + 1) - (A - 1) * cw - s]
    elif kind == "peaking":
        b, a = [1 + al * A, -2 * cw, 1 - al * A], [1 + al / A, -2 * cw, 1 - al / A]
    elif kind == "lp":
        b, a = [(1 - cw) / 2, 1 - cw, (1 - cw) / 2], [1 + al, -2 * cw, 1 - al]
    elif kind == "hp":
        b, a = [(1 + cw) / 2, -(1 + cw), (1 + cw) / 2], [1 + al, -2 * cw, 1 - al]
    else:
        raise ValueError("unknown filter " + kind)
    return b[0] / a[0], b[1] / a[0], b[2] / a[0], a[1] / a[0], a[2] / a[0]

def filt(x, kind, f, q=0.707, db=0):
    """Biquad; f may be (start, end) Hz for a log sweep, updated every 256 samples."""
    n = len(x)
    out = [0.0] * n
    z1 = z2 = 0.0
    for s in range(0, n, 256):
        fb = f if isinstance(f, (int, float)) else f[0] * (f[1] / f[0]) ** (s / max(n, 1))
        b0, b1, b2, a1, a2 = coefs(kind, fb, db, q)
        for i in range(s, min(s + 256, n)):
            v = x[i]
            y = b0 * v + z1
            z1 = b1 * v - a1 * y + z2
            z2 = b2 * v - a2 * y
            out[i] = y
    return out

def layer(L, m, f, k, rng):
    """One layer's raw samples (length m); k = per-sample log pitch slope from the sweep."""
    t, base = L["type"], f * L.get("ratio", 1)
    if t == "noise":
        y = [rng.uniform(-1, 1) for _ in range(m)]
        if L.get("hp"):
            y = filt(y, "hp", L["hp"])
        if L.get("lp"):
            y = filt(y, "lp", L["lp"])
        return y
    if t == "pluck":  # Karplus-Strong
        size = max(2, int(FS / base))
        buf = [rng.uniform(-1, 1) for _ in range(size)]
        y = []
        for i in range(m):
            j = i % size
            y.append(buf[j])
            buf[j] = L["damp"] * 0.5 * (buf[j] + buf[(j + 1) % size])
        return y
    y, ph, pm = [], 0.0, 0.0
    if t == "bell":
        rates = [math.exp(-1 / (FS * L["decay"] * dm)) for _, _, dm in BELL]
        env = [1.0] * len(BELL)
    for i in range(m):
        fr = base * math.exp(k * i)
        ph += fr / FS
        if t == "osc":
            p, w = ph % 1, L["wave"]
            v = (math.sin(2 * math.pi * ph) if w == "sine" else 2 * abs(2 * p - 1) - 1 if w == "tri"
                 else 2 * p - 1 if w == "saw" else (1.0 if p < 0.5 else -1.0))
            if L.get("ring"):
                v *= math.sin(2 * math.pi * L["ring"] * i / FS)
        elif t == "fm":
            pm += fr * L["mod"] / FS
            v = math.sin(2 * math.pi * ph + L["index"] * math.sin(2 * math.pi * pm))
        else:  # bell
            v = 0.0
            for j, (r, a, _) in enumerate(BELL):
                v += a * env[j] * math.sin(2 * math.pi * ph * r)
                env[j] *= rates[j]
            v /= 2.4
        y.append(v)
    return y

def resolve(cue, theme, knobs):
    """Cue x theme x knobs -> the full recipe dict (JSON-serialisable)."""
    c, th, kn = CUES[cue], THEMES[theme], knobs
    brightness_hz = clamp(1000 * 16 ** kn["brightness"], 300, 18000)
    tail_s = round(kn["tail"] * th["max_tail"] * c["tail"], 3)
    a, d, s, rel = c["env"]
    eq = [list(b) for b in th["eq"]]
    eq.insert(0, ["lowshelf", 150, round((kn["weight"] - 0.5) * 10, 2), 0.7])
    eq.append(["highshelf", 5000, round((kn["brightness"] - 0.5) * 10, 2), 0.7])
    rv = dict(th["reverb"], mix=round(clamp(th["reverb"]["mix"] * (0.3 + kn["tail"] * 1.4), 0, 1), 3),
              decay=round(0.2 + tail_s, 3))
    if tail_s < 0.01:
        rv["mix"] = 0
    return dict(
        cue=cue, theme=theme, seed=kn["seed"], variations=kn["variations"], knobs=dict(kn),
        duration=round(c["dur"] * (1.2 - 0.4 * kn["weight"]), 3), tail=tail_s,
        gain=round(0.5 + 0.5 * kn["intensity"], 3),
        f=round(c["f"] * 2 ** ((kn["pitch"] - (kn["weight"] - 0.5) * 12) / 12), 2),
        sweep=c["sweep"], env=[round(a * (1.6 - 1.2 * kn["intensity"]), 4), d, s, rel],
        lp=[round(clamp(brightness_hz * c["lp"][0], 60, 20000)), round(clamp(brightness_hz * c["lp"][1], 60, 20000))],
        layers=c[theme], drive=round(th["drive"] + kn["grit"] * 0.6 + kn["intensity"] * 0.2, 3),
        crush=dict(bits=round(th["bits"] - kn["grit"] * (th["bits"] - th["bits_grit"])),
                   div=round(th["div"] + kn["grit"] * (th["div_grit"] - th["div"]))),
        stutter=dict(slice_ms=40, prob=round(th["glitch"] * (0.4 + kn["grit"]), 3)),
        chorus=th["chorus"], reverb=rv, eq=eq)

def render(r, var):
    """Recipe + variation index -> list of float samples (peak-normalised, faded)."""
    rng = random.Random(r["seed"] * 1000 + var)
    f = r["f"] * 2 ** ((rng.uniform(-0.5, 0.5) if var else 0) / 12)
    n = int(r["duration"] * FS)
    k = r["sweep"] / 12 * math.log(2) / n
    body = [0.0] * n
    for L in r["layers"]:
        off = int(L.get("delay", 0) * FS)
        y = layer(L, n - off, f, k, rng)
        dec = L.get("decay") if L["type"] != "bell" else None
        for i in range(n - off):
            body[off + i] += y[i] * L["gain"] * (math.exp(-i / FS / dec) if dec else 1)
    a, d, s, rel = r["env"]
    dur = r["duration"]
    for i in range(n):
        t = i / FS
        e = (t / a if t < a else 1 - (1 - s) * (t - a) / d if t < a + d else s) if t < dur - rel else s * (dur - t) / rel
        body[i] *= max(e, 0.0) if t >= a else e
    x = filt(body, "lp", r["lp"])
    peak = max(abs(v) for v in x) or 1.0
    kd = 1 + r["drive"] * 10
    x = [math.tanh(kd * v / peak * r["gain"]) / math.tanh(kd) for v in x]
    q, div = 2 ** (r["crush"]["bits"] - 1), r["crush"]["div"]
    if r["crush"]["bits"] < 16 or div > 1:  # bitcrush + sample-rate reduction
        x = [round(x[i - i % div] * q) / q for i in range(n)]
    sl = int(r["stutter"]["slice_ms"] * FS / 1000)
    if r["stutter"]["prob"] > 0:  # glitch: repeat the previous slice or mute
        for s0 in range(sl, n - sl, sl):
            roll = rng.random()
            if roll < r["stutter"]["prob"] * 0.7:
                x[s0:s0 + sl] = x[s0 - sl:s0]
            elif roll < r["stutter"]["prob"]:
                x[s0:s0 + sl] = [0.0] * sl
    x += [0.0] * int(r["tail"] * FS)
    total = len(x)
    ch = r["chorus"]
    if ch:  # two slowly modulated delay voices
        src, x = x, list(x)
        for v, (rate, base) in enumerate(((ch["rate"], 11), (ch["rate"] * 0.8, 17))):
            for i in range(total):
                dl = (base + ch["depth_ms"] * math.sin(2 * math.pi * rate * i / FS + v)) * FS / 1000
                j = i - int(dl)
                if j > 0:
                    x[i] += ch["mix"] * 0.5 * src[j]
    rv = r["reverb"]
    if rv["mix"] > 0:  # Schroeder: 4 damped combs into 2 allpasses
        wet = [0.0] * total
        for ms in (29.7, 37.1, 41.1, 43.7):
            size = max(2, int(ms * rv["size"] * FS / 1000))
            g = 10 ** (-3 * size / FS / max(rv["decay"], 0.05))
            buf, idx, lp = [0.0] * size, 0, 0.0
            for i in range(total):
                o = buf[idx]
                lp = o * (1 - rv["damp"]) + lp * rv["damp"]
                buf[idx] = x[i] + g * lp
                wet[i] += o * 0.25
                idx = (idx + 1) % size
        for ms in (5.0, 1.7):
            size = max(2, int(ms * FS / 1000))
            buf, idx = [0.0] * size, 0
            for i in range(total):
                v = buf[idx]
                xi = wet[i]
                wet[i] = -0.5 * xi + v
                buf[idx] = xi + 0.5 * v
                idx = (idx + 1) % size
        gate = n + int(0.6 * r["tail"] * FS) if rv["gate"] else total
        for i in range(total):
            x[i] += rv["mix"] * wet[i] * (clamp(1 - (i - gate) / (0.02 * FS), 0, 1) if i > gate else 1)
    for kind, f0, db, qq in r["eq"]:
        x = filt(x, kind, f0, qq, db)
    peak = max(abs(v) for v in x) or 1.0
    x = [v / peak * 10 ** (-1 / 20) for v in x]
    fade = int(0.005 * FS)
    for i in range(min(fade, total)):
        x[i] *= i / fade
        x[total - 1 - i] *= i / fade
    return x

def write_wav(path, x):
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(FS)
        w.writeframes(struct.pack("<%dh" % len(x), *[int(clamp(round(v * 32767), -32768, 32767)) for v in x]))

def read_wav(path):
    with wave.open(path, "rb") as w:
        assert w.getframerate() == FS and w.getnchannels() == 1 and w.getsampwidth() == 2
        raw = w.readframes(w.getnframes())
    return [v / 32768 for v in struct.unpack("<%dh" % (len(raw) // 2), raw)]

def db(v):
    return 20 * math.log10(max(v, 1e-9))

def stats(x):
    return len(x) / FS, db(max(abs(v) for v in x)), db(math.sqrt(sum(v * v for v in x) / len(x)))

def luau_text(name, rec, dur, asset):
    aid = asset or "ASSET_ID"
    return f'''-- (a) Studio command-bar test (run in Studio, then check the printed length)
local s = Instance.new("Sound")
s.SoundId = "rbxassetid://{aid}"
s.Parent = game:GetService("SoundService")
local t = os.clock()
while not s.IsLoaded and os.clock() - t < 10 do task.wait() end
print("IsLoaded", s.IsLoaded, "TimeLength", s.TimeLength, "(expect about {dur:.2f})")
game:GetService("SoundService"):PlayLocalSound(s)

-- (b) Repo wiring: add to Sounds.IDS in src/client/Sounds.luau, only after (a) shows IsLoaded = true
	{name} = "rbxassetid://{aid}", -- sfx_engine "{rec['cue']}" ({rec['theme']}), {dur:.2f} s
-- then play it with
Sounds.play("{name}", partOrPosition)
'''

def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--list", action="store_true")
    ap.add_argument("--selftest", action="store_true")
    ap.add_argument("--cue")
    ap.add_argument("--theme", choices=list(THEMES))
    ap.add_argument("--recipe")
    ap.add_argument("--dump-recipe", action="store_true")
    ap.add_argument("--out", default=os.path.join("build", "sfx"))
    ap.add_argument("--luau", metavar="NAME")
    ap.add_argument("--asset-id")
    for k in ("intensity", "weight", "brightness", "tail", "grit"):
        ap.add_argument("--" + k, type=float, default=0.5 if k != "grit" else 0.3)
    ap.add_argument("--pitch", type=float, default=0)
    ap.add_argument("--variations", type=int, default=1)
    ap.add_argument("--seed", type=int, default=0)
    a = ap.parse_args()
    if a.list:
        print("themes:", ", ".join(THEMES), "\ncues:", ", ".join(CUES))
        return 0
    if a.selftest:
        return selftest()
    if a.recipe:
        with open(a.recipe) as fh:
            rec = json.load(fh)
        if a.variations != 1:
            rec["variations"] = a.variations
    elif a.cue and a.theme and a.cue in CUES:
        kn = {k: clamp(getattr(a, k), 0, 1) for k in ("intensity", "weight", "brightness", "tail", "grit")}
        kn.update(pitch=clamp(a.pitch, -12, 12), variations=max(1, a.variations), seed=a.seed)
        rec = resolve(a.cue, a.theme, kn)
    else:
        ap.error("give --list, --selftest, --recipe FILE or --cue X --theme Y (cues: %s)" % ", ".join(CUES))
    if a.dump_recipe:
        print(json.dumps(rec, indent=1))
        return 0
    os.makedirs(a.out, exist_ok=True)
    for v in range(rec["variations"]):
        x = render(rec, v)
        path = os.path.join(a.out, "%s_%s_%d.wav" % (rec["cue"], rec["theme"], v + 1))
        write_wav(path, x)
        dur, pk, rms = stats(read_wav(path))
        print("%s  %.2f s  peak %.1f dBFS  rms %.1f dBFS" % (path, dur, pk, rms))
        if a.luau:
            with open(path + ".luau.txt", "w") as fh:
                fh.write(luau_text(a.luau if v == 0 else "%s%d" % (a.luau, v + 1), rec, dur, a.asset_id))
    return 0

def selftest():
    fails, tmp, out = [], tempfile.mkdtemp(), {}
    kn = dict(intensity=0.5, weight=0.5, brightness=0.5, tail=0.5, grit=0.3, pitch=0, variations=1, seed=0)
    for cue in CUES:
        for theme in THEMES:
            tag = cue + "/" + theme
            try:
                rec = resolve(cue, theme, kn)
                path = os.path.join(tmp, cue + "_" + theme + ".wav")
                write_wav(path, render(rec, 0))
                x = read_wav(path)
                dur, pk, rms = stats(x)
                if any(math.isnan(v) for v in x):
                    fails.append(tag + ": NaN")
                if abs(dur - (rec["duration"] + rec["tail"])) > 0.01:
                    fails.append("%s: duration %.3f vs recipe %.3f" % (tag, dur, rec["duration"] + rec["tail"]))
                if pk > 0:
                    fails.append("%s: peak %.1f dBFS" % (tag, pk))
                if rms < -40:
                    fails.append("%s: rms %.1f dBFS" % (tag, rms))
                out[tag] = x
            except Exception as e:  # report every failing cue, not just the first
                fails.append("%s: %r" % (tag, e))
    for cue in CUES:
        if cue + "/myth" in out and out[cue + "/myth"] == out.get(cue + "/cyber"):
            fails.append(cue + ": myth and cyber renders are identical")
    print("PASS (%d renders)" % len(out) if not fails else "FAIL\n" + "\n".join(fails))
    return 1 if fails else 0

if __name__ == "__main__":
    sys.exit(main())
