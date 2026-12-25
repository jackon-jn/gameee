"""Makes every ability sound from nothing (numpy + scipy), so all of them are our own.

Run: python3 build.py [role ...]   (needs numpy, scipy and ffmpeg)
Out: out/<role>_<n>.wav to listen to, out/abilities_<n>.mp3 (what is uploaded: many sounds in one file, with gaps)
     and src/client/AbilityFx/SoundBank.luau (where each sound starts and stops in its file, and how loud it plays).
The uploaded ids are in ids.json; a sheet without an id is 0 and stays silent.
"""
import json
import subprocess
import sys
import zlib
from multiprocessing import Pool
from pathlib import Path

import numpy as np
from scipy import signal
from scipy.io import wavfile

SR = 44100
HERE = Path(__file__).parent
OUT = HERE / "out"
BANK = HERE / "../../../src/client/AbilityFx/SoundBank.luau"
GAP = 0.45  # silence between two sounds of a sheet: a slow one is cut a little late
SHEET = 100  # seconds
rng = np.random.default_rng(1)


# ---- building blocks: every one returns a mono array -------------------------------------------------------------------

def time(d):
    return np.arange(int(d * SR)) / SR


def curve(d, points):
    """Frequencies (or anything above 0) at even steps, joined on a log scale."""
    return np.exp(np.interp(time(d), np.linspace(0, d, len(points)), np.log(points)))


def tone(d, points, shape="sine", detune=(0,), wobble=0, rate=6):
    f = curve(d, points) * (1 + wobble * np.sin(2 * np.pi * rate * time(d)))
    out = 0
    for cents in detune:
        phase = np.cumsum(f * 2 ** (cents / 1200)) / SR + rng.random()
        if shape == "sine":
            wave = np.sin(2 * np.pi * phase)
        elif shape == "triangle":
            wave = signal.sawtooth(2 * np.pi * phase, 0.5)
        elif shape == "square":
            wave = np.tanh(3 * np.sin(2 * np.pi * phase))
        else:  # a saw made of 12 partials, so it does not hiss
            wave = sum(np.sin(2 * np.pi * phase * k) / k * (f * k < 9000) for k in range(1, 13)) * 0.6
        out = out + wave
    return out / len(detune)


def noise(d, low=20, high=16000):
    x = rng.standard_normal(int(d * SR))
    return norm(signal.sosfilt(signal.butter(2, [low, min(high, 20000)], "band", fs=SR, output="sos"), x))


def sweep(d, points, wide=0.5):
    """Noise whose band moves through `points` (Hz); `wide` in octaves."""
    centre, out = np.log2(curve(d, points)), 0
    for octave in np.arange(5.5, 14, 0.4):
        f = 2**octave
        out = out + noise(d, f / 1.2, f * 1.2) * np.exp(-0.5 * ((octave - centre) / wide) ** 2)
    return norm(out)


def fall(d, tau, attack=0.004):
    t = time(d)
    return np.minimum(t / attack, 1) * np.exp(-t / tau)


def swell(d, peak=0.45, power=2):
    t = time(d) / d
    k = np.where(t < peak, t / peak, (1 - t) / (1 - peak))
    return np.sin(np.clip(k, 0, 1) * np.pi / 2) ** power


def ping(f, tau, index=3.0, ratio=1.4, d=None):
    """A small bell."""
    d = d or tau * 6
    t = time(d)
    return np.sin(2 * np.pi * f * t + index * np.exp(-t / (tau * 0.4)) * np.sin(2 * np.pi * f * ratio * t)) * fall(d, tau, 0.002)


def norm(x, peak=1.0):
    return x * peak / max(np.abs(x).max(), 1e-9)


def mix(*layers):
    """Layers are (start seconds, gain, sound)."""
    out = np.zeros(max(int(at * SR) + len(x) for at, _, x in layers))
    for at, gain, x in layers:
        i = int(at * SR)
        out[i : i + len(x)] += gain * x
    return out


def drive(x, k=2.0):
    return np.tanh(norm(x) * k) / np.tanh(k)


def low(x, f):
    return signal.sosfilt(signal.butter(2, f, "low", fs=SR, output="sos"), x)


def high(x, f):
    return signal.sosfilt(signal.butter(2, f, "high", fs=SR, output="sos"), x)


def room(x, d=0.5, wet=0.25, bright=6000):
    tail = noise(d, 200, bright) * np.exp(-time(d) * 5 / d)
    echo = signal.fftconvolve(x, tail)
    return mix((0, 1, x), (0.012, wet * np.abs(x).max() / max(np.abs(echo).max(), 1e-9), echo))


def echoes(x, gap=0.11, n=3, keep=0.4):
    return mix(*[(gap * i, keep**i, x) for i in range(n + 1)])


# ---- the words the sounds are made of ----------------------------------------------------------------------------------

def whoosh(d=0.35, points=(300, 2500, 500), peak=0.45, wide=0.5):
    return sweep(d, points, wide) * swell(d, peak)


def pow_(deep=50, d=0.55, body=600, snap=1.0):
    """The anime hit: a drum that falls in pitch, a cartoon "bwop" on top, a slap of air."""
    t = time(d)
    drum = np.sin(2 * np.pi * np.cumsum(deep * (1 + 4 * np.exp(-t / 0.04))) / SR) * fall(d, d / 3)
    return mix(
        (0, 1, drive(drum, 2.5)),
        (0, 0.45, tone(0.16, (body, body / 4), "triangle") * fall(0.16, 0.05)),
        (0, 0.5 * snap, noise(0.2, 200, 2200) * fall(0.2, 0.04, 0.001)),
    )


def boom(deep=42, d=1.3, dirt=1.0):
    air = low(noise(d, 40, 5000), 1500) * fall(d, d / 4)
    return mix((0, 1, pow_(deep, d * 0.8, 420)), (0.02, 0.55 * dirt, air), (0.09, 0.4 * dirt, whoosh(d * 0.7, (900, 300, 90), 0.15)))


def sparkle(n=9, d=0.6, bottom=1500, tau=0.09, up=True):
    """Little bells on a five-note scale."""
    steps = np.array([0, 2, 4, 7, 9, 12, 14, 16, 19, 21])
    pick = np.sort(rng.choice(steps, n, replace=n > len(steps)))
    at = np.sort(rng.random(n)) ** 1.3 * d
    return echoes(mix(*[(a, 0.5 + 0.5 * rng.random(), ping(bottom * 2 ** (s / 12), tau * (0.7 + 0.6 * rng.random()), 1.2))
                        for a, s in zip(at, pick if up else pick[::-1])]), 0.11, 2)


def shwing(f=1800, d=0.5):
    """The glint. Kept soft: a bell with a breath of air, no clang."""
    return mix((0, 0.6, ping(f, 0.12, 2, 1.4, d)), (0, 0.3, ping(f * 2.01, 0.08, 1, 1.5, d)), (0, 0.4, sweep(0.12, (2000, 7000)) * swell(0.12, 0.7)))


def power(d=1.0, f=(110, 660), air=(500, 4000), shake=(6, 18)):
    """Energy gathers: it climbs, trembles faster and faster, and gets louder."""
    t = time(d)
    beat = 1 - 0.35 * (0.5 + 0.5 * np.sin(2 * np.pi * np.cumsum(np.linspace(*shake, len(t))) / SR))
    body = low(tone(d, f, "saw", (-8, 0, 8)), 3200) * beat
    return mix((0, 0.6, body), (0, 0.4, sweep(d, air) * beat)) * (0.12 + 0.88 * (t / d) ** 2) * np.minimum((d - t) / 0.02, 1)


def zip_(d=0.22, f=(300, 3200), shape="triangle"):
    return mix((0, 0.6, tone(d, f, shape) * swell(d, 0.4)), (0, 0.5, sweep(d, (f[0] * 2, f[1] * 2)) * swell(d, 0.6)))


def fire(d=0.6, tau=None, crackles=10):
    """Lapping flame: a rough body, a hiss that breathes, and small crackles."""
    lap = 0.55 + 0.45 * np.interp(time(d), np.linspace(0, d, int(d * 11) + 3), rng.random(int(d * 11) + 3))
    body = drive(noise(d, 110, 420), 2.5) * lap
    hiss = noise(d, 900, 5000) * lap**2
    x = mix((0, 0.8, body), (0, 0.32, hiss), *[
        (rng.random() * max(d - 0.05, 0.01), 0.3 + 0.3 * rng.random(), noise(0.02, 1200, 2600) * fall(0.02, 0.004, 0.0005)) for _ in range(crackles)])[: int(d * SR)]
    return x * fall((len(x) + 1) / SR, tau)[: len(x)] if tau else x


def foomp(d=0.5):
    """Fire catches: air is sucked in, then it goes up."""
    return mix((0, 0.5, whoosh(0.16, (2500, 700), 0.8)), (0.1, 1, pow_(70, 0.35, 380, 0.5)), (0.1, 0.9, fire(d, d / 2.5)))


def bubbles(n=12, d=0.5, f=(350, 900), long=0.06):
    out = []
    for _ in range(n):
        b = f[0] * (f[1] / f[0]) ** rng.random()
        k = long * (0.6 + 0.8 * rng.random())
        out.append((rng.random() * d, 0.4 + 0.6 * rng.random(), tone(k, (b, b * 2.1)) * swell(k, 0.25, 1)))
    return mix(*out)


def splash(d=0.6, deep=300):
    return mix((0, 0.7, sweep(d, (1800, 700, deep), 0.9) * fall(d, d / 4, 0.01)), (0.03, 0.6, bubbles(10, d * 0.7)), (0, 0.5, tone(0.14, (500, 160)) * fall(0.14, 0.05)))


def crystal(n=8, d=0.25, bottom=2200, tau=0.07):
    out = [(rng.random() ** 1.5 * d, 0.4 + 0.6 * rng.random(), ping(bottom * 2 ** (rng.random() * 1.2), tau, 2.2, 2.76)) for _ in range(n)]
    ticks = [(rng.random() * d, 0.4, noise(0.008, 2500, 8000) * fall(0.008, 0.002, 0.0004)) for _ in range(n)]
    return room(mix(*out, *ticks), 0.4, 0.25, 8000)


def zap(d=0.4, f=110, snaps=9):
    t = time(d)
    buzz = low(tone(d, (f * 1.6, f), "square", (0, 11)) * (0.4 + 0.6 * (rng.random(int(d * 60) + 1)[(t * 60).astype(int)] > 0.35)), 3000) * fall(d, d / 2.5)
    return mix((0, 0.5, buzz), (0, 0.7, tone(0.09, (3200, 300), "triangle") * fall(0.09, 0.04)), *[
        (rng.random() ** 1.6 * d * 0.8, 0.4 + 0.5 * rng.random(), noise(0.012, 1000, 6000) * fall(0.012, 0.004, 0.0004)) for _ in range(snaps)])


def rocks(n=9, d=0.5, f=(90, 260)):
    return mix(*[(rng.random() ** 1.4 * d, 0.3 + 0.7 * rng.random(),
                  mix((0, 0.8, tone(0.09, (b * 1.8, b), "triangle") * fall(0.09, 0.03)), (0, 0.6, noise(0.06, 250, 1600) * fall(0.06, 0.016, 0.001))))
                 for b in rng.uniform(*f, n)])


def creak(d=0.4, f=(180, 420)):
    """Wood and vines that stretch: a string of fast knocks which rise."""
    return low(drive(tone(d, f, "saw", (0, 15), 0.05, 13), 1.5) * (0.4 + 0.6 * (tone(d, (28, 60), "square") > 0)), 1800) * swell(d, 0.6)


def reverse(x):
    return x[::-1] * np.minimum(np.arange(len(x)) / 400, 1)


def ghost(d=0.7, f=(420, 620, 380)):
    voice = tone(d, f, "triangle", (-14, 0, 14), 0.02, 6)
    return room(mix((0, 0.6, voice * swell(d, 0.35)), (0, 0.35, sweep(d, [k * 2.5 for k in f], 0.35) * swell(d, 0.4))), 0.8, 0.5, 3500)


def dark(d=0.6, f=55):
    return low(tone(d, (f, f * 0.8), "saw", (-20, 0, 30)), 700)


def ticks(at, f=1900):
    return mix(*[(a, 1 if i % 2 == 0 else 0.7, mix((0, 1, ping(f * (1 if i % 2 == 0 else 0.8), 0.018, 1.5, 2.3)), (0, 0.5, noise(0.01, 1500, 5000) * fall(0.01, 0.003, 0.0005))))
                 for i, a in enumerate(at)])


def tape(x, end=0.2, bend=1.6):
    """Slows to a stop like a tape."""
    k = np.linspace(0, 1, int(len(x) * 1.5))
    at = np.cumsum(1 - (1 - end) * k**bend)
    return np.interp(at[at < len(x) - 1], np.arange(len(x)), x)


def pluck(f, d=0.5, keep=0.994):
    """A plucked string."""
    n = int(SR / f)
    x = np.zeros(int(d * SR))
    x[:n] = low(rng.standard_normal(n), 4500)
    return norm(signal.lfilter([1], np.r_[1, np.zeros(n - 1), -keep * 0.5, -keep * 0.5], x)) * fall(d, d / 3, 0.001)


def squelch(d=0.3, f=(900, 180)):
    return mix((0, 0.7, sweep(d, f, 0.35) * fall(d, d / 3, 0.01) * (0.55 + 0.45 * tone(d, (38, 22)))), (0, 0.5, tone(d * 0.6, (f[1] * 2.2, f[1] * 0.7)) * fall(d * 0.6, d / 5)))


def bong(f=130, d=1.6):
    return mix(*[(0, g, tone(d, (f * k, f * k * 0.995)) * fall(d, d / (3 + k), 0.006)) for k, g in ((1, 1), (2.0, 0.5), (2.98, 0.35), (4.1, 0.15))])


def ring(x, f=70):
    return x * (0.5 + 0.5 * tone(len(x) / SR + 0.001, (f, f))[: len(x)])


def loop(x, fade=0.35):
    """The end is laid over the start, so it can go round without a click."""
    n = int(fade * SR)
    k = np.linspace(0, np.pi / 2, n)
    out = x[:-n].copy()
    out[:n] = out[:n] * np.sin(k) + x[-n:] * np.cos(k)
    return out


def breathe(d, times, deep=0.4):
    return 1 - deep * (0.5 + 0.5 * np.cos(2 * np.pi * times * time(d) / (d - 0.35)))


# ---- the sounds --------------------------------------------------------------------------------------------------------
# role -> (how loud, how much the pitch may wander, how many versions, recipe)
L = 3.35  # seconds of a loop before its ends are joined
SMALL, CAST, HIT, BIG, LOOP = 0.035, 0.05, 0.065, 0.1, 0.014

TYPES = {
    "fire": (
        lambda: foomp(0.45),
        lambda: mix((0, 1, pow_(60, 0.4)), (0.01, 0.8, fire(0.5, 0.16))),
        lambda: mix((0, 1, boom(42, 1.4)), (0.05, 0.8, fire(1.5, 0.45, 26))),
        lambda: fire(L, None, 26),
    ),
    "water": (
        lambda: mix((0, 0.6, whoosh(0.4, (500, 1500, 400))), (0.05, 0.9, bubbles(9, 0.3))),
        lambda: splash(0.5),
        lambda: mix((0, 0.9, pow_(55, 0.6, 350, 0.3)), (0, 1, splash(1.2, 180)), (0.25, 0.6, bubbles(22, 0.9, (220, 800)))),
        lambda: mix((0, 0.5, noise(L, 200, 900) * breathe(L, 2)), (0.05, 0.7, bubbles(26, L - 0.3)))[: int(L * SR)],
    ),
    "ice": (
        lambda: mix((0, 0.8, crystal(7, 0.3)), (0, 0.35, whoosh(0.35, (1500, 5000), 0.7))),
        lambda: mix((0, 0.6, pow_(95, 0.25, 900)), (0, 1, crystal(12, 0.14, 2600, 0.045))),
        lambda: mix((0, 0.9, pow_(50, 0.7)), (0.02, 1, crystal(22, 0.5, 1900)), (0.3, 0.5, crystal(12, 0.7, 2600, 0.05))),
        lambda: mix((0, 0.35, noise(L, 1500, 4000) * breathe(L, 2, 0.6)), *[(rng.random() * (L - 0.6), 0.4, ping(2400 * 2 ** (rng.integers(0, 5) / 5), 0.1, 1)) for _ in range(9)])[: int(L * SR)],
    ),
    "lightning": (
        lambda: mix((0, 0.8, zap(0.3, 130, 7)), (0, 0.5, zip_(0.18, (400, 3000)))),
        lambda: mix((0, 0.7, pow_(80, 0.3, 800)), (0, 1, zap(0.4))),
        lambda: mix((0, 0.6, zap(0.16, 200, 8)), (0.09, 1, boom(45, 1.5)), (0.09, 0.8, zap(0.6, 80, 16)), (0.5, 0.35, low(noise(1.1, 40, 400), 300) * swell(1.1, 0.2))),
        lambda: low(tone(L, (100, 100), "square", (0, 9)), 1300) * (0.35 + 0.65 * (np.interp(time(L), np.linspace(0, L, 60), rng.random(60)) ** 2)),
    ),
    "wind": (
        lambda: whoosh(0.45, (400, 2200, 900)),
        lambda: mix((0, 0.6, pow_(75, 0.3, 500, 0.3)), (0, 1, whoosh(0.35, (2600, 500), 0.12))),
        lambda: mix((0, 0.8, pow_(48, 0.7, 380, 0.3)), (0, 1, whoosh(1.3, (300, 1800, 700, 250), 0.25, 0.7)), (0.1, 0.4, ghost(0.9, (300, 520, 260)))),
        lambda: sweep(L, (500, 900, 600, 1000, 500), 0.6) * breathe(L, 1),
    ),
    "earth": (
        lambda: mix((0, 0.8, rocks(7, 0.25)), (0, 0.5, whoosh(0.35, (150, 500, 200)))),
        lambda: mix((0, 1, pow_(55, 0.4, 420)), (0.01, 0.8, rocks(8, 0.25))),
        lambda: mix((0, 1, boom(38, 1.4)), (0.05, 0.9, rocks(20, 1.0, (60, 220)))),
        lambda: mix((0, 1, low(noise(L, 35, 200), 160)), (0, 0.35, rocks(14, L - 0.3)))[: int(L * SR)],
    ),
    "nature": (
        lambda: mix((0, 0.7, creak(0.35)), (0, 0.6, whoosh(0.35, (1800, 4500, 2500))), (0.12, 0.4, tone(0.12, (400, 900)) * swell(0.12))),
        lambda: mix((0, 0.7, pow_(85, 0.25, 700)), (0, 0.8, whoosh(0.25, (4500, 1500), 0.1)), (0.02, 0.5, creak(0.18, (500, 250)))),
        lambda: mix((0, 0.9, pow_(50, 0.7)), (0, 0.8, creak(0.8, (90, 320))), (0.1, 0.7, whoosh(1.1, (1500, 4500, 2000), 0.3)), (0.5, 0.35, sparkle(7, 0.5, 1200))),
        lambda: mix((0, 0.8, noise(L, 2200, 6000) * breathe(L, 3, 0.7)), (0.5, 0.25, creak(1.2, (120, 170))))[: int(L * SR)],
    ),
    "light": (
        lambda: mix((0, 0.8, shwing(1760)), (0.03, 0.5, sparkle(6, 0.25, 1760))),
        lambda: mix((0, 0.7, pow_(90, 0.25, 1000, 0.5)), (0, 0.9, shwing(2200, 0.4))),
        lambda: mix((0, 0.8, pow_(52, 0.7)), (0, 0.6, room(mix(*[(0, 0.3, tone(1.3, (f, f), "triangle", (-6, 6)) * fall(1.3, 0.4, 0.02)) for f in (523, 659, 784, 1047)]), 0.9, 0.4)), (0.1, 0.6, sparkle(14, 0.8, 1568))),
        lambda: mix(*[(0, 0.3, tone(L, (f, f), "triangle", (-5, 5)) * breathe(L, k, 0.6)) for f, k in ((523, 1), (784, 2), (1047, 3))]),
    ),
    "time": (
        lambda: mix((0, 0.8, ticks((0, 0.08, 0.16, 0.24))), (0, 0.5, whoosh(0.35, (600, 2500), 0.85))),
        lambda: mix((0, 0.6, pow_(80, 0.3)), (0, 0.9, tape(tone(0.3, (900, 850), "triangle"), 0.15) * np.linspace(1, 0, len(tape(tone(0.3, (900, 850), "triangle"), 0.15))) ** 0.5)),
        lambda: mix((0, 0.6, ticks((0, 0.08, 0.17, 0.28, 0.42, 0.62))), (0, 0.7, norm(tape(tone(0.8, (440, 430), "saw", (-9, 0, 9)), 0.12)) * np.linspace(1, 0, len(tape(tone(0.8, (440, 430)), 0.12))) * 0.6), (0.62, 1, room(bong(110, 1.6), 0.8, 0.3))),
        lambda: mix((0, 0.8, ticks(np.arange(6) * 0.5)), (0, 0.12, tone(L, (220, 220), "triangle", (-7, 7))))[: int(L * SR)],
    ),
    "space": (
        lambda: mix((0, 0.8, tone(0.4, (180, 1400), "sine", (0, 25), 0.06, 22) * swell(0.4, 0.7)), (0, 0.4, whoosh(0.4, (300, 3000), 0.8))),
        lambda: mix((0, 0.8, pow_(60, 0.4)), (0, 0.7, tone(0.35, (1600, 90), "triangle", (0, 20)) * fall(0.35, 0.13))),
        lambda: mix((0, 0.7, reverse(low(noise(0.45, 40, 3000), 1500) * fall(0.45, 0.13))), (0.43, 1, boom(32, 1.5, 0.6)), (0.45, 0.5, room(tone(0.9, (900, 60), "sine", (0, 30), 0.03, 9) * fall(0.9, 0.3), 1.0, 0.5))),
        lambda: ring(tone(L, (70, 70), "triangle", (0, 14, -14)), 1.0) + 0.25 * tone(L, (420, 420), "sine", (0, 10)) * breathe(L, 2, 0.9),
    ),
    "shadow": (
        lambda: mix((0, 0.7, reverse(pow_(70, 0.4, 300, 0.3))), (0.05, 0.6, dark(0.45, 75) * swell(0.45, 0.6)), (0, 0.4, whoosh(0.45, (1200, 250), 0.6))),
        lambda: mix((0, 0.9, pow_(58, 0.4, 300, 0.5)), (0, 0.7, dark(0.4, 85) * fall(0.4, 0.14)), (0, 0.4, whoosh(0.3, (1500, 200), 0.1))),
        lambda: mix((0, 0.6, reverse(dark(0.4, 90) * fall(0.4, 0.15))), (0.38, 1, boom(36, 1.4, 0.7)), (0.4, 0.7, dark(1.2, 65) * fall(1.2, 0.4)), (0.45, 0.4, ghost(0.9, (260, 180)))),
        lambda: dark(L, 58) * breathe(L, 2, 0.6) + 0.15 * noise(L, 200, 700),
    ),
    "blood": (
        lambda: mix((0, 0.9, squelch(0.3)), (0, 0.4, whoosh(0.3, (300, 1200)))),
        lambda: mix((0, 0.8, pow_(70, 0.3, 450)), (0, 0.9, squelch(0.25, (1500, 260)))),
        lambda: mix((0, 0.7, pow_(52, 0.25, 200, 0.2)), (0.22, 1, pow_(46, 0.7, 300)), (0.22, 0.9, squelch(0.7, (1300, 140))), (0.4, 0.5, bubbles(9, 0.5, (160, 420)))),
        lambda: mix(*[(i, g, tone(0.25, (75, 45)) * fall(0.25, 0.07, 0.01)) for i, g in ((0.05, 1), (0.3, 0.6), (1.05, 1), (1.3, 0.6), (2.05, 1), (2.3, 0.6))], (0, 0.08, noise(L, 100, 500))),
    ),
    "sound": (
        lambda: mix(*[(i * 0.07, 0.8, ping(f, 0.13, 0.8, 1.0, 0.5)) for i, f in enumerate((523, 659, 988))], (0, 0.4, zip_(0.25, (250, 1000)))),
        lambda: mix((0, 0.8, pow_(65, 0.4)), (0, 0.8, tone(0.35, (392, 380), "square", (0, 8), 0.02, 28) * fall(0.35, 0.12))),
        lambda: mix((0, 1, pow_(44, 0.9)), (0, 0.7, echoes(low(tone(0.6, (196, 192), "saw", (-9, 0, 9, 700, 1200)), 2600) * fall(0.6, 0.2, 0.01), 0.17, 3, 0.5))),
        lambda: mix(*[(i * 0.5, 0.6, ping(f, 0.22, 0.6, 1.0, 0.45)) for i, f in enumerate((262, 392, 330, 392, 294, 392))], (0, 0.0, time(L))),
    ),
    "illusion": (
        lambda: mix((0, 0.8, tone(0.35, (700, 1250, 900), "sine", (0, 18), 0.05, 13) * swell(0.35)), (0.06, 0.6, sparkle(6, 0.25, 1320))),
        lambda: mix((0, 0.6, pow_(95, 0.22, 1300, 0.4)), (0, 0.9, tone(0.3, (1500, 500), "sine", (0, 30), 0.1, 16) * fall(0.3, 0.12))),
        lambda: mix((0, 0.8, pow_(55, 0.6, 700, 0.4)), (0, 0.8, room(tone(0.9, (400, 1600, 600), "triangle", (-20, 20), 0.07, 9) * swell(0.9, 0.3), 0.8, 0.4)), (0.2, 0.6, sparkle(13, 0.8, 1175))),
        lambda: tone(L, (440, 494, 440, 392, 440), "sine", (-12, 12), 0.015, 4) * breathe(L, 2, 0.7) + 0.2 * tone(L, (880, 988, 880), "sine", (0, 15)) * breathe(L, 3, 0.9),
    ),
    "spirit": (
        lambda: ghost(0.5, (330, 660)),
        lambda: mix((0, 0.8, pow_(72, 0.35, 550, 0.4)), (0, 0.8, ghost(0.35, (900, 350)))),
        lambda: mix((0, 0.9, pow_(48, 0.8, 400, 0.5)), (0, 0.9, ghost(1.2, (280, 700, 420))), (0.08, 0.7, ghost(1.1, (420, 1050, 560)))),
        lambda: (tone(L, (330, 350, 320, 330), "triangle", (-12, 12), 0.015, 5) + 0.6 * tone(L, (495, 480, 510, 495), "sine", (-9, 9), 0.02, 4)) * breathe(L, 2, 0.6),
    ),
    "stars": (
        lambda: mix((0, 0.9, sparkle(8, 0.3, 1568)), (0, 0.4, zip_(0.3, (500, 2400), "sine"))),
        lambda: mix((0, 0.6, pow_(90, 0.25, 1100, 0.4)), (0, 0.9, sparkle(7, 0.12, 2093, 0.06))),
        lambda: mix((0, 0.5, tone(0.5, (3000, 300), "triangle") * swell(0.5, 0.8)), (0.45, 1, pow_(46, 0.8, 700)), (0.47, 0.9, sparkle(18, 0.8, 1568))),
        lambda: mix(*[(rng.random() * (L - 0.7), 0.5, ping(1568 * 2 ** (rng.choice([0, 2, 4, 7, 9, 12]) / 12), 0.16, 0.6)) for _ in range(13)], (0, 0.0, time(L)))[: int(L * SR)],
    ),
    "ink": (
        lambda: mix((0, 0.8, sweep(0.3, (2500, 4500, 1800), 0.4) * swell(0.3, 0.3)), (0.1, 0.7, bubbles(4, 0.15, (200, 450)))),
        lambda: mix((0, 0.6, pow_(78, 0.25, 350, 0.4)), (0, 1, squelch(0.3, (700, 200))), (0.08, 0.5, bubbles(5, 0.2, (250, 600)))),
        lambda: mix((0, 0.9, pow_(50, 0.6, 300, 0.5)), (0, 0.9, splash(1.0, 140)), (0.05, 0.6, sweep(0.6, (3000, 1200), 0.4) * fall(0.6, 0.2, 0.02)), (0.3, 0.6, bubbles(12, 0.7, (140, 420), 0.09))),
        lambda: mix((0, 0.7, bubbles(18, L - 0.3, (120, 380), 0.1)), (0, 0.15, noise(L, 100, 500)))[: int(L * SR)],
    ),
    "threads": (
        lambda: mix(*[(i * 0.05, 0.7, pluck(f, 0.4)) for i, f in enumerate((440, 587, 880))], (0, 0.3, whoosh(0.3, (1500, 5000)))),
        lambda: mix((0, 0.5, pow_(85, 0.25, 600)), (0, 0.9, pluck(330, 0.4)), (0, 0.5, noise(0.03, 1200, 5000) * fall(0.03, 0.008, 0.0005))),
        lambda: mix(*[(i * 0.045, 0.6, pluck(f, 0.8)) for i, f in enumerate((880, 698, 587, 440, 349, 294))], (0.27, 1, pow_(52, 0.6, 500)), (0.27, 0.6, pluck(110, 1.1))),
        lambda: mix(*[(i * 0.5 + 0.02, 0.6, pluck(f, 0.45)) for i, f in enumerate((294, 440, 349, 440, 262, 440))], (0, 0.0, time(L)))[: int(L * SR)],
    ),
    "mirrors": (
        lambda: mix((0, 0.8, shwing(1480, 0.45)), (0.08, 0.5, shwing(1976, 0.4)), (0.16, 0.25, shwing(2637, 0.35))),
        lambda: mix((0, 0.6, pow_(88, 0.25, 900, 0.5)), (0, 0.9, crystal(9, 0.1, 3000, 0.05))),
        lambda: mix((0, 0.9, pow_(50, 0.7, 700)), (0, 0.9, crystal(26, 0.35, 2400, 0.06)), (0.2, 0.5, echoes(shwing(1480, 0.5), 0.13, 3, 0.55))),
        lambda: tone(L, (988, 988), "sine", (0, 6)) * breathe(L, 3, 0.9) + 0.6 * tone(L, (1480, 1480), "sine", (0, 5)) * breathe(L, 2, 0.9),
    ),
    # no clang: hollow wood-and-anvil "tonk", never a screech
    "metal": (
        lambda: mix((0, 0.8, ping(620, 0.09, 1.2, 1.5)), (0.07, 0.6, ping(830, 0.08, 1.2, 1.5)), (0, 0.5, whoosh(0.3, (500, 2000, 700)))),
        lambda: mix((0, 0.9, pow_(75, 0.3, 700)), (0, 0.8, ping(520, 0.1, 1.6, 1.5))),
        lambda: mix((0, 1, boom(44, 1.1, 0.6)), (0, 0.8, room(ping(260, 0.3, 1.8, 1.5, 1.4), 0.6, 0.3)), (0.12, 0.4, ping(390, 0.2, 1.4, 1.5))),
        lambda: low(tone(L, (130, 130), "triangle", (-5, 5)), 900) * breathe(L, 3, 0.5) + 0.12 * noise(L, 300, 900),
    ),
    "poison": (
        lambda: mix((0, 0.9, bubbles(12, 0.3, (260, 700), 0.07)), (0, 0.4, sweep(0.4, (3000, 1800), 0.5) * swell(0.4, 0.3))),
        lambda: mix((0, 0.6, pow_(80, 0.25, 380, 0.4)), (0, 0.8, squelch(0.3, (1100, 240))), (0.05, 0.4, sweep(0.35, (5000, 3000), 0.4) * fall(0.35, 0.1, 0.02))),
        lambda: mix((0, 0.9, pow_(50, 0.6, 320, 0.5)), (0, 0.8, bubbles(32, 1.0, (160, 700), 0.09)), (0, 0.5, sweep(1.2, (4500, 2200), 0.5) * fall(1.2, 0.35, 0.03))),
        lambda: mix((0, 0.8, bubbles(30, L - 0.3, (180, 520), 0.08)), (0, 0.12, noise(L, 2000, 5000)))[: int(L * SR)],
    ),
}

SHARED = {
    # defence
    "guard_up": (CAST, 0.05, 2, lambda: mix((0, 0.8, tone(0.35, (220, 660), "triangle", (-8, 8)) * swell(0.35, 0.6)), (0.12, 0.5, shwing(1320, 0.4)))),
    "guard_hit": (HIT, 0.06, 2, lambda: mix((0, 0.9, pow_(95, 0.22, 500)), (0, 0.6, tone(0.3, (330, 300), "triangle", (0, 12), 0.04, 24) * fall(0.3, 0.1)))),
    "guard_break": (BIG, 0.04, 2, lambda: mix((0, 1, pow_(55, 0.5)), (0, 0.8, crystal(16, 0.3, 1500, 0.06)), (0.05, 0.4, tone(0.5, (700, 120), "triangle") * fall(0.5, 0.2)))),
    "counter": (HIT, 0.04, 2, lambda: mix((0, 0.8, shwing(2093, 0.5)), (0.09, 1, pow_(70, 0.4, 900)))),
    # help
    "heal": (CAST, 0.03, 2, lambda: mix(*[(i * 0.08, 0.6, ping(f, 0.2, 0.7, 1.0, 0.7)) for i, f in enumerate((523, 659, 784, 1047))], (0.1, 0.35, sparkle(6, 0.4, 2093, 0.06)))),
    "buff": (CAST, 0.04, 2, lambda: mix((0, 0.8, power(0.45, (165, 660))), (0.4, 0.7, sparkle(5, 0.12, 1320)), (0.4, 0.5, pow_(85, 0.25, 700, 0.3)))),
    "summon": (HIT, 0.05, 2, lambda: mix((0, 0.6, power(0.35, (90, 360))), (0.3, 1, pow_(60, 0.4, 700)), (0.32, 0.6, tone(0.25, (300, 900), "triangle") * swell(0.25, 0.3)))),
    # coming and going
    "vanish": (CAST, 0.06, 2, lambda: mix((0, 0.9, zip_(0.2, (350, 3400))), (0.14, 0.4, whoosh(0.2, (2500, 700), 0.2)))),
    "appear": (CAST, 0.06, 2, lambda: mix((0, 0.8, reverse(zip_(0.18, (350, 3000)))), (0.15, 0.7, pow_(100, 0.2, 900, 0.5)))),
    "dash": (CAST, 0.08, 3, lambda: mix((0, 1, whoosh(0.28, (500, 3200, 900), 0.3)), (0, 0.3, tone(0.2, (260, 900), "triangle") * swell(0.2, 0.4)))),
    "leap": (CAST, 0.06, 2, lambda: mix((0, 0.7, tone(0.28, (180, 720), "triangle") * swell(0.28, 0.4)), (0, 0.8, whoosh(0.35, (300, 2200), 0.4)))),
    "land": (HIT, 0.06, 2, lambda: mix((0, 1, pow_(62, 0.35, 350)), (0.02, 0.4, rocks(4, 0.12)))),
    # traps
    "trap_set": (CAST, 0.05, 2, lambda: mix((0, 0.7, ticks((0, 0.07), 1200)), (0.12, 0.7, tone(0.18, (300, 520), "triangle") * swell(0.18, 0.3)))),
    "trap_go": (HIT, 0.05, 2, lambda: mix((0, 0.7, tone(0.09, (900, 1800), "triangle") * swell(0.09)), (0.08, 1, pow_(72, 0.35, 900)))),
    # small answers
    "denied": (SMALL, 0.02, 1, lambda: mix((0, 0.8, tone(0.09, (240, 220), "triangle") * swell(0.09, 0.2, 1)), (0.11, 0.8, tone(0.13, (180, 160), "triangle") * swell(0.13, 0.2, 1)))),
    "ready": (SMALL, 0.02, 1, lambda: mix((0, 0.7, ping(1047, 0.07, 0.6, 1.0)), (0.06, 0.8, ping(1568, 0.1, 0.6, 1.0)))),
    "react": (HIT, 0.05, 2, lambda: mix((0, 0.8, pow_(68, 0.4, 1200)), (0, 0.6, zip_(0.2, (500, 2600))), (0.08, 0.5, sparkle(6, 0.2, 1760)))),
    "heartbeat": (HIT, 0.03, 1, lambda: mix((0, 1, tone(0.2, (85, 48)) * fall(0.2, 0.06, 0.006)), (0.21, 0.7, tone(0.2, (75, 45)) * fall(0.2, 0.06, 0.006)), (0, 0.25, noise(0.05, 100, 500) * fall(0.05, 0.015)))),
    "tick": (SMALL, 0.04, 2, lambda: ticks((0,), 1700)),
    "chime_soft": (SMALL, 0.03, 3, lambda: echoes(mix((0, 0.7, ping(rng.choice([1047, 1175, 1319]), 0.22, 0.6, 1.0)), (0.05, 0.4, ping(2093, 0.15, 0.5, 1.0))), 0.14, 2, 0.35)),
    "bell_low": (HIT, 0.02, 1, lambda: room(bong(147, 1.8), 0.9, 0.3)),
    "paper": (SMALL, 0.08, 3, lambda: mix((0, 0.9, sweep(0.16, (2500, 5000), 0.7) * swell(0.16, 0.3)), (0.09, 0.8, sweep(0.12, (4500, 2000), 0.7) * swell(0.12, 0.2)))),
    "splash_small": (SMALL, 0.08, 3, lambda: mix((0, 0.8, bubbles(5, 0.12)), (0, 0.5, sweep(0.22, (2200, 900), 0.6) * fall(0.22, 0.06, 0.006)))),
    "glass_small": (SMALL, 0.08, 3, lambda: crystal(4, 0.06, 2600, 0.05)),
    "rumble": (HIT, 0.05, 2, lambda: mix((0, 1, low(noise(1.3, 30, 220), 180) * swell(1.3, 0.3)), (0, 0.4, rocks(8, 0.9)))),
    "wing": (SMALL, 0.08, 3, lambda: mix((0, 0.9, whoosh(0.16, (300, 1100, 350), 0.35, 0.7)), (0.15, 0.6, whoosh(0.16, (350, 900, 300), 0.35, 0.7)))),
    "breath": (SMALL, 0.06, 3, lambda: whoosh(0.4, (900, 1700, 800), 0.4, 0.6)),
    "snap": (SMALL, 0.08, 3, lambda: mix((0, 0.9, noise(0.03, 900, 4500) * fall(0.03, 0.006, 0.0004)), (0, 0.7, tone(0.06, (1500, 500), "triangle") * fall(0.06, 0.016, 0.001)))),
    "clap": (HIT, 0.06, 2, lambda: mix(*[(i, 0.8, noise(0.12, 700, 3200) * fall(0.12, 0.022, 0.0006)) for i in (0, 0.011, 0.021)], (0.01, 0.6, pow_(100, 0.18, 500, 0)))),
    "stomp": (HIT, 0.06, 3, lambda: mix((0, 1, pow_(58, 0.35, 300)), (0.01, 0.35, rocks(3, 0.1)))),
    # Ember Bolt: it catches, drinks the air round it while it grows, pops at each step, and leaves with a roar
    "ember_catch": (CAST, 0.05, 2, lambda: foomp(0.45)),
    "ember_grow": (CAST, 0.0, 1, lambda: mix((0, 0.8, power(1.2, (98, 588), (400, 3500))), (0, 0.45, fire(1.2, None, 16) * np.linspace(0.2, 1, int(1.2 * SR))), (0.35, 0.3, reverse(sparkle(9, 0.5, 1175))[: int(0.8 * SR)]))),
    "ember_step": (CAST, 0.03, 2, lambda: mix((0, 0.8, pow_(95, 0.22, 800, 0.4)), (0.01, 0.6, fire(0.3, 0.09)))),
    "ember_full": (HIT, 0.02, 1, lambda: mix((0, 0.8, pow_(70, 0.35, 900, 0.5)), (0.02, 0.8, shwing(1760, 0.5)), (0.02, 0.6, fire(0.5, 0.15)))),
    "ember_swing": (CAST, 0.05, 2, lambda: mix((0, 0.9, whoosh(0.3, (350, 2400), 0.7)), (0, 0.5, fire(0.3) * swell(0.3, 0.7)))),
    "ember_throw": (HIT, 0.05, 2, lambda: mix((0, 0.9, pow_(65, 0.35, 1100)), (0, 0.9, whoosh(0.6, (3000, 1200, 350), 0.12, 0.6)), (0, 0.7, fire(0.7, 0.22)))),
    "ember_burst": (BIG * 0.8, 0.05, 2, lambda: mix((0, 1, pow_(54, 0.55, 700)), (0.01, 0.9, fire(0.8, 0.22, 16)), (0, 0.4, whoosh(0.5, (2500, 400), 0.1)))),
    "ember_blast": (BIG * 1.2, 0.03, 2, lambda: mix((0, 0.3, shwing(1568, 0.3)), (0.05, 1, boom(40, 1.6)), (0.06, 0.8, fire(1.7, 0.5, 30)), (0.35, 0.35, rocks(12, 0.8)))),
    # Kiln of the Sky: the ball goes up like a rocket, the ring opens far above, stones whistle down, the sun falls
    "kiln_rocket": (HIT, 0.04, 2, lambda: mix((0, 0.7, pow_(68, 0.3, 600)), (0, 0.8, tone(0.8, (260, 1500), "triangle", (0, 10), 0.03, 17) * swell(0.8, 0.25)), (0, 0.8, whoosh(0.9, (400, 2600, 1500), 0.25)))),
    "kiln_open": (BIG * 0.8, 0.02, 1, lambda: mix((0, 0.6, reverse(fire(0.35, 0.12))), (0.32, 1, boom(46, 1.3, 0.6)), (0.34, 0.6, room(bong(98, 1.5), 0.8, 0.4)), (0.32, 0.6, fire(1.4, 0.45)))),
    "kiln_stone": (SMALL, 0.08, 3, lambda: mix((0, 0.8, tone(0.5, (1900, 500), "sine", (0, 14)) * swell(0.5, 0.7)), (0, 0.5, whoosh(0.5, (2200, 600), 0.7)))),
    "kiln_hit": (HIT, 0.08, 3, lambda: mix((0, 1, pow_(64, 0.4, 550)), (0.01, 0.7, fire(0.45, 0.13)), (0.02, 0.35, rocks(4, 0.2)))),
    "kiln_fall": (HIT, 0.02, 1, lambda: mix((0, 0.8, tone(1.3, (900, 130), "triangle", (-12, 12), 0.02, 11) * swell(1.3, 0.8)), (0, 1, whoosh(1.3, (1600, 250), 0.8, 0.8)), (0, 0.6, fire(1.3) * swell(1.3, 0.8)))),
    "kiln_land": (BIG * 1.5, 0.02, 1, lambda: mix((0, 1, boom(34, 2.0)), (0.2, 0.7, boom(40, 1.6)), (0.05, 0.8, fire(2.2, 0.65, 40)), (0.35, 0.5, rocks(22, 1.2, (60, 220))))),
    "kick_blast": (BIG, 0.03, 2, lambda: mix((0, 1, boom(46, 0.9)), (0.02, 0.8, tone(0.5, (150, 900), "triangle", (0, 10)) * swell(0.5, 0.35)), (0, 0.7, fire(0.8, 0.25)))),
    "kick_dive": (HIT, 0.03, 1, lambda: mix((0, 0.6, foomp(0.5)), (0.08, 0.8, whoosh(0.9, (700, 2600, 1500), 0.5, 0.7)), (0.08, 0.5, tone(0.8, (1300, 380), "triangle", (-10, 10), 0.02, 14) * swell(0.8, 0.5)))),
}

ROLES = {}
for kind, recipes in TYPES.items():
    for what, loud, wander, versions, recipe in zip(("cast", "hit", "big", "loop"), (CAST, HIT, BIG, LOOP), (0.06, 0.07, 0.04, 0.02), (2, 2, 1, 1), recipes):
        ROLES[f"{kind}_{what}"] = (loud, wander, versions, recipe)
ROLES.update(SHARED)


def is_loop(role):
    return role.endswith("_loop")


def finish(x, role):
    x = high(low(x, 9500), 35)
    b, a = signal.iirpeak(3000, 1.2, fs=SR)  # 3 dB out of the band where ears hurt first
    x = norm(x - 0.3 * signal.lfilter(b, a, x), 0.7)
    if is_loop(role):
        return norm(loop(x[: int(L * SR)]), 0.7)
    heard = np.nonzero(np.abs(x) > 0.004)[0]
    x = x[max(heard[0] - 60, 0) : heard[-1] + 1].copy()
    n = min(int(0.02 * SR), len(x) // 4)
    x[-n:] *= np.linspace(1, 0, n)
    x[:60] *= np.linspace(0, 1, 60)
    return x


def loudness(x):
    """The loudest 0.15 s, weighed the way ears do it (little bass)."""
    n = int(0.15 * SR)
    power_ = np.convolve(high(x, 150) ** 2, np.ones(n) / n, "same" if len(x) > n else "full")
    return float(np.sqrt(power_.max()))


def make(role):
    global rng
    loud, wander, versions, recipe = ROLES[role]
    made = []
    for version in range(versions):
        rng = np.random.default_rng(zlib.crc32(f"{role}{version}".encode()))
        x = finish(recipe(), role)
        made.append((x, round(min(loud / loudness(x), 1.4), 3), wander))
    return made


def whole(x):
    return (np.clip(x, -1, 1) * 32767).astype("<i2")


def write(path, x):
    raw = whole(x).tobytes()
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "s16le", "-ar", str(SR), "-ac", "1", "-i", "-", "-b:a", "160k", str(path)], input=raw, check=True)


# What one use of the three hands-on abilities sounds like: (seconds, sound), at their timing in the game.
DEMOS = {
    "1 Ember Bolt": ((0, "ember_catch_1"), (0, "ember_grow_1"), (0.4, "ember_step_1"), (0.8, "ember_step_2"), (1.2, "ember_full_1"),
                     (2.0, "ember_swing_1"), (2.2, "ember_throw_1"), (3.0, "ember_blast_1")),
    "2 Kiln of the Sky": ((0, "ember_catch_2"), (0, "ember_grow_1"), (1.5, "ember_swing_2"), (1.7, "kiln_rocket_1"), (2.3, "kiln_open_1"),
                          *[(3 + i * 0.4, f"kiln_stone_{i % 3 + 1}") for i in range(6)], *[(3.55 + i * 0.4, f"kiln_hit_{i % 3 + 1}") for i in range(6)],
                          (6.2, "kiln_fall_1"), (7.4, "kiln_land_1")),
    "3 Kettle Kick": ((0, "kick_blast_1"), (1.0, "kick_dive_1"), (1.9, "kick_blast_2")),
}


def main():
    only = sys.argv[1:]
    OUT.mkdir(exist_ok=True)
    sheets, rows, now = [[]], {}, 0.0
    names = only or list(ROLES)
    with Pool(4) as pool:
        made = pool.map(make, names, 4)
    for role, sounds in zip(names, made):
        for version, (x, volume, wander) in enumerate(sounds):
            wavfile.write(OUT / f"{role}_{version + 1}.wav", SR, whole(x))
            if now > SHEET:
                sheets.append([])
                now = 0.0
            start = now + GAP / 2
            m = int(0.1 * SR) if is_loop(role) else 0  # a loop goes on past both ends: an mp3 may sit some ms off
            sheets[-1] += [np.zeros(int(round(start * SR)) - m - sum(map(len, sheets[-1]))), x[len(x) - m :], x, x[:m]]
            now = start + len(x) / SR + GAP / 2
            rows.setdefault(role, []).append((len(sheets), volume, 1 - wander, 1 + wander, start + len(x) / SR, start))
    if only:
        return
    path = HERE / "ids.json"
    ids = json.loads(path.read_text()) if path.exists() else {}
    for n, sheet in enumerate(sheets, 1):
        write(OUT / f"abilities_{n}.mp3", np.concatenate(sheet + [np.zeros(int(GAP * SR))]))
    for name, cues in DEMOS.items():
        volume = {f"{r}_{i + 1}": row[1] for r, all_ in rows.items() for i, row in enumerate(all_)}
        demo = mix(*[(at, volume[cue], wavfile.read(OUT / f"{cue}.wav")[1] / 32767) for at, cue in cues])
        write(OUT / f"{name}.mp3", norm(demo, 0.7))
    text = ["--!strict", "-- The ability sounds, all made by art/abilities/sounds/build.py, which also writes this file: change them there.",
            "-- role -> versions of { id, volume, lowest pitch, highest pitch, stop, start }, the format of FireballFx.Kit SOUNDS.", ""]
    text += [f"local SHEET_{n} = {ids.get(str(n), 0)}" for n in range(1, len(sheets) + 1)]
    text += ["", "local SoundBank: { [string]: { { number } } } = {"]
    for role, versions in rows.items():
        text.append(f"\t{role} = {{")
        text += [f"\t\t{{ SHEET_{n}, {v:g}, {a:g}, {b:g}, {stop:.3f}, {start:.3f} }}," for n, v, a, b, stop, start in versions]
        text.append("\t},")
    BANK.write_text("\n".join(text + ["}", "", "return SoundBank", ""]))
    print(len(rows), "roles,", sum(map(len, rows.values())), "sounds,", len(sheets), "sheets")


if __name__ == "__main__":
    main()
