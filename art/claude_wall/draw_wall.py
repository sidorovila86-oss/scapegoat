from PIL import Image
import sys, os
OUT = sys.argv[1]
C = {'W': (255,255,255,255), 'G': (153,153,153,255), '.': (0,0,0,0)}
def img(rows):
    h=len(rows); w=len(rows[0]); im=Image.new('RGBA',(w,h))
    for y,r in enumerate(rows):
        assert len(r)==w,(r,w)
        for x,ch in enumerate(r): im.putpixel((x,y),C[ch])
    return im
H = img([
 "........",
 "........",
 "WW..WW..",
 "WWWWWWWW",
 "GGGGGGGG",
 "WWW.WWWW",
 "WWW.WWWW",
 "WWWWWWWW",
])
V = img([
 ".WGGGWG.",
 ".WGGGWG.",
 "..GGG.G.",
 "..GGG.G.",
 ".WGGGWG.",
 ".WGGGWG.",
 "..GGG.G.",
 "..GGG.G.",
])
def diag(face):
    im=Image.new('RGBA',(8,14))
    for x in range(8):
        y0=x
        if x%4<2: im.putpixel((x,y0),C['W'])
        im.putpixel((x,y0+1),C['W'])
        im.putpixel((x,y0+2),C['W'])
        im.putpixel((x,y0+3),C['G'])
        for k in (4,5,6):
            ch = face
            if x==3 and k in (4,5): ch = '.' if face=='W' else 'W'
            im.putpixel((x,y0+k),C[ch])
    return im
D1 = diag('W')                       # ╲ : face to south-west, lit
D2 = diag('G').transpose(Image.FLIP_LEFT_RIGHT)  # ╱ : face to south-east, shadow
T = img([
 ".WW.WW.WG.",
 "WWWWWWWWGG",
 "GGGGGGGGGG",
 ".WWWWWWGG.",
 ".WWWWWWGG.",
 ".WWW.WWGG.",
 ".WWW.WWGG.",
 ".WWWWWWGG.",
 ".WWWWWWGG.",
 ".WWWWWWGG.",
 ".WWWWWWGG.",
 ".GGGGGGGG.",
])
os.makedirs(OUT, exist_ok=True)
for n,im in [('wall_h',H),('wall_v',V),('wall_diag_down',D1),('wall_diag_up',D2),('tower',T)]:
    im.save(os.path.join(OUT,n+'.png'))
print('ok')
