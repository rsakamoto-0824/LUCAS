function summary = estimateScatter(ax, measured, estimated, groupValues, titleText, unit, options)
%ESTIMATESCATTER 実測値（横軸）と推定値（縦軸）の散布図。y = x の線と回帰直線を引き、相関を題名に書く。
%   summary = alignest.plot.estimateScatter(ax, measured, estimated, groupValues, titleText)
%   summary = alignest.plot.estimateScatter(..., unit, swap=true, compactTitle=true, colors=色の行列)
%   unit（省略可）は軸の単位（既定 "nm"。1変数は alignest.valueSpec の単位）。
%   groupValues は点ごとの色分けの水準（文字列。"" だけなら1色）。水準が多すぎるときは凡例を出さない。
%   categorical で渡すと、その水準の順（例：内側 → 外周、第1象限 → 第4象限）で色と凡例を並べる。ほかは数の名前なら数の順、
%   それ以外は名前の順。
%   swap = true なら軸を入れ替える（横軸 = 推定値、縦軸 = 実測値。回帰直線は 実測値 = a + b·推定値）。
%   compactTitle = true なら題名を2行の短い形にする（カテゴリごとに分けて並べる小さな図）。
%   colors：水準ごとの色（既定 lines。カテゴリごとに分けた図で、全体の図と同じ色にする）。
%   summary は alignest.scatterSummary の結果（横軸の値・縦軸の値の順。r・r²・RMSE は入れ替えても同じ）。
arguments
    ax
    measured double
    estimated double
    groupValues
    titleText (1, 1) string
    unit (1, 1) string = "nm"
    options.swap (1, 1) logical = false
    options.compactTitle (1, 1) logical = false
    options.colors double = zeros(0, 3)
end
MAX_LEGEND_ITEMS = 20;
POINT_SIZE = 12;
POINT_ALPHA = 0.55;
valid = isfinite(measured) & isfinite(estimated);
measured = measured(valid);
estimated = estimated(valid);
order = strings(0, 1);
if iscategorical(groupValues)
    order = string(categories(groupValues));
end
groupValues = string(groupValues(valid));
names = ["実測値", "推定値"];
[xValues, yValues] = deal(measured, estimated);
if options.swap
    [xValues, yValues] = deal(estimated, measured);
    names = flip(names);
end
summary = alignest.scatterSummary(xValues, yValues);
cla(ax, 'reset');
hold(ax, 'on');
levels = unique(groupValues, 'stable');
numbers = str2double(levels);
if ~isempty(order)
    levels = order(ismember(order, levels));
elseif all(isfinite(numbers))
    [~, sortOrder] = sort(numbers);
    levels = levels(sortOrder);
else
    levels = sort(levels);   % 名前の順（例：Scan 1 → Scan 2。カテゴリごとに分けた図と同じ並び）
end
colors = options.colors;
if size(colors, 1) < numel(levels)
    colors = lines(max(numel(levels), 1));
end
for k = 1:numel(levels)
    select = groupValues == levels(k);
    name = levels(k);
    if name == ""
        name = "評価点";
    end
    scatter(ax, xValues(select), yValues(select), POINT_SIZE, colors(k, :), 'filled', 'MarkerFaceAlpha', POINT_ALPHA, ...
        'DisplayName', name);
end
if ~isempty(xValues)
    span = [min([xValues; yValues]), max([xValues; yValues])];
    span = span + [-1, 1] * 0.05 * max(diff(span), eps);
    plot(ax, span, span, '--', 'Color', [0.5, 0.5, 0.5], 'DisplayName', 'y = x');   % ライト・ダークのどちらでも見える灰色
    if isfinite(summary.slope)
        plot(ax, span, summary.intercept + summary.slope * span, '-', 'Color', [0.80, 0.22, 0.17], 'LineWidth', 1.5, ...
            'DisplayName', '回帰直線');
    end
    xlim(ax, span);
    ylim(ax, span);
end
hold(ax, 'off');
axis(ax, 'square');
grid(ax, 'on');
box(ax, 'on');
xlabel(ax, names(1) + alignest.unitSuffix(unit));
ylabel(ax, names(2) + alignest.unitSuffix(unit));
if options.compactTitle
    title(ax, [titleText; sprintf("r² = %.3f、傾き %.3f、RMSE %.3f（%d 点）", summary.r2, summary.slope, summary.rmse, ...
        summary.n)], 'Interpreter', 'none');
else
    title(ax, sprintf("%s：r = %.3f、r² = %.3f、傾き %.3f、RMSE %.3f%s（%d 点）", titleText, summary.r, summary.r2, ...
        summary.slope, summary.rmse, alignest.unitSuffix(unit, "value"), summary.n), 'Interpreter', 'none');
end
if numel(levels) <= MAX_LEGEND_ITEMS && ~options.compactTitle
    legend(ax, 'Location', 'southeast', 'Box', 'off', 'FontSize', 9, 'Interpreter', 'none');
end
end
