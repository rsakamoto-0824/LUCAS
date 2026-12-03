function coefficientSeriesLegend(ax, axisNames)
%COEFFICIENTSERIESLEGEND 「ばらつき分解」の分け方「成分」の図の凡例だけを、凡例用の図 ax に出す（軸は出さない）。
%   alignest.plot.coefficientSeriesLegend(ax, axisNames)
%   線の色・印は alignest.plot.coefficientSeries と同じ（X は青の ●、Y は橙の ■）。Operation などの区切りの縦の点線も
%   凡例に入れる。成分の図に凡例を描かず、ここに1つだけ出すので、どの図も同じ大きさになる。
arguments
    ax
    axisNames (1, :) string
end
AXIS_COLORS = [0.00, 0.45, 0.74; 0.85, 0.33, 0.10];   % coefficientSeries と同じ
MARKERS = ["o", "s"];
MARKER_SIZE = 5;
GUIDE_COLOR = [0.55, 0.55, 0.55];
cla(ax, 'reset');
hold(ax, 'on');
items = gobjects(1, 0);
for a = 1:numel(axisNames)
    style = mod(a - 1, size(AXIS_COLORS, 1)) + 1;
    items(end + 1) = plot(ax, NaN, NaN, '-', 'Color', AXIS_COLORS(style, :), 'Marker', MARKERS(style), ...
        'MarkerSize', MARKER_SIZE, 'MarkerFaceColor', AXIS_COLORS(style, :), 'DisplayName', axisNames(a)); %#ok<AGROW>
end
items(end + 1) = plot(ax, NaN, NaN, '--', 'Color', GUIDE_COLOR, 'DisplayName', '並びの区切り');
hold(ax, 'off');
ax.Visible = 'off';
legend(ax, items, 'Location', 'west', 'Interpreter', 'none', 'Box', 'off');
end
