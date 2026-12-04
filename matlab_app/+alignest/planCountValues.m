function values = planCountValues(results, kind, units)
%PLANCOUNTVALUES Wafer × 学習パターンの列（results.groups）ごとの、学習 Mark 数または計測率。
%   values = alignest.planCountValues(results, "marks")         % 学習に使った Mark の数（学習パターンの nMarks）
%   values = alignest.planCountValues(results, "rate", units)   % 計測率 [%] = 学習 Mark 数 ÷ 全計測の Mark 数 × 100
%   values は Wafer 数 × 列数。ランダムの繰り返しは平均、値の無い組（評価していない Wafer、学習パターンの記録の無い
%   読み込んだ結果）は NaN。全計測の Mark 数は units（app.Data.units。results.unitLabels と同じ並び）の、X・Y のどちらかの
%   値のある Mark の数。units が無ければ計測率は NaN。結果一覧のグラフ・補正の悪化の横軸に使う。
arguments
    results struct
    kind (1, 1) string {mustBeMember(kind, ["marks", "rate"])}
    units struct = struct([])
end
groups = reshape(string(results.groups), 1, []);
nUnits = numel(results.unitLabels);
values = nan(nUnits, numel(groups));
plans = results.plans;
if isempty(plans) || ~isfield(plans, "nMarks") || ~isfield(plans, "unitIndex")
    return
end
planGroups = string({plans.group});
planUnits = [plans.unitIndex];
counts = [plans.nMarks];
for g = 1:numel(groups)
    for u = 1:nUnits
        mine = counts(planGroups == groups(g) & planUnits == u);
        mine = mine(mine > 0);
        if ~isempty(mine)
            values(u, g) = mean(mine);
        end
    end
end
if kind == "rate"
    total = nan(nUnits, 1);
    if numel(units) == nUnits && isfield(units, "marks")
        for u = 1:nUnits
            total(u) = nnz(units(u).marks.validX | units(u).marks.validY);
        end
    end
    values = 100 * values ./ total;
    values(~isfinite(values)) = NaN;
end
end
