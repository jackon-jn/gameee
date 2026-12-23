"""Renders the sounds of the soul sword from CC0 recordings: dull, dry blows, and human or beast breath for the souls.

No bells, no shimmer, no ringing steel. Needs pedalboard, numpy and scipy (a venv outside the repo):
    <venv>/bin/python -I art/soulsword/sounds.py <folder with the CC0 packs> <output folder> [old sound files to compare]
The packs and their authors are in docs/CREDITS.md. Every render is measured by `gate`: a sound that is bright, tonal or
slow to start is reported. The gate catches the fairy-like ones, it does not prove that a sound is good: listen.
"""
import pathlib
import sys

import numpy as np
from pedalboard import (Compressor, Distortion, HighpassFilter, HighShelfFilter, Limiter, LowpassFilter, LowShelfFilter,
                        PeakFilter, Pedalboard, Reverb)
from pedalboard.io import AudioFile
from scipy.ndimage import median_filter
from scipy.signal import resample

SR = 48000
SRC, OUT = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
FILES = {}
for f in sorted(SRC.rglob("*")):
    if f.suffix in (".wav", ".ogg", ".flac") and "__MACOSX" not in str(f):
        FILES[f"{f.parent.name}/{f.stem}"] = f


def load(name, semis=0.0, start=0.0, length=None):
    """A recording as mono, played slower or faster (`semis`), without the quiet at its start."""
    found = [f for key, f in FILES.items() if key.endswith(name)]
    assert found, name
    with AudioFile(str(found[0])).resampled_to(SR) as a:
        x = a.read(a.frames).mean(0)
    x = x / (np.abs(x).max() + 1e-9)
    x = x[np.argmax(np.abs(x) > 0.03):]
    x = x[int(start * SR):]
    if length:
        x = x[: int(length * SR)]
    return fade(resample(x, int(len(x) / 2 ** (semis / 12))).astype(np.float32), 0.001, 0.02)


def fade(x, a, b):
    x = x.copy()
    n, m = min(int(a * SR), len(x)), min(int(b * SR), len(x))
    if n:
        x[:n] *= np.linspace(0, 1, n)
    if m:
        x[-m:] *= np.linspace(1, 0, m) ** 1.5
    return x


def fx(x, *chain):
    return Pedalboard(list(chain))(np.pad(x, (0, 2400)).astype(np.float32), SR)


def mix(length, *layers):
    """`layers`: (sound, start in seconds, gain in dB)."""
    out = np.zeros(int(length * SR), np.float32)
    for x, at, gain in layers:
        i = int(at * SR)
        n = min(len(x), len(out) - i)
        if n > 0:
            out[i:i + n] += x[:n] / (np.abs(x).max() + 1e-9) * 10 ** (gain / 20)
    return out


def shape(x, points):
    """An envelope from (second, level) pairs."""
    t = np.arange(len(x)) / SR
    return x * np.interp(t, [p[0] for p in points], [p[1] for p in points]).astype(np.float32)


def drop(top, low, length, curve=3.0):
    """The body of a heavy blow: a sine that falls from `top` to `low` hertz."""
    t = np.arange(int(length * SR)) / SR
    f = low + (top - low) * np.exp(-t * 14)
    return (np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * curve / length)).astype(np.float32)


def rough(x, hertz, depth=0.6):
    t = np.arange(len(x)) / SR
    return (x * (1 - depth * (0.5 + 0.5 * np.sin(2 * np.pi * hertz * t)))).astype(np.float32)


def cut(length, low, high, peak=0.4, seed=1):
    """Air that is cut: noise in a band that opens from `low` to `high` hertz as the blade passes, and closes again."""
    n, hop = 1024, 256
    noise = np.random.default_rng(seed).normal(size=int(length * SR) + n)
    out, f = np.zeros(len(noise)), np.fft.rfftfreq(n, 1 / SR) + 1
    for i in range(0, len(noise) - n, hop):
        k = min(i / SR / length, 1)
        open_ = (k / peak if k < peak else 1 - (k - peak) / (1 - peak)) ** 1.6
        middle = low * (high / low) ** open_
        band = np.exp(-(np.log2(f / middle) / 0.75) ** 2) * open_
        out[i:i + n] += np.fft.irfft(np.fft.rfft(noise[i:i + n] * np.hanning(n)) * band, n)
    return out[: int(length * SR)].astype(np.float32)


def suck(x, room=0.5, wet=0.5):
    """Sound that is drawn IN: the echo comes before it and it ends at once."""
    y = Pedalboard([Reverb(room_size=room, wet_level=wet, dry_level=0.6)])(np.pad(x, (0, int(0.5 * SR))), SR)
    return fade(y[::-1].copy(), 0.03, 0.004)


def finish(x, low=45, high=6500, drive=6, tail=0.05):
    y = fx(x, HighpassFilter(low), LowpassFilter(high), Distortion(drive), HighShelfFilter(4500, -6), LowShelfFilter(110, -4),
           PeakFilter(1500, 7, 0.6), Compressor(-16, 3, 4, 90), Limiter(-2, 60))[: len(x)]
    y = fade(y, 0.0005, tail)
    return y / np.abs(y).max() * 0.89


def moan(name, semis, low=120, high=1500, **cut):
    """A voice turned into a soul: slow, dark and torn."""
    return rough(fx(load(name, semis, **cut), HighpassFilter(low), LowpassFilter(high), Distortion(12)), 41, 0.45)


def swing(a, b, semis, length, breath, low, high, seed):
    air = cut(length, low, high, 0.35, seed)
    edge = fx(load(a, semis + 5), HighpassFilter(200))
    body = fx(load(b, semis - 5), LowpassFilter(500))
    ghost = moan("ghostbreath", breath, start=0.5, length=0.3)
    ghost = shape(ghost, [(0, 0), (0.1, 1), (length, 0)])
    return finish(mix(length, (body, 0.03, -8), (edge, 0.04, -5), (air, 0, 0), (ghost, 0.03, -9)), 80, 5500, 8, 0.12)


def hit(punch, bone, semis, breath):
    thud = fx(load(punch, semis), LowpassFilter(3200))
    crack = fx(load(bone, -4, length=0.12), HighpassFilter(300), LowpassFilter(4500))
    soul = shape(moan(breath, -6, 250, 2200, length=0.3), [(0, 0.2), (0.07, 1), (0.28, 0)])
    return finish(mix(0.36, (thud, 0, 0), (crack, 0, -3), (soul, 0.03, -8), (drop(150, 70, 0.2), 0, -9)), 60, 6000, 10, 0.12)


def hit_heavy():
    thud = fx(load("hit08.mp3", -4), LowpassFilter(3000))
    stone = fx(load("stones_01", -7, length=0.35), HighpassFilter(250), LowpassFilter(4000))
    soul = shape(moan("scream_02", -11, 200, 2000, length=0.35), [(0, 0.1), (0.1, 1), (0.6, 0)])
    return finish(mix(0.8, (thud, 0, 0), (stone, 0.01, -4), (soul, 0.05, -7), (drop(110, 46, 0.6), 0, -5)), 42, 5500, 10, 0.3)


def blast():
    """The stab: a punch, and the soul leaves the body with a torn breath while it is held out."""
    punch = fx(load("hit20.mp3", -2), LowpassFilter(3500))
    howl = shape(moan("scream_01", -12, 180, 2200), [(0, 0.2), (0.08, 1), (0.5, 0.45), (1.0, 0)])
    breath = shape(moan("ghostbreath", -7, 150, 1800, start=0.3, length=0.7), [(0, 0), (0.1, 1), (0.7, 0.7), (1.0, 0)])
    strain = rough(fx(load("monster_03", -10), LowpassFilter(420)), 37, 0.7)
    return finish(mix(1.0, (punch, 0, 0), (howl, 0.03, -5), (breath, 0.05, -7), (strain, 0.1, -9), (drop(130, 50, 0.5), 0, -6)),
                  45, 5000, 12, 0.35)


def rip():
    """Drawn in, a moment of nothing, then it slams home. The slam is 0.3 s in."""
    drawn = suck(moan("scream_02", -9, 200, 2500, length=0.25))[-int(0.28 * SR):]
    crack = fx(load("wood_cracking_04", -9), HighpassFilter(200), LowpassFilter(4500))
    thud = fx(load("hit02.mp3", -3), LowpassFilter(3200))
    groan = shape(moan("monster_06", -7, 90, 900), [(0, 1), (0.5, 0)])
    return finish(mix(0.95, (fade(drawn, 0.2, 0.002), 0, -9), (crack, 0.3, -1), (thud, 0.3, 0), (groan, 0.33, -9),
                      (drop(120, 44, 0.55), 0.3, -4)), 42, 5000, 12, 0.3)


def summon():
    """Breaths come from all sides, thicker and thicker, and the blade locks into the hand 1.46 s in."""
    layers, rng = [], np.random.default_rng(6)
    names = ("ghostbreath", "breath", "howl", "ghostbreath", "scream_02", "ghostbreath")
    for i in range(11):
        at = 1.3 * (i / 11) ** 0.75
        cut = {"start": float(rng.uniform(0, 1.8)), "length": 0.5} if i % 6 in (0, 3, 5) else {}
        x = moan(names[i % 6], float(rng.uniform(-12, -5)), 160, 2300, **cut)
        x = x[: int((1.44 - at) * SR)]
        layers.append((fade(x, 0.12, 0.05), at, -18 + 10 * i / 11))
    pull = suck(moan("monster_04", -4, 60, 600, length=0.8))[-int(1.0 * SR):]
    layers += [(fade(pull, 0.5, 0.01), 0.45, -8), (fx(load("hit07.mp3", -3), LowpassFilter(3000)), 1.46, 1),
               (fx(load("wood_slam_04", -5), LowpassFilter(3500)), 1.46, 0), (drop(100, 42, 0.8), 1.46, -3)]
    return finish(mix(2.4, *layers), 42, 5000, 10, 0.5)


def draw():
    grip = fx(load("wood_hit_07", -3), LowpassFilter(3500))
    air = cut(0.24, 350, 1500, 0.6, 5)
    soul = shape(moan("ghostbreath", -9, 130, 1200, start=1, length=0.3), [(0, 0), (0.15, 1), (0.5, 0)])
    return finish(mix(0.5, (soul, 0, -7), (air, 0.02, -2), (grip, 0.2, -2), (drop(120, 60, 0.2), 0.2, -9)), 70, 5000, 8, 0.15)


def stow():
    soul = shape(moan("ghostbreath", -11, 110, 900, start=2, length=0.3), [(0, 1), (0.4, 0)])
    knock = fx(load("wood_hit_08", -4), LowpassFilter(3000))
    return finish(mix(0.5, (soul, 0, -8), (knock, 0.14, 0), (drop(115, 62, 0.22), 0.14, -8)), 70, 4500, 6, 0.15)


def block(wood, semis):
    knock = fx(load(wood, semis), HighpassFilter(150), LowpassFilter(4500))
    body = fx(load("hit33.mp3", 0), LowpassFilter(2000))
    return finish(mix(0.32, (knock, 0, 0), (body, 0, -5), (drop(160, 80, 0.18), 0, -9)), 80, 5500, 9, 0.12)


def gate(x):
    """(centre of the sound in Hz, share of energy above 4 kHz, longest clear tone above 1 kHz in ms, ms to the peak)."""
    power = np.abs(np.fft.rfft(x)) ** 2
    f = np.fft.rfftfreq(len(x), 1 / SR)
    centre, bright = (power * f).sum() / power.sum(), power[f > 4000].sum() / power.sum()
    n, hop, tones, run, best = 2048, 480, None, 0, 0
    loud = np.abs(x).max()
    for i in range(0, max(len(x) - n, 1), hop):
        w = x[i:i + n]
        if len(w) < n or np.abs(w).max() < loud * 0.05:
            run = 0
            continue
        db = 20 * np.log10(np.abs(np.fft.rfft(w * np.hanning(n))) + 1e-9)
        band = (np.fft.rfftfreq(n, 1 / SR) > 1000) & (db > db.max() - 30)
        run = run + 1 if ((db - median_filter(db, 41)) > 18)[band].any() else 0
        best = max(best, run)
    return centre, bright, best * hop / SR * 1000, np.argmax(np.abs(x) > loud * 0.7) / SR * 1000


SOUNDS = {
    "swing_1": lambda: swing("swish-9", "swish-3", -2, 0.3, -7, 350, 1700, 1),
    "swing_2": lambda: swing("swish-7", "swish-5", -1, 0.3, -9, 380, 1900, 2),
    "swing_3": lambda: swing("swish-9", "swish-8", 1, 0.28, -5, 420, 2200, 3),
    "swing_heavy": lambda: swing("swish-9", "swish-7", -8, 0.5, -12, 200, 1000, 4),
    "hit_1": lambda: hit("hit30.mp3", "wood_cracking_02", -2, "hurt_02"),
    "hit_2": lambda: hit("hit26.mp3", "wood_cracking_03", -1, "ghostbreath"),
    "hit_3": lambda: hit("hit36.mp3", "wood_cracking_04", -3, "howl"),
    "hit_heavy": hit_heavy, "blast": blast, "rip": rip, "summon": summon, "draw": draw, "stow": stow,
    "block_1": lambda: block("wood_hit_05", -2), "block_2": lambda: block("wood_hit_07", -4),
}

if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    rows = []
    for name, make in SOUNDS.items():
        x = make()
        with AudioFile(str(OUT / f"soul_{name}.ogg"), "w", SR, 1, quality="160 kbps") as f:
            f.write(x)
        rows.append((name, x))
    for old in sys.argv[3:]:
        with AudioFile(old).resampled_to(SR) as a:
            rows.append(("OLD " + pathlib.Path(old).stem, a.read(a.frames).mean(0)))
    for name, x in rows:
        centre, bright, tone, rise = gate(x)
        bad = centre > 1500 or bright > 0.1 or tone > 80
        print(f"{name:12} {len(x) / SR:.2f}s centre {centre:5.0f} bright {bright:.3f} tone {tone:3.0f}ms peak at {rise:4.0f}ms", "BAD" if bad else "")
