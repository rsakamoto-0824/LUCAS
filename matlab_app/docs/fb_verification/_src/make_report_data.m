function make_report_data()
%MAKE_REPORT_DATA 「8. 計測Mapローテ」の FB の検証を、先頭の5 Lot（FB 側）について具体的な数値で追う報告書の数値と図を作る。
%   使い方（MATLAB で matlab_app フォルダを開いて）：
%       addpath docs/fb_verification/_src
%       make_report_data
%   出力：_src/report_data.json（報告書の数値）と images/*.png（図）。報告書の HTML は build_report.py で作る。
%   データ：同梱のサンプル（sample_data/sample_alignment.csv、模擬 Wafer 5 枚）の計測値を土台に、Lot ごとのずれ
%   （平行移動・倍率・回転）と計測のばらつきを足した模擬の 10 Lot（各 Lot 1 枚）。実データは使わない。
%   条件はアプリの初期値と同じ：ばらつき＝Mark ごと・指標＝長さ |v| の 3σ・しきい値＝累積 75% の値（有効数字 2 桁）・計測マップ 2 枚・
%   振り分け＝ポアソンディスク（乱数の種 42）・並び＝日時の古い順・FB 側の割合 0.5・1 Lot ごとに次のマップ・
%   補正＝「2. 面内推定の設定」の Overlay 補正の初期値（Wafer 成分 1次・Shot ごとの成分 1次）。
N_LOTS = 10;
SEED = 20261203;            % Lot ごとのずれと計測のばらつきの乱数の種
DRIFT_SHIFT_NM = 1.5;       % Lot ごとの平行移動のばらつき（標準偏差 [nm]）
DRIFT_LINEAR_PPM = 0.01;    % Lot ごとの倍率・回転のばらつき（標準偏差 [nm/mm]）
NOISE_NM = 0.8;             % 点ごとの計測のばらつき（標準偏差 [nm]）
here = fileparts(mfilename('fullpath'));
root = fileparts(fileparts(fileparts(here)));   % matlab_app
addpath(root);
raw = alignest.readMeasurementFile(fullfile(root, 'sample_data', 'sample_alignment.csv'));
data = alignest.prepareData(raw, alignest.guessColumnMapping(raw.Properties.VariableNames));
settings = alignest.defaultSettings();
rng(SEED, 'twister');
wafers = struct("label", {}, "points", {}, "lot", {}, "dateTime", {}, "operation", {}, "eqpId", {});
drift = zeros(N_LOTS, 6);
for L = 1:N_LOTS
    unit = data.units(mod(L - 1, numel(data.units)) + 1);
    points = alignest.rotationPoints(alignest.highOrderUnitPoints(unit), unit.marks.markNo);
    drift(L, :) = [DRIFT_SHIFT_NM * randn(1, 2), DRIFT_LINEAR_PPM * randn(1, 4)];   % Tx Ty Mx My Rx Ry
    points.valueX = points.valueX + drift(L, 1) + drift(L, 3) * points.x - drift(L, 5) * points.y + NOISE_NM * randn(height(points), 1);
    points.valueY = points.valueY + drift(L, 2) + drift(L, 4) * points.y + drift(L, 6) * points.x + NOISE_NM * randn(height(points), 1);
    lot = sprintf("LOT%02d", L);
    wafers(end + 1) = struct("label", lot + "-W01", "points", points, "lot", lot, ...
        "dateTime", sprintf("2026/11/%02d 09:00:00", L), "operation", unit.operation, "eqpId", unit.eqpId); %#ok<AGROW>
end
% ばらつきと計測マップ（アプリの初期値）
variability = alignest.markVariability(wafers, level="mark");
metric = "sigma3Length";
values = variability.table.(metric);
percentile75 = alignest.stats.percentile(values(isfinite(values)), 75);
threshold = round(percentile75, 2, 'significant');   % アプリと同じく有効数字 2 桁に丸めた値をしきい値の欄に入れる
maps = alignest.rotationMaps(variability, metric, threshold, 2, assignment="poisson", seed=settings.sampling.seed, ...
    waferRadiusMm=settings.data.waferRadiusMm);
% FB の検証（並び＝日時、FB 側の割合 0.5、1 Lot ごとに次のマップ、Overlay 補正）
result = alignest.feedbackSimulation(wafers, maps, settings, order="dateTime", splitKind="ratio", splitValue=0.5, ...
    rotationLots=1, model="overlay");
full = alignest.feedbackSimulation(wafers, [], settings, order="dateTime", splitKind="ratio", splitValue=0.5, ...
    rotationLots=1, model="overlay", fullMeasurement=true);

% ---- 報告書の数値 ----
out = struct();
out.conditions = struct("nLots", N_LOTS, "noiseNm", NOISE_NM, "driftShiftNm", DRIFT_SHIFT_NM, ...
    "driftLinear", DRIFT_LINEAR_PPM, "nMarks", height(wafers(1).points), "nShots", numel(unique(wafers(1).points.shotNo)), ...
    "threshold", threshold, "metric", "長さ |v| の 3σ", "nMaps", maps.nMaps, "intervals", maps.intervals, ...
    "rankNames", maps.rankNames, "counts", maps.counts, "rates", maps.rates, "averageRate", maps.averageRate, ...
    "seed", settings.sampling.seed, "overlay", string(alignest.overlayChoice(settings).description));
nRank = arrayfun(@(r) nnz(maps.table.rank == r), 1:numel(maps.rankNames));
out.conditions.nRank = nRank;
out.thresholdDetail = struct("nValues", nnz(isfinite(values)), "min", min(values), "median", median(values, 'omitnan'), ...
    "max", max(values), "p75", percentile75, "rounded", threshold);
a = result.assignment;
out.assignment = struct("order", num2cell(a.order), "wafer", cellstr(a.wafer), "lot", cellstr(a.lot), ...
    "dateTime", cellstr(a.dateTime), "role", cellstr(a.role), "map", num2cell(a.map), "measured", num2cell(a.measured), ...
    "available", num2cell(a.available));
out.measurementRate = result.measurementRate;
% 1つの Mark で、FB 側の5 Lot の値と平均を追う（優先度 2 の Mark：2 枚に1回だけ計測する）
fbOrder = a.wafer(a.role == "FB");
rank2 = maps.table(maps.table.rank == 2, :);
exampleKey = rank2.key(1);
example = struct("key", exampleKey, "shotNo", rank2.shotNo(1), "markNo", rank2.markNo(1), "inMap1", ...
    maps.membership(maps.table.key == exampleKey, 1), "inMap2", maps.membership(maps.table.key == exampleKey, 2));
rows = struct("wafer", {}, "map", {}, "measured", {}, "valueX", {}, "valueY", {});
usedX = [];
usedY = [];
for k = 1:numel(fbOrder)
    w = wafers(string({wafers.label}) == fbOrder(k));
    p = w.points(w.points.key == exampleKey, :);
    mapNo = a.map(a.wafer == fbOrder(k));
    inMap = maps.membership(maps.table.key == exampleKey, mapNo);
    rows(end + 1) = struct("wafer", fbOrder(k), "map", mapNo, "measured", inMap, "valueX", p.valueX(1), ...
        "valueY", p.valueY(1)); %#ok<AGROW>
    if inMap
        usedX(end + 1) = p.valueX(1); %#ok<AGROW>
        usedY(end + 1) = p.valueY(1); %#ok<AGROW>
    end
end
example.rows = rows;
example.averageX = mean(usedX);
example.averageY = mean(usedY);
% 優先度 1 の Mark の例（毎回計測）
rank1 = maps.table(maps.table.rank == 1, :);
example1Key = rank1.key(1);
values1 = arrayfun(@(k) wafers(string({wafers.label}) == fbOrder(k)).points.valueX( ...
    wafers(string({wafers.label}) == fbOrder(k)).points.key == example1Key), 1:numel(fbOrder));
example.rank1 = struct("key", example1Key, "shotNo", rank1.shotNo(1), "markNo", rank1.markNo(1), "valuesX", values1, ...
    "averageX", mean(values1));
% 検証側に当てた補正：例の Mark の補正量と残差（最初の検証 Wafer）
verifyWafers = a.wafer(a.role == "検証");
firstVerify = result.points(result.points.wafer == verifyWafers(1), :);
at = firstVerify(firstVerify.key == exampleKey, :);
example.verify = struct("wafer", verifyWafers(1), "valueX", at.valueX(1), "correctionX", at.correctionX(1), ...
    "residualX", at.residualX(1), "valueY", at.valueY(1), "correctionY", at.correctionY(1), "residualY", at.residualY(1));
out.example = example;
s = result.summary;
f = full.summary;
out.summary = struct("wafer", cellstr(s.wafer), "axis", cellstr(s.axis), "n", num2cell(s.n), "nCorrected", ...
    num2cell(s.nCorrected), "before", num2cell(s.before), "residual", num2cell(s.residual), "fullResidual", ...
    num2cell(f.residual));
out.description = result.description;
out.messages = result.messages;
json = jsonencode(out, 'PrettyPrint', true);
fid = fopen(fullfile(here, 'report_data.json'), 'w', 'n', 'UTF-8');
fwrite(fid, json, 'char');
fclose(fid);

% ---- 図 ----
images = fullfile(fileparts(here), 'images');
radius = settings.data.waferRadiusMm;
% 図1：ばらつき（長さ |v| の 3σ）としきい値、優先度
figure1 = figure('Visible', 'off', 'Position', [0, 0, 1100, 480], 'Color', 'w');
tiles = tiledlayout(figure1, 1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
ax = nexttile(tiles);
histogram(ax, values, 30, 'FaceColor', [0.45, 0.62, 0.80], 'EdgeColor', 'w');
hold(ax, 'on');
xline(ax, threshold, '--', sprintf('しきい値 %g nm（累積 75%% の値 %.2f を丸めた値）', threshold, percentile75), 'Color', [0.85, 0.33, 0.10], ...
    'LineWidth', 1.5, 'LabelVerticalAlignment', 'top');
hold(ax, 'off');
xlabel(ax, 'Mark ごとの長さ |v| の 3σ [nm]（10 Lot の間のばらつき）');
ylabel(ax, 'Mark の数');
title(ax, '① Mark ごとのばらつきとしきい値');
grid(ax, 'on');
ax = nexttile(tiles);
t = maps.table;
colors = [0.85, 0.33, 0.10; 0.00, 0.45, 0.74];
hold(ax, 'on');
for r = 1:2
    mine = t.rank == r;
    scatter(ax, t.x(mine), t.y(mine), 18, colors(r, :), 'filled', 'DisplayName', maps.rankNames(r));
end
plotCircle(ax, radius);
hold(ax, 'off');
axis(ax, 'equal');
xlim(ax, [-radius, radius] * 1.05);
ylim(ax, [-radius, radius] * 1.05);
legend(ax, 'Location', 'southoutside', 'Box', 'off');
title(ax, '② 優先度（1 = 毎回、2 = 2 枚に1回）');
exportgraphics(figure1, fullfile(images, 'fig1_threshold_priority.png'), 'Resolution', 110);
close(figure1);
% 図2：計測マップ 1・2
figure2 = figure('Visible', 'off', 'Position', [0, 0, 1100, 520], 'Color', 'w');
tiles = tiledlayout(figure2, 1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
for m = 1:2
    ax = nexttile(tiles);
    measured = maps.membership(:, m);
    hold(ax, 'on');
    scatter(ax, t.x(~measured), t.y(~measured), 14, [0.80, 0.80, 0.80], 'filled', 'DisplayName', '計測しない');
    scatter(ax, t.x(measured & t.rank == 1), t.y(measured & t.rank == 1), 18, colors(1, :), 'filled', ...
        'DisplayName', '計測する（優先度 1）');
    scatter(ax, t.x(measured & t.rank == 2), t.y(measured & t.rank == 2), 18, colors(2, :), 'filled', ...
        'DisplayName', '計測する（優先度 2）');
    plot(ax, t.x(t.key == exampleKey), t.y(t.key == exampleKey), 'ks', 'MarkerSize', 12, 'LineWidth', 1.8, ...
        'DisplayName', '例の Mark（4章）');
    plotCircle(ax, radius);
    hold(ax, 'off');
    axis(ax, 'equal');
    xlim(ax, [-radius, radius] * 1.05);
    ylim(ax, [-radius, radius] * 1.05);
    legend(ax, 'Location', 'southoutside', 'Box', 'off', 'NumColumns', 2);
    title(ax, sprintf('計測マップ %d（%d 点・計測率 %.1f%%）', m, maps.counts(m), 100 * maps.rates(m)));
end
exportgraphics(figure2, fullfile(images, 'fig2_maps.png'), 'Resolution', 110);
close(figure2);
% 図3：最初の検証 Wafer の実測値・補正値・残差（矢印）
figure3 = figure('Visible', 'off', 'Position', [0, 0, 1350, 470], 'Color', 'w');
tiles = tiledlayout(figure3, 1, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
fields = {[firstVerify.valueX, firstVerify.valueY], [firstVerify.correctionX, firstVerify.correctionY], ...
    [firstVerify.residualX, firstVerify.residualY]};
names = ["実測値", "補正値（FB の補正量）", "補正残差（実測値 − 補正値）"];
scale = alignest.plot.vectorScale(vertcat(fields{:}));
allFields = vertcat(fields{:});
magnitude = max(hypot(allFields(:, 1), allFields(:, 2)), [], 'omitnan');   % 3つの図で矢印の色の範囲をそろえる
for k = 1:3
    ax = nexttile(tiles);
    alignest.plot.waferMap(ax, [firstVerify.x, firstVerify.y], fields{k}, mode="vector", scaleMmPerNm=scale, ...
        magnitudeLimit=magnitude, titleText=verifyWafers(1) + "：" + names(k), waferRadiusMm=radius, showLegend=false);
end
exportgraphics(figure3, fullfile(images, 'fig3_verify_vectors.png'), 'Resolution', 110);
close(figure3);
fprintf('report_data.json と図 3 枚を作りました。\n');
end

function plotCircle(ax, radius)
angle = linspace(0, 2 * pi, 200);
plot(ax, radius * cos(angle), radius * sin(angle), '-', 'Color', [0.5, 0.5, 0.5], 'HandleVisibility', 'off');
end
