function result = correctionVarianceDecomposition(comparison, methodPlan, scope, kind)
%CORRECTIONVARIANCEDECOMPOSITION 補正前の値と、実測値・推定値で補正した残差のばらつき分解（「3. 結果一覧」の
%   「補正残差のばらつき分解」）。補正で Lot 間・Wafer 間・Shot 間・その他のばらつきがどう変わるかを比べる。
%   result = alignest.correctionVarianceDecomposition(comparison, methodPlan, scope)
%   result = alignest.correctionVarianceDecomposition(comparison, methodPlan, scope, "components")   % 成分の回帰係数
%   comparison：「実測値と推定値の補正」の結果（alignest.estimatedCorrectionComparison。points・stageNames・stageUsed を使う）。
%   methodPlan：手法と学習パターン（"手法の名前｜学習パターン"。省略・"" なら1つ目）、scope："すべての点"（既定）・
%   "推定対象の点"（学習に使わなかった Mark）。
%   棒（category）：補正前の値、補正の段階（足す成分のある段階。Wafer 成分・＋Shot 共通・全成分）ごとの実測値で補正した
%   残差と推定値で補正した残差。どの棒も同じ点（軸ごとに、全成分の残差が実測値・推定値の両方である点）で分ける
%   （alignest.varianceDecomposition。Lot 間は Lot が2つ以上あるとき）。
%   kind："nested"（既定。Lot 間・Wafer 間・Shot 間・その他）・"components"（「1. データ読込」のばらつき分解と同じ成分：
%   Wafer ごとの全体 Shift・Wafer 倍率・回転・残留・Shot 倍率・回転・残留・|平均|+3σ。alignest.componentCoefficients。
%   横軸の Wafer は棒の順に並べ、棒の切れ目に縦の点線）。成分のときは、補正前の値の代わりに「実測値」（計測値）と
%   「推定値」（学習に使った Mark は計測値、ほかの Mark は推定値。推定値で補正するときに補正量を求める値）の2つの棒を
%   並べ、成分を実測値と推定値で比べる（result.valueComparison）。
%   result：alignest.varianceDecomposition（成分は alignest.componentCoefficients）の結果に、methodPlans（選べる手法｜学習パターン）・methodPlan・scope・nWafers
%   （Wafer の数）・categoryNames（棒の長い名前）・unitLabel を足したもの。成分のときは valueComparison（軸 × 成分の、
%   Wafer ごとの係数の実測値と推定値の比較：実測値の平均・推定値の平均・差（推定値 − 実測値）の平均・差の RMS・
%   差の絶対値の最大・Wafer 数）も足す。
arguments
    comparison struct
    methodPlan (1, 1) string = ""
    scope (1, 1) string {mustBeMember(scope, ["すべての点", "推定対象の点"])} = "すべての点"
    kind (1, 1) string {mustBeMember(kind, ["nested", "components"])} = "nested"
end
BEFORE_NAME = "補正前";
ACTUAL_NAME = "実測値";      % 成分のとき、補正前の値（計測値）の棒の名前
ESTIMATE_NAME = "推定値";    % 成分のとき、推定値の場（学習した Mark は計測値、ほかは推定値）の棒の名前
if ~isfield(comparison, "points") || isempty(comparison.points)
    error('alignest:varianceDecomposition', '先に「実測値と推定値の補正」で比べてください（点ごとの値がありません）。');
end
points = comparison.points;
methodPlans = unique(points.method + "｜" + points.plan, 'stable');
if methodPlan == ""
    methodPlan = methodPlans(1);
end
if ~any(methodPlans == methodPlan)
    error('alignest:varianceDecomposition', '手法・学習パターン「%s」の結果がありません。', methodPlan);
end
points = points(points.method + "｜" + points.plan == methodPlan, :);
inScope = true(height(points), 1);
if scope == "推定対象の点"
    inScope = points.target;
end
% 棒：補正前（成分のときは実測値と推定値）、足す成分のある段階ごとに実測値で補正・推定値で補正。
% sources は棒ごとの値の出どころ（"actual"・"estimate"・段階の番号の実測 "m<段階>"・推定 "e<段階>"）
stages = find(comparison.stageUsed);
if kind == "components"
    if ~any(string(points.Properties.VariableNames) == "estimate")
        error('alignest:varianceDecomposition', '推定値の場がありません。「実測値と推定値の補正」で比べ直してください。');
    end
    shortNames = [ACTUAL_NAME, ESTIMATE_NAME];
    longNames = ["実測値（計測値）", "推定値（学習した Mark は計測値、ほかは推定値）"];
    sources = ["actual", "estimate"];
else
    shortNames = BEFORE_NAME;
    longNames = "補正前の値";
    sources = "actual";
end
for s = stages
    shortNames = [shortNames, "実測・" + comparison.stageNames(s), "推定・" + comparison.stageNames(s)]; %#ok<AGROW>
    longNames = [longNames, "実測値で補正（" + comparison.stageNames(s) + "まで）", ...
        "推定値で補正（" + comparison.stageNames(s) + "まで）"]; %#ok<AGROW>
    sources = [sources, "m" + s, "e" + s]; %#ok<AGROW>
end
axisColumns = ["X", "Y"];
parts = cell(numel(shortNames), 1);
for b = 1:numel(shortNames)
    values = nan(height(points), 2);
    for a = 1:2
        measured = points.("measured" + axisColumns(a));
        estimated = points.("estimated" + axisColumns(a));
        compared = inScope & isfinite(measured(:, end)) & isfinite(estimated(:, end));   % 「実測値と推定値の補正」と同じ点
        source = sources(b);
        if source == "actual"
            column = points.actual(:, a);
        elseif source == "estimate"
            column = points.estimate(:, a);
        elseif startsWith(source, "m")
            column = measured(:, str2double(extractAfter(source, 1)));
        else
            column = estimated(:, str2double(extractAfter(source, 1)));
        end
        column(~compared) = NaN;
        values(:, a) = column;
    end
    parts{b} = table(repmat(shortNames(b), height(points), 1), points.lot, points.wafer, points.wafer, points.shot, ...
        values(:, 1), values(:, 2), 'VariableNames', ["category", "lot", "wafer", "waferLabel", "shot", "valueX", "valueY"]);
    if kind == "components"
        parts{b}.wafer = shortNames(b) + "|" + points.wafer;   % 棒ごとに別の Wafer として係数を求める
        parts{b} = [parts{b}, points(:, ["shotX", "shotY", "localX", "localY"])];
    end
end
long = vertcat(parts{:});
if kind == "components"
    % 成分：棒（実測値・推定値・補正した残差）ごとに Wafer を並べ、Wafer ごとの回帰係数を求める（Wafer は棒ごとに別に数える）
    if ~all(ismember(["shotX", "shotY", "localX", "localY"], string(points.Properties.VariableNames)))
        error('alignest:varianceDecomposition', '点の座標が無いため、成分に分けられません。「計算する」で比べ直してください。');
    end
    long.shot = string(long.shot);
    result = alignest.componentCoefficients(long, categories=shortNames);
    result.valueComparison = valueComparison(result.table, ACTUAL_NAME, ESTIMATE_NAME);
else
    result = alignest.varianceDecomposition(long, categories=shortNames);
end
result.methodPlans = reshape(methodPlans, 1, []);
result.methodPlan = methodPlan;
result.scope = scope;
result.nWafers = numel(unique(points.wafer));
result.categoryNames = longNames;
result.unitLabel = "nm";
end

function comparison = valueComparison(coefficients, actualName, estimateName)
% 軸 × 成分ごとに、Wafer ごとの係数を実測値と推定値で比べる（同じ Wafer の係数の差 = 推定値 − 実測値）
actual = coefficients(coefficients.category == actualName, :);
estimate = coefficients(coefficients.category == estimateName, :);
[axisList, componentList] = deal(strings(0, 1));
values = zeros(0, 6);
for axisName = reshape(unique(actual.axis, 'stable'), 1, [])
    for component = reshape(unique(actual.component, 'stable'), 1, [])
        mine = actual(actual.axis == axisName & actual.component == component, :);
        theirs = estimate(estimate.axis == axisName & estimate.component == component, :);
        [found, position] = ismember(mine.wafer, theirs.wafer);
        a = mine.coefficient(found);
        e = theirs.coefficient(position(found));
        keep = isfinite(a) & isfinite(e);
        [a, e] = deal(a(keep), e(keep));
        difference = e - a;
        if isempty(difference)
            row = [NaN, NaN, NaN, NaN, NaN, 0];
        else
            row = [mean(a), mean(e), mean(difference), sqrt(mean(difference .^ 2)), max(abs(difference)), numel(difference)];
        end
        axisList(end + 1, 1) = axisName; %#ok<AGROW>
        componentList(end + 1, 1) = component; %#ok<AGROW>
        values(end + 1, :) = row; %#ok<AGROW>
    end
end
comparison = table(axisList, componentList, values(:, 1), values(:, 2), values(:, 3), values(:, 4), values(:, 5), ...
    values(:, 6), 'VariableNames', ["axis", "component", "actualMean", "estimateMean", "differenceMean", ...
    "differenceRms", "differenceMaxAbs", "nWafers"]);
end
