function exportResults(results, filePath, sourceFile, overallMetrics, rankingMetrics)
%EXPORTRESULTS 評価結果を Excel ファイル（.xlsx）に書き出す。Excel 本体は不要。
%   シート：説明／集計（XY の RMSE・MAE・R²、X・Y の RMSE、平均値・中央値に対する改善率の、Wafer の 平均・中央値・
%   ワースト値・95%値。1行 = 指標 × 集計 × 手法、列 = 学習パターンの列。Excel のフィルターで指標・集計を選べる）／
%   Waferごと／Waferのベスト・ワースト（手法 × 学習パターンの列 × 指標ごとの、最も良い・平均に近い・最も悪い Wafer と
%   総合。alignest.waferRanking。総合は overallMetrics の順位の平均。省略すると waferRanking の既定の指標）／
%   学習パターン（Wafer × 学習パターンごとの学習 Shot・I 基準・D 基準など）／
%   処理時間（処理時間を記録したときだけ。手法 × 学習パターンの列ごとの 1 枚あたりの秒数）／
%   設定（評価の設定。「結果を読み込む」で読み戻すためのもの。JSON を1行ずつ）
%   読みやすさのため、手法の識別子（内部の名前）は読み戻しに使う「Waferごと」の最後の列だけに書き、はい・いいえの値は
%   「はい」「いいえ」で書く（alignest.importResults は以前の版のシート・見出しも読める）。
%   同じ名前のファイルがあれば置き換える（Excel で開いているときは書き出せない）。
arguments
    results struct
    filePath (1, 1) string
    sourceFile (1, 1) string = ""
    overallMetrics (1, :) string = missing
    rankingMetrics (1, :) string = strings(1, 0)   % Waferのベスト・ワーストで比べる指標（空ならすべて。通常版は R² だけ）
end
[~, ~, extension] = fileparts(filePath);
if ~strcmpi(extension, ".xlsx")
    error('alignest:exportType', '書き出し先は .xlsx にしてください: %s', filePath);
end
if isfile(filePath)
    try
        delete(filePath);
    catch err
        error('alignest:exportLocked', '「%s」を置き換えられません（Excel で開いていないか確かめてください）。理由: %s', ...
            filePath, err.message);
    end
end
sheets = alignest.resultSheets(results, sourceFile, overallMetrics, rankingMetrics);
for k = 1:numel(sheets)
    writetable(sheets(k).table, filePath, 'Sheet', sheets(k).name);
end
end
