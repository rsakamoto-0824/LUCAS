# LUCASの初期設計メモ

旧リポジトリの design.md から、MATLABアプリに関する節を収録しました。記述とチェック状態は当時のものです。 [旧リポジトリの原文](https://github.com/rsakamoto-0824/alignment-estimation-benchmark/blob/6637c1c0daeae72e6a7018c5dd80277c9be3f155/design.md)

## 実データ検証ツール（MATLAB アプリ、2026-10-17）

ユーザーの依頼「実データでも検証したい。Excel のデータをアプリに入力し、UI で設定して、結果を画面で確認する MATLAB のアプリ。
スタンドアローンで GUI 必須、動作環境は Windows、この端末でも動作テスト」を受けて `matlab_app/` に作った。

### 決めたこと

| 項目 | 内容 | 理由 |
| --- | --- | --- |
| 入力の形 | Overlay 計測ルールのアライメント計測テーブル（Wafer〜StsY の14項目）。名前が違えば画面で対応づける | 共通ルールの標準。社内の書き出しの列名が違っても使えるように |
| 前処理 | Sts = 0 だけ使う、重複は平均、r < 150 mm、DateTime が違えば別の計測 | Overlay 計測ルールの前処理 |
| 評価の方法 | 学習 Shot の計測値で推定し、学習しなかった Shot の計測値と比べる（ホールドアウト） | 実データには真の値が無い。計測ノイズを含むので模擬データより誤差は大きく出る（I-006 の答え） |
| 学習 Shot | 制約付き I 最適（前回と同じ）・制約つきランダム（くり返し）・手動（shotNo の並び） | 前回の評価と同じ条件で比べられ、実際に使っている Shot の組も試せるように |
| 手法 | Python 版の全系統・全設定を選べる。初期設定は各系統の代表9手法 | 前回の結論を実データで確かめるため |
| 計算 | Python 版を MATLAB 本体だけで動くように移した（最適化は上下限つき L-BFGS を自作） | 会社の PC にある Toolbox が分からないため。スタンドアローン版にも Toolbox の追加ライセンスが要らない |
| 画面 | uifigure（プログラムで作る。App Designer の .mlapp は差分を見られないので使わない） | 変更履歴をテキストで追えるように。MATLAB Compiler でそのまま exe にできる |
| 文字の大きさ | 画面の文字は 16 px、グラフの目盛りは 13 px | UI 作成ルール（本文 16 px 以上） |

### Python 版との違い（結果がわずかに変わりうる点）

- GPR・GAM の最適化：SciPy の L-BFGS-B の代わりに、上下限に張り付いた変数を固定して残りを L-BFGS で動かす簡略版。
  照合では到達した尤度・REML 基準は同じ（差は丸め誤差〜2e−4）。
- Kriging のバリオグラムの当てはめ（2026-12-03 に変更）：PyKrige 1.7.3 と同じ点別予測にするため、SciPy の least_squares
  （信頼領域反射法・soft_l1・前進差分・ftol = xtol = gtol = 1e-8）を MATLAB に移した `alignest.optim.leastSquaresTrf` で、
  PyKrige と同じ1つの初期値から解く。以前は初期値を複数試して損失の最も小さい解を選んでいたが、PyKrige と別の局所解
  （べき指数が上限の 1.999 など）を選び、真値の RMSE が悪くなる例があった（20 Shot・XYR・power の Universal で 6.50 nm、PyKrige 2.82 nm）。
  Universal の経験バリオグラムも PyKrige と同じく計測値そのもので求める（以前はドリフトを除いた残差）。連立方程式も PyKrige と同じ形・
  通常の逆行列で解き、条件がとても悪いとき（逆条件数 < 1e-10）だけナゲットに γ の最大値の 1e-6 倍を足す（以前は常に足していた）。
  照合は `matlab_app/tests/TestPyKrigeReference.m`（基準値は `tests/reference/make_pykrige_reference.py`）。
- 制約付き I 最適：交換法の初期配置の数の初期値を 30 → 10 にした（計算時間のため。画面で変えられる）。基準値の差は ±0.2% 以内。
- 質的変数の水準は、学習点にある水準から決める（Python 版は全水準を固定）。学習点に無い Mark 番号の評価点は効果 0（平均）とする。

### 入力単位・Shot 行奇偶の追加（2026-10-20）

- `settings.data.coordinateUnits` は Xmm・Ymm・markXmm・markYmm・Radius ごとの入力単位（m/mm/um/nm、既定 mm）。`prepareData` で mm に変換してから半径照合・除外と重複処理を行う。入力値の二重変換を避けるため、再読み込みは常に元の `RawTable` から行う。
- Shot 行は、Wafer×DateTime ごとに有効な座標のある入力行の Shot 中心 Y を小数点以下3桁で丸め、大きい順に番号を付ける。半径除外前に決める。`shots.row` / `marks.shotRow` に行番号、`shots.rowParity` / `marks.shotRowParity` に奇数=1・偶数=2を持つ。入力にない行は補間しない。
- `settings.factors.shotRowParity`（既定 false）で GPR・GAM への追加を選ぶ。GPR は既存の8モードを使い、混合では行奇偶を固定効果にする。交互作用は有効な質的変数の全ペア。固定効果の一次従属列を学習点で除き、評価点にも同じ列選択を適用する。
- UI は列対応表に入力単位、評価設定に行奇偶のチェックを追加。列対応・単位・有効半径が変わったら準備済みデータと結果を無効化して再読み込みを求める。設定JSONには両方の設定を保存し、既存JSONの欠落項目は初期値で補う。

### RBF・空間モデルの Backfitting（2026-10-21）

- Gaussian RBF `exp(-r²/(2ℓ²))` に1次多項式を付け、TPS と共通の直交補空間で平滑化を解く。ℓ と λ は学習データの GCV だけで選ぶ。`RBF_gaussian_XY/XYR/XYRT` は質的変数なし。学習点で一次従属な多項式列は評価点でも同じ列を除く。
- TPS は `factorModes`、Kriging は `ordinaryFactorModes` / `universalFactorModes` に `none` / `backfit` または両方を指定できる。従来の ID は維持し、Backfitting の ID だけ `_backfit` を付ける。既存JSONや構造体には新項目を補い、推奨9手法は維持する。
- 固定効果の中心化した設計行列を C、空間モデルの学習点平滑化行列を S とする。外側は残差 `y-Cβ` から TPS の λ または Kriging のバリオグラムを更新。固定 S での内側の交互反復の収束値 `Cᵀ(I-S)C β = Cᵀ(I-S)y` を最小ノルムで解く。
- `B = pinv(Cᵀ(I-S)C) Cᵀ(I-S)` として、合成平滑化行列は `H = S + (I-S)CB`。有効自由度は `trace(H)`（最終パラメータ選択の不確実性は含めない）。Kriging はナゲットを測定誤差として扱い、学習点で厳密補間する重みを Backfitting に使わない。
- 収束は質的効果と学習点予測の RMS 変化の両方で判定し、上限到達時は `converged=false` とログに記録する。分類が学習点で1水準しかない場合は推定せず、重複する固定効果列は除く。検証は別の連立方程式・明示的交互反復・既存Python参照値・評価データを変更しても予測が変わらないことを使う。

### 入力レコードの選択除外（2026-10-21）

- `settings.data.excludeZeroMeasurements` は `measX == 0 && measY == 0`、`excludeUnmeasuredRecords` は `StsX == -1 || StsY == -1` の入力行全体を除外する。別々のチェック欄とし、既定値は両方 false。オフでも従来の軸ごとの `Sts == 0` 判定は維持する。
- `prepareData` は元の入力値で判定し、座標・半径の条件を満たす行から該当行を除いてから重複を平均する。条件ごとの該当件数と重複を除いた合計件数を記録する。Sts 列が対応づけられていない場合はその列を除外判定に使わず通知する。Shot 行奇偶は元の入力座標で決める。
- 除外条件を変更した場合は準備済みデータと結果を無効化し、元の入力からの再読み込みを求める。設定JSON・結果Excelに条件を保存し、従来の設定の欠落項目は false で補う。
