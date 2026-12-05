function summary = variableSummary(runs, statistic)
%VARIABLESUMMARY 一括で評価した変数（列）の精度を並べた表（Issue #14。「3. 結果一覧」の「変数の比較」と Excel）。
%   summary = alignest.variableSummary(runs)
%   summary = alignest.variableSummary(runs, statistic)   % statistic：alignest.statisticNames の集計（既定 "mean"）
%   runs は構造体配列（name：列の名前、unit：単位、data：alignest.prepareData の結果、results：alignest.runEvaluation の結果）。
%   1行 = 変数 × 手法 × 学習パターンの列。有効点数は読み込んだ点のうち値のある点の数（列ごとに欠けている点が違うため）。
%   誤差の列は変数ごとの単位（「単位」の列）。Wafer 数はその手法・学習パターンで推定できた Wafer の数。
arguments
    runs struct
    statistic (1, 1) string = "mean"
end
METRICS = ["RMSE_XY", "MAE_XY", "R2_XY", "improveMeanPct_XY"];
HEADERS = ["RMSE", "MAE", "決定係数 R²", "平均値に対する改善率[%]"];
parts = cell(numel(runs), 1);
for k = 1:numel(runs)
    run = runs(k);
    nValid = sum(arrayfun(@(unit) nnz(unit.marks.validX), run.data.units));
    nPoints = sum(arrayfun(@(unit) numel(unit.marks.validX), run.data.units));
    first = alignest.summarizeResults(run.results, METRICS(1), statistic);
    [methodGrid, groupGrid] = ndgrid(1:numel(first.methodLabels), 1:numel(first.groups));
    rows = numel(methodGrid);
    part = table(repmat(run.name, rows, 1), repmat(run.unit, rows, 1), repmat(nValid, rows, 1), ...
        repmat(nPoints - nValid, rows, 1), first.methodLabels(methodGrid(:)), reshape(first.groups(groupGrid(:)), [], 1), ...
        first.counts(:), 'VariableNames', ["変数", "単位", "有効点数", "欠けている点の数", "手法", "学習パターン", "Wafer数"]);
    for m = 1:numel(METRICS)
        aggregated = alignest.summarizeResults(run.results, METRICS(m), statistic);
        part.(HEADERS(m)) = aggregated.values(:);
    end
    parts{k} = part;
end
summary = vertcat(parts{:});
end
