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

## 開発

- MATLABのテストは `matlab_app/tests` で `runAllTests` を実行します。
- サンプルやPython照合用の基準値を再生成する場合は、Python環境に `requirements.txt` の依存パッケージを入れます。手順は [サンプルの生成スクリプト](matlab_app/sample_data/make_sample_data.py) と [照合用の生成スクリプト](matlab_app/tests/reference/make_python_reference.py) にあります。
- Pro版でDBを使用する場合は、アプリの設定からJDBC接続を入力します。入力したパスワードはアプリの実行中だけメモリに保持します。[DB接続の手順](matlab_app/README.md#db-からの読み込みpro-版)

## 開発履歴

旧GitHubからアプリのGit履歴とブランチを引き継いでいます。旧PRの本文、コミットIDの対応表、初期の設計メモと課題一覧は [移行記録](docs/migration/README.md) にあります。
