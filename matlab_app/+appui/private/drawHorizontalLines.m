function drawHorizontalLines(ax, values)
% 棒グラフに水平線（値の文字つき）を引く。凡例には出さない
LINE_COLOR = [0.35, 0.35, 0.35];
for value = values
    yline(ax, value, '--', sprintf('%g', value), 'Color', LINE_COLOR, 'LineWidth', 1.2, 'LabelHorizontalAlignment', 'left', ...
        'HandleVisibility', 'off');
end
end
