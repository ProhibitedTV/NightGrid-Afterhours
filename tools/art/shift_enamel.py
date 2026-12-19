"""Bake original fictional labels to a single trim atlas using Pillow and system type."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

dest = Path(__file__).resolve().parents[2]/'assets/models/nightgrid/brickwater_alley'
art = Image.new("RGB", (1024,2048))
draw = ImageDraw.Draw(art)
for j,(bg,fg,accent,head,body,foot) in enumerate([
    ("#184943","#f6d89b","#e9994d","NIGHT SHIFT   /   041","OPEN","PARTS    +    REPAIR     •     24 H"),
    ("#e4c967","#272321","#9e391e","MORROW    /    DISTRIBUTION","480 V","ISOLATE   BEFORE   SERVICE"),
    ("#82361d","#fff0c9","#f2b653","WALK-IN     /     COLLECTION","SERVICE","REPAIR    DESK     •     ALL    HOURS"),
    ("#175662","#f0e3c7","#80d9bd","JADE   LAUNDRY    /    02","DROP OFF","SELF    SERVICE     •     DAILY")]):
    y=j*512
    draw.rectangle((0,y,1023,y+511),fill=bg)
    draw.rounded_rectangle((26,y+21,997,y+490),radius=23,outline=fg,width=6)
    draw.line((58,y+129,965,y+129),fill=accent,width=8)
    draw.line((58,y+373,965,y+373),fill=accent,width=8)
    for caption,size,dy in [(head,47,82),(body,222,252),(foot,46,426)]:
        font=ImageFont.truetype("arialbd.ttf",size)
        if draw.textlength(caption,font=font)>893:
            font=ImageFont.truetype("arialbd.ttf",int(size*893/draw.textlength(caption,font=font)))
        draw.text((512,y+dy),caption,fill=fg,font=font,anchor='mm')
art.resize((512,1024),Image.Resampling.LANCZOS).save(dest/'shift_plates.png')
