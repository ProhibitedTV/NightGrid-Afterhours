"""Paint the four animation plates per Morrow Bay campaign from original paths.
Run with Python 3.11, NumPy and Pillow. No source photographs or network IO.
"""
from pathlib import Path
import math as m
from random import Random
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter

ROOT = Path(__file__).resolve().parents[2] / "assets"
OUT = ROOT / "models/nightgrid/motion_print"
OUT.mkdir(parents=True, exist_ok=True)
FONT = ROOT / "art/synaxis/DejaVuSansCondensed-Bold.ttf"
N = 768
Y, X = np.mgrid[:N, :N].astype("f")
R = Random(2036)
rand = R.uniform
noise = np.random.default_rng(2036)
tau = m.tau
sin, cos = m.sin, m.cos


def surface():
    return Image.new("RGBA", (N, N))


def rgb(code):
    return np.array(list(bytes.fromhex(code.strip("#"))), dtype="f")


def tone(code, alpha=255):
    return (*bytes.fromhex(code), int(alpha))


def paint(data):
    return Image.fromarray(np.uint8(np.clip(data, 0, 255))).convert("RGBA")


def grade(a, b, t):
    return rgb(a) + (rgb(b)-rgb(a)) * np.clip(t[..., None], 0, 1)


def disc(p, x, y, r, fill, h=None):
    h = r if h is None else h
    p.ellipse((x-r,y-h,x+r,y+h), fill)


def glow(im, r, power=.7):
    soft = im.filter(ImageFilter.GaussianBlur(r))
    soft.putalpha(soft.getchannel("A").point(lambda x: min(255, x*power)))
    return Image.alpha_composite(soft, im)


def word(im, text, rect, color, stroke=0, edge=None, track=0, slant=0):
    # Typeset at high resolution before the custom condensed / oblique fit.
    font = ImageFont.truetype(str(FONT), 238)
    width = int(sum(font.getlength(c)+track for c in text)) + 140
    layer = Image.new("RGBA", (width,400))
    p = ImageDraw.Draw(layer)
    x = 56
    for c in text:
        p.text((x,48), c, fill=color, font=font, stroke_width=stroke, stroke_fill=edge)
        x += font.getlength(c)+track
    layer = layer.crop(layer.getbbox())
    x,y,w,h = rect
    layer = layer.resize((w-slant,h), Image.Resampling.LANCZOS)
    if slant:
        layer = layer.transform((w,h),Image.Transform.AFFINE,(1,slant/h,-slant,0,1,0),Image.Resampling.BICUBIC)
    im.alpha_composite(layer,(x,y))


def star(p,x,y,r,col):
    p.polygon([(x,y-r),(x+r*.13,y-r*.13),(x+r*.7,y),(x+r*.13,y+r*.13),
               (x,y+r),(x-r*.13,y+r*.13),(x-r*.7,y),(x-r*.13,y-r*.13)],col)


def save(name, bg, subject, title, fx):
    atlas = Image.new("RGBA", (N*2,N*2))
    for k, image in enumerate([bg,subject,title,fx]):
        # Keep the original art inset, with mip gutters on all four sides.
        data = np.asarray(image.convert("RGBA")).astype("f")
        data[:,:,:3] += noise.normal(0, 3 if k == 0 else 1.9, (N,N,1))
        tile = paint(data).resize((N-24,N-24),Image.Resampling.LANCZOS)
        atlas.paste(Image.fromarray(np.pad(np.asarray(tile),((12,12),(12,12),(0,0)),mode="edge")),
                    (k%2*N,k//2*N))
    atlas.save(OUT/(name+".png"), compress_level=6)


def jelly():
    # A glass medusa. Thread bundles twist behind the ribbed translucent dome.
    d = np.hypot(X-390,Y-273)
    bg = grade("061332","2446ab", np.exp(-d*d/66000))
    bg += np.exp(-Y[...,None]/260)*rgb("092d62")*(.5+.5*np.sin(X*.04+Y*.018))[...,None]
    bg = paint(bg)
    p = ImageDraw.Draw(bg)
    for i in range(120):
        disc(p,rand(0,N),rand(0,N),rand(.2,1.5),R.choice(["#26498a","#358ca5"]))
    medusa, title, fx = surface(), surface(), surface()
    p = ImageDraw.Draw(medusa)
    for i in range(110):
        x = rand(-195,193)
        l = rand(110,390)*(1-abs(x)/490)
        phase = rand(0,tau)
        c = R.choice(["f580cb","73fffc","3674ec","2fb4db","8d73ff"])
        p.line([(380+x*(1-t*.17)+sin(t*10+phase)*t*43+80*t*t,285+l*t)
                for t in np.linspace(0,1,130)],tone(c,rand(66,198)),R.choice([1,1,2]))
    for j in range(9):
        u = (j-4)*27
        for a in range(215):
            t = a/215
            x = 378+u*(1-t*.4)+sin(j+t*12)*t*55 + 57*t*t
            y = 281 + t*(352-abs(u)*.85)
            r = (6+15*(1+cos(t*39+j)))*(1-t**1.8)
            disc(p,x,y,r,(int(145+104*sin(j+t*19)),120,246,157),3)
            disc(p,x+r*.85,y,1.85,"#ffc6f1")
    v = (X-380)/249
    contour = 295-189*np.sqrt(np.maximum(0,1-v*v))
    b = 301+52*np.sqrt(np.maximum(0,1-v*v)) + 11*np.cos(37*v)
    f = np.clip((Y-contour)/np.maximum(b-contour,1),0,1)
    dome = grade("77f8ff","2353bf",f*2) + rgb("ff5cac") * (f**6)[...,None]
    dome += rgb("795fff")*(.3+.3*np.cos(42*v/(.6+.4*f)))[...,None]
    cap = paint(dome)
    cap.putalpha(Image.fromarray(np.uint8(230*((Y>contour)&(Y<b)&(abs(v)<1)))))
    medusa.alpha_composite(cap)
    for i in range(33):
        q = i/16-1
        def rib(t):
            return (380+248*q*sin(1.57*t), 106+193*(1-cos(t*1.57))+t*t*(10*cos(q*37)+52*(1-q*q)**.5))
        p.line([rib(t) for t in np.linspace(0,1,60)],tone("c6ffff",125 if i%4 else 220),1 if i%4 else 3)
        for j in range(21):
            x,y = rib(rand(.14,.98))
            disc(p,x+rand(-6,6),y,rand(.25,2.65),tone("ddffff",rand(105,255)))
    p.line([(380+248*t,295-189*m.sqrt(max(0,1-t*t))) for t in np.linspace(-1,1,201)],"#afffff",5)
    for i in range(94):
        x,y,r = rand(40,720),rand(20,741),rand(.6,4.2)
        disc(ImageDraw.Draw(fx),x,y,r,tone(R.choice(["fdd1fb","79e4ff"]),rand(88,244)))
    for x,y in [(131,445),(615,136),(523,540),(224,87)]:
        star(ImageDraw.Draw(fx),x,y,18,"#fcdbff")
    for y,line in [(144,"BLUE"),(369,"HOUR")]:
        word(title,line,(63,y,642,206),"#50a9da",6,"#c7ffff",13)
        word(title,line,(65,y+2,638,202),"#deffff")
    word(title,"A F T E R H O U R S",(118,620,532,35),"#ff91da")
    word(title,"N I G H T    S W I M",(179,62,410,31),"#abedff")
    save("blue",bg,glow(medusa,13),glow(title,10,.46),glow(fx,5))


def moon():
    # Red lacquer, egg halves, bamboo shoots and hand-pulled strands.
    radial = np.hypot(X-410,Y-360)
    bg = grade("e74b22","810e1a",radial/545)
    bg += rgb("260f03")*(np.sin(m.pi*radial/15)>.88)[...,None]
    bg = paint(bg)
    bowl, title, fx = surface(),surface(),surface()
    p = ImageDraw.Draw(bowl)
    black, cream, red, gold = "#291d28","#fff0be","#b41a17","#ffab2f"
    disc(p,380,356,284,"#ffbc41")
    disc(p,380,642,142,black,36)
    for radius,yy,c in [(301,410,black),(288,407,cream),(266,406,red),(246,410,black)]:
        p.pieslice((380-radius,yy-radius*.86,380+radius,yy+radius*.86),0,180,c)
    for i in range(23):
        a = .35+i*.11
        x,y = 380+263*cos(a),410+221*sin(a)
        disc(p,x,y,6,cream)
    for r,c in [(311,black),(299,cream),(277,black),(260,"#dd461d"),(234,"#e87824")]:
        disc(p,380,411,r,c,r*.309)
    for j in range(27):
        disc(p,rand(193,580),rand(375,450),rand(3,11),gold,3)
    for j in range(10):
        x,y = rand(193,327),rand(336,388)
        p.line((x-18,y-83,x+35,y+27),black,27)
        p.line((x-18,y-78,x+35,y+27),"#33523b",15)
    for x,y in [(255,401),(524,414)]:
        for r,c in [(73,black),(66,cream),(41,gold),(32,"#ff6720")]:
            disc(p,x,y,r,c,r*.76)
        disc(p,x-12,y-8,8,"#fff1b0",4)
    for i in range(8):
        x = 343+i*13
        path = [(x+sin(t*.041+i*.22)*11+sin(t*.023)*15, 176+t) for t in range(252)]
        p.line(path,black,16)
        p.line(path,gold,11)
        p.line([(a-2,b) for a,b in path],cream,4)
    for x,y in [(325,194),(322,177)]:
        p.line((x,y,688,y-107),black,18)
        p.line((x+5,y-2,688,y-108),cream,8)
    for i in range(19):
        x,y = rand(247,541),rand(442,465)
        disc(p,x,y,9,"#48772c",6)
        disc(p,x,y,4,"#dde36e",3)
    p = ImageDraw.Draw(fx)
    for i in range(3):
        for k in range(12):
            x = 211+i*43+k
            p.line([(x+17*sin(t*.055+i)+t*.16,273-t) for t in range(164-i*8)],tone("fff1cd",99+k*10),3)
    for x,y in [(119,288),(586,256),(609,552),(164,558)]:
        star(p,x,y,32,cream)
    for x,y,w,h,c in [(57,167,655,216,"MOON"),(62,390,641,144,"NOODLES")]:
        word(title,c,(x+6,y+13,w,h),black,10,black,0,30)
        word(title,c,(x,y,w,h),cream,5,cream,0,30)
    word(title,"VESPER   MARKET",(163,86,446,38),"#ffc369",track=45)
    word(title,"HOT  TILL  DAWN",(145,605,478,50),cream,track=48)
    save("moon",bg,bowl,title,fx)

def volt():
    # Cylindrical label, rolled silver seams, reflected strip lights and cold dew.
    d = np.hypot(X-390,Y-388)
    bg = grade("ff7653","900732",d/460)
    angle = np.arctan2(Y-383,X-390)
    bg += (np.sin(angle*24+d*.003)>0)[...,None]*rgb("180604")
    can, title, fx = surface(), surface(), surface()
    ink, pink = "#320e29", "#ff3971"
    label = surface()
    p = ImageDraw.Draw(label)
    p.polygon([(0,276),(N,69),(N,264),(0,536)], pink)
    p.polygon([(0,476),(N,338),(N,425),(0,591)],"#bc1448")
    disc(p,384,249,93,"#ffe7b4")
    p.polygon([(407,162),(326,257),(375,257),(362,342),(440,230),(390,230)],ink)
    word(label,"VOLT",(228,351,312,96),"white",9,ink,-8,18)
    word(label,"C O L A",(292,467,185,34),"#ffaec7")
    word(label,"MORROW BAY",(301,584,166,19),"#fff1d0",track=22)
    p = ImageDraw.Draw(label)
    for i in range(4):
        p.line((230,528+i*5,526,528+i*5),tone("ff4b7b",170),2)
    u = (X-384)/np.interp(Y,[80,100,126,620,656,690],[119,124,146,146,127,121])
    bend = np.arcsin(np.clip(u,-1,1))
    y = Y-21*(1-u*u)
    data = np.asarray(label)[np.int32(np.clip(y,0,N-1)),np.int32(384+bend*159),:].astype("f")
    pigment = rgb("5b0b31")*(1-data[:,:,3:]/255)+data[:,:,:3]*(data[:,:,3:]/255)
    pigment *= (.51+.52*np.cos(bend))[...,None]
    lamp = .87*np.exp(-120*(u+.63)**2)+.45*np.exp(-66*(u-.88)**2)+.36*np.exp(-2800*(u+.9)**2)
    pigment += lamp[...,None]*rgb("efafc3")
    pigment += (.3*np.exp(-.018*(y-108)**2)+.48*np.exp(-.035*(y-622)**2))[...,None]*rgb("ff84a2")
    silver = (y<91)|(y>648)
    pigment[silver] = (rgb("e5dcda")*(.52+lamp+.22*np.sin(9*u)+.21*np.cos(y*.54))[...,None])[silver]
    can = paint(pigment)
    can.putalpha(Image.fromarray(np.uint8(255*((abs(u)<1)&(y>76)&(y<665)))))
    for i in range(570):
        x,y = rand(257,510),rand(145,636)
        r = .55+rand(0,1)**6*5
        p = ImageDraw.Draw(can)
        disc(p,x,y+r*.35,r*1.17,"#6b1939",r*1.39)
        disc(p,x,y,r,"#ca5074",r*1.17)
        disc(p,x-r*.26,y-r*.31,r*.48,"#ffe5e4")
    can = can.rotate(-14,Image.Resampling.BICUBIC)
    p = ImageDraw.Draw(fx)
    for i in range(174):
        a,r = rand(0,tau),rand(207,339)
        x,y = 384+r*cos(a),384+r*sin(a)
        if abs(x-384)<151:
            continue
        radius = rand(2,12)
        p.ellipse((x-radius,y-radius,x+radius,y+radius),outline="#ffaaa6",width=2)
        disc(p,x-radius*.4,y-radius*.42,radius*.3,"#ffefcc")
    for i in range(8):
        x = rand(45,191) if i%2 else rand(587,712)
        star(p,x,rand(80,699),rand(14,34),"#ffdeac")
    for dy,color in [(22,ink),(9,"#ff215e"),(0,"#fff5d9")]:
        word(title,"VOLT",(41,159+dy,687,263),color,6,color,-8,69)
    word(title,"C  O  L  A",(128,478,512,76),ink,track=14,slant=20)
    word(title,"THE  SECOND  SHIFT",(115,617,537,40),"#ffe5c2",track=40)
    save("volt",paint(bg),can,title,fx)


def quay():
    # Pacific woodblock travel print. The ship and birds travel on different planes.
    sea, navy, sand = "#007e83","#063648","#ffecb3"
    bg = grade("053e55","127280",Y/N)
    for i in range(52):
        bg += (np.abs(Y-(i*16+4*np.sin(.016*X+i*.18)))<1.1)[...,None]*rgb("0c1415")
    coast, title, gulls = surface(),surface(),surface()
    p = ImageDraw.Draw(coast)
    disc(p,384,364,295,"#fcc78f")
    disc(p,384,324,173,"#ff5736")
    for j in range(16):
        x,y = rand(196,548),rand(144,344)
        disc(p,x,y,rand(25,103),sand,rand(1,4))
    for j,col in enumerate(["#cc6f54","#8b5052","#374b59",navy]):
        pts = []
        for i in range(591):
            x = i+89
            edge = m.sqrt(max(0,295**2-(x-384)**2))
            y = 337+j*30+46*sin(i*.012+j*2.2)+14*sin(i*.048+j)+rand(-6,4)
            if j==3:
                y = 469-127*abs((i-295)/295)**1.65+rand(-5,5)
            y = min(364+edge,max(364-edge,y))
            pts.append((x,y))
            if j>1 and R.random()<.34:
                t = rand(4,27)
                p.polygon([(x-4,y+3),(x,y-t),(x+4,y+4)],col)
        for x,y in pts:
            p.line((x,y,x,364+m.sqrt(max(0,295**2-(x-384)**2))),col,1)
    for i in range(181):
        width = m.sqrt(max(0,295**2-(i+114)**2))
        p.line((384-width,478+i,384+width,478+i),sea)
    for i in range(134):
        x,y = rand(165,592),rand(481,643)
        if (abs(x-384)+37)**2+(y-364)**2 < 290**2:
            disc(p,x,y,rand(5,39),sand if abs(x-385)<50 else "#57b7ae",rand(.75,2.3))
    for x,y in [(198,334),(235,312),(509,223),(564,250),(310,191)]:
        ImageDraw.Draw(gulls).line([(x-21,y-8),(x-7,y-6),(x,y),(x+10,y-10),(x+21,y-13)],navy,5)
    # The harbour ferry is animated separately from its circular landscape.
    p = ImageDraw.Draw(gulls)
    p.polygon([(203,453),(573,452),(537,492),(243,492)],navy)
    p.polygon([(203,453),(573,452),(558,467),(219,467)],"#ff6737")
    for i in range(2):
        x,y = 242+24*i,413-36*i
        p.rectangle((x,y,762-x,y+36),sand)
        p.rectangle((x-8,y-6,770-x,y),navy)
        for col in range(10-2*i):
            p.rectangle((x+9+27*col,y+6,x+27+27*col,y+24),navy)
    p.polygon([(320,372),(312,336),(364,336),(376,372)],"#e74b2a")
    p.line((418,372,418,281),navy,6)
    p.polygon([(421,282),(498,297),(421,311)],navy)
    p.line((387,320,453,320),navy,4)
    disc(p,386,495,175,sand,5)
    p = ImageDraw.Draw(title)
    word(title,"NORTH",(64,171,640,146),sand,track=7)
    word(title,"QUAY",(65,344,638,169),"#ff9160",track=22)
    word(title,"M O R R O W    B A Y",(131,631,504,34),sand)
    for i in range(3):
        p.line([(x,548+17*i+5*sin(x/14)) for x in range(81,687)],sand,5)
    for x in [290,384,478]:
        star(p,x,99,27,sand)
    save("quay",paint(bg),coast,title,gulls)


def synaxis():
    # Faceted interference colours on an orbital band. The blue hexagon
    # follows the in-world Synaxis identity from assets/art/synaxis.
    d = np.hypot(X-384,Y-384)
    bg = grade("b6e6ef","f7f4df",X/N*.52+Y/N*.6)
    bg -= ((d%39)<1.5)[...,None]*rgb("133033")
    bg -= (((X%18==0)&(Y%18==0))|((X%18==1)&(Y%18==0)))[...,None]*rgb("567688")
    ring, title, emblem = surface(),surface(),surface()
    p = ImageDraw.Draw(ring)
    for j in range(-24,210):
        a = j*tau/234
        r = 237+29*sin(a*3)
        width = 58+30*sin(3*a+1)
        points = []
        for k in range(30):
            b = k*tau/30
            x,y = width*cos(b),width*.54*sin(b)
            t = a*2
            u,v = r+x*cos(t)-y*sin(t),x*sin(t)+y*cos(t)
            points.append((384+u*cos(a)-v*sin(a),384+u*sin(a)+v*cos(a)))
        lum = .5+.5*sin(a*6+2*cos(a*3))
        tint = rgb("092346")+lum*rgb("106b8c")+(lum**8)*rgb("ab865e")
        if j in range(40,59) or j in range(135,166):
            tint = rgb("34318b")+lum*rgb("b36466")
        p.polygon(points,tuple(np.uint8(np.clip(tint,0,255))))
        p.line(points+[points[0]],"#c9f6fc" if j%6==0 else "#214869",3 if j%6==0 else 1)
    p = ImageDraw.Draw(emblem)
    def mark(path):
        return [(384+q*2.08-133,384+r*2.08-133) for q,r in path]
    ink = "#08283d"
    p.line(mark([(64,5),(117,35),(117,93),(64,123),(11,93),(11,35),(64,5)]),ink,18,joint="curve")
    p.polygon(mark([(37,44),(65,28),(91,43),(78,51),(65,43),(50,52),(91,76),(91,85),
                    (63,101),(37,86),(50,78),(63,86),(78,77),(37,53)]),ink)
    p = ImageDraw.Draw(title)
    word(title,"SYNAXIS",(39,259,690,139),ink,track=3)
    word(title,"O M N I S Y S T E M S",(82,428,604,44),ink)
    word(title,"TRUST IS AUTOMATIC.",(107,564,555,38),"#174d67",track=22)
    for x in range(124,645,13):
        p.line((x,171,x,202 if x%4==0 else 185),ink,4)
    save("synaxis", paint(bg),ring,title,emblem)


if __name__ == "__main__":
    jelly()
    moon()
    volt()
    quay()
    synaxis()
