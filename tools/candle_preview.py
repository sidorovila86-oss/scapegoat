"""Candle that keeps heroes' colours juicy: warm grading only on dull/dark pixels."""
import numpy as np, sys
from PIL import Image, ImageFilter
S = 2
src, dst = sys.argv[1], sys.argv[2]
raw = Image.open(src).convert("RGB")
W, H = raw.size
big = raw.resize((W * S, H * S), Image.NEAREST)
a = np.asarray(big).astype(np.float32) / 255
mx, mn = a.max(axis=2, keepdims=True), a.min(axis=2, keepdims=True)
sat = np.where(mx > 0, (mx - mn) / np.maximum(mx, 1e-4), 0)
keep = np.clip((sat - 0.25) / 0.35, 0, 1) * np.clip((mx - 0.3) / 0.3, 0, 1)   # 1 = vivid hero colour
out = a.copy()
out[:, :, 0] = np.roll(a[:, :, 0], -1, axis=1); out[:, :, 2] = np.roll(a[:, :, 2], 1, axis=1)
warm = out * np.array([1.10, 1.02, 0.72])
out = warm * (1 - keep) + out * keep * 1.08
glow = np.asarray(big.filter(ImageFilter.GaussianBlur(3 * S))).astype(np.float32) / 255
lum = glow.mean(axis=2, keepdims=True)
out += (glow * 0.55 + lum * np.array([1.0, 0.72, 0.38]) * 0.8) * 0.35
yy, xx = np.mgrid[0:H * S, 0:W * S]
r2 = (xx / (W * S) - 0.5) ** 2 + (yy / (H * S) - 0.5) ** 2
out += np.clip(1 - r2 * 3.0, 0, 1)[:, :, None] * np.array([0.08, 0.05, 0.012])
out *= (1 - 0.5 * np.clip(r2 * 2.2, 0, 1))[:, :, None]
# scanline: darken gap rows, lift the lit rows so average brightness is kept
out *= np.where((np.arange(H * S) % S) >= 1, 0.72, 1.12)[:, None, None]
Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8)).save(dst)
