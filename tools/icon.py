"""אייקון: שלושה פסים – שניים זהים (מקרא) ואחד שונה (תרגום). שימוש: python -I tools/icon.py"""
from pathlib import Path
from PIL import Image, ImageDraw

S = 4
W = 1024 * S
im = Image.new("RGB", (W, W), (255, 253, 250))
d = ImageDraw.Draw(im)


def bar(x0, y0, x1, y1, color):
    d.rounded_rectangle([x0 * S, y0 * S, x1 * S, y1 * S], (y1 - y0) * S // 2, fill=color)


cinnamon, pistachio = (138, 75, 45), (126, 201, 180)
bar(150, 210, 874, 362, cinnamon)
bar(150, 436, 874, 588, cinnamon)
# התרגום: שלוש חוליות בצבע אחר
for x in (150, 405, 660):
    bar(x, 662, x + 214, 814, pistachio)
im.resize((1024, 1024), Image.LANCZOS).save(Path(__file__).resolve().parent.parent / "Assets.xcassets/AppIcon.appiconset/icon.png")
