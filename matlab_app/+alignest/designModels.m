function [orders, features, labels] = designModels(sampling)
%DESIGNMODELS 最適計画（I 最適・D 最適。Shot 単位・Mark 単位）の基準モデルの組（次数 × 説明変数）の一覧。
%   [orders, features, labels] = alignest.designModels(sampling)
%   sampling.designOrder：次数（1〜8 の整数。複数なら、それぞれの次数で最適計画を作って比べる）。
%   sampling.designFeatures：説明変数（"XYR"：X・Y・半径、"XY"：X・Y。両方を入れると、両方で作って比べる）。
%   orders・features：組ごとの次数と説明変数（次数の小さい順、同じ次数では XY → XYR の順）。labels：学習パターンの名前に
%   付ける短い名前（例："5次 XY"・"5次 XY半径"）。以前の設定（designFeatures が無い）は X・Y・半径。
%   次数・説明変数がそれぞれ1つなら組は1つ（学習パターンの名前は以前と同じで、名前は付けない）。
FEATURE_ORDER = ["XY", "XYR"];
FEATURE_NAMES = struct("XY", "XY", "XYR", "XY半径");
MAX_ORDER = 8;
orderList = unique(double(sampling.designOrder(:)).');
if isempty(orderList) || any(~isfinite(orderList)) || any(orderList ~= round(orderList)) || ...
        any(orderList < 1 | orderList > MAX_ORDER)
    error('alignest:designOrder', '最適計画の基準モデルの次数は 1〜%d の整数にしてください。', MAX_ORDER);
end
featureList = "XYR";
if isfield(sampling, "designFeatures") && ~isempty(sampling.designFeatures)
    featureList = unique(string(sampling.designFeatures(:)).');
end
if any(~ismember(featureList, FEATURE_ORDER))
    error('alignest:designFeatures', '最適計画の基準モデルの説明変数は XY・XYR のどちらかです: %s', strjoin(featureList, "・"));
end
featureList = FEATURE_ORDER(ismember(FEATURE_ORDER, featureList));
[orderIndex, featureIndex] = ndgrid(1:numel(orderList), 1:numel(featureList));
orderIndex = orderIndex.';
featureIndex = featureIndex.';
orders = orderList(orderIndex(:).');
features = featureList(featureIndex(:).');
labels = strings(1, numel(orders));
for k = 1:numel(orders)
    labels(k) = sprintf("%d次 %s", orders(k), FEATURE_NAMES.(features(k)));
end
end
