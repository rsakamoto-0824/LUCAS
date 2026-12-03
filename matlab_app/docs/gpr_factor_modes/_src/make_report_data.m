function make_report_data()
%MAKE_REPORT_DATA GPR の質的変数の扱い方（6つ）の違いを、同じ模擬データで比べる報告書の数値を作る。
%   使い方（MATLAB で matlab_app フォルダを開いて）：
%       addpath docs/gpr_factor_modes/_src
%       make_report_data
%   出力：_src/report_data.json（報告書の数値）。報告書の HTML は build_report.py で作る（図も JSON から描く）。
%   データ：同梱のサンプル（sample_data/sample_alignment.csv）の1枚目の Wafer の座標・Scan 方向・Mark 番号だけを使い、
%   計測値は「なめらかな面内の形 + Scan 方向の効果 + Mark 番号の効果（+ その交互作用）+ 計測のばらつき」で作る
%   （答えが分かっているので、推定値を本当の値と比べられる）。実データは使わない。
%   計算はアプリと同じ alignest.models.gprFitPredict（カーネル matern52、説明変数 X,Y,半径、質的変数 Scan 方向・Mark 番号）。
N_REPEATS = 10;             % 学習パターン（ランダムに選ぶ Shot）を変えて繰り返す回数
N_TRAIN_SHOTS = 20;         % 学習に使う Shot の数（その Shot の全 Mark を学習点にする）
SEED = 20261203;            % 学習パターンと計測のばらつきの乱数の種
NOISE_NM = 0.5;             % 計測のばらつき（標準偏差 [nm]）
SCAN_EFFECT_NM = 1.5;       % Scan 方向の効果（方向 1 は +、方向 2 は −）
MARK_EFFECT_SCALE_NM = 1.2; % Mark 番号の効果の大きさ（水準ごとの値の最大）
INTERACTION_NM = 0.8;       % Scan 方向 × Mark 番号の交互作用の大きさ
KERNEL = "matern52";
FEATURE_SET = "XYR";
here = fileparts(mfilename('fullpath'));
root = fileparts(fileparts(fileparts(here)));   % matlab_app
addpath(root);
raw = alignest.readMeasurementFile(fullfile(root, 'sample_data', 'sample_alignment.csv'));
data = alignest.prepareData(raw, alignest.guessColumnMapping(raw.Properties.VariableNames));
settings = alignest.defaultSettings();
unit = data.units(1);
marks = unit.marks;
radius = settings.data.waferRadiusMm;
[modes, modeLabels] = alignest.models.gprFactorModes();
direction = marks.direction(:);
markNo = marks.markNo(:);
markLevels = unique(markNo);
nMarkLevels = numel(markLevels);
% 本当の値：なめらかな面内の形と、質的変数の効果（和が 0 になるように決める）
xn = marks.x(:) / radius;
yn = marks.y(:) / radius;
smooth = 4 * (xn .^ 2 + yn .^ 2) - 2 * xn + 3 * sin(pi * xn) .* cos(pi * yn);
markValues = MARK_EFFECT_SCALE_NM * linspace(-1, 1, nMarkLevels).';
markValues = markValues([2:2:end, 1:2:end]);   % 並びを入れ替えて、Mark 番号の順と効果の大きさの順を変える
markValues = markValues - mean(markValues);
interactionValues = INTERACTION_NM * (-1) .^ (1:nMarkLevels).';
interactionValues = interactionValues - mean(interactionValues);
scanSign = 3 - 2 * direction;        % 方向 1 → +1、方向 2 → −1
[~, markIndex] = ismember(markNo, markLevels);
scenarioNames = ["none", "main", "interaction"];
scenarioLabels = ["質的変数の効果なし", "主効果だけ（Scan 方向・Mark 番号）", "主効果＋交互作用（Scan 方向 × Mark 番号）"];
truths = {smooth, smooth + SCAN_EFFECT_NM * scanSign + markValues(markIndex), ...
    smooth + SCAN_EFFECT_NM * scanSign + markValues(markIndex) + scanSign .* interactionValues(markIndex)};
features = alignest.basis.distanceFeatures(marks.x(:), marks.y(:), FEATURE_SET, radius);
groups = alignest.basis.featureGroups(FEATURE_SET);
nShots = numel(unit.shots.shotNo);
shotOfMark = marks.shotIndex(:);
rng(SEED, 'twister');
patterns = cell(1, N_REPEATS);
noises = cell(1, N_REPEATS);
for r = 1:N_REPEATS
    patterns{r} = sort(randperm(nShots, N_TRAIN_SHOTS));
    noises{r} = NOISE_NM * randn(numel(xn), 1);
end
% 1回目の呼び出しは関数の読み込みの時間がかかるので、計る前に1回動かしておく（処理時間を扱い方どうしで比べるため）
warmTrain = find(ismember(shotOfMark, patterns{1}));
alignest.models.gprFitPredict(features(warmTrain, :), features(1, :), groups, truths{1}(warmTrain), KERNEL, "none", ...
    struct("scanTrain", direction(warmTrain), "scanTest", direction(1), "markTrain", markNo(warmTrain), ...
    "markTest", markNo(1)));
rows = struct("scenario", {}, "mode", {}, "repeat", {}, "rmse", {}, "rmseMeasured", {}, "seconds", {}, ...
    "scanEffect", {}, "tauScan", {}, "tauMark", {}, "tauScanMark", {}, "noiseStd", {}, "nTrain", {}, "nTest", {});
for s = 1:numel(scenarioNames)
    for r = 1:N_REPEATS
        train = find(ismember(shotOfMark, patterns{r}));
        test = find(~ismember(shotOfMark, patterns{r}));
        measured = truths{s} + noises{r};
        factors = struct("scanTrain", direction(train), "scanTest", direction(test), ...
            "markTrain", markNo(train), "markTest", markNo(test));
        for m = 1:numel(modes)
            timer = tic;
            result = alignest.models.gprFitPredict(features(train, :), features(test, :), groups, measured(train), ...
                KERNEL, modes(m), factors);
            seconds = toc(timer);
            scanEffect = NaN;   % 効果コードの Scan 方向の列の係数（方向 1 の効果。本当の値は SCAN_EFFECT_NM）
            if any(modes(m) == ["basis", "basis_int", "backfit"]) && ~isempty(result.factorEffects)
                scanEffect = result.factorEffects(1);
            end
            rows(end + 1) = struct("scenario", scenarioNames(s), "mode", modes(m), "repeat", r, ...
                "rmse", sqrt(mean((result.prediction - truths{s}(test)) .^ 2)), ...
                "rmseMeasured", sqrt(mean((result.prediction - measured(test)) .^ 2)), "seconds", seconds, ...
                "scanEffect", scanEffect, "tauScan", tauOf(result, "scan"), "tauMark", tauOf(result, "mark"), ...
                "tauScanMark", tauOf(result, "scan_mark"), "noiseStd", result.noiseStd, ...
                "nTrain", numel(train), "nTest", numel(test)); %#ok<AGROW>
        end
    end
end
% ---- 報告書の数値 ----
out = struct();
out.conditions = struct("nRepeats", N_REPEATS, "nTrainShots", N_TRAIN_SHOTS, "nShots", nShots, ...
    "nMarks", numel(xn), "nMarkLevels", nMarkLevels, "noiseNm", NOISE_NM, "scanEffectNm", SCAN_EFFECT_NM, ...
    "markValues", markValues.', "markLevels", markLevels.', "interactionValues", interactionValues.', ...
    "kernel", KERNEL, "featureSet", FEATURE_SET, "seed", SEED, "nTrainMean", mean([rows.nTrain]), ...
    "nTestMean", mean([rows.nTest]));
out.modes = modes;
out.modeLabels = modeLabels;
out.scenarios = scenarioNames;
out.scenarioLabels = scenarioLabels;
summary = struct("scenario", {}, "mode", {}, "rmseMean", {}, "rmseStd", {}, "rmseMeasuredMean", {}, "secondsMean", {}, ...
    "scanEffectMean", {}, "tauScanMean", {}, "tauMarkMean", {}, "tauScanMarkMean", {}, "noiseStdMean", {}, "wins", {});
for s = scenarioNames
    inScenario = [rows.scenario] == s;
    rmseMatrix = reshape([rows(inScenario).rmse], numel(modes), []);   % 扱い方 × 繰り返し
    [~, best] = min(rmseMatrix, [], 1);
    for m = 1:numel(modes)
        pick = rows(inScenario & [rows.mode] == modes(m));
        summary(end + 1) = struct("scenario", s, "mode", modes(m), "rmseMean", mean([pick.rmse]), ...
            "rmseStd", std([pick.rmse]), "rmseMeasuredMean", mean([pick.rmseMeasured]), ...
            "secondsMean", mean([pick.seconds]), "scanEffectMean", mean([pick.scanEffect]), ...
            "tauScanMean", mean([pick.tauScan]), "tauMarkMean", mean([pick.tauMark]), ...
            "tauScanMarkMean", mean([pick.tauScanMark]), "noiseStdMean", mean([pick.noiseStd]), ...
            "wins", nnz(best == m)); %#ok<AGROW>
    end
end
out.summary = summary;
out.rows = rows;
out.matlab = version;
out.generated = char(datetime('now', 'Format', 'yyyy/MM/dd HH:mm'));
text = jsonencode(out, 'PrettyPrint', true);
text = regexprep(text, 'NaN', 'null');
fid = fopen(fullfile(here, 'report_data.json'), 'w', 'n', 'UTF-8');
cleanup = onCleanup(@() fclose(fid));
fwrite(fid, text, 'char');
fprintf('report_data.json を書き出しました（%d 行）\n', numel(rows));
end

function value = tauOf(result, name)
% 加法カーネルの質的変数の項の大きさ τ（その項が無ければ NaN）
value = NaN;
if isfield(result.tau, name)
    value = result.tau.(name);
end
end
