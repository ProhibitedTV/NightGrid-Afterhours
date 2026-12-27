"""Original counter signage, printed on one shared mipmapped sheet. Python 3.11 + Pillow."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2] / "assets"
ART = ROOT / "models/nightgrid/first_shift"
ART.mkdir(exist_ok=True)
FACE = ROOT / "art/synaxis/DejaVuSansCondensed-Bold.ttf"
sheet = Image.new("RGB", (2048, 1024), "#201f22")
d = ImageDraw.Draw(sheet)
cream = "#ffedc7"
gold = "#efb754"
red = "#a32e20"
ink = "#11262c"
chalk = "#ede9da"


def text(x, y, msg, size, color, align="lm"):
    d.text((x, y), msg, font=ImageFont.truetype(str(FACE), size), anchor=align, fill=color)


def plate(x, y, w, h, bg, edge):
    d.rectangle((x, y, x+w-1, y+h-1), fill=bg)
    d.rounded_rectangle((x+10, y+10, x+w-11, y+h-11), radius=8, outline=edge, width=3)
    for i in (x+20, x+w-20):
        for j in (y+20, y+h-20):
            d.ellipse((i-3, j-3, i+3, j+3), fill="#7e7765")


plate(0, 0, 1536, 256, red, gold)
d.ellipse((60, 28, 260, 228), fill=gold)
d.ellipse((103, 38, 263, 198), fill=red)
d.pieslice((96, 74, 242, 184), 0, 180, fill=cream)
for x in (137, 162, 187):
    d.arc((x, 69, x+20, 117), 80, 267, fill=cream, width=6)
text(300, 102, "MOON NOODLES", 146, cream)
text(311, 209, "A U N T I E   S O L     /     H A N D  P U L L E D      •      V E S P E R   M A R K E T", 29, cream)
plate(0, 256, 1536, 256, "#1b3b3b", "#d39c61")
for x in (85, 111, 137):
    d.arc((x, 301, x+48, 383), 70, 275, fill=cream, width=8)
d.pieslice((65, 331, 210, 452), 0, 180, fill="#f1bc82")
d.line((70, 459, 206, 459), fill=cream, width=6)
text(259, 357, "L A N T E R N   C U P", 109, cream)
text(265, 461, "N E I G H B O R H O O D   R O A S T E R S     /     E S T.   2 0 0 9", 35, "#e8be92")
plate(0, 512, 1536, 256, "#152a38", "#70a1ac")
d.rectangle((34, 546, 220, 734), fill=gold)
text(127, 643, "04", 120, ink, "mm")
text(256, 614, "FREIGHT CONTROL", 124, chalk)
text(266, 714, "W E S T   D O C K S     /     2 4 H    D I S P A T C H", 37, gold)
for i, (title, subtitle, bg, fg) in enumerate([
    ("PICK UP", "QUOTADROP", ink, cream), ("RECEIVING", "NIGHT WINDOW", "#eed5a6", ink),
    ("BAY  04", "KEEP CLEAR", "#e6ac42", ink), ("LC   /   09", "HOUSE BLEND", "#683320", cream)
]):
    x = i*384
    plate(x, 768, 384, 256, bg, fg)
    text(x+192, 867, title, 56, fg, "mm")
    text(x+192, 955, subtitle, 34, fg, "mm")
for j, items in enumerate([["HOUSE BOWLS","Star anise broth","Braised mushroom","Chilli & scallion","Extra egg  /  tea"],
                           ["ON THE BAR","Deepwater blend","Short black","Oat milk cortado","Cold brew"]]):
    y = j*512
    plate(1536, y, 512, 512, "#172724", "#a7895a")
    text(1575, y+78, items[0], 54, gold)
    for k, item in enumerate(items[1:]):
        yy = y+169+k*85
        d.line((1573, yy-41, 2011, yy-41), fill="#907957", width=2)
        text(1576, yy, item, 38, chalk)
sheet.save(ART / "counter_print.png", optimize=True)
