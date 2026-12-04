function results = check_run_estimates()
%CHECK_RUN_ESTIMATES 時間の目安（alignest.estimateRunSeconds）と、実際に評価（alignest.runEvaluation）にかかった時間を比べる。
%   results = check_run_estimates()
%   同梱のサンプルデータ（5 Wafer）で、手法・学習パターンの違う条件を評価し、目安と実際の時間 [秒] を表にして
%   docs/run_time_benchmark/estimate_check.csv に書く。以前の目安（1 条件 2 秒、ν を指定した Matérn は 6 秒）も並べる。
%   runTimeModel.m を作った PC と同じ PC で実行すること（PC が違えば実際の時間も違う）。
OLD_SECONDS_PER_RUN = 2;     % 以前の目安の1条件あたりの秒数
OLD_MATERN_NU_FACTOR = 3;    % 以前の目安の ν を指定した Matérn の倍率
here = fileparts(mfilename('fullpath'));
studyFolder = fileparts(here);
appRoot = fileparts(fileparts(studyFolder));
addpath(appRoot);
raw = alignest.readMeasurementFile(fullfile(appRoot, 'sample_data', 'sample_alignment.csv'));
data = alignest.prepareData(raw, alignest.guessColumnMapping(raw.Properties.VariableNames));
conditions = buildConditions();
rows = cell(0, 7);
alignest.runEvaluation(data, conditions(1).settings);   % 初回だけかかる時間を除くため、空で動かす
for k = 1:numel(conditions)
    settings = conditions(k).settings;
    [estimate, detail] = alignest.estimateRunSeconds(data.units, settings);
    methods = alignest.activeMethods(settings);
    weights = ones(1, numel(methods));
    weights(contains(string({methods.variant}), "_nu")) = OLD_MATERN_NU_FACTOR;
    oldEstimate = OLD_SECONDS_PER_RUN * detail.nRuns / numel(methods) * sum(weights) + detail.planSeconds;
    timer = tic;
    alignest.runEvaluation(data, settings);
    actual = toc(timer);
    rows(end + 1, :) = {conditions(k).name, detail.nRuns, actual, estimate, oldEstimate, estimate / actual, ...
        oldEstimate / actual}; %#ok<AGROW>
    fprintf('%-40s 条件 %4d：実際 %7.1f 秒、目安 %7.1f 秒（%.2f 倍）、以前の目安 %7.1f 秒（%.1f 倍）\n', ...
        conditions(k).name, detail.nRuns, actual, estimate, estimate / actual, oldEstimate, oldEstimate / actual);
end
results = cell2table(rows, 'VariableNames', ["condition", "nRuns", "actualSeconds", "estimateSeconds", ...
    "oldEstimateSeconds", "estimateRatio", "oldEstimateRatio"]);
writetable(results, fullfile(studyFolder, 'estimate_check.csv'));
end

function conditions = buildConditions()
base = alignest.defaultSettings();
conditions = struct("name", {}, "settings", {});
conditions(end + 1) = struct("name", "初期設定（GPR 加法カーネル・I 最適 13 通り）", "settings", base);
settings = base;
settings.methods = alignest.recommendedMethods("recommended");
settings.sampling.nShots = [10, 20, 40];
conditions(end + 1) = struct("name", "推奨の組み合わせ・I 最適 10/20/40", "settings", settings);
settings = base;
settings.methods = alignest.recommendedMethods("none");
settings.methods.gpr.enabled = true;
settings.methods.gpr.kernels = ["matern52", "ardmatern52", "matern"];
settings.methods.gpr.factorModes = ["none", "additive", "backfit"];
settings.methods.kriging.ordinary = true;
settings.methods.kriging.universal = true;
settings.methods.tps.enabled = true;
settings.methods.zernike.enabled = true;
settings.sampling.method = ["ioptimal", "random"];
settings.sampling.nShots = [20, 40];
conditions(end + 1) = struct("name", "GPR 9・Kriging・TPS・Zernike・I 最適とランダム", "settings", settings);
settings = base;
settings.methods = alignest.recommendedMethods("recommended");
settings.sampling.unit = "mark";
settings.sampling.method = "mark";
settings.sampling.markPerShot = [1, 2];
conditions(end + 1) = struct("name", "推奨の組み合わせ・Mark 単位の I 最適 1/2 点", "settings", settings);
end
