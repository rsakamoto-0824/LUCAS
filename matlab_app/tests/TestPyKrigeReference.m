classdef TestPyKrigeReference < matlab.unittest.TestCase
    %TESTPYKRIGEREFERENCE 通常 Kriging・Universal Kriging を PyKrige 1.7.3 と点ごとに照合する。
    %   基準値は tests/reference/pykrige_reference.json（make_pykrige_reference.py で作る。入力は python_reference.json の
    %   模擬データ：Wafer 3枚 × 10・20 Shot、XY は2次元・XYR は3次元、5 種類のバリオグラム、X・Y 成分）。
    %   - 自動の当てはめ（240 件）：経験バリオグラム・推定値を照合する。推定値の差の許容は 1e-6 nm と、PyKrige 自身の
    %     結果のぶれ（SciPy の止める条件によるもの intrinsic と、丸め誤差ほどの入力のずれによるもの roundoff）の
    %     SPREAD_FACTOR 倍の大きい方。連立方程式の条件が悪く LUCAS が安定化した例は分けて数え、PyKrige より
    %     真値に近いことを確かめる。
    %   - 係数を与えた推定（80 件）：exact_values の True・False とも、条件の良い例は 1e-6 nm 以内。
    %   - pseudo_inv=True（3 件）・評価と未知の座標の推定が同じ計算を使うこと。

    properties (Constant)
        PREDICTION_TOLERANCE = 1e-6       % 推定値の差の目安 [nm]
        SPREAD_FACTOR = 3                 % PyKrige 自身のぶれの何倍まで許すか
        WELL_CONDITIONED = 1e-10          % 連立方程式の逆条件数がこれ以上なら「条件が良い」
        N_COINCIDENT = 3                  % fixed の評価点の後ろに足した学習点の数
    end

    properties
        Reference
        Inputs
        Features
        Root
    end

    methods (TestClassSetup)
        function loadReference(testCase)
            testCase.Root = fileparts(fileparts(mfilename('fullpath')));
            addpath(testCase.Root);
            folder = fullfile(testCase.Root, 'tests', 'reference');
            testCase.Reference = jsondecode(fileread(fullfile(folder, 'pykrige_reference.json')));
            testCase.Inputs = jsondecode(fileread(fullfile(folder, 'python_reference.json')));
            layout = testCase.Inputs.layout;
            x = (layout.Xmm + layout.markXmm) / layout.wafer_radius_mm;
            y = (layout.Ymm + layout.markYmm) / layout.wafer_radius_mm;
            testCase.Features = struct("XY", [x, y], "XYR", [x, y, hypot(x, y)]);
        end
    end

    methods (Test)
        function autoFitMatchesPyKrige(testCase)
            cases = testCase.Reference.auto;
            summary = zeros(numel(cases), 4);   % 推定値の差、許容、安定化したか、PyKrige のぶれ
            for k = 1:numel(cases)
                item = cases(k);
                [model, y, truth] = caseModel(testCase, item, []);
                result = alignest.models.krigingFitPredict(model, y);
                label = caseLabel(item);
                testCase.verifyEqual(result.lags, item.lags, 'RelTol', 1e-12, label + " 経験バリオグラムの距離");
                testCase.verifyEqual(result.semivariance, item.semivariance, 'RelTol', 1e-10, label + " 経験バリオグラム");
                spread = max(item.intrinsic, item.roundoff);
                tolerance = max(testCase.PREDICTION_TOLERANCE, testCase.SPREAD_FACTOR * spread);
                difference = max(abs(result.prediction - item.prediction));
                summary(k, :) = [difference, tolerance, result.stabilized, spread];
                if result.stabilized
                    % 条件の悪い連立方程式（PyKrige でも推定値が崩れる）：安定化した推定値は PyKrige より真値に近い
                    testCase.verifyLessThan(item.rcond, testCase.WELL_CONDITIONED, label + " 条件の良い例は安定化しない");
                    testCase.verifyLessThanOrEqual(rmse(result.prediction, truth), rmse(item.prediction, truth), ...
                        label + " 安定化した推定値の誤差");
                    testCase.verifyGreaterThan(result.jitter, 0);
                else
                    testCase.verifyLessThanOrEqual(difference, tolerance, label + " 推定値（PyKrige との差）");
                end
            end
            stable = summary(:, 3) == 0;
            fprintf(['Kriging の自動の当てはめ %d 件（PyKrige %s）：安定化 %d 件。それ以外 %d 件の推定値の差は最大 %.2e nm、' ...
                '1e-6 nm 以内 %d 件、PyKrige 自身のぶれ（最大 %.2e nm）を超えた例 %d 件\n'], numel(cases), ...
                testCase.Reference.versions.pykrige, sum(~stable), sum(stable), max(summary(stable, 1)), ...
                sum(summary(stable, 1) <= testCase.PREDICTION_TOLERANCE), max(summary(stable, 4)), ...
                sum(summary(stable, 1) > max(summary(stable, 4), testCase.PREDICTION_TOLERANCE)));
            % PyKrige 自身のぶれが小さい例（1e-7 nm 以下）は、すべて 1e-6 nm 以内
            tight = stable & summary(:, 4) <= 1e-7;
            testCase.verifyLessThanOrEqual(max(summary(tight, 1)), testCase.PREDICTION_TOLERANCE);
        end

        function universalPowerRegressionCase(testCase)
            % 以前の版で PyKrige と別の解（べき指数が上限 1.999）を選び、真値の RMSE が 6.50 nm（PyKrige 2.82 nm）だった例
            item = findCase(testCase.Reference.auto, "20", "XYR", "UK", "power", 0, 0);
            [model, y, truth] = caseModel(testCase, item, []);
            result = alignest.models.krigingFitPredict(model, y);
            testCase.verifyLessThanOrEqual(max(abs(result.prediction - item.prediction)), testCase.PREDICTION_TOLERANCE);
            testCase.verifyEqual(result.params, item.params, 'RelTol', 1e-6, 'AbsTol', 1e-9);
            testCase.verifyLessThan(result.params(2), 1.9, "べき指数が上限に張り付かない");
            testCase.verifyEqual(rmse(result.prediction, truth), rmse(item.prediction, truth), 'AbsTol', 1e-6);
            testCase.verifyLessThan(rmse(result.prediction, truth), 3);
        end

        function fixedParamsMatchPyKrige(testCase)
            worst = [0, 0];
            nIll = 0;
            for item = testCase.Reference.fixed.'
                [model, y] = caseModel(testCase, item, testCase.N_COINCIDENT);
                label = caseLabel(item);
                exact = alignest.models.krigingFitPredict(model, y, fixedParams=item.params, stabilize=false);
                smooth = alignest.models.krigingFitPredict(model, y, fixedParams=item.params, stabilize=false, exactValues=false);
                coincident = numel(item.prediction) - testCase.N_COINCIDENT + 1:numel(item.prediction);
                if exact.conditionReciprocal < testCase.WELL_CONDITIONED
                    nIll = nIll + 1;   % 条件の悪い例は丸め誤差が大きく増えるので数えるだけ
                    continue
                end
                differences = [max(abs(exact.prediction - item.prediction)), ...
                    max(abs(smooth.prediction(coincident) - item.prediction_not_exact))];
                worst = max(worst, differences);
                testCase.verifyLessThanOrEqual(differences(1), testCase.PREDICTION_TOLERANCE, label + " exact_values=True");
                testCase.verifyLessThanOrEqual(differences(2), testCase.PREDICTION_TOLERANCE, label + " exact_values=False");
                % exact_values=True なら学習点と重なる点は計測値そのもの
                testCase.verifyEqual(exact.prediction(coincident), y(1:testCase.N_COINCIDENT), 'AbsTol', testCase.PREDICTION_TOLERANCE, label);
            end
            fprintf(['Kriging の係数を与えた推定 %d 件：条件の良い %d 件の差は最大 %.2e nm（exact_values=True）・' ...
                '%.2e nm（False）、条件の悪い例 %d 件\n'], numel(testCase.Reference.fixed), ...
                numel(testCase.Reference.fixed) - nIll, worst, nIll);
        end

        function pseudoInverseMatchesPyKrige(testCase)
            for item = testCase.Reference.pinv.'
                [model, y] = caseModel(testCase, item, []);
                result = alignest.models.krigingFitPredict(model, y, fixedParams=item.params, pseudoInv=true);
                testCase.verifyEqual(result.solver, "pinv");
                testCase.verifyFalse(result.stabilized);
                difference = max(abs(result.prediction - item.prediction));
                plain = alignest.models.krigingFitPredict(model, y, fixedParams=item.params, stabilize=false);
                fprintf('Kriging の擬似逆行列 %s：PyKrige との差 %.2e nm（逆条件数 %.1e）\n', caseLabel(item), ...
                    difference, plain.conditionReciprocal);
                if plain.conditionReciprocal >= testCase.WELL_CONDITIONED
                    testCase.verifyLessThanOrEqual(difference, testCase.PREDICTION_TOLERANCE, caseLabel(item));
                else
                    testCase.verifyLessThanOrEqual(difference, 1e-3, caseLabel(item));
                end
            end
        end

        function evaluationAndTargetsUseTheSameKriging(testCase)
            % 評価（estimateWafer）と未知の座標の推定（predictTargets）の Kriging は krigingFitPredict と同じ推定値
            raw = alignest.readMeasurementFile(fullfile(testCase.Root, 'sample_data', 'sample_alignment.csv'));
            data = alignest.prepareData(raw, alignest.guessColumnMapping(raw.Properties.VariableNames));
            settings = alignest.defaultSettings();
            settings.evaluation.removeLinear = false;
            settings.evaluation.excludeOutliers = false;
            settings.methods.kriging.ordinary = true;
            settings.methods.kriging.universal = true;
            settings.methods.kriging.variograms = ["power", "spherical"];
            settings.methods.featureSets = ["XY", "XYR"];
            methods = alignest.buildMethodList(settings.methods);
            unit = data.units(1);
            trainShots = 1:2:numel(unit.shots.shotNo);
            marks = unit.marks;
            for id = ["OK_power_XYR", "UK_spherical_XY"]
                method = methods(string({methods.id}) == id);
                testCase.assertNumElements(method, 1, id);
                reference = alignest.estimateWafer(unit, trainShots, method, settings);
                train = find(alignest.trainingMarks(unit, trainShots) & marks.validY);
                test = reference.testIndex.Y;
                features = alignest.basis.distanceFeatures(marks.x, marks.y, method.featureSet, settings.data.waferRadiusMm);
                kinds = struct("OK", "ordinary", "UK", "universal");
                model = alignest.models.krigingSetup(features(train, :), features(test, :), kinds.(method.family), ...
                    method.variant, 6);
                direct = alignest.models.krigingFitPredict(model, marks.measY(train));
                testCase.verifyEqual(reference.estimate.Y, direct.prediction, 'AbsTol', 1e-9, id + " 評価");
                rows = test(1:5);
                targets = alignest.targetTemplate(numel(rows));
                targets.Xmm = marks.Xmm(rows);
                targets.Ymm = marks.Ymm(rows);
                targets.markXmm = marks.markXmm(rows);
                targets.markYmm = marks.markYmm(rows);
                targets.markNo = marks.markNo(rows);
                targets.shotNo = marks.shotNo(rows);
                predicted = alignest.predictTargets(unit, trainShots, method, settings, targets);
                testCase.verifyEqual(predicted.table.estimateY, direct.prediction(1:5), 'AbsTol', 1e-9, id + " 未知の座標");
            end
        end
    end
end

function [model, y, truth] = caseModel(testCase, item, nCoincident)
% 基準値の1件の Kriging の前計算（nCoincident を与えると評価点の後ろに学習点の先頭を足す）
kinds = struct("OK", "ordinary", "UK", "universal");
inputs = testCase.Inputs;
train = ismember(inputs.layout.shot_index, inputs.levels.("x" + string(item.level)).shot_indices);
features = testCase.Features.(item.feature);
trainFeatures = features(train, :);
testFeatures = features(~train, :);
if ~isempty(nCoincident)
    testFeatures = [testFeatures; trainFeatures(1:nCoincident, :)];
end
model = alignest.models.krigingSetup(trainFeatures, testFeatures, kinds.(item.family), string(item.variogram), ...
    testCase.Reference.settings.nlags);
measured = inputs.wafers(item.wafer + 1).measured;
y = measured(train, item.axis + 1);
truth = inputs.wafers(item.wafer + 1).truth(~train, item.axis + 1);
end

function item = findCase(cases, level, feature, family, variogram, wafer, axis)
keep = arrayfun(@(c) string(c.level) == level && string(c.feature) == feature && string(c.family) == family && ...
    string(c.variogram) == variogram && c.wafer == wafer && c.axis == axis, cases);
item = cases(keep);
end

function label = caseLabel(item)
label = sprintf("%s Shot %s %s %s wafer%d axis%d", string(item.level), item.feature, item.family, item.variogram, ...
    item.wafer, item.axis);
end

function value = rmse(prediction, truth)
value = sqrt(mean((prediction - truth) .^ 2));
end
