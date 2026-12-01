"""Export Pixelorama .pxo art to transparent PNGs for Godot.

Run from anywhere:  python tools/export_art.py
Takes visible layers except "bg", drops pixels close to the background colour,
and writes assets/portraits/<id>.png and assets/city/<id>.png (city art turned
white, because the game tints it in the owner's colour).
"""
import json
import zipfile
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
ART = ROOT / "art"

PORTRAITS = {
    "king": "king.pxo",
    "treasurer": "treasurer.pxo",
    "marshal": "marshal.pxo",
    "queen": "qween.pxo",
    "bishop": "churchman.pxo",
    "favourite": "favorite_man.pxo",
    "mistress": "favorite_humor.pxo",
}
CITY = {
    "house": "little_house.pxo",
    "house_2": "house_2.pxo",
    "house_3": "house_3.pxo",
    "person": "pepole.pxo",
}
BACKGROUNDS = [(30, 12, 20), (29, 12, 19), (12, 14, 30), (9, 12, 29)]


def face_variants(path: Path) -> list[str]:
    """Names after "face_" of emotion layers, e.g. ["angry"] for a "face_angry" layer."""
    d = json.loads(zipfile.ZipFile(path).read("data.json"))
    return [l["name"][5:] for l in d["layers"] if l["name"].startswith("face_")]


def compose(path: Path, face: str | None = None) -> Image.Image:
    """face=None: the plain "face" layer (whatever is visible in Pixelorama);
    face="angry": the "face_angry" layer instead of "face"."""
    z = zipfile.ZipFile(path)
    d = json.loads(z.read("data.json"))
    w, h = d["size_x"], d["size_y"]
    canvas = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    cels = d["frames"][0]["cels"]
    names = [l["name"] for l in d["layers"]]
    want = "face" if face is None else "face_" + face
    for i, layer in enumerate(d["layers"]):
        name = layer["name"]
        if name == "bg":
            continue
        if name == "face" or name.startswith("face_"):
            if name != want and want in names:
                continue
        elif not layer.get("visible", True):
            continue
        cel = cels[i]
        cw, ch = [int(v) for v in cel["image_size"].split("(")[1].rstrip(")").split(",")]
        ox, oy = [int(float(v)) for v in cel["offset"].strip("()").split(",")]
        raw = z.read(f"image_data/frames/1/layer_{i + 1}")
        if len(raw) != cw * ch * 4:
            continue
        img = Image.frombytes("RGBA", (cw, ch), raw)
        tmp = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        tmp.paste(img, (ox, oy))
        canvas = Image.alpha_composite(canvas, tmp)
    px = canvas.load()
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a and any(abs(r - br) + abs(g - bg) + abs(b - bb) < 30 for br, bg, bb in BACKGROUNDS):
                px[x, y] = (0, 0, 0, 0)
    return canvas


def to_white(img: Image.Image) -> Image.Image:
    """City art is tinted in the game, so its brightest colour becomes pure white
    and darker tones keep their ratio (e.g. a shadow side stays grey)."""
    px = img.load()
    lums = [sum(px[x, y][:3]) for y in range(img.height) for x in range(img.width) if px[x, y][3]]
    top = max(lums) if lums else 1
    for y in range(img.height):
        for x in range(img.width):
            r, g, b, a = px[x, y]
            if a:
                v = min(255, round(255 * (r + g + b) / top))
                px[x, y] = (v, v, v, a)
    return img


def compose_full(path: Path) -> Image.Image:
    """Whole picture with its background: every visible layer, bg included."""
    z = zipfile.ZipFile(path)
    d = json.loads(z.read("data.json"))
    w, h = d["size_x"], d["size_y"]
    canvas = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    cels = d["frames"][0]["cels"]
    for i, layer in enumerate(d["layers"]):
        if not layer.get("visible", True):
            continue
        cel = cels[i]
        cw, ch = [int(v) for v in cel["image_size"].split("(")[1].rstrip(")").split(",")]
        ox, oy = [int(float(v)) for v in cel["offset"].strip("()").split(",")]
        raw = z.read(f"image_data/frames/1/layer_{i + 1}")
        if len(raw) != cw * ch * 4:
            continue
        tmp = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        tmp.paste(Image.frombytes("RGBA", (cw, ch), raw), (ox, oy))
        canvas = Image.alpha_composite(canvas, tmp)
    return canvas


def main() -> None:
    title = ART / "all.pxo"   # the title screen, 320x180, shown x3
    if title.exists():
        out = ROOT / "assets" / "title" / "title.png"
        out.parent.mkdir(exist_ok=True)
        compose_full(title).save(out)
        print("wrote", out.relative_to(ROOT))
    for folder, table in (("portraits", PORTRAITS), ("city", CITY)):
        for out_id, src in table.items():
            path = ART / src
            if not path.exists():
                print("missing", path)
                continue
            out = ROOT / "assets" / folder / f"{out_id}.png"
            img = compose(path)
            if folder == "city":
                img = to_white(img)
            img.save(out)
            print("wrote", out.relative_to(ROOT))
            if folder == "portraits":
                for v in face_variants(path):
                    out_v = ROOT / "assets" / folder / f"{out_id}_{v}.png"
                    compose(path, v).save(out_v)
                    print("wrote", out_v.relative_to(ROOT))


if __name__ == "__main__":
    main()
