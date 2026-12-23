# -*- coding: utf-8 -*-
"""
Generate Kindle Scriptlet standalone launcher (ShengZi.sh) + high-contrast cover icon
(ShengZi.sh.sdr/icon.png) matching KOReader.sh's exact Scriptlet/KMC format.
"""
import base64
import io
import os
from PIL import Image, ImageDraw, ImageFont

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(REPO_ROOT, "launcher")

FONT_CANDIDATES = [
    os.environ.get("SHIZI_FONT_CJK", ""),
    r"C:\Windows\Fonts\NotoSansSC-VF.ttf",
    r"C:\Windows\Fonts\msyh.ttc",
    "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc",
    "/System/Library/Fonts/PingFang.ttc",
]
FONT_CJK = next((p for p in FONT_CANDIDATES if p and os.path.exists(p)), None)
if not FONT_CJK:
    raise FileNotFoundError("Please set SHIZI_FONT_CJK to a CJK TTF/OTF font path.")


def draw_tianzi_box(draw, x, y, size, ch, font_path):
    # Outer solid border
    draw.rounded_rectangle([x, y, x + size, y + size], radius=24, fill=(255, 255, 255), outline=(20, 20, 20), width=10)
    # Dashed inner cross
    mx, my = x + size // 2, y + size // 2
    inset, dash, gap = 22, 18, 14
    step = dash + gap
    for dx in range(inset, size - inset, step):
        draw.line([(x + dx, my), (min(x + dx + dash, x + size - inset), my)], fill=(190, 190, 190), width=4)
    for dy in range(inset, size - inset, step):
        draw.line([(mx, y + dy), (mx, min(y + dy + dash, y + size - inset))], fill=(190, 190, 190), width=4)
    # Giant bold char
    f = ImageFont.truetype(font_path, int(size * 0.68))
    draw.text((mx, my), ch, fill=(10, 10, 10), font=f, anchor="mm")


def render_cover_png():
    # Match Kindle book cover aspect ratio (~2:3, crisp at 600x900, compact PNG for base64 header)
    W, H = 600, 900
    img = Image.new("RGB", (W, H), (255, 255, 255))
    d = ImageDraw.Draw(img)

    # Outer book-style crisp border
    d.rectangle([18, 18, W - 18, H - 18], outline=(25, 25, 25), width=8)
    d.rectangle([32, 32, W - 32, H - 32], outline=(160, 160, 160), width=2)

    # Top dark banner pill
    banner_w, banner_h = 340, 74
    bx = (W - banner_w) // 2
    by = 72
    d.rounded_rectangle([bx, by, bx + banner_w, by + banner_h], radius=37, fill=(30, 30, 30))
    f_top = ImageFont.truetype(FONT_CJK, 42)
    d.text((W // 2, by + banner_h // 2), "小学二年级", fill=(255, 255, 255), font=f_top, anchor="mm")

    # Centerpiece: large 田字格 with "字" or twin boxes "识" + "写"
    box_sz = 228
    gap = 28
    start_x = (W - (box_sz * 2 + gap)) // 2
    box_y = 200
    draw_tianzi_box(d, start_x, box_y, box_sz, "识", FONT_CJK)
    draw_tianzi_box(d, start_x + box_sz + gap, box_y, box_sz, "写", FONT_CJK)

    # Big bold title below
    f_title = ImageFont.truetype(FONT_CJK, 92)
    d.text((W // 2, 545), "二年级生字", fill=(10, 10, 10), font=f_title, anchor="mm")

    # Divider line
    d.line([(90, 635), (W - 90, 635)], fill=(120, 120, 120), width=4)

    # Bottom feature summary
    f_sub = ImageFont.truetype(FONT_CJK, 38)
    d.text((W // 2, 695), "识字表 460 字", fill=(50, 50, 50), font=f_sub, anchor="mm")
    d.text((W // 2, 755), "写字表 250 字", fill=(50, 50, 50), font=f_sub, anchor="mm")

    f_foot = ImageFont.truetype(FONT_CJK, 28)
    d.text((W // 2, 825), "艾宾浩斯记忆曲线强化", fill=(100, 100, 100), font=f_foot, anchor="mm")

    buf = io.BytesIO()
    img.save(buf, format="PNG", optimize=True)
    return buf.getvalue()


def main():
    os.makedirs(os.path.join(OUT_DIR, "ShengZi.sh.sdr"), exist_ok=True)
    png_bytes = render_cover_png()
    b64 = base64.b64encode(png_bytes).decode("ascii")

    icon_path = os.path.join(OUT_DIR, "ShengZi.sh.sdr", "icon.png")
    with open(icon_path, "wb") as f:
        f.write(png_bytes)

    sh_lines = [
        "#!/bin/sh",
        "# Name: 二年级生字",
        "# Author: 识字 · 写字",
        f"# Icon: data:image/png;base64,{b64}",
        "# DontUseFBInk",
        "",
        "mkdir -p /mnt/us/koreader/settings",
        "printf '%s\\n' '1' > /mnt/us/koreader/settings/shizi_standalone.flag",
        "sync",
        "/var/local/kmc/bin/kpm launch koreader --asap",
        "",
    ]
    sh_path = os.path.join(OUT_DIR, "ShengZi.sh")
    with open(sh_path, "wb") as f:
        f.write("\n".join(sh_lines).encode("utf-8"))

    print(f"Wrote {icon_path} ({len(png_bytes)} bytes)")
    print(f"Wrote {sh_path} ({os.path.getsize(sh_path)} bytes, LF-only UTF-8)")


if __name__ == "__main__":
    main()
