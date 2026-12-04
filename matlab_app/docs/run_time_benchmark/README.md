# 評価の時間の目安の測定（run_time_benchmark）

「2. 面内推定の設定」「3. 評価の実行」に出す評価の時間の目安（`alignest.estimateRunSeconds`）のもとになる値を、PC で測って作ります。
2026-12-04 に開発用の Mac（Apple M1・MATLAB R2022b）で測った値が `+alignest/runTimeModel.m` に入っています。

## 目安の求め方

- **推定の時間**：条件（Wafer × 学習パターン × 手法 の1つ）ごとに、手法の種類（`alignest.methodTimeClass`：系統・カーネルなど・質的変数の扱い。説明変数の組と ν・λ の値は区別しない）の
  **係数 × (学習に使う Mark の数)<sup>指数</sup>** と、推定のほかの手間（指標の計算・Overlay 補正・表にまとめるなど。1 条件あたり `overheadSecondsPerRun`）を足す。
  学習に使う Mark の数は Wafer・学習パターンごとの見込み（`alignest.planTrainingMarkCount`）。
  測っていない種類（GAM のほかのカーネルなど）は、同じ系統・同じ質的変数の扱いの種類の係数・指数の中央値を使う。
- **学習パターンを作る時間**：交換法（I 最適・D 最適）の 初期配置 1 つ・学習 Shot（Mark）1 つあたりの秒数（`secondsPerShotStart`・`secondsPerMarkStart`）× 学習 Shot（Mark）数 × 初期配置の数 × 候補の数の比（`alignest.planSecondsGuide`・`exchangeSecondsGuide`）。
- 評価中の「残り」は、これまでどおり実際にかかった時間から出す（目安のモデルは使わない）。

## 測り方（`_src/benchmark_run_times.m`）

- データは `sample_data/sample_alignment.csv` の 1 枚目の Wafer（99 Shot・396 Mark）。
- 手法は「すべて選ぶ」の説明変数 X,Y,半径の手法に、GAM のガウス過程の形状関数・質的変数なし、TPS の平滑化（GCV・なし・固定の λ）を足した 129 手法。
- 学習 Shot は 10・25・50（学習 Mark 40・100・200）を乱数で選び（種は固定）、残りの Shot の Mark を推定する。手法ごとに 1 回空で動かしてから測り、0.5 秒より速い手法は 3 回の中央値。
- 種類ごとに log(時間) = log(係数) + 指数 × log(Mark の数) を最小二乗で当てはめる（指数は 0〜3）。
- 学習パターン：I 最適・D 最適の学習 Shot 10・20・40、Mark 単位の I 最適の 1 Shot あたり 1・2 点（初期配置 3）。
- 推定のほかの手間：推奨の組み合わせ・I 最適 13 通り・5 Wafer の評価で、(全体 − 推定の時間の和 − 学習パターンの時間の和) / 条件の数。

測り直すとき（約 30 分。会社の PC の目安に合わせたいときは、その PC の MATLAB で実行する）：

```matlab
cd docs/run_time_benchmark/_src
benchmark_run_times()        % run_times_raw.csv・run_times_fit.csv・plan_times_raw.csv と +alignest/runTimeModel.m を書き直す
check_run_estimates()        % 目安と実際の時間を比べて estimate_check.csv に書く
```

`benchmark_run_times(reuseRaw=true)` は、測った時間（run_times_raw.csv）を読んで当てはめと学習パターン・手間の測定だけをやり直します。

## 目安と実際の時間（2026-12-04、Apple M1・MATLAB R2022b、サンプルデータ 5 Wafer）

| 条件 | 条件の数 | 実際 [秒] | 目安 [秒]（実際の何倍） | 以前の目安 [秒]（1 条件 2 秒。実際の何倍） |
| --- | ---: | ---: | ---: | ---: |
| 初期設定（GPR 加法カーネル・I 最適 13 通り） | 65 | 18.2 | 19.4（1.07 倍） | 144（7.9 倍） |
| 推奨の組み合わせ・I 最適 10/20/40 | 75 | 3.8 | 3.3（0.86 倍） | 152（40 倍） |
| GPR 9 種類・Kriging・TPS・Zernike・I 最適とランダム | 1430 | 189 | 169（0.90 倍） | 4181（22 倍） |
| 推奨の組み合わせ・Mark 単位の I 最適 1/2 点 | 50 | 16.6 | 13.2（0.79 倍） | 112（6.7 倍） |

同じ PC では実際の 0.8〜1.1 倍に収まった（以前の目安は 7〜40 倍の見積もりすぎ）。Mark 単位の交換法は Mark の数で時間の伸び方が大きく（1 点/Shot と 2 点/Shot で 1 点あたりの秒数が約 2.7 倍）、中央の値を使うので少なめに出やすい。

## ファイル

| ファイル | 中身 |
| --- | --- |
| `_src/benchmark_run_times.m` | 測ってモデルを作る |
| `_src/check_run_estimates.m` | 目安と実際の時間を比べる |
| `run_times_raw.csv` | 手法 × 学習 Shot 数ごとの推定の時間 [秒] |
| `run_times_fit.csv` | 手法の種類ごとの係数・指数 |
| `plan_times_raw.csv` | 学習パターンを作る時間と、初期配置 1 つ・1 点あたりの秒数 |
| `estimate_check.csv` | 目安と実際の時間の比較 |
