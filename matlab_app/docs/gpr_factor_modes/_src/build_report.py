"""GPR の質的変数の扱い方（6つ）の違いをまとめた報告書（gpr_factor_modes.html）を作る。

使い方（リポジトリの直下で。先に MATLAB で make_report_data.m を実行して report_data.json を作る）
    python3 matlab_app/docs/gpr_factor_modes/_src/build_report.py
本文・表・図の数値はすべて report_data.json から入れる（手で書き写さない）。標準ライブラリだけで動く。
"""
from __future__ import annotations

import json
from html import escape
from pathlib import Path

HERE = Path(__file__).resolve().parent
OUTPUT = HERE.parent / "gpr_factor_modes.html"
UPDATED = "2026/12/03"
SECTIONS = [("summary", "要点"), ("factors", "質的変数とは"), ("modes", "6つの扱い方の式"),
            ("differences", "違いの整理"), ("conditions", "比べた条件（模擬データ）"), ("accuracy", "結果：推定の誤差"),
            ("estimates", "結果：推定された効果と τ"), ("choose", "選び方の目安"), ("app", "アプリでの設定"),
            ("reproduce", "再現方法"), ("limits", "注意と限界")]
MODE_COLORS = {"none": "#94a3b8", "basis": "#0072bd", "backfit": "#4dbeee", "basis_int": "#1f3a5f",
               "additive": "#d9541a", "additive_int": "#a2142f"}


def num(value: float | None, digits: int = 3) -> str:
    """数を決まった桁で書く（値が無ければ —）"""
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


def concept_svg() -> str:
    """固定効果（平均の基底）と変量効果（カーネルの項）の置き場所の違いの図"""
    def box(x: float, y: float, w: float, h: float, fill: str, stroke: str, title: str, lines: list[str]) -> str:
        parts = [f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="10" fill="{fill}" stroke="{stroke}" stroke-width="1.5"/>',
                 f'<text x="{x + w / 2}" y="{y + 26}" text-anchor="middle" font-size="15" font-weight="700" fill="#1f3a5f">{escape(title)}</text>']
        for k, line in enumerate(lines):
            parts.append(f'<text x="{x + w / 2}" y="{y + 52 + k * 20}" text-anchor="middle" font-size="12.5" fill="#334155">{escape(line)}</text>')
        return "".join(parts)
    parts = [
        '<text x="20" y="28" font-size="14" font-weight="700" fill="#1f3a5f">GPR のモデル：y = 平均 m(x) + 空間の確率過程 f(x) + 計測のばらつき ε</text>',
        box(20, 50, 300, 150, "#eef3fa", "#0072bd", "固定効果（平均に入れる）",
            ["同時推定・同時推定＋交互作用・Backfitting", "m(x) = β0 + Σ（効果コード × β）", "水準ごとのずれ β を1つずつ推定",
             "β の数 = 水準の数 − 1（変数ごと）"]),
        box(340, 50, 300, 150, "#fdf0ea", "#d9541a", "変量効果（カーネルに入れる）",
            ["加法カーネル・加法カーネル＋交互作用", "k = σf² g(r) + Σ τ² δ（水準が同じなら 1）", "ずれは 0 の方へ縮んで推定される",
             "推定するのは τ だけ（変数ごとに1つ）"]),
        box(660, 50, 300, 150, "#f1f5f9", "#94a3b8", "使わない",
            ["m(x) = β0（定数）", "k = σf² g(r)", "質的変数のずれは", "空間の形かばらつき ε に入る"]),
    ]
    return f"""      <figure class="report-figure">
        <svg viewBox="0 0 980 215" role="img" aria-label="固定効果は平均に、変量効果はカーネルに質的変数を入れる。使わないときはどちらにも入れない">
          {''.join(parts)}
        </svg>
        <figcaption>図1　質的変数を入れる場所の違い（同時推定と Backfitting は平均、加法カーネルはカーネル）</figcaption>
      </figure>"""


def accuracy_svg(data: dict) -> str:
    """場面ごと・扱い方ごとの推定誤差（RMSE の平均と ±1 標準偏差）の棒グラフ"""
    modes, labels = data["modes"], data["modeLabels"]
    scenarios, scenario_labels = data["scenarios"], data["scenarioLabels"]
    summary = {(s["scenario"], s["mode"]): s for s in data["summary"]}
    top = max(s["rmseMean"] + s["rmseStd"] for s in data["summary"])
    top = (int(top * 2) + 1) / 2   # 0.5 刻みに切り上げ
    left, plot_top, plot_height, group_width, bar = 70, 30, 260, 290, 36
    width = left + group_width * len(scenarios) + 20
    height = plot_top + plot_height + 120
    y_of = lambda v: plot_top + plot_height * (1 - v / top)
    parts = []
    step = 0.5
    tick = 0.0
    while tick <= top + 1e-9:
        y = y_of(tick)
        parts.append(f'<line x1="{left}" y1="{y:.1f}" x2="{width - 20}" y2="{y:.1f}" stroke="#e2e8f0"/>')
        parts.append(f'<text x="{left - 8}" y="{y + 4:.1f}" text-anchor="end" font-size="12" fill="#475569">{tick:.1f}</text>')
        tick += step
    parts.append(f'<text x="18" y="{plot_top + plot_height / 2}" font-size="12" fill="#475569" transform="rotate(-90 18 {plot_top + plot_height / 2})" text-anchor="middle">RMSE [nm]</text>')
    noise = data["conditions"]["noiseNm"]
    for g, scenario in enumerate(scenarios):
        x0 = left + g * group_width + (group_width - bar * len(modes)) / 2
        for m, mode in enumerate(modes):
            s = summary[(scenario, mode)]
            x = x0 + m * bar
            y = y_of(s["rmseMean"])
            parts.append(f'<rect x="{x + 3:.1f}" y="{y:.1f}" width="{bar - 6}" height="{plot_top + plot_height - y:.1f}" fill="{MODE_COLORS[mode]}"><title>{escape(labels[m])}：{s["rmseMean"]:.3f} nm</title></rect>')
            low, high = y_of(max(s["rmseMean"] - s["rmseStd"], 0)), y_of(s["rmseMean"] + s["rmseStd"])
            cx = x + bar / 2
            parts.append(f'<line x1="{cx:.1f}" y1="{high:.1f}" x2="{cx:.1f}" y2="{low:.1f}" stroke="#0f172a" stroke-width="1.2"/>')
        label_x = left + g * group_width + group_width / 2
        words = scenario_labels[g].split("（")
        parts.append(f'<text x="{label_x}" y="{plot_top + plot_height + 22}" text-anchor="middle" font-size="12.5" font-weight="700" fill="#1f3a5f">{escape(words[0])}</text>')
        if len(words) > 1:
            parts.append(f'<text x="{label_x}" y="{plot_top + plot_height + 40}" text-anchor="middle" font-size="11" fill="#475569">（{escape(words[1])}</text>')
    y_noise = y_of(noise)
    parts.append(f'<line x1="{left}" y1="{y_noise:.1f}" x2="{width - 20}" y2="{y_noise:.1f}" stroke="#0f172a" stroke-dasharray="5 4"/>')
    parts.append(f'<text x="{left + 6}" y="{plot_top + 14}" text-anchor="start" font-size="11" fill="#0f172a">点線：計測のばらつき σ = {noise:g} nm</text>')
    legend_y = plot_top + plot_height + 68
    for m, mode in enumerate(modes):
        lx = left + (m % 3) * 270
        ly = legend_y + (m // 3) * 22
        parts.append(f'<rect x="{lx}" y="{ly - 11}" width="14" height="14" fill="{MODE_COLORS[mode]}"/>')
        parts.append(f'<text x="{lx + 20}" y="{ly}" font-size="12.5" fill="#1f2937">{escape(labels[m])}</text>')
    return f"""      <figure class="report-figure">
        <svg viewBox="0 0 {width} {height}" role="img" aria-label="3つの場面での6つの扱い方の推定誤差の棒グラフ">
          {''.join(parts)}
        </svg>
        <figcaption>図2　学習しなかった点の推定誤差（本当の値との RMSE。{data['conditions']['nRepeats']} 回の学習パターンの平均、縦の線は ±1 標準偏差）。点線は計測のばらつき</figcaption>
      </figure>"""


def build(data: dict) -> str:
    c = data["conditions"]
    modes, labels = data["modes"], data["modeLabels"]
    label_of = dict(zip(modes, labels))
    scenarios, scenario_labels = data["scenarios"], data["scenarioLabels"]
    summary = {(s["scenario"], s["mode"]): s for s in data["summary"]}
    mark_values = "、".join(f"Mark {int(level)}：{value:+.1f}" for level, value in zip(c["markLevels"], c["markValues"]))
    inter_values = "、".join(f"Mark {int(level)}：{value:+.1f}" for level, value in zip(c["markLevels"], c["interactionValues"]))
    best = {s: min(modes, key=lambda m: summary[(s, m)]["rmseMean"]) for s in scenarios}
    rmse = lambda s, m: summary[(s, m)]["rmseMean"]

    body = []
    # 1. 要点
    body.append(section("summary", 1, "Summary", SECTIONS[0][1], f"""
      <p>
        GPR（ガウス過程回帰）の「質的変数の扱い」は、Scan 方向・Mark 番号などの<strong>水準ごとのずれ</strong>を、モデルのどこにどう入れるかの選択です。
        大きく分けて、平均に入れて水準ごとのずれを1つずつ推定する<strong>固定効果</strong>（同時推定・Backfitting）と、カーネルに入れてずれの大きさ τ だけを推定する
        <strong>変量効果</strong>（加法カーネル）があり、それぞれに 2つの質的変数の組み合わせのずれ（交互作用）を足すかどうかの違いがあります。
      </p>
{table(['扱い', '質的変数を入れる場所', '推定するもの', '交互作用', '一言で'], [
        ['使わない', '入れない', '—', '—', 'ずれは空間の形か計測のばらつきに混ざる'],
        ['同時推定（基底関数）', '平均（固定効果）', '水準ごとのずれ β', 'なし', 'ずれをそのまま推定。水準が少なく点が十分なら素直'],
        ['Backfitting', '平均（固定効果）', '水準ごとのずれ β', 'なし', '同時推定と同じ答えに近づく。交互にくり返すぶん遅い'],
        ['同時推定＋交互作用', '平均（固定効果）', 'β と組み合わせのずれ', 'すべての2つの組', '組み合わせのずれも推定。推定する数が増える'],
        ['加法カーネル', 'カーネル（変量効果）', 'ずれの大きさ τ（変数ごとに1つ）', 'なし', 'ずれを 0 の方へ縮める。水準が多い・点が少ないときに安定'],
        ['加法カーネル＋交互作用', 'カーネル（変量効果）', 'τ と組み合わせの τ', 'すべての2つの組', '交互作用の有無を τ の大きさで自動で調整'],
      ], '表1　6つの扱い方の違い（詳しくは3・4章）')}
      <div class="callout tip">
        <div class="callout-icon" aria-hidden="true">!</div>
        <div>
          <h3>模擬データで比べた結果（6章）</h3>
          <p>
            質的変数のずれがあると「使わない」は誤差が大きく（主効果だけの場面で {num(rmse('main', 'none'))} nm）、ずれを入れた5つは {num(min(rmse('main', m) for m in modes if m != 'none'))}〜{num(max(rmse('main', m) for m in modes if m != 'none'))} nm でした。
            Scan 方向 × Mark 番号の交互作用もある場面では、交互作用を入れない3つは {num(rmse('interaction', 'basis'))} nm 前後にとどまり、
            「同時推定＋交互作用」（{num(rmse('interaction', 'basis_int'))} nm）と「加法カーネル＋交互作用」（{num(rmse('interaction', 'additive_int'))} nm）だけが下がりました。
            ずれが無い場面では、ずれを入れても誤差の増え方は小さく（{num(rmse('none', 'none'))} → 最大 {num(max(rmse('none', m) for m in modes))} nm）、加法カーネルの方が増えにくい結果でした。
          </p>
        </div>
      </div>"""))
    # 2. 質的変数
    body.append(section("factors", 2, "Factors", SECTIONS[1][1], """
      <p>質的変数は、数の大小ではなく<strong>「同じ水準かどうか」だけに意味がある値</strong>です。このアプリでは次の質的変数を選べます（「2. 面内推定の設定」の「質的変数」。X 成分・Y 成分で別に選べる）。</p>
      <ul class="check-list">
        <li><strong>Scan 方向</strong>：Direction の列、または取り込みで付けた値（1・2）。Scan の向きで計測値がずれるとき。</li>
        <li><strong>Mark 番号</strong>：Shot 内の Mark の番号。Mark の作り（位置・形）ごとに計測値がずれるとき。</li>
        <li><strong>Shot 行の奇偶</strong>：上から数えた Shot の行の奇数・偶数。露光の順番などで行ごとにずれるとき。</li>
        <li><strong>その他の列</strong>：ファイルのその他の列（Chuck など）の値を水準にする。</li>
      </ul>
      <p>
        どの扱い方でも、空間の形（GPR の確率過程）は同じで、違うのは<strong>水準ごとのずれ</strong>の入れ方だけです。学習点に水準が1つしかない質的変数は推定できないので使いません。
        学習点に無い水準（新しい Mark 番号など）の点は、ずれを「全水準の平均」（0）として推定します（どの扱い方でも同じ）。
      </p>"""))
    # 3. 式
    body.append(section("modes", 3, "Formulas", SECTIONS[2][1], concept_svg() + """
      <p>記号：g(r) は空間のカーネル（matern52 など。r は説明変数の距離）、δ<sub>f</sub> は2点の質的変数 f の水準が同じなら 1・違えば 0、c<sub>f</sub> は効果コード（水準の数 − 1 列。和が 0 になる表し方で、最後の水準は全列 −1）。</p>
      <div class="formula-box">
        <p><span>使わない</span><span>:</span><span>平均 = β<sub>0</sub>、 k = σ<sub>f</sub>² g(r)</span></p>
        <p><span>同時推定</span><span>:</span><span>平均 = β<sub>0</sub> + Σ<sub>f</sub> c<sub>f</sub> β<sub>f</sub>、 k = σ<sub>f</sub>² g(r)（β は一般化最小二乗で、ハイパーパラメータと同時に推定）</span></p>
        <p><span>＋交互作用</span><span>:</span><span>上の平均に、2つの質的変数の効果コードの積の列 c<sub>f</sub>·c<sub>h</sub> を足す（すべての2つの組。3つ以上の組は入れない）</span></p>
        <p><span>Backfitting</span><span>:</span><span>① ずれを除いた値 y − Σ c<sub>f</sub>β<sub>f</sub> で GPR のハイパーパラメータを推定 → ② ハイパーパラメータを固定してずれ β を推定 → ずれの変化が 0.001 nm 未満（最大 20 回）になるまでくり返す</span></p>
        <p><span>加法カーネル</span><span>:</span><span>平均 = β<sub>0</sub>、 k = σ<sub>f</sub>² g(r) + Σ<sub>f</sub> τ<sub>f</sub>² δ<sub>f</sub>（τ は周辺尤度で、ほかのハイパーパラメータと同時に推定）</span></p>
        <p><span>＋交互作用</span><span>:</span><span>k に Σ<sub>f&lt;h</sub> τ<sub>fh</sub>² δ<sub>f</sub> δ<sub>h</sub>（2つの水準がどちらも同じなら 1）を足す</span></p>
      </div>
      <p>
        同時推定は、ずれ β を「決まった値」として推定します。加法カーネルは、ずれを「平均 0・分散 τ² の確率変数」とみなし、同じ水準の点どうしの相関として表します。
        その結果、加法カーネルの推定値のずれは、データから見たずれより少し 0 の方へ縮みます（点が少ない水準ほど強く縮む）。τ が 0 に近ければ「ずれは無い」と判断したことになり、
        自動で「使わない」に近い式になります。
      </p>"""))
    # 4. 違い
    body.append(section("differences", 4, "Differences", SECTIONS[3][1], table(
        ['観点', '同時推定（Backfitting）', '同時推定＋交互作用', '加法カーネル', '加法カーネル＋交互作用'], [
            ['ずれの見方', '固定効果（決まった値）', '固定効果', '変量効果（確率変数）', '変量効果'],
            ['推定する数（Scan 2 水準・Mark 4 水準の例）', 'β 1 + 3 = 4 個', '4 + 3 = 7 個', 'τ 2 個', 'τ 3 個'],
            ['水準が多いとき', 'β が水準の数だけ増え、点の少ない水準のずれがぶれる', 'さらに増える（積の列）', 'τ は1つのまま。点の少ない水準は縮んで安定', '同じく安定'],
            ['ずれが無いとき', '0 に近い β を推定（推定のぶれが少し残る）', '列が多いぶん、ぶれが増える', 'τ が小さくなり、使わないに近づく', '同じく近づく'],
            ['ずれの値を読む', 'β がそのまま水準ごとのずれ（Backfitting も同じ）', 'β と組のずれ', 'τ はずれの大きさ（標準偏差）。水準ごとの値は出さない', 'τ と組の τ'],
            ['計算', '速い。Backfitting はくり返すぶん数倍かかる', '速い', 'ハイパーパラメータが τ のぶん増える', 'さらに τ が増える'],
        ], '表2　扱い方ごとの違い') + """
      <p>
        <strong>同時推定と Backfitting の違い</strong>：Backfitting は、空間の形とずれを交互に当てはめ直す方法で、ハイパーパラメータを固定すれば同時推定と同じ解に収束します。
        違いはハイパーパラメータを「ずれを除いた値」で推定し直す点だけで、ふつうは結果がほぼ同じです（6章でも RMSE は小数第3位まで同じ）。TPS・RBF・Kriging・Zernike の
        質的変数はこの Backfitting で入れるので、GPR でも同じ入れ方で比べたいときに使います。
      </p>"""))
    # 5. 条件
    body.append(section("conditions", 5, "Conditions", SECTIONS[4][1], f"""
      <p>答えが分かるように、同梱のサンプル（sample_alignment.csv）の1枚目の Wafer の座標・Scan 方向・Mark 番号だけを使い、計測値を次の式で作りました（実データは使っていません）。</p>
      <div class="formula-box">
        <p><span>計測値</span><span>=</span><span>なめらかな面内の形 + Scan 方向のずれ + Mark 番号のずれ（+ 交互作用）+ 計測のばらつき</span></p>
        <p><span>面内の形</span><span>:</span><span>4(x̃² + ỹ²) − 2x̃ + 3 sin(πx̃) cos(πỹ)　[nm]（x̃・ỹ は座標を Wafer 半径で割った値）</span></p>
        <p><span>Scan 方向</span><span>:</span><span>方向 1 は +{c['scanEffectNm']:g} nm、方向 2 は −{c['scanEffectNm']:g} nm</span></p>
        <p><span>Mark 番号</span><span>:</span><span>{mark_values} nm</span></p>
        <p><span>交互作用</span><span>:</span><span>方向 1 で {inter_values} nm（方向 2 は符号が逆）</span></p>
        <p><span>ばらつき</span><span>:</span><span>標準偏差 {c['noiseNm']:g} nm の正規乱数</span></p>
      </div>
{table(['項目', '値'], [
        ['場面', '、'.join(f'{k + 1}. {escape(l)}' for k, l in enumerate(scenario_labels))],
        ['Wafer', f"Shot {c['nShots']} 個・Mark {c['nMarks']} 個（Mark 番号 {c['nMarkLevels']} 水準、Scan 方向 2 水準）"],
        ['学習点', f"ランダムに選んだ {c['nTrainShots']} Shot の全 Mark（平均 {c['nTrainMean']:.0f} 点）。残りの {c['nTestMean']:.0f} 点を推定"],
        ['くり返し', f"学習する Shot の選び方と計測のばらつきを変えて {c['nRepeats']} 回（乱数の種 {int(c['seed'])}）"],
        ['GPR', f"カーネル {escape(c['kernel'])}、説明変数 X,Y,半径、質的変数 Scan 方向・Mark 番号（アプリの alignest.models.gprFitPredict）"],
        ['評価', '学習しなかった点の推定値と、ばらつきを足す前の本当の値との RMSE'],
      ], '表3　比べた条件')}"""))
    # 6. 誤差
    acc_rows = []
    for m, mode in enumerate(modes):
        row = [escape(labels[m])]
        for s in scenarios:
            item = summary[(s, mode)]
            text = f"{item['rmseMean']:.3f} ± {item['rmseStd']:.3f}"
            row.append(f"<strong>{text}</strong>" if best[s] == mode else text)
        row.append(f"{summary[('main', mode)]['secondsMean'] * 1000:.0f}")
        acc_rows.append(row)
    wins_rows = [[escape(labels[m])] + [str(summary[(s, mode)]["wins"]) for s in scenarios] for m, mode in enumerate(modes)]
    body.append(section("accuracy", 6, "Accuracy", SECTIONS[5][1], accuracy_svg(data) + f"""
{table(['扱い'] + [f'{k + 1}. {l.split("（")[0]} [nm]' for k, l in enumerate(scenario_labels)] + ['1回の時間 [ms]'], acc_rows,
       f"表4　推定誤差（RMSE の平均 ± 標準偏差、{c['nRepeats']} 回）と、場面2での1回の当てはめ・推定の時間（太字は場面ごとの最小）")}
{table(['扱い'] + [f'{k + 1}. {l.split("（")[0]}' for k, l in enumerate(scenario_labels)], wins_rows,
       f"表5　{c['nRepeats']} 回のうち、その扱い方の誤差が6つの中で最も小さかった回数")}
      <ul class="check-list">
        <li><strong>場面1（ずれなし）</strong>：使わないが最も小さく（{num(rmse('none', 'none'))} nm）、加法カーネル（{num(rmse('none', 'additive'))} nm）はほぼ同じ、同時推定（{num(rmse('none', 'basis'))} nm）・＋交互作用（{num(rmse('none', 'basis_int'))} nm）は推定する β のぶれのぶん少し大きくなりました。</li>
        <li><strong>場面2（主効果だけ）</strong>：使わないは {num(rmse('main', 'none'))} nm。ずれを入れた5つはどれも {num(c['noiseNm'], 1)} nm 前後まで下がりました（差は小さい）。</li>
        <li><strong>場面3（交互作用あり）</strong>：交互作用を入れない同時推定・Backfitting・加法カーネルは {num(rmse('interaction', 'basis'))} nm 前後で、組み合わせのずれが残りました。＋交互作用の2つは {num(rmse('interaction', 'basis_int'))}・{num(rmse('interaction', 'additive_int'))} nm まで下がりました。</li>
        <li>同時推定と Backfitting は、どの場面でも RMSE が同じでした（同じ解に収束する。4章）。時間は Backfitting の方が数倍かかります。</li>
      </ul>"""))
    # 7. 推定値
    est_rows = []
    for s_index, s in enumerate(scenarios):
        for mode in modes:
            item = summary[(s, mode)]
            est_rows.append([f"{s_index + 1}", escape(label_of[mode]), num(item["scanEffectMean"]), num(item["tauScanMean"]),
                             num(item["tauMarkMean"]), num(item["tauScanMarkMean"]), num(item["noiseStdMean"])])
    body.append(section("estimates", 7, "Estimates", SECTIONS[6][1], f"""
      <p>
        同時推定・Backfitting の「Scan 方向のずれ」は、効果コードの係数（方向 1 のずれ。本当の値は +{c['scanEffectNm']:g} nm）です。加法カーネルの τ はずれの大きさ（標準偏差）で、
        本当の値は Scan 方向 {c['scanEffectNm']:g} nm、Mark 番号 約 {(sum(v * v for v in c['markValues']) / len(c['markValues'])) ** 0.5:.2f} nm（水準ごとのずれの二乗平均の平方根）です。
        「ばらつき σ」は、計測のばらつきとして推定した値です（本当の値 {c['noiseNm']:g} nm）。
      </p>
{table(['場面', '扱い', 'Scan 方向のずれ [nm]', 'τ Scan [nm]', 'τ Mark [nm]', 'τ Scan×Mark [nm]', 'ばらつき σ [nm]'], est_rows,
       f"表6　推定された値（{c['nRepeats']} 回の平均。— はその扱い方に無い値）")}
      <ul class="check-list">
        <li><strong>使わない</strong>は、ずれを「計測のばらつき」として扱うので、ばらつき σ が本当の値より大きく推定されます（場面2で {num(summary[('main', 'none')]['noiseStdMean'])} nm）。その分、推定値はなめらかになり、ずれは推定値に入りません。</li>
        <li><strong>同時推定</strong>は Scan 方向のずれを {num(summary[('main', 'basis')]['scanEffectMean'])} nm と、本当の値に近く推定しました。値をそのまま読めるのが固定効果の利点です。</li>
        <li><strong>加法カーネル</strong>の τ は、水準が 2〜4 つしかないので、ずれの大きさの推定としては粗くなります（τ は水準の数が多いほど安定）。場面3の「＋交互作用」では τ Scan×Mark が {num(summary[('interaction', 'additive_int')]['tauScanMarkMean'])} nm と大きく、交互作用が無い場面では {num(summary[('main', 'additive_int')]['tauScanMarkMean'])} nm と小さくなり、交互作用の有無を自動で見分けています。</li>
      </ul>"""))
    # 8. 選び方
    body.append(section("choose", 8, "Guide", SECTIONS[7][1], """
      <ol class="numbered-steps">
        <li><div><strong>まず「1. データ読込」の「質的変数の交互作用」で調べる</strong><p>主効果と2つの組の交互作用の分散分析（F・p 値・η²）と目安が出ます。効果がはっきりしない質的変数は選ばない方が、推定のぶれが減ります。</p></div></li>
        <li><div><strong>ずれがある・水準が少ない（Scan 方向・Mark 番号など）</strong><p>同時推定か加法カーネル。ずれの値を読みたい・説明したいなら同時推定、ずれがあるか分からないなら加法カーネル（ずれが無ければ τ が小さくなる）。</p></div></li>
        <li><div><strong>交互作用がある（例：Mark ごとに Scan の向きのずれ方が違う）</strong><p>＋交互作用。点が少ない・組の数が多いときは、加法カーネル＋交互作用の方が安定します（同時推定＋交互作用は推定する数が急に増える）。</p></div></li>
        <li><div><strong>水準が多い（その他の列：Chuck・装置など）</strong><p>加法カーネル。同時推定は水準の数だけ β を推定するので、学習点の少ない水準のずれがぶれます。</p></div></li>
        <li><div><strong>ほかの手法（TPS・RBF・Kriging・Zernike）と同じ入れ方で比べたい</strong><p>Backfitting（同時推定とほぼ同じ結果）。</p></div></li>
        <li><div><strong>迷ったら比べる</strong><p>「質的変数の扱い」は複数チェックでき、扱い方ごとに手法として並べて評価できます（推奨の組み合わせは「使わない・同時推定・加法カーネル」）。</p></div></li>
      </ol>"""))
    # 9. アプリ
    body.append(section("app", 9, "In the app", SECTIONS[8][1], """
      <ul class="check-list">
        <li><strong>質的変数を選ぶ</strong>：「2. 面内推定の設定」→「比べる手法」の左の「質的変数」。X 成分・Y 成分の行で Scan 方向・Mark 番号・Shot 行の奇偶を選び、「その他の列」の一覧で列を選びます（「Y 成分は別に選ぶ」をオフにすると X と同じ）。</li>
        <li><strong>扱い方を選ぶ</strong>：同じ画面の右「確率過程系」→ GPR の「質的変数の扱い」で、6つの扱い方をチェックします（複数なら扱い方ごとに比べる）。</li>
        <li><strong>1つずつ効くか確かめる</strong>：「チェックした質的変数を1つだけ使う手法も比べる」をオンにすると、質的変数を1つだけ使う手法も足して評価します。</li>
        <li><strong>結果を見る</strong>：「3. 結果一覧」の表で手法ごとの誤差を比べます。GPR の τ・長さスケールなどのハイパーパラメータは、結果の Excel の書き出しにも入ります。</li>
      </ul>"""))
    # 10. 再現
    body.append(section("reproduce", 10, "Reproduce", SECTIONS[9][1], """
      <ol class="numbered-steps">
        <li><div><strong>数値を作る（MATLAB）</strong><p>matlab_app フォルダで <code>addpath docs/gpr_factor_modes/_src</code>、<code>make_report_data</code>。_src/report_data.json ができる（乱数の種は固定。数秒）。</p></div></li>
        <li><div><strong>報告書を作る</strong><p>リポジトリの直下で <code>python3 matlab_app/docs/gpr_factor_modes/_src/build_report.py</code>。本文・表・図の数値は report_data.json から入る。</p></div></li>
      </ol>"""))
    # 11. 限界
    body.append(section("limits", 11, "Limits", SECTIONS[10][1], f"""
      <ul class="check-list">
        <li>模擬データ1種類（Wafer 1枚の座標、ずれの大きさは説明のために決めた値）での比較です。実データでは、ずれの大きさ・水準の数・学習点の数で順位が変わります。必ずアプリの評価で確かめてください。</li>
        <li>処理時間は、このパソコン（{escape(data['matlab'])}）での目安です。</li>
        <li>水準が 2〜4 つの質的変数だけで比べました。水準が多い列（その他の列）では、加法カーネルの利点がもっと大きくなる見込みです（この報告書では確かめていません）。</li>
      </ul>"""))

    toc = "\n".join(f'        <li><a href="#{identifier}">{k + 1}. {escape(title)}</a></li>' for k, (identifier, title) in enumerate(SECTIONS))
    return PAGE.format(toc=toc, body="".join(body), updated=UPDATED, n_repeats=c["nRepeats"])


PAGE = """<!doctype html>
<html lang="ja">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <meta name="description" content="LUCAS の GPR の質的変数の扱い方（使わない・同時推定・Backfitting・交互作用・加法カーネル）の違いを、式と模擬データの比較でまとめた報告書。">
  <title>GPR の質的変数の扱い方の違い</title>
  <link rel="icon" href="data:,">
  <link rel="stylesheet" href="procedure-guide.css">
  <style>
    .report-figure {{ margin: 16px 0 22px; }}
    .report-figure img, .report-figure svg {{ display: block; width: 100%; max-width: 1000px; height: auto;
      border: 1px solid var(--color-slate-200); border-radius: var(--radius-medium-px); background: #fff; }}
    .report-figure figcaption {{ margin-top: 6px; color: var(--color-slate-600); font-size: 0.8rem; }}
    table caption {{ caption-side: top; text-align: left; padding: 6px 0; color: var(--color-slate-600); font-size: 0.8rem; }}
    td {{ font-variant-numeric: tabular-nums; }}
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
      <p class="sidebar-subtitle">GPR の質的変数の扱い方</p>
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
        <p class="eyebrow">Report · 2. 面内推定の設定</p>
        <h1>GPR の質的変数の扱い方の違い<br><span>使わない・同時推定・Backfitting・交互作用・加法カーネル</span></h1>
        <p class="hero-lead">
          「2. 面内推定の設定」の GPR の「質的変数の扱い」で選べる6つの扱い方について、式の違い・向いている場面を整理し、
          答えの分かる模擬データで推定の誤差を比べました。
        </p>
        <div class="hero-badges" aria-label="文書情報">
          <span>データ: 模擬（サンプルの座標から作成）</span>
          <span>くり返し: {n_repeats} 回</span>
          <span>更新日: {updated}</span>
        </div>
      </div>
    </header>
{body}
    <footer class="page-footer">
      <p>LUCAS · GPR の質的変数の扱い方の違い · matlab_app/docs/gpr_factor_modes</p>
      <p>更新日: {updated} · 版: 1.0</p>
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
