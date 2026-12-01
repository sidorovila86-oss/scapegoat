"""Synthesized card sounds (no samples): paper swishes, snaps, thumps.

Run: python tools/make_sfx.py  ->  assets/sfx/*.wav  (44.1 kHz, 16-bit mono)
"""
import math
import wave
from pathlib import Path

import numpy as np

SR = 44100
OUT = Path(__file__).resolve().parent.parent / "assets" / "sfx"
rng = np.random.default_rng(7)


def t(sec):
    return np.arange(int(SR * sec)) / SR


def noise(sec):
    return rng.uniform(-1, 1, int(SR * sec))


def biquad(x, kind, f, q=0.7):
    """f may be a number or an array (sweeping filter), RBJ cookbook."""
    f = np.broadcast_to(np.asarray(f, float), x.shape)
    y = np.zeros_like(x)
    x1 = x2 = y1 = y2 = 0.0
    for i in range(len(x)):
        w = 2 * math.pi * min(f[i], SR * 0.45) / SR
        a = math.sin(w) / (2 * q)
        c = math.cos(w)
        if kind == "lp":
            b0, b1, b2 = (1 - c) / 2, 1 - c, (1 - c) / 2
        elif kind == "hp":
            b0, b1, b2 = (1 + c) / 2, -(1 + c), (1 + c) / 2
        else:  # band
            b0, b1, b2 = a, 0.0, -a
        a0, a1, a2 = 1 + a, -2 * c, 1 - a
        yi = (b0 * x[i] + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2) / a0
        x2, x1, y2, y1 = x1, x[i], y1, yi
        y[i] = yi
    return y


def env(n, attack, decay_pow=2.0):
    e = np.ones(n)
    a = max(1, int(SR * attack))
    e[:a] = np.linspace(0, 1, a)
    e[a:] = np.linspace(1, 0, n - a) ** decay_pow
    return e


def save(name, x, gain=0.8):
    x = x / (np.max(np.abs(x)) + 1e-9) * gain
    fade = min(len(x), 200)
    x[-fade:] *= np.linspace(1, 0, fade)
    data = (x * 32767).astype(np.int16)
    OUT.mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())
    print("wrote", name, round(len(x) / SR, 2), "s")


# deal: a card sliding through the air, the swish rises
n = noise(0.16)
x = biquad(n, "band", np.linspace(1800, 5200, len(n)), 1.2) * env(len(n), 0.03, 1.6)
save("card_deal", x, 0.55)

# flip: a dry paper snap
n = noise(0.05)
x = biquad(n, "hp", 2500) * env(len(n), 0.001, 4.0)
x[:60] += np.linspace(1, 0, 60) * 0.8
save("card_flip", x, 0.5)

# hover: a soft tick
n = noise(0.025)
x = biquad(n, "band", 4200, 2.0) * env(len(n), 0.001, 3.0)
save("card_hover", x, 0.25)

# pick up: a short lift swish
n = noise(0.09)
x = biquad(n, "band", np.linspace(3000, 1600, len(n)), 1.0) * env(len(n), 0.015, 2.0)
save("card_pick", x, 0.4)

# place: the card slapped on the table, a low thump under a paper slap
tt = t(0.12)
thump = np.sin(2 * math.pi * (140 - 400 * tt) * tt) * env(len(tt), 0.002, 3.0)
slap = biquad(noise(0.12), "band", 2200, 0.9) * env(len(tt), 0.001, 6.0)
save("card_place", thump * 0.9 + slap * 0.7, 0.75)

# land in the pile: lighter, higher
tt = t(0.08)
x = np.sin(2 * math.pi * 220 * tt) * env(len(tt), 0.001, 4.0) * 0.6
x += biquad(noise(0.08), "band", 3000, 1.2) * env(len(tt), 0.001, 5.0)
save("card_land", x, 0.5)

# whoosh: a played card flying off (spin), filter sweeps down
n = noise(0.3)
x = biquad(n, "band", np.linspace(3500, 700, len(n)), 0.9) * env(len(n), 0.08, 1.5)
save("card_whoosh", x, 0.5)

# burn: an instant card flaring up and crumbling, crackles on a rushing noise
n = noise(0.45)
x = biquad(n, "lp", np.linspace(6000, 900, len(n))) * env(len(n), 0.02, 1.3) * 0.6
crack = np.zeros(len(n))
for _ in range(26):
    p = rng.integers(0, len(n) - 300)
    crack[p:p + 40] += rng.uniform(-1, 1, 40) * np.linspace(1, 0, 40) * rng.uniform(0.4, 1.0)
x += biquad(crack, "hp", 3000) * env(len(n), 0.0, 0.8)
save("card_burn", x, 0.6)

# reveal: a crisp turn with a low bell-ish ring under it
tt = t(0.35)
ring = (np.sin(2 * math.pi * 330 * tt) + 0.5 * np.sin(2 * math.pi * 495 * tt)) * env(len(tt), 0.002, 3.5)
snap = biquad(noise(0.35), "hp", 2500) * env(len(tt), 0.001, 30.0)
save("card_reveal", ring * 0.5 + snap, 0.5)

# button: a short wooden knock
tt = t(0.07)
x = np.sin(2 * math.pi * 520 * tt) * env(len(tt), 0.001, 5.0)
x += biquad(noise(0.07), "band", 1500, 2.0) * env(len(tt), 0.001, 8.0) * 0.5
save("button", x, 0.45)
