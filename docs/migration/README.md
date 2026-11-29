# LUCASの移行記録

LUCASは旧リポジトリの `matlab_app/` で開発されていました。旧GitHubの `main`（`6637c1c`）と、初回登録前のローカルコミット（`23bf3fa`）を起点に独立したリポジトリにしました。[旧リポジトリ](https://github.com/rsakamoto-0824/alignment-estimation-benchmark)

- `matlab_app/` を変更した履歴と、そこへつながるマージの履歴を保存しました。抽出時点の履歴は126コミットです。
- 旧GitHubの26ブランチを `archive/` 配下に保存しました。`archive/main` は移行時点の旧 `main` です。
- 対象フォルダを抽出し、個人メールアドレスをGitHubの非公開用アドレスに置き換えたため、コミットIDが変わりました。[コミットIDの対応表](commit-map.tsv)
- 過去のPR本文と日時、元のリンクを保存しました。旧リポジトリに独立したGitHub Issue、リリース、タグはありませんでした。[旧PR 4件](pull-requests.md)
- 旧リポジトリ直下の設計メモと課題一覧から、MATLABアプリに関する節を保存しました。[初期設計メモ](design-notes.md) [課題・確認事項](open-items.md)
- サンプルとPython比較用の基準値を作るため、旧 `main` のPython実装と設定のうち必要なファイルを取り込みました。MATLABでの起動と同梱データの使用にPythonは不要です。

初回登録にはHome画面、折りたたみ、データ入力の改善を含みます。撮り直した画面画像を使った機能仕様書・画面遷移図・詳細設計書のPowerPoint再生成は残っています。
