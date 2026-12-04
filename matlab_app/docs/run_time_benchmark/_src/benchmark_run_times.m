function benchmark_run_times(options)
%BENCHMARK_RUN_TIMES この PC で手法ごと・学習点の数ごとの推定の時間と、学習パターンを作る時間を測り、
%   評価にかかる時間の目安のモデル（+alignest/runTimeModel.m）を作り直す。
%   benchmark_run_times()                 % 同梱のサンプルデータで測る（約 30〜60 分）
%   benchmark_run_times(shotCounts=[10 25 50], quick=true)
%   測り方：
%     - データは sample_data/sample_alignment.csv の 1 枚目の Wafer（99 Shot・396 Mark）。
%     - 手法は「すべて選ぶ」（alignest.recommendedMethods("all")）の説明変数 X,Y,半径の手法に、GAM のガウス過程の形状関数
%       （項ごとに spline・gp）と質的変数なし、TPS の平滑化（gcv・なし・固定の λ）を足したもの。
%     - 学習 Shot は shotCounts の数だけ乱数で選ぶ（種は固定）。残りの Shot の Mark を推定する（アプリの評価と同じ）。
%     - 初回だけかかる時間を除くため、手法ごとに 1 回空で動かしてから測る。速い手法（QUICK_SECONDS 未満）は 3 回測った中央値。
%     - 手法の「時間の種類」（alignest.methodTimeClass）ごとに、時間 t = a × n^p（n は学習に使う Mark の数）を
%       対数で最小二乗に当てはめる（p は 0〜MAX_EXPONENT に収める）。
%     - 学習パターン：I 最適・D 最適（Shot 単位）は学習 Shot 10・20・40、Mark 単位の I 最適は 1 Shot あたり 1・2 点で測り、
%       初期配置 1 つ・学習 Shot（Mark）1 つあたりの秒数の中央値を求める（alignest.planSecondsGuide の係数）。
%     - 推定のほかの手間：初期設定に近い評価（推奨の手法・I 最適）を全 Wafer で実行し、1 条件あたりの残りの時間を求める。
%   書き出すもの：docs/run_time_benchmark/run_times_raw.csv（測った時間）、run_times_fit.csv（当てはめた a・p）、
%   plan_times_raw.csv（学習パターンを作る時間）、
%   +alignest/runTimeModel.m（アプリが読むモデル。手で直さない）。
arguments
    options.shotCounts double = [10, 25, 50]
    options.quick (1, 1) logical = false   % true なら手法を減らして試す（作るモデルは書き出さない）
    options.reuseRaw (1, 1) logical = false   % true なら測った時間（run_times_raw.csv）を読んで、手法の時間は測り直さない
end
QUICK_SECONDS = 0.5;       % これより速い手法は 3 回測って中央値にする（ぶれが大きいため）
MAX_EXPONENT = 3;          % 学習点の数に対する時間の伸び方の上限（GPR の行列分解は約 3 乗）
SEED = 20261204;
here = fileparts(mfilename('fullpath'));
studyFolder = fileparts(here);
appRoot = fileparts(fileparts(studyFolder));
addpath(appRoot);
raw = alignest.readMeasurementFile(fullfile(appRoot, 'sample_data', 'sample_alignment.csv'));
data = alignest.prepareData(raw, alignest.guessColumnMapping(raw.Properties.VariableNames));
unit = data.units(1);
settings = alignest.defaultSettings();
settings.methods = benchmarkMethods(options.quick);
methods = alignest.buildMethodList(settings.methods);
nShotsAll = numel(unit.shots.shotNo);
rawFile = fullfile(studyFolder, 'run_times_raw.csv');
if options.reuseRaw
    rawTable = readtable(rawFile, 'TextType', 'string');
    methods = methods([]);
end
rows = cell(0, 7);
fprintf('手法 %d 個 × 学習 Shot %s\n', numel(methods), mat2str(options.shotCounts));
for m = 1:numel(methods)
    method = methods(m);
    classKey = alignest.methodTimeClass(method);
    rng(SEED);
    try
        alignest.estimateWafer(unit, sort(randperm(nShotsAll, options.shotCounts(1))), method, settings);   % 空で動かす
    catch err
        fprintf('  %s：%s\n', method.id, err.message);
        continue
    end
    for nShots = options.shotCounts
        rng(SEED + nShots);
        training = sort(randperm(nShotsAll, nShots));
        nMarks = nnz(alignest.trainingMarks(unit, training));
        seconds = timeOnce(unit, training, method, settings);
        if seconds < QUICK_SECONDS
            seconds = median([seconds, timeOnce(unit, training, method, settings), timeOnce(unit, training, method, settings)]);
        end
        rows(end + 1, :) = {classKey, string(method.family), string(method.variant), string(method.factorMode), ...
            nShots, nMarks, seconds}; %#ok<AGROW>
    end
    fprintf('%3d/%d %-45s %s 秒\n', m, numel(methods), classKey, mat2str(round([rows{end - numel(options.shotCounts) + 1:end, 7}], 3)));
end
if ~options.reuseRaw
    rawTable = cell2table(rows, 'VariableNames', ["classKey", "family", "variant", "factorMode", "nShots", "nMarks", "seconds"]);
    if ~options.quick
        writetable(rawTable, rawFile);   % 先に書き出す（後の段階で止まっても測り直さずに済む）
    end
end
fit = fitClasses(rawTable, MAX_EXPONENT);
[shotCoefficient, markCoefficient, planRows] = planCoefficients(unit, settings);
fprintf('学習パターン：Shot 単位 %.4f 秒、Mark 単位 %.4f 秒（初期配置 1 つ・1 点あたり）\n', shotCoefficient, markCoefficient);
overheadSeconds = runOverhead(data, settings);
fprintf('推定のほかの手間：1 条件あたり %.4f 秒\n', overheadSeconds);
if options.quick
    disp(fit)
    return
end
writetable(fit, fullfile(studyFolder, 'run_times_fit.csv'));
writetable(planRows, fullfile(studyFolder, 'plan_times_raw.csv'));
writeModel(fullfile(appRoot, '+alignest', 'runTimeModel.m'), fit, shotCoefficient, markCoefficient, ...
    overheadSeconds, [min(rawTable.nMarks), max(rawTable.nMarks)]);
fprintf('書き出しました：%s\n', fullfile(appRoot, '+alignest', 'runTimeModel.m'));
end

function methods = benchmarkMethods(quick)
methods = alignest.recommendedMethods("all");
methods.featureSets = "XYR";
methods.tps.smoothing = ["gcv", "none", "fixed"];
methods.gam.shapes = struct("xy", ["spline", "gp"], "r", ["spline", "gp"]);
methods.gam.factorModes = ["factor", "none"];
if quick
    methods.gpr.kernels = ["matern52", "ardmatern52"];
    methods.gpr.factorModes = ["none", "additive"];
    methods.kriging.variograms = "exponential";
end
end

function seconds = timeOnce(unit, training, method, settings)
timer = tic;
alignest.estimateWafer(unit, training, method, settings);
seconds = toc(timer);
end

function fit = fitClasses(rawTable, maxExponent)
% 時間の種類ごとに log t = log a + p log n を最小二乗で当てはめる（p は 0〜maxExponent）
classes = unique(rawTable.classKey, 'stable');
coefficient = zeros(numel(classes), 1);
exponent = zeros(numel(classes), 1);
for k = 1:numel(classes)
    picked = rawTable.classKey == classes(k);
    x = log(rawTable.nMarks(picked));
    y = log(max(rawTable.seconds(picked), 1e-4));
    p = 0;
    if numel(unique(x)) >= 2
        slope = polyfit(x, y, 1);
        p = min(max(slope(1), 0), maxExponent);
    end
    exponent(k) = p;
    coefficient(k) = exp(mean(y - p * x));
end
fit = table(classes, coefficient, exponent, 'VariableNames', ["classKey", "coefficient", "exponent"]);
end

function [shotCoefficient, markCoefficient, planRows] = planCoefficients(unit, settings)
% 交換法の時間を、初期配置 1 つ・学習 Shot（Mark）1 つあたり（候補の数で割り戻す）に直す
REFERENCE_CANDIDATES = 99;   % alignest.exchangeSecondsGuide の基準の候補 Shot 数
REFERENCE_MARKS = 396;       % alignest.planSecondsGuide の基準の候補 Mark 数
sampling = settings.sampling;
radius = settings.data.waferRadiusMm;
shots = unit.shots;
candidateShots = find(shots.nValidX + shots.nValidY > 0);
nCandidateShots = numel(candidateShots);
nCandidateMarks = nnz(ismember(unit.marks.shotIndex, candidateShots) & (unit.marks.validX | unit.marks.validY));
nStarts = sampling.exchangeStarts;
rows = cell(0, 4);
for type = ["ioptimal", "doptimal"]
    for nShots = [10, 20, 40]
        sampling.method = type;
        sampling.nShots = nShots;
        spec = alignest.buildPlanSpecs(sampling);
        timer = tic;
        alignest.planTrainingShots(unit, spec(1), sampling, radius);
        seconds = toc(timer);
        rows(end + 1, :) = {type, nShots, seconds, ...
            seconds / (nShots * nStarts * nCandidateShots / REFERENCE_CANDIDATES)}; %#ok<AGROW>
    end
end
for markPerShot = [1, 2]
    sampling.method = "mark";
    sampling.markPerShot = markPerShot;
    spec = alignest.buildPlanSpecs(sampling);
    nMarks = round(markPerShot * nCandidateShots);
    timer = tic;
    alignest.planTrainingShots(unit, spec(1), sampling, radius);
    seconds = toc(timer);
    rows(end + 1, :) = {"mark", nMarks, seconds, ...
        seconds / (nMarks * nStarts * nCandidateMarks / REFERENCE_MARKS)}; %#ok<AGROW>
end
planRows = cell2table(rows, 'VariableNames', ["type", "count", "seconds", "secondsPerPointStart"]);
shotCoefficient = median(planRows.secondsPerPointStart(planRows.type ~= "mark"));
markCoefficient = median(planRows.secondsPerPointStart(planRows.type == "mark"));
end

function overheadSeconds = runOverhead(data, settings)
% 評価（alignest.runEvaluation）の 1 条件あたりの、推定と学習パターンを作るほかの時間（指標の計算・Overlay 補正・表に
% まとめるなど）。初期設定の手法・学習パターンで全 Wafer を評価し、(全体 − 推定の時間の和 − 学習パターンの時間の和) / 条件の数
settings.methods = alignest.recommendedMethods("recommended");
settings.sampling.exchangeStarts = 1;
alignest.runEvaluation(data, settings);   % 空で動かす
results = alignest.runEvaluation(data, settings);
planSeconds = sum([results.plans.seconds]);
nRuns = height(results.table);
overheadSeconds = max(0, (results.elapsedSeconds - sum(results.table.seconds) - planSeconds) / nRuns);
end

function writeModel(file, fit, shotCoefficient, markCoefficient, overheadSeconds, markRange)
[~, cpu] = system('sysctl -n machdep.cpu.brand_string 2>/dev/null');
cpu = strtrim(string(cpu));
if cpu == ""
    cpu = string(computer('arch'));
end
lines = [
    "function model = runTimeModel()"
    "%RUNTIMEMODEL 評価にかかる時間の目安のモデル（alignest.estimateRunSeconds・planSecondsGuide が使う）。"
    "%   docs/run_time_benchmark/_src/benchmark_run_times.m が作ったファイル。手で直さない（測り直すときはスクリプトを実行する）。"
    "%   model.classes の手法の種類（alignest.methodTimeClass）ごとに、1 Wafer・1 学習パターンの推定の時間 [秒] を"
    "%   coefficient × (学習に使う Mark の数) ^ exponent とする。測った学習 Mark の数は model.measuredMarks の範囲。"
    "%   model.secondsPerShotStart・secondsPerMarkStart は、交換法（I 最適・D 最適）の初期配置 1 つ・学習 Shot（Mark）1 つ"
    "%   あたりの秒数（候補 99 Shot・396 Mark のとき）。model.overheadSecondsPerRun は、1 条件ごとに推定のほかにかかる秒数"
    "%   （指標の計算・Overlay 補正・表にまとめるなど）。"
    "model.measuredOn = """ + string(datetime('now', 'Format', 'yyyy-MM-dd')) + """;"
    "model.machine = """ + replace(cpu, """", "") + """;"
    "model.matlabRelease = """ + string(version('-release')) + """;"
    "model.measuredMarks = " + mat2str(markRange) + ";"
    "model.secondsPerShotStart = " + sprintf('%.6g', shotCoefficient) + ";"
    "model.secondsPerMarkStart = " + sprintf('%.6g', markCoefficient) + ";"
    "model.overheadSecondsPerRun = " + sprintf('%.6g', overheadSeconds) + ";"
    "model.classes = ["
    ];
lines = [lines; "    """ + fit.classKey + """"; "    ];"; "model.coefficient = ["];
lines = [lines; "    " + compose("%.6g", fit.coefficient); "    ];"; "model.exponent = ["];
lines = [lines; "    " + compose("%.4f", fit.exponent); "    ];"; "end"];
writelines(lines, file);
end
