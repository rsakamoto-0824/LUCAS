"""ヘルプ（help/help.html）の「高次補正ガイド」（Shot・Wafer の補正式の項ごとの歪み方の図）と、
「Fringe Zernike 多項式」のモードの図（Z1〜Z64。次数 7 まで）を作り直す。

使い方（matlab_app フォルダで）: python3 help/_src/make_high_order_guide.py
help.html の <!-- HIGH_ORDER_GUIDE_START --> と <!-- HIGH_ORDER_GUIDE_END --> の間を、このスクリプトで作った HTML
（項ごとの図は SVG を埋め込む。外のファイルを読まないので exe の中のヘルプでも出る）に置き換える。
Zernike のモードの図は <!-- ZERNIKE_MODES_START --> と <!-- ZERNIKE_MODES_END --> の間に入れる（単位円の中の値の色の図。
PNG を自前で作って埋め込む。外のライブラリは使わない）。
項の番号の付け方はアプリと同じ（alignest.highOrderTerms のカスタムの式。Canon・Nikon の式と同じ番号）：
次数の低い順に、dx（奇数の k）は x^n, x^(n-1)·y, …, y^n、dy（偶数の k）は y^n, x·y^(n-1), …, x^n。
ASML・Canon・Nikon の式に入る項は alignest.overlayTerms と同じ（下の MAKER_TERMS）。
"""
import base64
import math
import struct
import zlib
from pathlib import Path

HERE = Path(__file__).resolve().parent
HELP_FILE = HERE.parent / "help.html"
START = "<!-- HIGH_ORDER_GUIDE_START -->"
END = "<!-- HIGH_ORDER_GUIDE_END -->"

SHOT_MAX_ORDER = 5            # カスタムの式（k1〜k38）は 5次の途中まで
CUSTOM_MAX_K = 38
REFERENCE_K = [39, 40]             # アプリの式では使えないが、形を見るために載せる項（5次の残り）
NIKON_EXTRA_K = [41, 44, 46, 55]   # Nikon の式だけにある k38 より後の項
ZERNIKE_START = "<!-- ZERNIKE_MODES_START -->"
ZERNIKE_END = "<!-- ZERNIKE_MODES_END -->"
ZERNIKE_MAX_ORDER = 7         # 画面で選べる Fringe の次数の上限（Z1〜Z64）
ZERNIKE_PIXELS = 96           # モードの図の画素数（縦横。表示は ZERNIKE_DISPLAY_PX）
ZERNIKE_DISPLAY_PX = 84
ZERNIKE_LEVELS = 21           # 色の段階の数（PNG を小さくするため、色を段階に分けた索引カラーにする）
WAFER_MAX_ORDER = 5           # Wafer 成分の多項式の次数の上限（画面の「Wafer 成分」）
SHOT_SIZE = (26.0, 33.0)      # 図の Shot の縦横比（幅・高さ [mm]。形を見るだけ）
SHOT_BOX = (112, 136)         # Shot の図の大きさ [px]
WAFER_BOX = 128               # Wafer の図の大きさ [px]
GRID_LINES = (7, 9)           # Shot のグリッドの線の数（縦の線・横の線）
WAFER_GRID_LINES = 9          # Wafer のグリッドの線の数（縦・横とも）
SAMPLES = 11                  # 変形させた線1本を描く点の数（灰色の線は両端の2点）
SHIFT_RATIO = 0.22            # 変位の最大を、Shot の幅の半分のこの割合で描く（形が分かる大きさ）
WAFER_SHIFT_RATIO = 0.14      # Wafer の図の変位の最大（半径に対する割合）
MARGIN = 0.32                 # 図の周りの余白（Shot・Wafer の大きさに対する割合。変形してはみ出さないように）

# 各社の式に入る k（alignest.overlayTerms と同じ）
MAKER_TERMS = {
    "ASML": {1, 3, 5, 7, 9, 11, 13, 15, 17, 19, 2, 4, 6, 8, 10, 12, 14, 16, 18},
    "Canon": {1, 3, 5, 9, 11, 17, 19, 27, 2, 4, 6, 8, 10, 14, 16, 24},
    "Nikon": {1, 3, 5, 7, 9, 11, 13, 17, 19, 29, 41, 55, 2, 4, 6, 8, 10, 12, 14, 16, 18, 22, 24, 32, 34, 44, 46},
}

# 0〜3次の項の呼び名（軸, x のべき, y のべき）→ 名前。4次より上は次数と式だけを出す
SHOT_NAMES = {
    ("dx", 0, 0): "X の並進（Shot 全体が X にずれる）",
    ("dy", 0, 0): "Y の並進（Shot 全体が Y にずれる）",
    ("dx", 1, 0): "X の倍率（X 方向に伸び縮み）",
    ("dy", 0, 1): "Y の倍率（Y 方向に伸び縮み）",
    ("dx", 0, 1): "X の回転成分（上ほど X にずれる）",
    ("dy", 1, 0): "Y の回転成分（右ほど Y にずれる）",
    ("dx", 2, 0): "X の2次の倍率（左右で倍率が違う）",
    ("dy", 0, 2): "Y の2次の倍率（上下で倍率が違う）",
    ("dx", 1, 1): "台形（上下で X の倍率が違う）",
    ("dy", 1, 1): "台形（左右で Y の倍率が違う）",
    ("dx", 0, 2): "弓形（X 方向に弓なり）",
    ("dy", 2, 0): "弓形（Y 方向に弓なり）",
    ("dx", 3, 0): "X の3次の倍率（端ほど伸びる）",
    ("dy", 0, 3): "Y の3次の倍率（端ほど伸びる）",
    ("dx", 2, 1): "X の3次の台形",
    ("dy", 1, 2): "Y の3次の台形",
    ("dx", 1, 2): "X の3次の歪曲（上下の端ほど X に伸びる）",
    ("dy", 2, 1): "Y の3次の歪曲（左右の端ほど Y に伸びる）",
    ("dx", 0, 3): "X 方向の S 字（3次の弓）",
    ("dy", 3, 0): "Y 方向の S 字（3次の弓）",
}


def monomial(a, b):
    """x^a·y^b の書き方（アプリの項の名前と同じ）。"""
    parts = []
    if a == 1:
        parts.append("x")
    elif a > 1:
        parts.append(f"x<sup>{a}</sup>")
    if b == 1:
        parts.append("y")
    elif b > 1:
        parts.append(f"y<sup>{b}</sup>")
    return "·".join(parts) if parts else "1"


def custom_terms(max_k):
    """カスタムの式の番号の付け方で、k1〜max_k の項 [(k, 軸, x のべき, y のべき)]。"""
    terms = []
    next_k = {"dx": 1, "dy": 2}
    order = 0
    while min(next_k.values()) <= max_k:
        for j in range(order + 1):
            if next_k["dx"] <= max_k:
                terms.append((next_k["dx"], "dx", order - j, j))   # x^n, x^(n-1)·y, …, y^n
                next_k["dx"] += 2
            if next_k["dy"] <= max_k:
                terms.append((next_k["dy"], "dy", j, order - j))   # y^n, x·y^(n-1), …, x^n
                next_k["dy"] += 2
        order += 1
    return terms


def deformed_lines(lines, displacement, scale):
    """線（点の列）を変位で動かした線。"""
    moved = []
    for line in lines:
        moved.append([(x + scale * displacement(x, y)[0], y + scale * displacement(x, y)[1]) for x, y in line])
    return moved


def straight(lines):
    """灰色の線（歪みの無いグリッド）は両端だけで描く（ファイルを小さくする）。"""
    return [[line[0], line[-1]] for line in lines]


def polyline(points, transform, css_class):
    text = " ".join(f"{px:.1f},{py:.1f}" for px, py in (transform(x, y) for x, y in points))
    return f'<polyline class="{css_class}" points="{text}"/>'


def shot_svg(axis, a, b):
    """Shot の枠のグリッド（灰色）と、その項だけで変形させたグリッド（色）。係数は正。"""
    half_w, half_h = SHOT_SIZE[0] / 2, SHOT_SIZE[1] / 2
    columns = [-half_w + 2 * half_w * i / (GRID_LINES[0] - 1) for i in range(GRID_LINES[0])]
    rows = [-half_h + 2 * half_h * i / (GRID_LINES[1] - 1) for i in range(GRID_LINES[1])]
    along = [i / (SAMPLES - 1) for i in range(SAMPLES)]
    lines = [[(-half_w + 2 * half_w * t, y) for t in along] for y in rows]
    lines += [[(x, -half_h + 2 * half_h * t) for t in along] for x in columns]
    # 変位：Shot の幅・高さの半分で割った座標の単項式（最大がおよそ1）。向きは axis
    def displacement(x, y):
        value = (x / half_w) ** a * (y / half_h) ** b
        return (value, 0.0) if axis == "dx" else (0.0, value)
    scale = SHIFT_RATIO * half_w
    width, height = SHOT_BOX
    span_x = 2 * half_w * (1 + MARGIN)
    span_y = 2 * half_h * (1 + MARGIN)
    unit = min(width / span_x, height / span_y)
    def transform(x, y):
        return width / 2 + unit * x, height / 2 - unit * y   # 画面の y は下向き
    parts = [polyline(line, transform, "hog-frame") for line in straight(lines)]
    parts += [polyline(line, transform, "hog-shape") for line in deformed_lines(lines, displacement, scale)]
    return (f'<svg class="hog-svg" viewBox="0 0 {width} {height}" width="{width}" height="{height}" role="img" '
            f'aria-label="{axis} = x^{a}·y^{b} の形">' + "".join(parts) + "</svg>")


def wafer_svg(axis, a, b):
    """Wafer の円の中のグリッド（灰色）と、その項だけで変形させたグリッド（色）。係数は正。"""
    radius = 1.0
    levels = [-radius + 2 * radius * i / (WAFER_GRID_LINES - 1) for i in range(WAFER_GRID_LINES)]
    lines = []
    for level in levels:
        reach = (radius ** 2 - level ** 2) ** 0.5
        if reach <= 0:
            continue
        along = [-reach + 2 * reach * i / (SAMPLES - 1) for i in range(SAMPLES)]
        lines.append([(t, level) for t in along])   # 横の線
        lines.append([(level, t) for t in along])   # 縦の線
    def displacement(x, y):
        value = x ** a * y ** b
        return (value, 0.0) if axis == "dx" else (0.0, value)
    scale = WAFER_SHIFT_RATIO * radius
    size = WAFER_BOX
    unit = size / (2 * radius * (1 + MARGIN))
    def transform(x, y):
        return size / 2 + unit * x, size / 2 - unit * y
    circle = (f'<circle class="hog-frame" cx="{size / 2:.1f}" cy="{size / 2:.1f}" r="{unit * radius:.1f}"/>')
    parts = [circle] + [polyline(line, transform, "hog-frame") for line in straight(lines)]
    parts += [polyline(line, transform, "hog-shape") for line in deformed_lines(lines, displacement, scale)]
    return (f'<svg class="hog-svg" viewBox="0 0 {size} {size}" width="{size}" height="{size}" role="img" '
            f'aria-label="Wafer の {axis} = X^{a}·Y^{b} の形">' + "".join(parts) + "</svg>")


def shot_card(k, axis, a, b):
    order = a + b
    name = SHOT_NAMES.get((axis, a, b), f"{order}次の項")
    makers = [maker for maker, ks in MAKER_TERMS.items() if k in ks]
    maker_text = "・".join(makers) if makers else "カスタムだけ"
    card_class = "hog-card"
    if k in REFERENCE_K:
        maker_text = "参考（アプリの式では使えない）"
        card_class = "hog-card hog-reference"
    return (f'<div class="{card_class}">' + shot_svg(axis, a, b) +
            f'<div class="hog-k">k{k}</div><div class="hog-formula">{axis} = k{k}·{monomial(a, b)}</div>'
            f'<div class="hog-name">{name}</div><div class="hog-maker">{maker_text}</div></div>')


def wafer_card(axis, a, b):
    order = a + b
    name = SHOT_NAMES.get((axis, a, b), f"{order}次の項").replace("Shot 全体", "Wafer 全体")
    formula = monomial(a, b).replace("x", "X").replace("y", "Y")
    return ('<div class="hog-card">' + wafer_svg(axis, a, b) +
            f'<div class="hog-formula">{axis} = c·{formula}</div><div class="hog-name">{name}</div></div>')


ORDER_TITLES = {0: "0次（並進）", 1: "1次（倍率・回転）", 2: "2次", 3: "3次", 4: "4次", 5: "5次", 6: "6次"}


def shot_section():
    terms = custom_terms(CUSTOM_MAX_K)
    extra = [t for t in custom_terms(max(NIKON_EXTRA_K)) if t[0] in REFERENCE_K + NIKON_EXTRA_K]
    html = []
    by_order = {}
    for k, axis, a, b in terms + extra:
        by_order.setdefault(a + b, []).append((k, axis, a, b))
    for order in sorted(by_order):
        title = ORDER_TITLES[order]
        if order == 5:
            title += "（カスタムは k38 まで。k39・k40 は形を見るための参考でアプリの式では使えない。k41 より後は Nikon の式だけ）"
        if order == 6:
            title += "（Nikon の式だけ）"
        cards = "".join(shot_card(*term) for term in sorted(by_order[order]))
        html.append(f'<h4>{title}</h4><div class="hog-grid">{cards}</div>')
    return "\n".join(html)


def wafer_section():
    html = []
    for order in range(WAFER_MAX_ORDER + 1):
        cards = []
        for axis in ("dx", "dy"):
            for j in range(order + 1):
                a, b = (order - j, j) if axis == "dx" else (j, order - j)
                cards.append(wafer_card(axis, a, b))
        html.append(f'<h4>{ORDER_TITLES[order]}</h4><div class="hog-grid">{"".join(cards)}</div>')
    return "\n".join(html)


def combination_section():
    """よく使う組み合わせ（回転・直交度・等方の倍率・3次の歪曲）。"""
    def combo_svg(displacement):
        half_w, half_h = SHOT_SIZE[0] / 2, SHOT_SIZE[1] / 2
        columns = [-half_w + 2 * half_w * i / (GRID_LINES[0] - 1) for i in range(GRID_LINES[0])]
        rows = [-half_h + 2 * half_h * i / (GRID_LINES[1] - 1) for i in range(GRID_LINES[1])]
        along = [i / (SAMPLES - 1) for i in range(SAMPLES)]
        lines = [[(-half_w + 2 * half_w * t, y) for t in along] for y in rows]
        lines += [[(x, -half_h + 2 * half_h * t) for t in along] for x in columns]
        normalized = lambda x, y: displacement(x / half_w, y / half_h)
        scale = SHIFT_RATIO * half_w
        width, height = SHOT_BOX
        unit = min(width / (2 * half_w * (1 + MARGIN)), height / (2 * half_h * (1 + MARGIN)))
        transform = lambda x, y: (width / 2 + unit * x, height / 2 - unit * y)
        parts = [polyline(line, transform, "hog-frame") for line in straight(lines)]
        parts += [polyline(line, transform, "hog-shape") for line in deformed_lines(lines, normalized, scale)]
        return f'<svg class="hog-svg" viewBox="0 0 {width} {height}" width="{width}" height="{height}">' + "".join(parts) + "</svg>"
    combos = [
        ("回転", "k5 = −θ、k6 = +θ（dx = −θ·y、dy = θ·x）", lambda x, y: (-0.7 * y, 0.7 * x)),
        ("直交度のずれ", "k5 = k6（dx = c·y、dy = c·x。X 軸と Y 軸の角度が 90° からずれる）", lambda x, y: (0.7 * y, 0.7 * x)),
        ("等方の倍率", "k3 = k4（dx = c·x、dy = c·y）", lambda x, y: (0.7 * x, 0.7 * y)),
        ("3次の歪曲（樽型・糸巻き型）", "k13 = k17、k14 = k18（dx = c·x·(x²+y²)、dy = c·y·(x²+y²)。c が正なら糸巻き型、負なら樽型）",
         lambda x, y: (0.5 * x * (x * x + y * y), 0.5 * y * (x * x + y * y))),
    ]
    cards = "".join(f'<div class="hog-card hog-wide">{combo_svg(f)}<div class="hog-k">{name}</div>'
                    f'<div class="hog-name">{text}</div></div>' for name, text, f in combos)
    return f'<div class="hog-grid">{cards}</div>'


def zernike_modes(max_order):
    """Fringe 番号順の [(n, m)]（alignest.basis.fringeZernikeModes と同じ並び。Z1〜Z(k+1)²）。"""
    modes = [(n, m) for n in range(2 * max_order + 1) for m in range(-n, n + 1, 2)]
    def fringe_index(mode):
        n, m = mode
        k = (n + abs(m)) // 2
        offset = 2 * k if m == 0 else 2 * (k - abs(m)) + (1 if m < 0 else 0)
        return k * k + 1 + offset
    modes.sort(key=fringe_index)
    return modes[:(max_order + 1) ** 2]


def zernike_value(n, m, rho, theta):
    """RMS で正規化した実数値の Zernike 多項式（alignest.basis.zernikeMatrix と同じ式）。"""
    radial = 0.0
    for s in range((n - abs(m)) // 2 + 1):
        radial += ((-1) ** s * math.factorial(n - s) /
                   (math.factorial(s) * math.factorial((n + abs(m)) // 2 - s) * math.factorial((n - abs(m)) // 2 - s))
                   * rho ** (n - 2 * s))
    if m == 0:
        return math.sqrt(n + 1) * radial
    angular = math.cos(m * theta) if m > 0 else math.sin(-m * theta)
    return math.sqrt(2 * (n + 1)) * radial * angular


def diverging_palette(levels):
    """青（負）→ 白（0）→ 赤（正）の色の段階。最後の1色は円の外（透明）。"""
    low, mid, high = (44, 90, 160), (255, 255, 255), (192, 57, 43)
    colors = []
    for i in range(levels):
        t = i / (levels - 1) * 2 - 1
        a, b, w = (mid, high, t) if t >= 0 else (mid, low, -t)
        colors.append(tuple(round(a[c] + (b[c] - a[c]) * w) for c in range(3)))
    return colors


def png_indexed(width, height, rows, palette, transparent_index):
    """索引カラーの PNG（rows は行ごとの色の番号の並び）。"""
    def chunk(kind, data):
        body = kind + data
        return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body) & 0xFFFFFFFF)
    raw = b"".join(b"\x00" + bytes(row) for row in rows)
    plte = b"".join(bytes(color) for color in palette)
    trns = bytes(255 if i != transparent_index else 0 for i in range(len(palette)))
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 3, 0, 0, 0)) +
            chunk(b"PLTE", plte) + chunk(b"tRNS", trns) + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def zernike_png(n, m):
    """単位円の中のモードの値の色の図（値の最大の絶対値で ±1 にそろえる。上が +Y）。"""
    size = ZERNIKE_PIXELS
    values = []
    for row in range(size):
        y = 1 - 2 * (row + 0.5) / size
        line = []
        for column in range(size):
            x = 2 * (column + 0.5) / size - 1
            rho = math.hypot(x, y)
            line.append(None if rho > 1 else zernike_value(n, m, rho, math.atan2(y, x)))
        values.append(line)
    peak = max(abs(v) for line in values for v in line if v is not None) or 1.0
    palette = diverging_palette(ZERNIKE_LEVELS) + [(255, 255, 255)]
    outside = len(palette) - 1
    rows = [[outside if v is None else round((v / peak + 1) / 2 * (ZERNIKE_LEVELS - 1)) for v in line] for line in values]
    return png_indexed(size, size, rows, palette, outside)


ZERNIKE_NAMES = {
    (0, 0): "ピストン", (1, 1): "チルト X", (1, -1): "チルト Y", (2, 0): "パワー",
    (2, 2): "非点収差 0°", (2, -2): "非点収差 45°", (3, 1): "コマ X", (3, -1): "コマ Y", (4, 0): "球面収差",
    (3, 3): "トレフォイル", (3, -3): "トレフォイル", (4, 2): "2次の非点収差", (4, -2): "2次の非点収差",
    (5, 1): "2次のコマ X", (5, -1): "2次のコマ Y", (6, 0): "2次の球面収差",
    (4, 4): "テトラフォイル", (4, -4): "テトラフォイル",
}


def zernike_section():
    html = [f"""{ZERNIKE_START}
<h3 id="zernike-modes">モードの図（Z1〜Z64、次数 7 まで）</h3>
<p>各モードの値を単位円（Wafer）の上に色で示します（<span class="zm-scale"></span> 青：負、白：0、赤：正。モードごとに最大の絶対値でそろえています。上が +Y、右が +X）。
「Fringe Zernike」の手法は X・Y の計測値を別々にこのモードの和で当てはめるので、色は X（または Y）のずれの大きさの分布の形です。
次数 k を選ぶと Z1〜Z(k+1)² を使います（見出しの「次数 k」の行までのモード）。</p>"""]
    modes = zernike_modes(ZERNIKE_MAX_ORDER)
    for order in range(ZERNIKE_MAX_ORDER + 1):
        first, last = order * order + 1, (order + 1) ** 2
        cards = []
        for j in range(first, last + 1):
            n, m = modes[j - 1]
            image = base64.b64encode(zernike_png(n, m)).decode("ascii")
            kind = "" if m == 0 else ("cos" if m > 0 else "sin")
            name = ZERNIKE_NAMES.get((n, m), "")
            label = f'<div class="zm-nm">(n, m) = ({n}, {m}) {kind}</div>' + (f"<div>{name}</div>" if name else "")
            cards.append(f'<div class="zm-card"><img src="data:image/png;base64,{image}" width="{ZERNIKE_DISPLAY_PX}" '
                         f'height="{ZERNIKE_DISPLAY_PX}" alt="Z{j} の形"><div class="zm-j">Z{j}</div>{label}</div>')
        title = "次数 0（Z1）" if order == 0 else f"次数 {order}（Z{first}〜Z{last}）"
        html.append(f'<h4>{title}</h4><div class="zm-grid">{"".join(cards)}</div>')
    html.append(ZERNIKE_END)
    return "\n".join(html)


def guide_html():
    return f"""{START}
<h2 id="high-order-guide">高次補正ガイド（項と歪み方）</h2>
<p>Shot 高次補正（「6. Shot高次補正」・「5. 未知の座標の推定」の補正モデル）と Wafer 成分の式の項が、それぞれどう歪ませるかを図で示します。
灰色は歪みの無いグリッド、色の線はその項だけで動かしたグリッド（係数が正のとき。負なら逆向き。変位は形が分かるように大きくして描いています）。</p>
<h3 id="high-order-guide-shot">Shot 内の項（k1〜k40）</h3>
<div class="formula">dx = Σ k<sub>奇数</sub>·x<sup>a</sup>·y<sup>b</sup>、 dy = Σ k<sub>偶数</sub>·x<sup>a</sup>·y<sup>b</sup>（x・y は Shot 中心から見た Shot 内の座標）</div>
<p>番号の付け方は Canon・Nikon の式と同じです（次数の低い順に、dx は x<sup>n</sup>, x<sup>n−1</sup>·y, …, y<sup>n</sup>、dy は y<sup>n</sup>, x·y<sup>n−1</sup>, …, x<sup>n</sup>）。
図の下の会社名は、その項が入る式（「6. Shot高次補正」の式の ASML・Canon・Nikon。カスタム・1次・2次の式はこの番号の中から選びます）。
k1〜k6（並進・倍率・回転）は補正の土台なので、項の選択で外しません。
<strong>k39・k40</strong>（5次の残りの2項。dx = k39·x·y<sup>4</sup>、dy = k40·x<sup>4</sup>·y）は、アプリのどの式（カスタムを含む）にも入らず<strong>使えません</strong>。5次の形をそろえて見るための参考として、点線の枠で載せています。</p>
{shot_section()}
<h3 id="high-order-guide-combo">よく使う組み合わせ</h3>
<p>回転や直交度は1つの項ではなく、k5・k6 の組み合わせで表します。3次の歪曲（レンズの樽型・糸巻き型の歪み）は k13 と k17、k14 と k18 の組み合わせです。</p>
{combination_section()}
<h3 id="high-order-guide-wafer">Wafer 成分の項（Shot 中心の座標の多項式）</h3>
<div class="formula">dx = Σ c·X<sup>a</sup>·Y<sup>b</sup>、 dy = Σ c·X<sup>a</sup>·Y<sup>b</sup>（X・Y は Shot 中心の座標。a + b ≤ 次数）</div>
<p>「5. 未知の座標の推定」の補正モデルの「Wafer 成分」と「2. 面内推定の設定」の Overlay 補正で選ぶ次数（1〜5次）の項です。
Shot 内の項と同じ形の歪みを、Wafer 全体の大きさで起こします（Shot の中は同じ値だけずれる。Shot ごとにずれ方が違う）。</p>
{wafer_section()}
{END}"""


CSS = """  .hog-card.hog-reference { border-style: dashed; opacity: 0.85; }
  .zm-grid { display: flex; flex-wrap: wrap; gap: 6px; margin: 6px 0 12px; }
  .zm-card { width: 104px; border: 1px solid var(--line); border-radius: 6px; padding: 4px; background: var(--panel); text-align: center; font-size: 12px; line-height: 1.35; }
  .zm-card img { display: block; margin: 0 auto 2px; }
  .zm-j { font-weight: 700; }
  .zm-nm { color: var(--muted); font-size: 11px; }
  .zm-scale { display: inline-block; width: 160px; height: 10px; vertical-align: middle; border: 1px solid var(--line);
    background: linear-gradient(to right, #2c5aa0, #ffffff, #c0392b); }
  .hog-grid { display: flex; flex-wrap: wrap; gap: 8px; margin: 6px 0 12px; }
  .hog-card { width: 150px; border: 1px solid var(--line); border-radius: 6px; padding: 6px; background: var(--panel); text-align: center; }
  .hog-card.hog-wide { width: 220px; }
  .hog-svg { display: block; margin: 0 auto 4px; }
  .hog-svg .hog-frame { fill: none; stroke: var(--muted); stroke-opacity: 0.5; stroke-width: 0.8; stroke-dasharray: 2 2; }
  .hog-svg .hog-shape { fill: none; stroke: #d0452f; stroke-width: 1.2; }
  body.dark .hog-svg .hog-shape { stroke: #ff8a70; }
  .hog-k { font-weight: 700; }
  .hog-formula { font-family: "Times New Roman", "STIX Two Math", serif; font-size: 14px; }
  .hog-name { font-size: 12px; line-height: 1.4; }
  .hog-maker { font-size: 11px; color: var(--muted); }
  h4 { font-size: 14px; margin: 12px 0 4px; }
"""
CSS_MARK = "/* HIGH_ORDER_GUIDE_CSS */"


def main():
    text = HELP_FILE.read_text(encoding="utf-8")
    if START not in text or END not in text:
        raise SystemExit(f"{HELP_FILE} に {START} と {END} がありません。入れる場所に2行を書いてください。")
    before, rest = text.split(START, 1)
    _, after = rest.split(END, 1)
    text = before + guide_html() + after
    if ZERNIKE_START not in text or ZERNIKE_END not in text:
        raise SystemExit(f"{HELP_FILE} に {ZERNIKE_START} と {ZERNIKE_END} がありません。入れる場所に2行を書いてください。")
    before, rest = text.split(ZERNIKE_START, 1)
    _, after = rest.split(ZERNIKE_END, 1)
    text = before + zernike_section() + after
    if CSS_MARK in text:
        head, tail = text.split(CSS_MARK, 1)
        tail = tail.split(CSS_MARK, 1)[1] if CSS_MARK in tail else tail
        text = head + CSS_MARK + "\n" + CSS + "  " + CSS_MARK + tail
    HELP_FILE.write_text(text, encoding="utf-8")
    print("updated:", HELP_FILE)


if __name__ == "__main__":
    main()
