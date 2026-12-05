function exportVariableResults(runs, filePath, sourceFile, overallMetrics, rankingMetrics)
%EXPORTVARIABLERESULTS 一括で評価した変数（列）の結果を1つの Excel ファイル（.xlsx）に書き出す（Issue #14）。
%   alignest.exportVariableResults(runs, filePath, sourceFile, overallMetrics, rankingMetrics)
%   runs は構造体配列（name・unit・data・results。alignest.variableSummary と同じ）。
%   シート：説明／変数の比較（alignest.variableSummary）／alignest.exportResults と同じシート（集計・Waferごと・…）。
%   各シートは変数ごとの表を縦に積み、先頭に「変数」「単位」の列を付ける（変数ごとに単位が違うため、見出しには単位を
%   付けない）。同じ名前のファイルは置き換える（Excel で開いているときは書き出せない）。
arguments
    runs struct
    filePath (1, 1) string
    sourceFile (1, 1) string = ""
    overallMetrics (1, :) string = missing
    rankingMetrics (1, :) string = strings(1, 0)
end
[~, ~, extension] = fileparts(filePath);
if ~strcmpi(extension, ".xlsx")
    error('alignest:exportType', '書き出し先は .xlsx にしてください: %s', filePath);
end
if isempty(runs)
    error('alignest:noResults', '書き出す変数の結果がありません。');
end
if isfile(filePath)
    try
        delete(filePath);
    catch err
        error('alignest:exportLocked', '「%s」を置き換えられません（Excel で開いていないか確かめてください）。理由: %s', ...
            filePath, err.message);
    end
end
perRun = cell(numel(runs), 1);
names = strings(1, 0);
for k = 1:numel(runs)
    perRun{k} = alignest.resultSheets(runs(k).results, sourceFile, overallMetrics, rankingMetrics);
    names = [names, setdiff(string({perRun{k}.name}), names, 'stable')]; %#ok<AGROW>
end
% 説明：評価ID（一括の評価は全部の変数で同じ）、一括で評価したことと変数の一覧を先に書き、その下に変数ごとの説明を積む
variableText = strings(numel(runs), 1);
for k = 1:numel(runs)
    variableText(k) = runs(k).name + "（単位 " + alignest.unitSuffix(runs(k).unit, "note") + "）";
end
head = table(strings(4, 1), strings(4, 1), ["評価ID"; "作成日時"; "一括で評価した変数"; "見分け方"], ...
    [alignest.evaluationIdOf(runs(1).results); string(datetime('now', 'Format', 'yyyy/MM/dd HH:mm:ss')); strjoin(variableText, "、"); ...
    "どのシートも、先頭の「変数」「単位」の列で変数を見分ける。列ごとに同じ設定で別々に推定した（ほかの列の値は使わない）。" + ...
    "有効点数は列ごとに違うことがある（「変数の比較」シート）。"], 'VariableNames', ["変数", "単位", "項目", "内容"]);
writeSheet(filePath, "説明", [{head}; sheetParts(runs, perRun, "説明")]);
writetable(alignest.variableSummary(runs), filePath, 'Sheet', '変数の比較');
for name = names(names ~= "説明")
    writeSheet(filePath, name, sheetParts(runs, perRun, name));
end
end

function parts = sheetParts(runs, perRun, name)
% 変数ごとの、名前が name のシートの表（先頭に「変数」「単位」の列。その変数に無いシートは飛ばす）
parts = cell(0, 1);
for k = 1:numel(runs)
    sheets = perRun{k};
    index = find(string({sheets.name}) == name, 1);
    if isempty(index)
        continue
    end
    part = sheets(index).table;
    rows = height(part);
    prefix = table(repmat(runs(k).name, rows, 1), repmat(runs(k).unit, rows, 1), 'VariableNames', ["変数", "単位"]);
    parts{end + 1, 1} = [prefix, part]; %#ok<AGROW>
end
end

function writeSheet(filePath, name, parts)
stacked = stackTables(parts);
writetable(stacked, filePath, 'Sheet', char(name));
end

function stacked = stackTables(parts)
% 列のそろわない表も縦に積む（無い列は空欄。数と文字が混ざる列は文字にそろえる）
names = strings(1, 0);
for k = 1:numel(parts)
    names = [names, setdiff(string(parts{k}.Properties.VariableNames), names, 'stable')]; %#ok<AGROW>
end
for name = names
    numeric = true;
    for k = 1:numel(parts)
        if any(string(parts{k}.Properties.VariableNames) == name)
            numeric = numeric && (isnumeric(parts{k}.(name)) || islogical(parts{k}.(name)));
        end
    end
    for k = 1:numel(parts)
        rows = height(parts{k});
        if ~any(string(parts{k}.Properties.VariableNames) == name)
            parts{k}.(name) = ternaryFill(numeric, rows);
        elseif ~numeric
            values = parts{k}.(name);
            text = string(values);
            text(ismissing(values)) = "";
            parts{k}.(name) = text;
        end
    end
end
for k = 1:numel(parts)
    parts{k} = parts{k}(:, cellstr(names));
end
stacked = vertcat(parts{:});
end

function values = ternaryFill(numeric, rows)
if numeric
    values = nan(rows, 1);
else
    values = strings(rows, 1);
end
end
