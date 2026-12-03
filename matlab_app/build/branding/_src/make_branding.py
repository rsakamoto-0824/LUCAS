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
TITLE_TOP = 90         # LUCAS の文字の上端の位置（文字のかたまりがロゴの高さの中央に来るように）
TITLE_SIZE = 64
EDITION_SIZE = 30      # 「Pro」の文字の大きさ
EDITION_GAP = 14       # LUCAS と「Pro」の間
SUBTITLE_GAP = 10      # LUCAS と正式名称の間
LOADING_GAP = 34       # 正式名称と「Loading ...」の間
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
    title_font = font(TITLE_SIZE, index=2)
    draw.text((left, TITLE_TOP), "LUCAS", font=title_font, fill=TEXT)
    title_box = draw.textbbox((left, TITLE_TOP), "LUCAS", font=title_font)
    if edition_label:
        # 版は LUCAS の右に、文字の下端（ベースライン）をそろえて置く（通常版と同じ行の高さにするため）
        edition_font = font(EDITION_SIZE, index=2)
        baseline = TITLE_TOP + title_font.getmetrics()[0]
        edition_top = baseline - edition_font.getmetrics()[0]
        draw.text((title_box[2] + EDITION_GAP, edition_top), edition_label, font=edition_font, fill=ACCENT)
    subtitle_top = title_box[3] + SUBTITLE_GAP   # 正式名称は LUCAS のすぐ下（通常版・Pro 版で同じ位置）
    draw.multiline_text((left + 4, subtitle_top), SUBTITLE, font=font(15), fill=MUTED, spacing=6)
    subtitle_box = draw.multiline_textbbox((left + 4, subtitle_top), SUBTITLE, font=font(15), spacing=6)
    draw.text((left + 4, subtitle_box[3] + LOADING_GAP), "Loading ...", font=font(14), fill=MUTED)
    image.save(OUTPUT / file_name)


def icon():
    logo = Image.open(LOGO).convert("RGBA").resize((ICON_SIZE, ICON_SIZE), Image.LANCZOS)
    logo.save(OUTPUT / "lucas_icon.png")


if __name__ == "__main__":
    splash("", "lucas_splash.png")
    splash("Pro", "lucas_pro_splash.png")
    icon()
    print("saved:", ", ".join(p.name for p in sorted(OUTPUT.glob("*.png"))))
