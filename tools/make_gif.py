"""refs/title_gif/f*.png -> refs/title.gif (12 fps, loops). Run after tools/title_gif.gd."""
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
frames = [Image.open(p).convert("RGB") for p in sorted((ROOT / "refs" / "title_gif").glob("f*.png"))]
pal = frames[len(frames) // 2].quantize(colors=255, method=Image.Quantize.MEDIANCUT)
q = [f.quantize(palette=pal, dither=Image.Dither.NONE) for f in frames]
out = ROOT / "refs" / "title.gif"
q[0].save(out, save_all=True, append_images=q[1:], duration=83, loop=0, optimize=True, disposal=1)
print(out, len(q), "frames", round(out.stat().st_size / 1e6, 1), "MB")
