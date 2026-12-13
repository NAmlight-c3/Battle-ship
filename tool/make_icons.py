"""Draws the launcher icon into tool/res (needs Pillow)."""
import pathlib

from PIL import Image, ImageDraw

S = 768
NAVY, BRASS, PALE, SEA = (7, 20, 27), (210, 166, 74), (232, 239, 233), (34, 70, 86)
im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
d = ImageDraw.Draw(im)
d.rounded_rectangle((0, 0, S - 1, S - 1), radius=160, fill=NAVY)
d.ellipse((96, 96, S - 96, S - 96), outline=BRASS, width=26)
for line in ((384, 48, 384, 160), (384, 608, 384, 720), (48, 384, 160, 384), (608, 384, 720, 384)):
    d.line(line, fill=BRASS, width=26)
d.polygon([(190, 430), (590, 430), (530, 510), (240, 510)], fill=PALE)
d.rectangle((300, 370, 470, 430), fill=PALE)
d.rectangle((345, 295, 415, 370), fill=PALE)
d.line((380, 220, 380, 300), fill=PALE, width=16)
d.line((470, 395, 560, 370), fill=PALE, width=18)
d.arc((180, 500, 390, 580), 20, 160, fill=SEA, width=22)
d.arc((378, 500, 588, 580), 20, 160, fill=SEA, width=22)
res = pathlib.Path(__file__).resolve().parent / "res"
for name, size in {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}.items():
    out = res / f"mipmap-{name}"
    out.mkdir(parents=True, exist_ok=True)
    im.resize((size, size), Image.LANCZOS).save(out / "ic_launcher.png")
