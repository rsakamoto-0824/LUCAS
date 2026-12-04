function key = planCacheKey(unit, spec, settings)
%PLANCACHEKEY 学習パターン（計測マップ）を使い回すときの目印。同じ目印なら、前に作った学習パターンをそのまま使う。
%   key = alignest.planCacheKey(unit, spec, settings)
%   目印は「学習パターンの中身（spec）」＋「学習パターンの作り方に効く設定」＋「Wafer のレイアウト」
%   （alignest.planLayoutKey）。設定を変えて戻したときや、同じレイアウトの Wafer のデータを読み直したときも、前に作った
%   学習パターンを使い回せるように、設定やデータが変わっても使い回しの記録（planCache）は消さずに、この目印で見分ける。
%   学習パターンの並び（数の開始・終了・刻み、選び方の一覧、繰り返しの回数など）だけを決める設定は、1つ1つの学習パターン
%   の中身（spec）に入っているので目印に入れない（並びを広げても、前に作った分は使い回せる）。
arguments
    unit struct
    spec struct
    settings struct
end
level = alignest.planSpecLevel(spec);
sampling = settings.sampling;
listOnly = intersect(string(fieldnames(sampling)), LIST_ONLY_FIELDS());
sampling = rmfield(sampling, cellstr(listOnly));
radius = NaN;
if isfield(settings, "data") && isfield(settings.data, "waferRadiusMm")
    radius = settings.data.waferRadiusMm;
end
key = [char(spec.label), '|', char(level), '|', jsonencode(spec), '|', jsonencode(sampling), '|', ...
    sprintf('%.6g', radius), '|', alignest.planLayoutKey(unit, level, settings.sampling)];
end

function names = LIST_ONLY_FIELDS()
% 学習パターンの並びだけを決める設定（1つの学習パターンの作り方には効かない）
names = ["unit", "compareUnits", "method", "nShots", "nShotsStart", "nShotsEnd", "nShotsStep", "countBy", "rateStart", "rateEnd", ...
    "rateStep", "randomRepeats", "markPerShot", "markCountBy", "markCountStart", "markCountEnd", "markCountStep", ...
    "layoutFile"];
end
