"""Bake two sets of original tread blocks and moulded sidewall relief.

The top of each tile is a radial sidewall strip. The bottom wraps the full
tread width. R stores height, G/B store centred tangent derivatives.
"""
from pathlib import Path
import hashlib
import json
from PIL import Image, ImageDraw, ImageFont, ImageChops

OUT = Path(__file__).resolve().parents[2]/"assets/models/nightgrid/motor_pool"
FONT = OUT.parents[2]/"art/synaxis/DejaVuSansCondensed-Bold.ttf"


def bake(work):
    height=Image.new("L",(2048,512),128)
    draw=ImageDraw.Draw(height)
    for y in (28,38,195,198,219):
        draw.line((0,y,2047,y),171,width=3)
    for x in range(0,2048,16):
        draw.line((x,148,x+7,185),148,width=4)
    for start in (0,1024):
        draw.text((start+512,92),"N I G H T G R I D" if not start else
                  ("C A R G O    /    L T" if work else "S P O R T    /    R S"),
                  font=ImageFont.truetype(str(FONT),74),anchor="mm",fill=214)
        for x in (start+75,start+854):
            draw.polygon([(x,108),(x+21,69),(x+48,69),(x+28,108)],fill=187)
            draw.polygon([(x+34,108),(x+55,69),(x+82,69),(x+62,108)],fill=168)
    pitch=64 if work else 32
    for s in (-1,1):
        def row(x,v):
            return (x,384+s*v)
        for x in range(-pitch,2048+pitch,pitch):
            x+=pitch//2 if s<0 else 0
            if work:
                draw.line([row(x,6),row(x+13,42),row(x-4,69),row(x+5,124)],44,width=10)
                draw.line([row(x+23,59),row(x+20,88),row(x+32,115)],78,width=4)
            else:
                draw.line([row(x,9),row(x+38,49),row(x+51,111)],59,width=6)
                draw.line([row(x+21,13),row(x+43,43)],89,width=3)
            draw.line([row(x+7,91),row(x+7,121)],81,width=4)
        for v in ((51,87) if work else (29,68)):
            draw.line([row(0,v),row(2047,v)],27,width=8 if work else 6)
    draw.line((0,384,2047,384),42,width=8 if work else 4)
    return height


def generate():
    image=Image.new("RGB",(2048,1024))
    for i in range(2):
        h=bake(i==1)
        slopes=[ImageChops.subtract(ImageChops.offset(h,dx,dy),
                  ImageChops.offset(h,-dx,-dy),1.35,128) for dx,dy in ((1,0),(0,1))]
        image.paste(Image.merge("RGB",(h,*slopes)),(0,i*512))
    file=OUT/"rubber.png"
    image.save(file,compress_level=9)
    source={"author":"NightGrid Afterhours","source":"tools/art/author_tire_relief.py",
            "font":"assets/art/synaxis/DejaVuSansCondensed-Bold.ttf",
            "license":"assets/art/synaxis/DejaVu-LICENSE.txt",
            "sha256":hashlib.sha256(file.read_bytes()).hexdigest()}
    (OUT/"rubber.json").write_text(json.dumps(source,indent=2)+"\n",encoding="utf-8",newline="\n")


if __name__=="__main__":
    generate()
