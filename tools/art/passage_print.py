"""Three original local enamel prints, drawn at 2x. No font files distributed."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

root = Path(__file__).resolve().parents[2] / 'assets/models/nightgrid/shop_row'
sheet = Image.new('RGB', (3072, 1536))
ink, cream, cayenne, mint = '#152e35', '#ffe5b5', '#c23d20', '#8fcbbb'
for i, (ground, line, accent) in enumerate([
    (cream, ink, cayenne), ('#482441', '#ffdcb7', '#fa7856'), (ink, cream, mint)
]):
    page = Image.new('RGB', (1024, 1536), ground)
    d = ImageDraw.Draw(page)
    d.rounded_rectangle((26, 26, 998, 1510), 40, outline=line, width=9)

    def label(x, y, text, size, color, anchor='mm'):
        font = ImageFont.truetype('arialbd.ttf', size)
        d.text((x, y), text, font=font, anchor=anchor, fill=color)

    if i == 0:
        label(512, 127, 'VESPER    /    HOUSE SPECIALS', 53, ink)
        label(512, 300, 'BROTH', 228, cayenne)
        for j in range(3):
            x = 420+90*j
            d.arc((x-41, 451, x+41, 512), 90, 268, ink, 18)
            d.arc((x-41, 495, x+41, 563), -90, 86, ink, 18)
        d.pieslice((249, 373, 775, 823), 0, 180, cayenne)
        d.rectangle((389, 788, 635, 842), fill=cayenne)
        for j in range(2):
            d.line((586, 578, 900, 424+j*55), fill=ink, width=18)
        for j, (food, price) in enumerate([('Roast garlic', '9'), ('Chili sesame', '11'), ('Soy egg', '+2')]):
            y = 974+j*146
            d.line((98, y-72, 926, y-72), fill=ink, width=4)
            label(99, y, food, 87, ink, 'lm')
            label(918, y, price, 92, cayenne, 'rm')
        label(512, 1430, 'C O U N T E R    /    0 3', 44, ink)
    elif i == 1:
        label(512, 135, 'A F T E R H O U R S    /    3 6', 51, line)
        for j in range(12):
            d.ellipse((112+j*26, 246+j*24, 624+j*26, 758+j*24),
                      outline=accent if j < 8 else line, width=14)
        d.polygon([(64, 696), (958, 414), (958, 619), (64, 901)], fill=ground)
        label(512, 604, 'SECOND', 190, line)
        label(512, 788, 'SET', 216, line)
        label(512, 1142, 'LATE SHOW', 139, accent)
        label(512, 1297, 'F R I D A Y   +   S A T U R D A Y', 44, line)
        label(512, 1419, 'DOORS   23.00', 66, line)
    else:
        label(512, 142, 'NORTH QUAY', 119, line)
        label(512, 277, 'M A R I T I M E    /    0 4', 51, accent)
        d.ellipse((214, 377, 810, 973), fill=accent)
        d.polygon([(110, 808), (914, 740), (794, 948), (262, 948)], fill=ground)
        d.polygon([(500, 388), (500, 714), (267, 738)], fill=ground)
        d.polygon([(536, 518), (713, 684), (536, 704)], fill=ground)
        for j in range(3):
            for k in range(5):
                x, y = 92+168*k, 873+57*j
                d.line((x, y, x+84, y+30, x+168, y), fill=line, width=16)
        label(512, 1177, 'CLEAN WAKE', 116, accent)
        label(512, 1319, 'KEEP OUR HARBOR CLEAR', 59, line)
        label(512, 1427, 'PACK   OUT   YOUR   LINE', 51, line)
    sheet.paste(page, (1024*i, 0))
sheet.resize((1536, 768), Image.Resampling.LANCZOS).save(root / 'passage_print.png')
