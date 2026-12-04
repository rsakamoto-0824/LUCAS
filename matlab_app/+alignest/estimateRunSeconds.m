function [seconds, detail] = estimateRunSeconds(units, settings, planCache)
%ESTIMATERUNSECONDS 評価にかかる時間の目安 [秒]（「2. 面内推定の設定」と「3. 評価の実行」に出す）。
%   [seconds, detail] = alignest.estimateRunSeconds(data.units, settings)
%   [seconds, detail] = alignest.estimateRunSeconds(data.units, settings, planCache)   % planCache：前に作った学習パターン
%         （alignest.cachedTrainingPlan の containers.Map）。目印（alignest.planCacheKey）が同じ学習パターンは使い回すので、
%         作る時間を数えない（detail.nCachedPlans に数を入れる）
%   目安 = 推定の時間 + 学習パターンを作る時間。
%   推定の時間 = 条件（Wafer × 学習パターン × 手法 の1つ）ごとの (手法の推定の時間 + 推定のほかの手間) の和。
%   手法の推定の時間は、この PC で測ったモデル（alignest.runTimeModel。docs/run_time_benchmark の測り方）から
%   手法の種類（alignest.methodTimeClass）ごとに 係数 × (学習に使う Mark の数) ^ 指数 で求める。学習に使う Mark の数は
%   Wafer・学習パターンごとの見込み（alignest.planTrainingMarkCount）。測っていない種類の手法（GAM のほかのカーネルなど）は、
%   同じ系統・同じ質的変数の扱いの種類の係数・指数の中央値（無ければ同じ系統、それも無ければ全体の中央値）を使う。
%   推定のほかの手間（指標の計算・Overlay 補正・表にまとめるなど）は1条件あたり model.overheadSecondsPerRun。
%   学習パターンを作る時間 = 配置の種類（alignest.planLayoutKey。Shot・Mark の座標と Scan 方向が同じ Wafer で学習パターンを
%   使い回す。計測値の有無は見ない）ごとの alignest.planSecondsGuide の和。交換法で解く I 最適・D 最適（Shot 単位・Mark 単位）
%   だけ数える。値の無い Shot・Mark が違う Wafer は、作った学習パターンからその点を外して使う（alignest.cachedTrainingPlan）
%   ので、作り直す時間は数えない。
%   Wafer は評価に使う Wafer（alignest.evaluationUnitIndex。settings.evaluation の枚数・割合）だけを数える。
%   PC の性能が違えば実際の時間も違う（目安は測った PC の値。計算中の「残り」は実際にかかった時間から出す）。
%   detail.nRuns は条件の数（推定の回数）、detail.secondsPerRun は1条件あたりの平均の秒数（推定のほかの手間を含む）、
%   detail.overheadSecondsPerRun は推定のほかの手間、detail.nEstimatedClasses は測っていない種類で中央値を使った手法の数、
%   detail.measuredOn・machine は測った日と PC、
%   detail.estimateSeconds は推定の時間、detail.planSeconds は学習パターンを作る時間、detail.nLayouts は配置の種類の数、
%   detail.planSecondsEach は最初の Wafer の配置での学習パターンごとの時間（1 × 学習パターンの数）。
model = alignest.runTimeModel();
detail = struct("nRuns", 0, "secondsPerRun", 0, "overheadSecondsPerRun", model.overheadSecondsPerRun, ...
    "nEstimatedClasses", 0, "measuredOn", model.measuredOn, "machine", model.machine, "estimateSeconds", 0, ...
    "planSeconds", 0, "nLayouts", 0, "planSecondsEach", zeros(1, 0), "nCachedPlans", 0);
if nargin < 3 || ~isa(planCache, 'containers.Map')
    planCache = containers.Map('KeyType', 'char', 'ValueType', 'any');
end
seconds = 0;
if isempty(units)
    return
end
methods = alignest.activeMethods(settings);
specs = alignest.buildPlanSpecs(settings.sampling);
if isfield(settings, "evaluation")
    % 評価に使う Wafer（枚数・割合で決めたとき）だけを数える
    units = units(alignest.evaluationUnitIndex(numel(units), settings.evaluation, settings.sampling.seed));
end
[coefficient, exponent, estimated] = methodCoefficients(methods, model);
detail.nEstimatedClasses = nnz(estimated);
detail.nRuns = numel(units) * numel(specs) * numel(methods);
for u = 1:numel(units)
    for p = 1:numel(specs)
        nMarks = max(1, alignest.planTrainingMarkCount(units(u), specs(p)));
        detail.estimateSeconds = detail.estimateSeconds + sum(coefficient .* nMarks .^ exponent);
    end
end
detail.estimateSeconds = detail.estimateSeconds + detail.nRuns * model.overheadSecondsPerRun;
if detail.nRuns > 0
    detail.secondsPerRun = detail.estimateSeconds / detail.nRuns;
end
% 学習パターンを作る時間（配置の種類ごとに1回。Shot 単位と Mark 単位の計画は、配置の目印が違う）
if isempty(specs)
    seconds = detail.estimateSeconds;
    return
end
detail.planSecondsEach = alignest.planSecondsGuide(units(1), specs, settings.sampling);
levels = arrayfun(@(spec) alignest.planSpecLevel(spec), specs);
for level = ["shot", "mark"]
    picked = levels == level;
    if ~any(picked)
        continue
    end
    keys = strings(numel(units), 1);
    for u = 1:numel(units)
        keys(u) = string(alignest.planLayoutKey(units(u), level, settings.sampling));
    end
    [~, firstOfLayout] = unique(keys, 'stable');
    detail.nLayouts = max(detail.nLayouts, numel(firstOfLayout));
    for u = reshape(firstOfLayout, 1, [])
        levelSpecs = specs(picked);
        cached = false(1, numel(levelSpecs));
        if planCache.Count > 0
            cached = arrayfun(@(spec) spec.type ~= "manual" && ...
                isKey(planCache, alignest.planCacheKey(units(u), spec, settings)), levelSpecs);
        end
        detail.nCachedPlans = detail.nCachedPlans + nnz(cached);
        if any(~cached)
            detail.planSeconds = detail.planSeconds + ...
                sum(alignest.planSecondsGuide(units(u), levelSpecs(~cached), settings.sampling));
        end
    end
end
seconds = detail.estimateSeconds + detail.planSeconds;
end

function [coefficient, exponent, estimated] = methodCoefficients(methods, model)
% 手法ごとの係数・指数（1 × 手法の数）。測っていない種類は、近い種類の中央値（estimated = true）
classes = string(model.classes(:));
parts = split(classes, "|", 2);
family = parts(:, 1);
factorMode = parts(:, 3);
coefficient = zeros(1, numel(methods));
exponent = zeros(1, numel(methods));
estimated = false(1, numel(methods));
for m = 1:numel(methods)
    [found, index] = ismember(alignest.methodTimeClass(methods(m)), classes);
    if found
        coefficient(m) = model.coefficient(index);
        exponent(m) = model.exponent(index);
        continue
    end
    estimated(m) = true;
    near = family == string(methods(m).family) & factorMode == string(methods(m).factorMode);
    if ~any(near)
        near = family == string(methods(m).family);
    end
    if ~any(near)
        near = true(size(classes));
    end
    coefficient(m) = median(model.coefficient(near));
    exponent(m) = median(model.exponent(near));
end
end
