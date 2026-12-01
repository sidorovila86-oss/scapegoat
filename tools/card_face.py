"""Card face 60x84 (author: room for the gothic title). Built from the old face
(refs/card_face_old.png): same border and art frame; the frame moves up, the
value sits under it, the title gets a wide plate at the bottom (2 lines).
Run: python tools/card_face.py"""
from PIL import Image
R = __file__.replace("\\", "/").rsplit("/tools/", 1)[0] + "/"
old = Image.open(R + "refs/card_face_old.png").convert("RGBA")
W, H = old.size
DARK = (29, 10, 16, 255); CREAM = (232, 216, 176, 255); GOLD = (200, 144, 44, 255)
FILL = (74, 18, 28, 255); BROWN = (122, 74, 28, 255)
im = Image.new("RGBA", (W, H), FILL)
# border: the old outer 3 px ring
for y in range(H):
    for x in range(W):
        if x < 3 or y < 3 or x >= W - 3 or y >= H - 3:
            im.putpixel((x, y), old.getpixel((x, y)))
# top corner curls (old ones, top only: the plate takes the bottom)
for y in range(3, 8):
    for x in range(3, 7):
        c = old.getpixel((x, y))
        if c[:3] in (GOLD[:3], BROWN[:3]):
            im.putpixel((x, y), c)
            im.putpixel((W - 1 - x, y), c)
# art frame: old rows 18..50, moved up to start at y 5
for y in range(18, 51):
    for x in range(6, W - 6):
        c = old.getpixel((x, y))
        if c != FILL:
            im.putpixel((x, y - 13), c)
# title plate: full width between the borders, gold edges, cream inside, shadow
for x in range(3, W - 3):
    im.putpixel((x, 52), GOLD)
    for y in range(53, 79):
        im.putpixel((x, y), CREAM)
    im.putpixel((x, 79), GOLD)
    im.putpixel((x, 80), DARK)
# a short brown rule under the value, like the old divider
for x in range(18, W - 18):
    im.putpixel((x, 50), BROWN)
im.save(R + "assets/cards/card_face.png")
im.resize((W * 6, H * 6), Image.NEAREST).save(R + "refs/card_face_x6.png")
print("ok")
