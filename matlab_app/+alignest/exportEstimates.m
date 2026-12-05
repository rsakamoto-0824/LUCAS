function exportEstimates(estimates, analysis, filePath, notes, options)
%EXPORTESTIMATES 推定値（Mark ごとの計測値・推定値・残差）と残差の検定結果を Excel ファイル（.xlsx）に書き出す。
%   推定値の表に学習データの行（role が「学習」…。alignest.collectEstimates の includeTraining）があれば、その推定値・
%   残差は空欄で書き出す。
%   alignest.exportEstimates(estimates, analysis, filePath, notes)
%   estimates は alignest.collectEstimates、analysis は alignest.residualAnalysis の結果。
%   notes は「説明」シートに書く [項目, 内容] の文字列（2列）。
%   シート：説明／推定値／残差の検定（上に正規性検定、その下に質的変数の ANOVA。1行 = 手法 × 学習パターン × 軸
%   （× 質的変数））／Overlay残差（options.overlayPoints を渡したとき）。手法の識別子（内部の名前）は読み戻し
%   （alignest.importEstimates）に使う「推定値」の最後の列だけに書く。
%   options.unit は推定した値の単位（説明と「残差の検定」の見出しに書く。1変数で空欄なら単位を書かない）。
%   「推定値」シートの見出し（計測値X[nm] など）は読み戻しに使う固定の名前なので、単位にかかわらず変えない。
%   options.evaluationId は評価ID（説明の先頭に書く。読み込むとき、画面の結果と同じ評価か確かめる。Issue #15）。
%   同じ名前のファイルは置き換える（Excel で開いているときは書き出せない）。
arguments
    estimates table
    analysis struct
    filePath (1, 1) string
    notes (:, 2) string = strings(0, 2)
    options.overlayPoints table = table()
    options.unit (1, 1) string = "nm"
    options.evaluationId (1, 1) string = ""
end
EXCEL_MAX_DATA_ROWS = 1048575;  % Excel の最大行数 1,048,576 から見出しの1行を除いた数
[~, ~, extension] = fileparts(filePath);
if ~strcmpi(extension, ".xlsx")
    error('alignest:exportType', '書き出し先は .xlsx にしてください: %s', filePath);
end
if max(height(estimates), height(options.overlayPoints)) > EXCEL_MAX_DATA_ROWS
    error('alignest:tooManyRows', '推定値が %d 行あり、Excel の上限（%d 行）を超えます。範囲を絞ってください。', ...
        max(height(estimates), height(options.overlayPoints)), EXCEL_MAX_DATA_ROWS);
end
replaceFile(filePath);

isEvaluation = true(height(estimates), 1);
if any(string(estimates.Properties.VariableNames) == "role")
    isEvaluation = estimates.role == "評価";
end
items = ["評価ID"; "作成日時"; "評価点の数"; "学習データの行の数"; "残差"; "正規性検定（残差の検定）"; "ANOVA（残差の検定）"; ...
    "Overlay残差"; notes(:, 1)];
values = [options.evaluationId; string(datetime('now', 'Format', 'yyyy/MM/dd HH:mm:ss')); string(nnz(isEvaluation)); ...
    string(nnz(~isEvaluation)); ...
    "残差 = 計測値 − 推定値" + alignest.unitSuffix(options.unit) + "。評価点は学習しなかった Shot の有効な Mark。「区分」が学習の行（学習 Shot の有効な Mark。" + ...
    "異常値として学習から除いた Mark も含む）は推定値・残差が空欄。その軸が無効な点も空欄。"; ...
    "手法 × 学習パターン × 軸ごとに、選んだ Wafer の評価点をまとめて検定。p 値が 0.05 より小さいと正規分布から外れていると判断（判定は Shapiro–Wilk、5000 点を超えるときは Anderson–Darling）。点数が多いと小さなずれでも p 値が小さくなる。"; ...
    "残差の平均が質的変数の水準で違うかの F 検定。一元配置はその変数だけで分けた検定、調整はほかの質的変数も入れた主効果モデル（交互作用なし、Type II）での検定。"; ...
    overlayNote(height(options.overlayPoints)); notes(:, 2)];
writetable(table(items, values, 'VariableNames', ["項目", "内容"]), filePath, 'Sheet', '説明');

points = estimates;
if any(string(points.Properties.VariableNames) == "markIndex")
    points = removevars(points, "markIndex");
end
[internal, headers] = alignest.estimateColumnNames("points");
names = string(points.Properties.VariableNames);
[found, position] = ismember(names, internal);
names(found) = headers(position(found));  % 質的変数に選んだその他の列（質的変数:<列名>）はそのまま
points.Properties.VariableNames = cellstr(names);
if any(names == "手法の識別子")
    points = movevars(points, "手法の識別子", 'After', width(points));   % 読み戻し用の内部の名前は最後に
end
writetable(points, filePath, 'Sheet', '推定値');

if height(options.overlayPoints) > 0
    [overlayNames, overlayHeaders] = alignest.estimateColumnNames("overlay");
    overlay = options.overlayPoints(:, overlayNames);
    overlay.Properties.VariableNames = cellstr(overlayHeaders);
    overlay = movevars(overlay, "手法の識別子", 'After', width(overlay));
    writetable(overlay, filePath, 'Sheet', 'Overlay残差');
end
writeTests(filePath, analysis, strtrim(alignest.unitSuffix(options.unit)));
end

function writeTests(filePath, analysis, unitText)
% 「残差の検定」シート：正規性検定の表と、その下に1行あけて質的変数の ANOVA の表（それぞれ見出しの行の上に表の名前）。
% 計算しなかった理由は1つの「メモ」の列にまとめる。unitText は見出しに付ける単位（"[nm]" など。空なら付けない）
SHEET = '残差の検定';
row = 1;
if height(analysis.normality) > 0
    [prefix, normality] = variablePrefix(analysis.normality);
    notes = strtrim(join([string(normality{:, end - 1}), string(normality{:, end})], " "));
    normality = [normality(:, [1, 3:width(normality) - 2]), table(notes, 'VariableNames', "note")];
    normality.Properties.VariableNames = cellstr(["手法", "列", "軸", "点数", "平均" + unitText, "標準偏差" + unitText, "歪度", ...
        "尖度(過剰)", "Shapiro-Wilk W", "Shapiro-Wilk p値", "Anderson-Darling A2", "Anderson-Darling p値", ...
        "Jarque-Bera", "Jarque-Bera p値", "判定に使った検定", "判定", "メモ"]);
    normality = [prefix, normality];
    writecell({'正規性検定（p 値が 0.05 より小さいと正規分布から外れている）'}, filePath, 'Sheet', SHEET, 'Range', 'A1');
    writetable(normality, filePath, 'Sheet', SHEET, 'Range', 'A2');
    row = height(normality) + 4;
end
if height(analysis.anova) > 0
    [prefix, anova] = variablePrefix(analysis.anova);
    anova = anova(:, [1, 3:width(anova)]);
    anova.Properties.VariableNames = cellstr(["手法", "列", "軸", "質的変数", "水準の数", ...
        "水準ごとの平均残差" + unitText + "(点数)", "F(一元配置)", "自由度1", "自由度2", "p値(一元配置)", "η²", ...
        "F(ほかの変数で調整)", "自由度(調整)", "p値(調整)", "メモ", "判定(一元配置)"]);
    anova = [prefix, anova];
    writecell({'質的変数の ANOVA（残差の平均が水準で違うか）'}, filePath, 'Sheet', SHEET, 'Range', sprintf('A%d', row));
    writetable(anova, filePath, 'Sheet', SHEET, 'Range', sprintf('A%d', row + 1));
end
end

function [prefix, rest] = variablePrefix(tests)
% 一括で評価した変数の検定の表（先頭に variable・unit の列）を、「変数」「単位」の列とそれ以外に分ける
prefix = table();
rest = tests;
if all(ismember(["variable", "unit"], string(tests.Properties.VariableNames)))
    prefix = tests(:, ["variable", "unit"]);
    prefix.Properties.VariableNames = {'変数', '単位'};
    rest = removevars(tests, ["variable", "unit"]);
end
end

function text = overlayNote(nRows)
if nRows == 0
    text = "なし（Overlay 補正の評価をしない設定）";
else
    text = "全 Mark（学習・評価 Shot）の補正残差。実測値で補正した残差 = 計測値 − 補正量(計測値)、" + ...
        "推定値で補正した残差 = 計測値 − 補正量(学習 Shot は計測値・それ以外は推定値)、推定による変化 = 両者の差 [nm]。";
end
end

function replaceFile(filePath)
if isfile(filePath)
    try
        delete(filePath);
    catch err
        error('alignest:exportLocked', '「%s」を置き換えられません（Excel で開いていないか確かめてください）。理由: %s', ...
            filePath, err.message);
    end
end
end
