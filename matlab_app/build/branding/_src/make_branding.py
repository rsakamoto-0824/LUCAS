"""スタンドアローン版（exe）の起動画面の画像とアイコンを、Home のロゴ（+appui/assets/lucas.png）から作る。

使い方（matlab_app フォルダで）: python3 build/branding/_src/make_branding.py
出力（このスクリプトの1つ上のフォルダ = build/branding/）:
  lucas_splash.png      通常版の起動画面（exe を起動して画面が出るまでの間に表示）
  lucas_pro_splash.png  Pro 版の起動画面
  lucas_icon.png        exe・インストーラーのアイコン（256 px）
フォントは Avenir Next（macOS）。無ければ Helvetica、それも無ければ Pillow の既定のフォント。
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
OUTPUT = HERE.parent
LOGO = HERE.parents[2] / "+appui" / "assets" / "lucas.png"

SPLASH_SIZE = (640, 360)
ICON_SIZE = 256
LOGO_SIZE = 220
BACKGROUND = (43, 63, 84)      # ロゴの外枠と同じ紺
ACCENT = (122, 160, 160)       # ロゴの中の青緑
TEXT = (255, 255, 255)
MUTED = (190, 205, 215)
SUBTITLE = "Lithography Utilities for Correction Analysis\nand Sampling Optimization"
FONT_CANDIDATES = ["/System/Library/Fonts/Avenir Next.ttc", "/System/Library/Fonts/Helvetica.ttc"]


def font(size, index=0):
    for path in FONT_CANDIDATES:
        if Path(path).exists():
            return ImageFont.truetype(path, size, index=index)
    return ImageFont.load_default()


def splash(edition_label, file_name):
    image = Image.new("RGB", SPLASH_SIZE, BACKGROUND)
    logo = Image.open(LOGO).convert("RGBA").resize((LOGO_SIZE, LOGO_SIZE), Image.LANCZOS)
    top = (SPLASH_SIZE[1] - LOGO_SIZE) // 2
    image.paste(logo, (40, top), logo)
    draw = ImageDraw.Draw(image)
    left = 40 + LOGO_SIZE + 30
    draw.text((left, 92), "LUCAS", font=font(64, index=2), fill=TEXT)
    if edition_label:
        draw.text((left + 4, 168), edition_label, font=font(26, index=2), fill=ACCENT)
    draw.multiline_text((left + 4, 210), SUBTITLE, font=font(15), fill=MUTED, spacing=6)
    draw.text((left + 4, 290), "Loading ...", font=font(14), fill=MUTED)
    image.save(OUTPUT / file_name)


def icon():
    logo = Image.open(LOGO).convert("RGBA").resize((ICON_SIZE, ICON_SIZE), Image.LANCZOS)
    logo.save(OUTPUT / "lucas_icon.png")


if __name__ == "__main__":
    splash("", "lucas_splash.png")
    splash("Pro", "lucas_pro_splash.png")
    icon()
    print("saved:", ", ".join(p.name for p in sorted(OUTPUT.glob("*.png"))))
