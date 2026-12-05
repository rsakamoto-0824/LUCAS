# LUCAS（ルーカス）

**Lithography Utilities for Correction Analysis and Sampling Optimization**

アライメント計測データを読み込み、Wafer面内の推定、補正の評価、計測するShotやMarkの配置の比較を行うMATLABアプリです。

## 起動

MATLABで同梱の `matlab_app` フォルダを開き、コマンドウィンドウで実行します。MATLAB R2022bで動作確認済みです。

| 版 | コマンド |
| --- | --- |
| 通常版 | `runAlignmentEstimationAppStandard` |
| Pro版 | `runAlignmentEstimationApp` |

同梱の模擬データは `matlab_app/sample_data/` にあります。Windows用の実行ファイルを作るにはMATLAB Compilerが必要です。[アプリの使い方と仕様](matlab_app/README.md) [Windows手順書](matlab_app/docs/windows_guide/windows_guide.html)

## データベースからの読み込み（Windows）

通常版・Pro版ともに、Windowsでデータベースに接続できます。接続先に対応した64ビットODBCドライバーが必要です。スタンドアローン版を実行する場合はMATLAB Runtimeも用意します。

1. Windowsの「ODBC データ ソース（64 ビット）」で接続先のデータソース名（DSN）を登録します。ODBC接続文字列を使う場合は、この登録を省略できます。
2. アプリの「設定」→「DB の接続…」でDSNまたは接続文字列を入力します。「接続を試す」で確認し、「保存して閉じる」を押します。
3. 「1. データ読込」の「DB（SQL）」を選び、SQLを実行して計測データを読み込みます。

パスワード欄の入力はアプリの実行中だけ保持します。[DB接続の詳しい手順](matlab_app/README.md#db-からの読み込み通常版pro-版)

## 開発

- MATLABのテストは `matlab_app/tests` で `runAllTests` を実行します。
- サンプルやPython照合用の基準値を再生成する場合は、Python環境に `requirements.txt` の依存パッケージを入れます。手順は [サンプルの生成スクリプト](matlab_app/sample_data/make_sample_data.py) と [照合用の生成スクリプト](matlab_app/tests/reference/make_python_reference.py) にあります。

## 開発履歴

旧GitHubからアプリのGit履歴とブランチを引き継いでいます。旧PRの本文、コミットIDの対応表、初期の設計メモと課題一覧は [移行記録](docs/migration/README.md) にあります。
