# GitHubでのプルリクエスト記録

旧リポジトリでマージされたLUCAS関連の4件を収録しています。番号、本文、日時は旧リポジトリの記録です。日時は日本時間です。

## #3 実データ検証ツール（MATLAB アプリ、画面つき・スタンドアローン版を作れる）

- 作成 2026-10-17 20:58、マージ 2026-10-17 21:08

- 作成者 `rsakamoto-0824`

- ブランチ `feature/matlab-real-data-app` → `main`

- 変更の先頭コミット `c2fd213` → `68d70b4`

- [GitHub上の元のPR #3](https://github.com/rsakamoto-0824/alignment-estimation-benchmark/pull/3)



#### 概要

模擬データでの手法比較を **実データ（Excel）** で確かめるための、画面つきの MATLAB アプリを `matlab_app/` に追加します。
Excel の計測データを読み込み、画面で比べ方を決めて実行し、結果を画面で確認・Excel に書き出します。

#### 画面（5つのタブ）

| タブ | 内容 |
| --- | --- |
| 1. データの読み込み | Excel／CSV を選び、列の対応（標準の項目名なら自動）を確かめて読み込む。読み込み結果と計測値の図 |
| 2. 評価の設定 | 学習 Shot の選び方（制約付き I 最適・制約つきランダム・手動）と Shot 数、比べる手法（推奨の組み合わせ／すべて） |
| 3. 実行 | 進み具合・残り時間・途中で止める。記録 |
| 4. 結果一覧 | 表（手法 × 学習パターン、各列の最良に ★）・グラフ・基準の手法との比較。Excel に書き出す |
| 5. Wafer ごとのマップ | 計測値・推定値・残差（矢印または色）、学習 Shot、指標 |

#### 決めたこと

- 入力は Overlay 計測ルールのアライメント計測テーブル（Wafer〜StsY）。前処理もルールどおり（Sts = 0 だけ、重複は平均、r < 150 mm、DateTime が違えば別の計測）
- 評価は、学習しなかった Shot の **計測値** と比べる（実データには真の値が無いため。ノイズを含むので模擬データより誤差は大きく出る）
- 計算は Python 版（`src/`）を **MATLAB 本体だけ** で動くように移した（Toolbox 不要。`requiredFilesAndProducts` で MATLAB だけと確認）
- 画面は uifigure をコードで作る（.mlapp は差分を見られないため）。文字は 16 px

#### 確認したこと

- 自動テスト 29 件すべて成功（MATLAB R2022b、このMac）
  - Python 版との照合 8 件：GPR（固定）・TPS・XY5・RT・指標は丸め誤差で一致。GPR（最適化あり）84件は尤度差の中央値 3e−11。Kriging 96件は同じかより良い当てはめ。GAM の推定値の差は最大 0.004 nm。I 最適の基準値は ±0.2% 以内
  - 読み込み・前処理 9 件、評価・集計・書き出し・設定 9 件、画面の流れ 3 件
- 画面を実際に開き、5つのタブの表示を画面キャプチャで確認（このMacの 1440×900 の画面に収まる大きさ）
- 計算時間：約150 Shot の Wafer で1回の推定 0.01〜0.08 秒、推奨の組み合わせ × 7 Shot 数 × 25枚で約2〜3分（見込み）
- Python のテスト 46 件も成功（既存の計算は変えていない）

#### 未確認

- **スタンドアローン版（.exe）の作成と動作**：この Mac には MATLAB Compiler が無い。Windows の Compiler 入り PC で `build/buildStandaloneApp.m` を実行して確認する（issues I-040）
- サンプルの Excel を Microsoft Excel で開く確認（LibreOffice で読めて CSV と一致することは確認）
- 実データでの動作（I-042）

🤖 Generated with [Claude Code](https://claude.com/claude-code)

## #4 Windows 手順書（HTML）の追加と、画面・exe 作成の小さな改善

- 作成 2026-10-17 21:39、マージ 2026-10-17 21:46

- 作成者 `rsakamoto-0824`

- ブランチ `feature/windows-guide` → `main`

- 変更の先頭コミット `0279d88` → `b85d00b`

- [GitHub上の元のPR #4](https://github.com/rsakamoto-0824/alignment-estimation-benchmark/pull/4)



#### 概要

検証ツール（`matlab_app/`）を会社の Windows PC で使うための手順書を HTML で追加します。
ブラウザで `matlab_app/docs/windows_guide/windows_guide.html` を開いて読みます（CSS・JS・画像が同じフォルダにあるので、フォルダごと扱います）。

#### 手順書の内容（11章）

1. 目的と対象（使い方 A：MATLAB の中／B：exe を作る／C：exe を使う）
2. 作業前の確認（MATLAB の版、MATLAB Compiler の確認コマンド、Runtime、置き場所、実データの扱い）
3. 全体の流れ
4. フォルダを置く（GitHub の ZIP から `C:\work\matlab_app` へ）
5. MATLAB で使う（起動、テスト 29 件）
6. exe を作る（3つの配り方：exe だけ／ネットから Runtime／Runtime 入りインストーラー）
7. exe を配る・使う（インストーラー、MATLAB Runtime、Windows の警告）
8. 画面の使い方（5つのタブ、画面の画像7枚）
9. 読み込むデータの形（標準の項目と前処理）
10. 完了確認（チェックリスト）
11. 困ったとき（10項目）

作り方は手順書テンプレート（`~/.codex/templates/html-procedure-guide`）を使用。左に目次、右下にトップへ戻るボタン、狭い画面では目次を折りたたみます。

#### あわせて変えたこと

| ファイル | 変更 |
| --- | --- |
| `AlignmentEstimationApp.m` | 読み込んだファイルは **ファイル名だけ** を表示し、フォルダはマウスを重ねたときに出す（長いパスが切れて読めず、ユーザー名も写るため）。読み込む前は空の図の枠を出さない |
| `build/buildStandaloneApp.m` | `runtimeDelivery="installer"` で MATLAB Runtime 入りのインストーラーを作れるようにした（社外に出られない PC 用） |
| `docs/windows_guide/procedure-guide.js` | テンプレートの目次の強調表示が、画面より長い章（8章）で働かなかったので直した（この手順書のコピーだけ。テンプレート本体は変えていない） |
| `README.md`・`matlab_app/README.md` | 手順書へのリンク |

#### 確認したこと

- ブラウザ（ローカルの HTTP サーバー）で表示：画像7枚の読み込み、コンソールのエラーなし、目次の移動と強調表示、トップへ戻るボタン、幅 375 px で横にはみ出さないこと・目次の開閉（Esc で閉じる）
- 画面の画像は、このMacでアプリを実際に動かして撮影（サンプルデータ、ユーザー名やフォルダのパスは写っていない）
- MATLAB の自動テスト 29 件すべて成功（画面の変更後）

#### 未確認

- Windows 上での手順そのもの（exe の作成・インストーラー・Runtime）。手順書の記載は MATLAB Compiler の仕様と作成スクリプトに基づく
- 手順書を Windows の Edge で開いたときの見た目（Mac のブラウザで確認）

🤖 Generated with [Claude Code](https://claude.com/claude-code)

## #5 管理者向け画面編集手順書を追加（HTML・スクリーンショット）

- 作成 2026-10-27 08:09、マージ 2026-10-29 10:33

- 作成者 `rsakamoto-0824`

- ブランチ `docs/matlab-ui-editing-guide` → `main`

- 変更の先頭コミット `3199769` → `c520302`

- [GitHub上の元のPR #5](https://github.com/rsakamoto-0824/alignment-estimation-benchmark/pull/5)



MATLABアプリの画面を保守する管理者向けに、13章・実画面8枚のHTML手順書を追加します。文字・グリッド配置・説明行の変更、設定とコールバックの接続、再起動確認、Windows版の再作成・復元を、ソースの編集箇所と対応させて説明します。

画像・CSS・JavaScriptを内包した単独HTMLと、保守用の相対参照版・生成元・検証記録を収録し、MATLABアプリのREADMEから案内します。対象ソースはa8eb43aです。アプリ本体の計算処理は変更していません。

確認内容：

- MATLAB R2022bで画面を生成し、同梱の合成CSVによる小規模評価5件でエラー0。
- 説明用コピーでボタン名、7行のグリッド、追加説明文の存在を確認。
- PC幅で目次移動、画像拡大、Esc、コードコピー、トラブル対処の展開、上部への移動を確認。コンソールエラー0。
- HTML内の参照・画像形式・ハッシュ、生成用Pythonの構文、差分の空白を確認。

アプリ画像はMac版MATLAB、ソース編集画像はCotEditorです。Windowsのエディター実機撮影・exe作成と、既存テスト全件の再実行は実施していません。

## #6 LUCASの正式名称と機能紹介画像をREADMEに追加

- 作成 2026-11-07 19:45、マージ 2026-11-07 19:56

- 作成者 `rsakamoto-0824`

- ブランチ `docs/lucas-name-and-infographic` → `main`

- 変更の先頭コミット `8f18333` → `43c75bd`

- [GitHub上の元のPR #6](https://github.com/rsakamoto-0824/alignment-estimation-benchmark/pull/6)



MATLABアプリの正式名称「Lithography Utilities for Correction Analysis and Sampling Optimization」と略称「LUCAS（ルーカス）」を、リポジトリ直下とmatlab_appのREADMEに追記し、最新版の機能紹介画像を掲載します。画像はSDF入出力、Wafer上のShot配置、Shot内のMark配置の最適化を紹介しています。

アプリ画面の表示名、実行ファイル名、起動コマンド、および既存のREADME見出しは維持します。今回の変更はREADME 2ファイルと画像1ファイルのみです。

確認済み：READMEからの画像参照、PNGの読み込みと寸法（1672 × 941）、git diff --check。既存の無関係な変更はコミットに含めていません。
