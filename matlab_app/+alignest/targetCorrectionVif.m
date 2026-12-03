function [terms, info] = targetCorrectionVif(unit, targetTable, settings, threshold, options)
%TARGETCORRECTIONVIF 「5. 未知の座標の推定」の補正モデルの項の VIF（分散拡大係数）と、しきい値で外す項。
%   [terms, info] = alignest.targetCorrectionVif(unit, targetTable, settings)
%   [terms, info] = alignest.targetCorrectionVif(unit, targetTable, settings, threshold)   % しきい値で外す項も選ぶ
%   ... = alignest.targetCorrectionVif(..., progressFcn=@(done, total) ...)            % 進み具合（止めるなら false を返す）
%   点：Wafer の計測値のある Mark（X・Y 別）と、未知の座標の点（Wafer の外を除く。alignest.targetCorrectionLayout）。
%   VIF は点の位置だけで決まり、値（計測値・推定値）には依らない。設計行列は補正と同じ alignest.overlayDesign。
%   VIF_j = 1 / (1 − R_j²)（R_j²：列 j をほかの列で回帰したときの決定係数。alignest.varianceInflation と同じ定義）。
%   補正と同じく、前の項（Wafer → Shot 共通 → Shot ごと）で表せる列（alignest.independentColumns）は Inf とし、残りの列で
%   求める。値が変わらない列（Wafer 成分・Shot 共通成分の定数）は対象外で NaN。Shot ごとの成分は Shot ごとに列があるので、
%   項の VIF は Shot の中の最大。
%   terms：alignest.targetCorrectionTerms の表に列を足して返す。
%   - vifAll：式のすべての項で求めた VIF、vifUsed：使う項（terms.used）だけで求めた VIF（使わない項は NaN）
%   - vifRemoved：しきい値で選ぶと外れる項の、外す直前の VIF（外れない項は NaN）、removalOrder：外す順番
%   info.suggestedExcluded：しきい値で選んだときに外す項の key、info.points：VIF に使った点の数 [X, Y]、
%   info.cancelled：progressFcn で止めた。
%   選び方（すべての項から始める）：VIF がしきい値以上の2次以上の項があれば、その中で次数の最も高い項（同じ次数なら
%   VIF の最も大きい項）を外し、VIF を求め直す。しきい値以上の2次以上の項が無くなったら終わり。0次・1次の項は補正の
%   土台なので外さない（Shot 高次補正の「VIF で選ぶ」と同じく、低い次数の項を残す）。
arguments
    unit struct
    targetTable table
    settings struct
    threshold double = NaN
    options.progressFcn = []
end
RELATIVE_TOLERANCE = 1e-9;   % 前の項で表せるとみなす割合（alignest.targetOverlayCorrection と同じ）
AXIS_NAMES = ["dx", "dy"];
terms = alignest.targetCorrectionTerms(settings);
n = height(terms);
[terms.vifAll, terms.vifUsed, terms.vifRemoved, terms.removalOrder] = deal(nan(n, 1));
info = struct("suggestedExcluded", strings(1, 0), "points", [0, 0], "cancelled", false);
choice = alignest.targetCorrectionChoice(settings);
if ~choice.enabled
    return
end
layout = alignest.targetCorrectionLayout(unit, targetTable);
marks = unit.marks;
nTargets = height(layout.targets);
valid = [[marks.validX(:); true(nTargets, 1)], [marks.validY(:); true(nTargets, 1)]];
radius = settings.data.waferRadiusMm;
allChoice = choice;
allChoice.excludedTerms = strings(1, 0);
screen = isfinite(threshold);
% 進み具合：VIF を求める回数（全項・使う項 × X・Y と、外すたびに求め直す回数の見込み）
total = 4 + screen * nnz(~terms.required);
done = 0;
removalCount = 0;
for a = 1:2
    index = find(valid(:, a));
    info.points(a) = numel(index);
    rows = find(terms.axis == AXIS_NAMES(a));
    if isempty(index) || isempty(rows)
        continue
    end
    terms.vifAll(rows) = keyVif(layout.points, allChoice, radius, a, index, terms.key(rows), RELATIVE_TOLERANCE);
    if ~step()
        return
    end
    used = rows(terms.used(rows));
    terms.vifUsed(used) = keyVif(layout.points, choice, radius, a, index, terms.key(used), RELATIVE_TOLERANCE);
    if ~step()
        return
    end
    if ~screen
        continue
    end
    % しきい値で選ぶ：すべての項から始め、2次以上の項を1つずつ外して求め直す
    current = terms.vifAll(rows);
    removed = false(numel(rows), 1);
    removable = ~terms.required(rows);
    while true
        candidates = find(removable & ~removed & current >= threshold);
        if isempty(candidates)
            break
        end
        orders = terms.order(rows(candidates));
        highest = candidates(orders == max(orders));
        [~, pick] = max(current(highest));
        chosen = highest(pick);
        removalCount = removalCount + 1;
        terms.vifRemoved(rows(chosen)) = current(chosen);
        terms.removalOrder(rows(chosen)) = removalCount;
        removed(chosen) = true;
        trial = allChoice;
        trial.excludedTerms = terms.key(rows(removed)).';
        current = nan(numel(rows), 1);
        current(~removed) = keyVif(layout.points, trial, radius, a, index, terms.key(rows(~removed)), RELATIVE_TOLERANCE);
        if ~step()
            return
        end
    end
end
if screen
    [~, order] = sort(terms.removalOrder);
    order = order(isfinite(terms.removalOrder(order)));
    info.suggestedExcluded = reshape(terms.key(order), 1, []);
end

    function proceed = step()
        % 進み具合を知らせる（止めると info.cancelled = true）
        done = done + 1;
        proceed = true;
        if ~isempty(options.progressFcn)
            proceed = ~isequal(options.progressFcn(min(done, total), total), false);
        end
        info.cancelled = ~proceed;
    end
end

function vif = keyVif(points, choice, radiusMm, axisIndex, index, keys, tolerance)
% 項（key）ごとの VIF。Shot ごとの成分は、その項の列（Shot ごと）の最大
vif = nan(numel(keys), 1);
[design, listed] = alignest.overlayDesign(points, choice, radiusMm, axisIndex, index);
if isempty(design)
    return
end
columnVif = designVif(design, tolerance);
columnKeys = alignest.overlayTermKeys(listed, axisIndex);
for k = 1:numel(keys)
    values = columnVif(columnKeys == keys(k));
    if isempty(values) || all(isnan(values))
        continue
    end
    vif(k) = max(values, [], 'omitnan');
end
end

function vif = designVif(design, tolerance)
% 設計行列の列ごとの VIF。前の列で表せる列は Inf、値が変わらない列（定数）は NaN。残りの列は
% VIF_j = TSS_j · [(XᵀX)⁻¹]_jj（TSS_j：列 j の平均からの偏差の平方和。XᵀX の逆行列の対角は QR 分解の R から求める）
nColumns = size(design, 2);
vif = nan(nColumns, 1);
scale = max(abs(design), [], 1);
scale(scale == 0) = 1;
design = design ./ scale;   % VIF は列の定数倍で変わらない（桁をそろえて数値計算を安定させる）
keep = alignest.independentColumns(design, tolerance);
vif(~keep) = Inf;
X = design(:, keep);
if isempty(X)
    return
end
[~, R] = qr(X, 0);
inverseDiagonal = sum((R \ eye(size(R, 1))) .^ 2, 2);
centered = X - mean(X, 1);
totalSum = sum(centered .^ 2, 1).';
values = max(totalSum .* inverseDiagonal, 1);
constant = totalSum <= eps * max(1, sum(X .^ 2, 1).');
values(constant) = NaN;
vif(keep) = values;
end
