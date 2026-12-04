"""「8. 計測Mapローテ」の FB の検証を、先頭の5 Lot で具体的に追う報告書（fb_verification.html）を作る。

使い方（リポジトリの直下で。先に MATLAB で make_report_data.m を実行して report_data.json と図を作る）
    python3 matlab_app/docs/fb_verification/_src/build_report.py
本文・表の数値はすべて report_data.json から入れる（手で書き写さない）。標準ライブラリだけで動く。
"""
from __future__ import annotations

import json
from html import escape
from pathlib import Path

HERE = Path(__file__).resolve().parent
OUTPUT = HERE.parent / "fb_verification.html"
UPDATED = "2026/12/03"
N_FB_SHOWN = 5   # 追う Lot の数（先頭の5 Lot = FB 側）
SECTIONS = [("summary", "要点と2つの質問への答え"), ("flow", "FB の検証の流れ"), ("conditions", "例の条件"),
            ("threshold", "① しきい値と優先度"), ("maps", "② 計測マップ"), ("rotation", "③ 先頭の5 Lot へのマップの当て方"),
            ("average", "④ FB 側の値の平均"), ("correction", "⑤ 補正値を求めて検証側に当てる"),
            ("result", "⑥ 検証の結果"), ("reproduce", "再現方法"), ("limits", "注意と限界")]


def num(value: float, digits: int = 3) -> str:
    """数を決まった桁で書く（負の符号は全角のマイナスにしない。表の桁をそろえる）"""
    if value is None:
        return "—"
    return f"{value:.{digits}f}"


def section(identifier: str, number: int, kicker: str, title: str, body: str) -> str:
    return f"""
    <section id="{identifier}" class="content-section">
      <div class="section-heading">
        <span class="section-number">{number:02d}</span>
        <div>
          <p class="section-kicker">{kicker}</p>
          <h2>{escape(title)}</h2>
        </div>
      </div>
{body}
    </section>"""


def table(header: list[str], rows: list[list[str]], caption: str = "") -> str:
    head = "".join(f'<th scope="col">{escape(h)}</th>' for h in header)
    body = "\n".join("            <tr>" + "".join(f"<td>{cell}</td>" for cell in row) + "</tr>" for row in rows)
    cap = f"<caption>{escape(caption)}</caption>" if caption else ""
    return f"""      <div class="table-wrap">
        <table>
          {cap}
          <thead><tr>{head}</tr></thead>
          <tbody>
{body}
          </tbody>
        </table>
      </div>"""


def figure(file: str, alt: str, caption: str) -> str:
    return f"""      <figure class="report-figure">
        <img src="images/{file}" alt="{escape(alt)}" loading="lazy">
        <figcaption>{escape(caption)}</figcaption>
      </figure>"""


def flow_svg() -> str:
    """FB の検証の流れ（5つの段）の図"""
    steps = [("1. 並べる", "日時の古い順"), ("2. 分ける", "前の 50% = FB 側"), ("3. ローテーション", "Lot ごとに次のマップ"),
             ("4. FB の補正値", "点ごとに平均→当てはめ"), ("5. 検証", "残りの Wafer に当てる")]
    width, box, gap = 980, 172, 20
    parts = []
    for k, (title, sub) in enumerate(steps):
        x = 10 + k * (box + gap)
        parts.append(f'<rect x="{x}" y="20" width="{box}" height="70" rx="10" fill="#eef3fa" stroke="#1f3a5f" stroke-width="1.5"/>')
        parts.append(f'<text x="{x + box / 2}" y="48" text-anchor="middle" font-size="15" font-weight="700" fill="#1f3a5f">{escape(title)}</text>')
        parts.append(f'<text x="{x + box / 2}" y="72" text-anchor="middle" font-size="12" fill="#334155">{escape(sub)}</text>')
        if k < len(steps) - 1:
            ax = x + box + 2
            parts.append(f'<line x1="{ax}" y1="55" x2="{ax + gap - 6}" y2="55" stroke="#1f3a5f" stroke-width="2" marker-end="url(#arrow)"/>')
    return f"""      <figure class="report-figure">
        <svg viewBox="0 0 {width} 110" role="img" aria-label="FB の検証の流れ：並べる、分ける、ローテーション、FB の補正値、検証">
          <defs><marker id="arrow" markerWidth="8" markerHeight="8" refX="7" refY="4" orient="auto"><path d="M0,0 L8,4 L0,8 z" fill="#1f3a5f"/></marker></defs>
          {''.join(parts)}
        </svg>
        <figcaption>図0　FB の検証の流れ（alignest.feedbackSimulation の手順。数字は5章以降の段と同じ）</figcaption>
      </figure>"""


def rotation_svg(assignment: list[dict], n_maps: int) -> str:
    """先頭の Lot（FB 側）にどの計測マップを当てたかの図"""
    fb = [a for a in assignment if a["role"] == "FB"][:N_FB_SHOWN]
    verify = [a for a in assignment if a["role"] != "FB"]
    colors = ["#d9541a", "#0072bd", "#7e2f8e", "#77ac30"]
    cell, height = 150, 150
    parts = []
    for k, item in enumerate(fb):
        x = 10 + k * (cell + 12)
        color = colors[(int(item["map"]) - 1) % len(colors)]
        parts.append(f'<rect x="{x}" y="15" width="{cell}" height="110" rx="10" fill="#ffffff" stroke="{color}" stroke-width="2.5"/>')
        parts.append(f'<text x="{x + cell / 2}" y="42" text-anchor="middle" font-size="14" font-weight="700" fill="#1f3a5f">{escape(item["lot"])}</text>')
        parts.append(f'<text x="{x + cell / 2}" y="64" text-anchor="middle" font-size="12" fill="#334155">{escape(item["dateTime"][:10])}</text>')
        parts.append(f'<text x="{x + cell / 2}" y="90" text-anchor="middle" font-size="14" font-weight="700" fill="{color}">計測マップ {int(item["map"])}</text>')
        parts.append(f'<text x="{x + cell / 2}" y="112" text-anchor="middle" font-size="12" fill="#334155">{item["measured"]} / {item["available"]} 点</text>')
    x = 10 + len(fb) * (cell + 12)
    parts.append(f'<rect x="{x}" y="15" width="{cell}" height="110" rx="10" fill="#f1f5f9" stroke="#94a3b8" stroke-dasharray="6 4"/>')
    parts.append(f'<text x="{x + cell / 2}" y="55" text-anchor="middle" font-size="14" font-weight="700" fill="#334155">検証側 {len(verify)} Lot</text>')
    parts.append(f'<text x="{x + cell / 2}" y="80" text-anchor="middle" font-size="12" fill="#334155">全点を使って評価</text>')
    width = x + cell + 10
    return f"""      <figure class="report-figure">
        <svg viewBox="0 0 {width} {height}" role="img" aria-label="先頭の5 Lot に計測マップ1と2を交互に当て、残りを検証側にする図">
          {''.join(parts)}
        </svg>
        <figcaption>図3　先頭の {len(fb)} Lot（FB 側）への計測マップの当て方（{n_maps} 枚のマップを Lot ごとに順に当て、{n_maps} 枚の後は1枚目に戻る）。枠の色がマップ、下の数字は使った点 / 値のある点</figcaption>
      </figure>"""


def build(data: dict) -> str:
    c = data["conditions"]
    td = data["thresholdDetail"]
    assignment = data["assignment"]
    fb = [a for a in assignment if a["role"] == "FB"]
    verify = [a for a in assignment if a["role"] != "FB"]
    ex = data["example"]
    summary = data["summary"]
    total = [s for s in summary if s["wafer"] == "すべての検証 Wafer"]
    total_x = next(s for s in total if s["axis"] == "X")
    total_y = next(s for s in total if s["axis"] == "Y")
    rates = c["rates"] if isinstance(c["rates"], list) else [c["rates"]]
    counts = c["counts"] if isinstance(c["counts"], list) else [c["counts"]]
    n_rank = c["nRank"] if isinstance(c["nRank"], list) else [c["nRank"]]
    rank_names = c["rankNames"] if isinstance(c["rankNames"], list) else [c["rankNames"]]
    n_fb = len(fb)
    n_total = len(assignment)

    body = []
    # 1. 要点
    body.append(section("summary", 1, "Summary", SECTIONS[0][1], f"""
      <div class="callout tip">
        <div class="callout-icon" aria-hidden="true">?</div>
        <div>
          <h3>質問1：計測の優先度のしきい値は、既定ではどう計算しているか</h3>
          <p>
            しきい値の欄が空のとき（初期値）は、<strong>選んだ指標（初期値は長さ |v| の 3σ）の、全 Shot・Mark の値の累積 75% の値</strong>
            （Excel の PERCENTILE.INC と同じ計算。alignest.stats.percentile）を、有効数字 2 桁に丸めて入れます。3σ が大きい上位 25% が
            優先度 1（毎回計測）、残り 75% が優先度 2 になります。「しきい値の決め方」を「分布の累積 %」にしたときは、初期値は 75（%）です。
            各 Shot・Mark の 3σ は、読み込んだ Wafer の間の標準偏差（不偏）の 3 倍で、値のある Wafer が 2 枚未満の点は 3σ が求められないので優先度 1 にします。
          </p>
          <p>例（4章）：{td['nValues']} 点の 3σ は {num(td['min'], 2)}〜{num(td['max'], 2)} nm（中央値 {num(td['median'], 2)} nm）で、累積 75% の値は {num(td['p75'], 3)} nm、有効数字 2 桁に丸めたしきい値は {td['rounded']:g} nm でした。</p>
        </div>
      </div>
      <div class="callout info">
        <div class="callout-icon" aria-hidden="true">?</div>
        <div>
          <h3>質問2：「FB 側の割合」は何を意味するか</h3>
          <p>
            読み込んだ Wafer（ここでは Lot）を<strong>並べた順の前から何割を「FB 側」（補正値を求める側）にするか</strong>です。残りは「検証側」（求めた補正値を当てて、
            補正残差を評価する側）になります。FB 側の枚数 = 全体の枚数 × 割合 を四捨五入した値（1 枚以上、全体 − 1 枚以下）。
            例：{n_total} Lot・割合 0.5 なら、日時の古い {n_fb} Lot が FB 側、新しい {len(verify)} Lot が検証側です。「計測率」（計測マップで計測する点の割合）とは別のものです。
          </p>
        </div>
      </div>
      <p>
        この報告書では、同梱のサンプルから作った模擬の {n_total} Lot で、FB 側になる<strong>先頭の {N_FB_SHOWN} Lot</strong> にどの計測マップを当て、どの値を平均し、
        どんな補正値になり、検証側でどれだけ残差が減ったかを、具体的な数値と図で追います。結果：検証側すべての補正残差（|平均|+3σ）は
        X {num(total_x['before'])} → {num(total_x['residual'])} nm、Y {num(total_y['before'])} → {num(total_y['residual'])} nm
        （全点を計測した FB なら X {num(total_x['fullResidual'])}・Y {num(total_y['fullResidual'])} nm）。
      </p>"""))
    # 2. 流れ
    body.append(section("flow", 2, "Flow", SECTIONS[1][1], flow_svg() + f"""
      <ol class="numbered-steps">
        <li><div><strong>並べる</strong><p>「並び順」（初期値は日時 DateTime の古い順）で Wafer を並べます。読めない日時は後ろにします。</p></div></li>
        <li><div><strong>分ける</strong><p>前から「FB 側の割合」（または枚数）だけを FB 側、残りを検証側にします。</p></div></li>
        <li><div><strong>ローテーション</strong><p>FB 側の Wafer に、並べた順に計測マップを当てます。LotID が2つ以上あれば Lot ごと（同じ Lot の Wafer は同じマップ）、無ければ Wafer ごとに数え、「何 Lot ごとに次のマップ」（初期値 1）ごとに次のマップにし、最後のマップの後は1枚目に戻ります。FB 側の Wafer は、当てたマップで計測する Shot・Mark の値だけを使います（ほかの点は計測していないものとして扱う）。</p></div></li>
        <li><div><strong>FB の補正値</strong><p>FB 側で計測した値を Shot・Mark ごとに平均し（計測した Wafer だけで）、その平均に「2. 面内推定の設定」の Overlay 補正の式を最小二乗で当てはめて、点ごとの補正量（補正値）を求めます。</p></div></li>
        <li><div><strong>検証</strong><p>検証側の Wafer の同じ Shot・Mark に補正量を当て、補正残差 = 実測値 − 補正量 を求めます。補正前と補正残差の |平均|+3σ を、同じ点で比べます。</p></div></li>
      </ol>"""))
    # 3. 条件
    body.append(section("conditions", 3, "Conditions", SECTIONS[2][1], table(["項目", "内容"], [
        ["データ", f"同梱のサンプル（sample_alignment.csv、模擬 Wafer 5 枚・{c['nShots']} Shot × 4 Mark = {c['nMarks']} 点）の計測値を土台に、Lot ごとのずれ（平行移動 標準偏差 {c['driftShiftNm']} nm、倍率・回転 {c['driftLinear']} nm/mm）と点ごとの計測のばらつき（標準偏差 {c['noiseNm']} nm）を足した模擬の {c['nLots']} Lot（各 Lot 1 枚。LOT01〜LOT{c['nLots']:02d}、日時は 1 日ずつ新しい）"],
        ["ばらつき", "Mark ごと、指標は長さ |v| の 3σ（アプリの初期値）"],
        ["しきい値", f"空欄（初期値）→ 累積 75% の値 {num(td['p75'], 3)} nm を有効数字 2 桁に丸めた {c['threshold']:g} nm"],
        ["計測マップ", f"{c['nMaps']} 枚（初期値）、振り分けはポアソンディスク（乱数の種 {c['seed']}）"],
        ["FB の検証", "並び＝日時の古い順、FB 側の割合 0.5、1 Lot ごとに次のマップ（すべて初期値）"],
        ["補正のモデル", "「2. 面内推定の設定」の Overlay 補正（初期値）：" + escape(c["overlay"])],
    ], "表1　この報告書の条件（アプリの「8. 計測Mapローテ」の初期値と同じ）")))
    # 4. しきい値
    rank_rows = [[escape(rank_names[k]), str(n_rank[k])] for k in range(len(n_rank))]
    body.append(section("threshold", 4, "Step ①", SECTIONS[3][1], f"""
      <p>
        各 Mark で、{n_total} Lot の値の Wafer 間の 3σ（長さ |v| = √(X² + Y²) の標準偏差 × 3）を求めます。しきい値の欄が空なので、{td['nValues']} 点の 3σ を
        小さい順に並べた累積 75% の値 {num(td['p75'], 3)} nm（PERCENTILE.INC：(n − 1) × 0.75 番目を前後の値で内挿）を、有効数字 2 桁に丸めた
        {td['rounded']:g} nm をしきい値の欄に入れます。
        3σ がしきい値以上の点が優先度 1（毎回計測）、未満が優先度 2 です。
      </p>
{figure('fig1_threshold_priority.png', 'Mark ごとの 3σ のヒストグラムとしきい値、Wafer 上の優先度', '図1　① Mark ごとのばらつき（3σ）としきい値（左）、② Wafer 上の優先度（右）')}
{table(['優先度', 'Mark の数'], rank_rows, '表2　優先度ごとの Mark の数')}"""))
    # 5. マップ
    map_rows = [[f"計測マップ {k + 1}", str(counts[k]), f"{100 * rates[k]:.1f}%"] for k in range(len(counts))]
    body.append(section("maps", 5, "Step ②", SECTIONS[4][1], f"""
      <p>
        計測マップは {c['nMaps']} 枚です。優先度 1 はすべてのマップで計測し、優先度 2 は {c['nMaps']} 枚のうち 1 枚だけで計測します（{c['nMaps']} 枚に1回）。
        優先度 2 の点はポアソンディスクの振り分けで、各マップに Wafer 全体に散らばるように分けます。
      </p>
{figure('fig2_maps.png', '計測マップ1と2で計測する点', '図2　計測マップ 1・2 で計測する点（赤：優先度 1、青：優先度 2、灰：そのマップでは計測しない）。黒い四角は7章で追う Mark')}
{table(['マップ', '計測する点', '計測率'], map_rows, f'表3　マップごとの計測数（平均の計測率 {100 * c["averageRate"]:.1f}%）')}"""))
    # 6. ローテーション
    rows = [[str(a["order"]), escape(a["lot"]), escape(a["dateTime"]), escape(a["role"]),
             (f"計測マップ {int(a['map'])}" if a["map"] is not None else "—"), str(a["measured"]), str(a["available"])]
            for a in assignment[:N_FB_SHOWN]]
    body.append(section("rotation", 6, "Step ③", SECTIONS[5][1], rotation_svg(assignment, c["nMaps"]) + f"""
      <p>
        日時の古い順に並べ、全体 {n_total} Lot × 0.5 = {n_fb} Lot を FB 側にします。LotID が2つ以上あるので Lot ごとに数え、1 Lot ごとに次のマップにします：
        1番目の Lot → マップ 1、2番目 → マップ 2、3番目 → マップ 1（{c['nMaps']} 枚の後は1枚目に戻る）… です。
        FB 側の Wafer では、当てたマップで計測する点の値だけを使います（表の「使った点」。ほかの点は計測しなかったものとして扱う）。
      </p>
{table(['順', 'Lot', '日時', '役割', '当てたマップ', '使った点', '値のある点'], rows, f'表4　先頭の {N_FB_SHOWN} Lot（FB 側）の並びと当てたマップ（FB 側で使った点の割合は全体で {100 * data["measurementRate"]:.1f}%）')}"""))
    # 7. 平均
    ex_rows = [[escape(r["wafer"]), f"マップ {int(r['map'])}", "計測する" if r["measured"] else "計測しない",
                num(r["valueX"]) if r["measured"] else f"<span class=\"muted\">（{num(r['valueX'])}）</span>",
                num(r["valueY"]) if r["measured"] else f"<span class=\"muted\">（{num(r['valueY'])}）</span>"]
               for r in ex["rows"]]
    used = [r for r in ex["rows"] if r["measured"]]
    r1 = ex["rank1"]
    r1_values = r1["valuesX"] if isinstance(r1["valuesX"], list) else [r1["valuesX"]]
    body.append(section("average", 7, "Step ④", SECTIONS[6][1], f"""
      <p>
        FB 側の {n_fb} Lot の値を、Shot・Mark ごとに<strong>計測した Lot だけで</strong>平均します。優先度 2 の Mark（shotNo {ex['shotNo']}・markNo {ex['markNo']}、
        計測マップ {1 if ex['inMap1'] else 2} だけで計測）を例にすると、計測マップ {1 if ex['inMap1'] else 2} を当てた {len(used)} Lot の値だけを使います
        （かっこの値は、データにはあるが計測しなかったものとして使わない値）。
      </p>
{table(['Lot（Wafer）', '当てたマップ', 'この Mark', 'X [nm]', 'Y [nm]'], ex_rows, f'表5　例の Mark（shotNo {ex["shotNo"]}・markNo {ex["markNo"]}、優先度 2）の FB 側の値')}
      <div class="formula-box">
        <p><span>平均 X</span><span>=</span><span>（{' + '.join(num(r['valueX']) for r in used)}）÷ {len(used)} = {num(ex['averageX'])} nm</span></p>
        <p><span>平均 Y</span><span>=</span><span>（{' + '.join(num(r['valueY']) for r in used)}）÷ {len(used)} = {num(ex['averageY'])} nm</span></p>
      </div>
      <p>
        優先度 1 の Mark（例：shotNo {r1['shotNo']}・markNo {r1['markNo']}）は毎回計測するので、{n_fb} Lot すべての値の平均です：
        X =（{' + '.join(num(v) for v in r1_values)}）÷ {len(r1_values)} = {num(r1['averageX'])} nm。
        優先度 2 の点は、計測したマップを当てた Lot の数が少ないぶん、平均に使う値の数が少なくなります。
      </p>"""))
    # 8. 補正
    v = ex["verify"]
    body.append(section("correction", 8, "Step ⑤", SECTIONS[7][1], f"""
      <p>
        すべての Shot・Mark の平均値に、「2. 面内推定の設定」の Overlay 補正の式（{escape(c['overlay'])}）を最小二乗で当てはめ、点ごとの補正量を求めます
        （X・Y は別々に当てはめる）。この補正量を、検証側の Wafer の<strong>同じ Shot・Mark</strong> に当てます（FB 側で一度も計測していない点は補正しません）。
      </p>
      <div class="formula-box">
        <p><span>補正量</span><span>=</span><span>（FB 側の平均値）に当てはめた式の値（例の Mark では X {num(v['correctionX'])}・Y {num(v['correctionY'])} nm）</span></p>
        <p><span>補正残差</span><span>=</span><span>検証側の実測値 − 補正量</span></p>
        <p><span>例（{escape(v['wafer'])}）</span><span>:</span><span>X {num(v['valueX'])} − {num(v['correctionX'])} = {num(v['residualX'])} nm、Y {num(v['valueY'])} − {num(v['correctionY'])} = {num(v['residualY'])} nm</span></p>
      </div>
{figure('fig3_verify_vectors.png', '検証側の最初の Wafer の実測値・補正値・補正残差のベクトル場', '図4　最初の検証 Wafer の実測値（左）・補正値（中）・補正残差（右）。矢印の倍率は3つの図で同じ（アプリの「FB 検証のベクトル場」タブと同じ図）')}"""))
    # 9. 結果
    res_rows = [[escape(s["wafer"]), escape(s["axis"]), str(s["nCorrected"]), num(s["before"]), num(s["residual"]),
                 num(s["fullResidual"])] for s in summary]
    body.append(section("result", 9, "Result", SECTIONS[8][1], f"""
      <p>検証側の各 Wafer と、検証側すべてをまとめた補正前・補正残差の |平均|+3σ です。「全計測の FB」は、FB 側ですべての点を計測したときの補正残差（「全計測とも比べる」と同じ）で、計測マップを使うことで残差がどれだけ増えるかの比較になります。この模擬データでは Lot ごとのずれを乱数で決めているので、FB 側の平均の形と合わない Wafer（例：LOT06 の X）では、補正で残差が増えることもあります（FB は過去の Lot の平均の形を当てるため）。</p>
{table(['Wafer', '軸', '補正した点', '補正前 [nm]', '補正残差 [nm]', '全計測の FB の残差 [nm]'], res_rows, '表6　検証側の補正前と補正残差（|平均|+3σ）')}
      <p class="note">{escape(data['description'])}。</p>"""))
    # 10. 再現
    body.append(section("reproduce", 10, "Reproduce", SECTIONS[9][1], """
      <ol class="numbered-steps">
        <li><div><strong>数値と図を作る（MATLAB）</strong><p>matlab_app フォルダで <code>addpath docs/fb_verification/_src</code>、<code>make_report_data</code>。_src/report_data.json と images の図ができる（乱数の種は固定）。</p></div></li>
        <li><div><strong>報告書を作る</strong><p>リポジトリの直下で <code>python3 matlab_app/docs/fb_verification/_src/build_report.py</code>。本文と表の数値は report_data.json から入る。</p></div></li>
        <li><div><strong>アプリで同じことをする</strong><p>「8. 計測Mapローテ」で同じデータを読み込み、② 計算の粒度で「ばらつきを求める」→ ③ 計測マップを作る（しきい値は空欄）→ ④ 検証する（初期値）。「FB 検証のベクトル場」タブで図4と同じ図が見られる。</p></div></li>
      </ol>"""))
    body.append(section("limits", 11, "Limits", SECTIONS[10][1], """
      <ul class="check-list">
        <li>模擬データでの説明です。Lot ごとのずれ・計測のばらつきの大きさは説明のために決めた値で、実データの大きさとは違います。</li>
        <li>各 Lot は 1 枚です。Lot に複数の Wafer があるときも、同じ Lot の Wafer には同じマップを当てます（数えるのは Lot）。</li>
        <li>補正のモデルは Overlay 補正（初期値）だけを示しました。「6. の Shot 高次補正」を選ぶと、補正値の求め方は Shot 高次補正の式になります。</li>
      </ul>"""))

    toc = "\n".join(f'        <li><a href="#{identifier}">{k + 1}. {escape(title)}</a></li>' for k, (identifier, title) in enumerate(SECTIONS))
    return f"""<!doctype html>
<html lang="ja">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <meta name="description" content="LUCAS の「8. 計測Mapローテ」の FB の検証を、先頭の5 Lot について具体的な数値と図で説明する報告書。">
  <title>FB の検証の計算（先頭の5 Lot）</title>
  <link rel="icon" href="data:,">
  <link rel="stylesheet" href="procedure-guide.css">
  <style>
    .report-figure {{ margin: 16px 0 22px; }}
    .report-figure img, .report-figure svg {{ display: block; width: 100%; max-width: 1000px; height: auto;
      border: 1px solid var(--color-slate-200); border-radius: var(--radius-medium-px); background: #fff; }}
    .report-figure figcaption {{ margin-top: 6px; color: var(--color-slate-600); font-size: 0.8rem; }}
    table caption {{ caption-side: top; text-align: left; padding: 6px 0; color: var(--color-slate-600); font-size: 0.8rem; }}
    td {{ font-variant-numeric: tabular-nums; }}
    .muted {{ color: var(--color-slate-500); }}
    .formula-box p {{ grid-template-columns: 120px 20px 1fr; }}
    @media (max-width: 720px) {{ .formula-box p {{ grid-template-columns: 1fr; }} }}
    .mobile-bar {{ display: none; }}
    @media (max-width: 900px) {{
      .mobile-bar {{ position: sticky; top: 0; z-index: 130; display: flex; justify-content: space-between;
        align-items: center; gap: 10px; padding: 8px 14px; background: var(--color-navy-900); }}
      .mobile-bar .toc-toggle {{ position: static; box-shadow: none; }}
      .mobile-top {{ padding: 8px 12px; border: 1px solid var(--overlay-white-16); border-radius: 999px;
        color: var(--color-white); font-size: 0.78rem; font-weight: 700; text-decoration: none; }}
      .back-to-top {{ display: none !important; }}
      .content-section {{ scroll-margin-top: 56px; }}
    }}
  </style>
  <script src="procedure-guide.js" defer></script>
</head>
<body id="top">
  <a class="skip-link" href="#main-content">本文へ移動</a>
  <div class="mobile-bar">
    <button id="toc-toggle" class="toc-toggle" type="button" aria-controls="sidebar" aria-expanded="false">
      <span aria-hidden="true">☰</span> 目次
    </button>
    <a class="mobile-top" href="#top"><span aria-hidden="true">↑</span> トップへ戻る</a>
  </div>
  <aside id="sidebar" class="sidebar" aria-label="目次">
    <div class="sidebar-header">
      <p class="eyebrow">Report</p>
      <p class="sidebar-title">LUCAS</p>
      <p class="sidebar-subtitle">計測Mapローテ：FB の検証</p>
    </div>
    <nav>
      <ol class="toc-list">
{toc}
      </ol>
    </nav>
    <div class="sidebar-footer">
      <span class="status-dot" aria-hidden="true"></span>
      模擬データによる説明
    </div>
  </aside>
  <div id="sidebar-overlay" class="sidebar-overlay" aria-hidden="true"></div>
  <main id="main-content" class="main-content">
    <header class="hero">
      <div class="hero-content">
        <p class="eyebrow">Report · 8. 計測Mapローテ</p>
        <h1>FB の検証の計算<br><span>先頭の5 Lot で、マップの当て方・平均・補正値・残差を追う</span></h1>
        <p class="hero-lead">
          「8. 計測Mapローテ」の「FB の検証」で、計測マップをローテーションした FB の補正値がどう求まり、検証側の残差がどうなるかを、
          模擬の {n_total} Lot（先頭の {n_fb} Lot が FB 側）について具体的な数値と図で説明します。
        </p>
        <div class="hero-badges" aria-label="文書情報">
          <span>データ: 模擬 {n_total} Lot（サンプルから作成）</span>
          <span>条件: アプリの初期値</span>
          <span>更新日: {UPDATED}</span>
        </div>
      </div>
    </header>
{''.join(body)}
    <footer class="page-footer">
      <p>LUCAS · FB の検証の計算 · matlab_app/docs/fb_verification</p>
      <p>更新日: {UPDATED} · 版: 1.0</p>
    </footer>
  </main>
  <button id="back-to-top" class="back-to-top" type="button" aria-label="ページ上部へ戻る">
    <span aria-hidden="true">↑</span>
    トップへ戻る
  </button>
</body>
</html>
"""


if __name__ == "__main__":
    data = json.loads((HERE / "report_data.json").read_text(encoding="utf-8"))
    OUTPUT.write_text(build(data), encoding="utf-8")
    print(f"{OUTPUT} を書き出しました")
