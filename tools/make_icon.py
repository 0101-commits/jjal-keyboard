"""앱 아이콘과 iMessage 아이콘을 그린다. 쓰는 법: python -X utf8 tools/make_icon.py (pillow 필요)"""
import json
import pathlib
from PIL import Image, ImageDraw

ROOT = pathlib.Path(__file__).resolve().parent.parent
BLUE, WHITE, INK = (31, 102, 229), (255, 255, 255), (20, 32, 58)


def draw(w, h):
    """파란 바탕 위에 웃는 말풍선. 4배로 그려 줄인다."""
    k = 4 if max(w, h) <= 1024 else 1
    im = Image.new("RGB", (w * k, h * k), BLUE)
    d = ImageDraw.Draw(im)
    s = min(w, h) * k / 100
    cx, cy = w * k / 2, h * k / 2

    def box(x0, y0, x1, y1):
        return [cx + (x0 - 50) * s, cy + (y0 - 50) * s, cx + (x1 - 50) * s, cy + (y1 - 50) * s]

    d.rounded_rectangle(box(18, 20, 82, 72), radius=20 * s, fill=WHITE)
    p = box(32, 66, 50, 84)
    d.polygon([(p[0], p[1]), (p[2], p[1]), (p[0], p[3])], fill=WHITE)
    for x in (36, 58):
        d.ellipse(box(x, 35, x + 6, 45), fill=INK)
    d.pieslice(box(38, 42, 62, 64), 0, 180, fill=INK)
    return im.resize((w, h), Image.LANCZOS)


def save(folder, entries, info):
    folder.mkdir(parents=True, exist_ok=True)
    images = []
    for e, (w, h) in entries:
        name = f"icon-{w}x{h}.png"
        draw(w, h).save(folder / name)
        images.append({**e, "filename": name})
    (folder / "Contents.json").write_text(json.dumps({"images": images, "info": info}, indent=2) + "\n", encoding="utf-8")


INFO = {"author": "xcode", "version": 1}
for cat in ("App", "Messages"):
    p = ROOT / cat / "Assets.xcassets"
    p.mkdir(parents=True, exist_ok=True)
    (p / "Contents.json").write_text(json.dumps({"info": INFO}, indent=2) + "\n", encoding="utf-8")

save(ROOT / "App/Assets.xcassets/AppIcon.appiconset",
     [({"idiom": "universal", "platform": "ios", "size": "1024x1024"}, (1024, 1024))], INFO)

rows = [("iphone", "29x29", (2, 3)), ("iphone", "60x45", (2, 3)), ("ipad", "29x29", (2,)), ("ipad", "67x50", (2,)), ("ipad", "74x55", (2,)),
        ("universal", "27x20", (2, 3)), ("universal", "32x24", (2, 3))]
entries = []
for idiom, size, scales in rows:
    a, b = map(int, size.split("x"))
    for n in scales:
        e = {"idiom": idiom, "size": size, "scale": f"{n}x"}
        if idiom == "universal":
            e["platform"] = "ios"
        entries.append((e, (a * n, b * n)))
entries.append(({"idiom": "ios-marketing", "size": "1024x1024", "scale": "1x"}, (1024, 1024)))
entries.append(({"idiom": "ios-marketing", "size": "1024x768", "scale": "1x", "platform": "ios"}, (1024, 768)))
save(ROOT / "Messages/Assets.xcassets/iMessage App Icon.stickersiconset", entries, INFO)
