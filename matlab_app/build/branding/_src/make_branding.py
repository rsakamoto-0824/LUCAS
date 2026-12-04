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

# exe の起動画面は MATLAB Compiler が 400 × 400 px に縮めて出す（ExecutableSplashScreen・InstallerSplash）ので、
# 横長の画像だと幅が縮んで見える。はじめから正方形で作り、ロゴ・名前を縦に並べる
SPLASH_SIZE = (400, 400)
ICON_SIZE = 256
LOGO_SIZE = 150
BACKGROUND = (43, 63, 84)      # ロゴの外枠と同じ紺
ACCENT = (122, 160, 160)       # ロゴの中の青緑
TEXT = (255, 255, 255)
MUTED = (190, 205, 215)
LOGO_TOP = 46          # ロゴの上端
TITLE_GAP = 14         # ロゴと LUCAS の間
TITLE_SIZE = 52
EDITION_SIZE = 26      # 「Pro」の文字の大きさ
EDITION_GAP = 10       # LUCAS と「Pro」の間
SUBTITLE_SIZE = 14
SUBTITLE_GAP = 8       # LUCAS と正式名称の間
LOADING_SIZE = 13
LOADING_BOTTOM = 26    # 「Loading ...」の下端と画像の下端の間
SUBTITLE = "Lithography Utilities for Correction Analysis\nand Sampling Optimization"
FONT_CANDIDATES = ["/System/Library/Fonts/Avenir Next.ttc", "/System/Library/Fonts/Helvetica.ttc"]


def font(size, index=0):
    for path in FONT_CANDIDATES:
        if Path(path).exists():
            return ImageFont.truetype(path, size, index=index)
    return ImageFont.load_default()


def splash(edition_label, file_name):
    width, height = SPLASH_SIZE
    image = Image.new("RGB", SPLASH_SIZE, BACKGROUND)
    logo = Image.open(LOGO).convert("RGBA").resize((LOGO_SIZE, LOGO_SIZE), Image.LANCZOS)
    image.paste(logo, ((width - LOGO_SIZE) // 2, LOGO_TOP), logo)
    draw = ImageDraw.Draw(image)
    title_font = font(TITLE_SIZE, index=2)
    edition_font = font(EDITION_SIZE, index=2)
    title_width = draw.textlength("LUCAS", font=title_font)
    edition_width = draw.textlength(edition_label, font=edition_font) + EDITION_GAP if edition_label else 0
    # LUCAS（と「Pro」）のかたまりを左右の中央に置く
    left = (width - title_width - edition_width) / 2
    title_top = LOGO_TOP + LOGO_SIZE + TITLE_GAP
    draw.text((left, title_top), "LUCAS", font=title_font, fill=TEXT)
    title_box = draw.textbbox((left, title_top), "LUCAS", font=title_font)
    if edition_label:
        # 版は LUCAS の右に、文字の下端（ベースライン）をそろえて置く
        baseline = title_top + title_font.getmetrics()[0]
        edition_top = baseline - edition_font.getmetrics()[0]
        draw.text((title_box[2] + EDITION_GAP, edition_top), edition_label, font=edition_font, fill=ACCENT)
    subtitle_font = font(SUBTITLE_SIZE)
    draw.multiline_text((width / 2, title_box[3] + SUBTITLE_GAP), SUBTITLE, font=subtitle_font, fill=MUTED,
                        spacing=5, align="center", anchor="ma")
    loading_font = font(LOADING_SIZE)
    draw.text((width / 2, height - LOADING_BOTTOM), "Loading ...", font=loading_font, fill=MUTED, anchor="md")
    image.save(OUTPUT / file_name)


def icon():
    logo = Image.open(LOGO).convert("RGBA").resize((ICON_SIZE, ICON_SIZE), Image.LANCZOS)
    logo.save(OUTPUT / "lucas_icon.png")


if __name__ == "__main__":
    splash("", "lucas_splash.png")
    splash("Pro", "lucas_pro_splash.png")
    icon()
    print("saved:", ", ".join(p.name for p in sorted(OUTPUT.glob("*.png"))))
