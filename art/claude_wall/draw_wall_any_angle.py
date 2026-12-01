import sys
from PIL import Image, ImageChops
W_,G_ = (255,255,255,255),(153,153,153,255)
CORNERS=[(22,250),(70,118),(250,46),(470,38),(700,50),(900,108),(942,240),(914,402),(760,480),(540,506),(300,494),(110,430)]
img = Image.new('RGBA',(980,540),(0,0,0,0)); px=img.load()
def put(x,y,c):
    if 0<=x<img.width and 0<=y<img.height: px[x,y]=c
cols={}  # draw order: collect per segment then paint by y
def shallow(a,b):
    (x0,y0),(x1,y1)=a,b
    if x1<x0: (x0,y0),(x1,y1)=(x1,y1),(x0,y0)
    k=(y1-y0)/(x1-x0); face = W_ if k > -0.15 else G_
    for i,x in enumerate(range(x0,x1+1)):
        y=round(y0+k*(x-x0))-6
        if i%4<2: put(x,y,W_)
        put(x,y+1,W_); put(x,y+2,W_); put(x,y+3,G_)
        for d in (4,5,6): put(x,y+d, (0,0,0,0) if (i%12==5 and d<6) else face)
def steep(a,b):
    (x0,y0),(x1,y1)=a,b
    if y1<y0: (x0,y0),(x1,y1)=(x1,y1),(x0,y0)
    k=(x1-x0)/(y1-y0)
    for i,y in enumerate(range(y0,y1+1)):
        x=round(x0+k*(y-y0))-3
        on = i%4<2
        row = ".WGGGWG" if on else "..GGG.G"
        for j,ch in enumerate(row):
            if ch!='.': put(x+j,y-6, W_ if ch=='W' else G_)
        # a little of the front face shows when the wall leans
        if abs(k)>0.25:
            put(x+(0 if k<0 else 6), y-5, W_ if k<0 else G_)
segs=list(zip(CORNERS, CORNERS[1:]+CORNERS[:1]))
for a,b in segs:
    (shallow if abs(b[0]-a[0])>=abs(b[1]-a[1]) else steep)(a,b)
tower=Image.open(sys.argv[1]+'/tower_big.png').convert('RGBA')
big=tower  # 10x12
for (x,y) in sorted(CORNERS,key=lambda p:p[1]):
    img.alpha_composite(big,(x-7,y-big.height+3))
def tint(im,c):
    r=ImageChops.multiply(im,Image.new('RGBA',im.size,c+(255,))); r.putalpha(im.getchannel('A')); return r
bg=Image.new('RGBA',img.size,(30,12,20,255)); bg.alpha_composite(tint(img,(184,170,150)))
bg.save(sys.argv[2]+'/city_wall_1x.png')
bg.resize((img.width*2,img.height*2),Image.NEAREST).save(sys.argv[2]+'/city_wall_2x.png')
crop=bg.crop((640,20,960,260)).resize((320*4,240*4),Image.NEAREST); crop.save(sys.argv[2]+'/city_wall_zoom.png')
img.save(sys.argv[2]+'/city_wall_white.png')
