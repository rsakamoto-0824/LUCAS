classdef TestResultsRotationAdditions < matlab.unittest.TestCase
    %TESTRESULTSROTATIONADDITIONS 2026-12 に足した画面の機能を確かめる：結果一覧（散布図の軸の入れ替え・カテゴリごとの図、
    %   残差の箱ひげ図の水準ごとの RMSE・MAE・R²、計測を足す場所の Overlay 補正残差、実測値と推定値の補正のエラーバー・
    %   水平線・凡例、補正残差のばらつき分解の成分、処理時間の学習パターンの比較）、Mark 配置の初期値、計測Mapローテ
    %   （振り分け「手法を比較」、計測マップを評価に使う、FB 検証のベクトル場）。

    properties
        Root
    end

    methods (TestClassSetup)
        function addPath(testCase)
            testCase.Root = fileparts(fileparts(mfilename('fullpath')));
            addpath(testCase.Root);
        end
    end

    methods (Test)
        function resultsAdditions(testCase)
            app = evaluatedApp(testCase);
            cleanup = onCleanup(@() delete(app));
            c = app.Controls;
            group = app.Results.groups(1);
            % 散布図：軸の入れ替え（横軸 = 推定値）とカテゴリ（Scan 方向）ごとの図
            app.drawScatter(1, group, 0, "scan");
            normal = findobj(c.scatterAxes(1), 'Type', 'scatter');
            normalY = [normal.YData];   % 描き直すと点の物は消えるので、値を先に取っておく
            c.scatterSwap.Value = true;
            app.drawScatter();
            swapped = findobj(c.scatterAxes(1), 'Type', 'scatter');
            testCase.verifyEqual(sort([swapped.XData]), sort(normalY), 'AbsTol', 1e-12, ...
                "入れ替えると横軸が推定値");
            testCase.verifyEqual(string(c.scatterAxes(1).XLabel.String), "推定値 [nm]");
            c.scatterSplit.Value = true;
            app.drawScatter();
            layout = findobj(c.scatterSplitPanel.Children, 'flat', 'Type', 'tiledlayout');
            testCase.verifyNumElements(layout, 1);
            testCase.verifyEqual(layout.GridSize, [2, 2], "X・Y × Scan 1・2");
            testCase.verifyEqual(c.scatterArea.RowHeight, {0, '1x'});
            % 残差の箱ひげ図：水準ごとの RMSE・MAE・R²
            app.analyzeResiduals(1, group, 0);
            summary = app.drawResidualBoxplot("Scan 方向");
            metrics = summary(1).metrics;
            estimates = app.Analysis.estimates;
            mine = estimates.direction == 1 & isfinite(estimates.residualX);
            testCase.verifyEqual(metrics.rmse(metrics.axis == "X" & metrics.level == "1"), ...
                sqrt(mean(estimates.residualX(mine) .^ 2)), 'AbsTol', 1e-12);
            testCase.verifyEqual(metrics.mae(metrics.axis == "X" & metrics.level == "1"), ...
                mean(abs(estimates.residualX(mine))), 'AbsTol', 1e-12);
            testCase.verifyNotEmpty(c.boxMetricTable.Data);
            % 計測を足す場所：Overlay 補正残差の基準（評価点の推定値で補正した残差の大きさ）
            candidates = app.findMeasurementCandidates(criterion="overlay", count=3, level="shot");
            testCase.verifyEqual(height(candidates), 3);
            testCase.verifyTrue(all(diff(candidates.value) <= 0), "大きい順");
            % 実測値と推定値の補正：凡例は右の列、エラーバー（Wafer ごとの値の ±1σ）、水平線
            app.compareEstimatedCorrection(1, group, 0);
            c.estimatedCorrectionErrorBar.Value = 'sd';
            c.estimatedCorrectionLines.Value = '2.5, 4';
            c.estimatedCorrectionLines.ValueChangedFcn(c.estimatedCorrectionLines, []);   % 画面で値を入れたときと同じ
            testCase.verifyNumElements(findall(c.estimatedCorrectionAxes(1), 'Type', 'errorbar'), 2);   % 凡例に出さない物も数える
            lines_ = findall(c.estimatedCorrectionAxes(1), 'Type', 'ConstantLine');
            testCase.verifyEqual(sort([lines_.Value]), [2.5, 4]);
            testCase.verifyEmpty(c.estimatedCorrectionAxes(2).Legend, "凡例は図の外の1か所だけ");
            testCase.verifyNotEmpty(c.estimatedCorrectionLegendAxes.Legend);
            % 補正残差のばらつき分解：成分（1. データ読込と同じ8つの成分）
            result = app.decomposeCorrectionVariance(c.correctionVarianceMethodPlan.Value, "すべての点", "components");
            testCase.verifyEqual(result.kind, "components");
            testCase.verifyNumElements(result.components, 8);
            testCase.verifyTrue(all(ismember(result.waferCategories, result.categories)));
            testCase.verifyEqual(c.correctionVarianceChartGrid.RowHeight, {0, '1x'});
            app.decomposeCorrectionVariance(c.correctionVarianceMethodPlan.Value, "すべての点", "nested");
            testCase.verifyEqual(c.correctionVarianceChartGrid.RowHeight, {'1x', 0});
        end

        function markLayoutDefaults(testCase)
            % Mark 配置最適化：最低数の初期値 4、最大数の初期値は読み取ったデータの候補の Mark の数、横軸の初期値は Mark の数
            testCase.verifyEqual(alignest.defaultSettings().markLayout.minMarks, 4);
            app = AlignmentEstimationApp(false);
            cleanup = onCleanup(@() delete(app));
            c = app.Controls;
            testCase.verifyEqual(string(c.markOptChartAxis.ItemsData), ["count", "efficiencyD", "efficiency", ...
                "criterionD", "criterionI"]);
            testCase.verifyEqual(string(c.markOptChartAxis.Value), "count");
            candidates = app.makeMarkLayoutGrid([20, 24], [3, 3]);
            testCase.verifyEqual(c.markOptMaxMarks.Value, height(candidates), "最大数は候補の Mark の数");
            candidates = app.makeMarkLayoutGrid([20, 24], [4, 3]);
            testCase.verifyEqual(c.markOptMaxMarks.Value, height(candidates), "候補が変われば合わせる");
            c.markOptMaxMarks.Value = 7;   % 自分で入れた数は変えない
            app.makeMarkLayoutGrid([20, 24], [5, 3]);
            testCase.verifyEqual(c.markOptMaxMarks.Value, 7);
        end

        function rotationAdditions(testCase)
            app = AlignmentEstimationApp(false);
            cleanup = onCleanup(@() delete(app));
            app.loadFile(fullfile(testCase.Root, 'sample_data', 'sample_alignment.csv'));
            app.applyMapping();
            c = app.Controls;
            app.setRotationInput("data");
            % 設計用・検証用に分けない（全 Wafer で設計・検証。以前と同じ。分け方は TestRotationDesignSplit で確かめる）
            app.computeRotationVariability("mark", "", designMode="none");
            % 振り分け「手法を比較」：マップ間の KL が最も小さい振り分けを使う
            maps = app.makeRotationMaps(assignment="compare");
            comparison = app.RotationAssignmentComparison;
            kl = comparison.table.("マップ間の KL");
            [~, best] = min(kl);
            testCase.verifyEqual(maps.assignment, comparison.assignments(best));
            testCase.verifyTrue(contains(string(c.rotationMapInfo.Text), "手法を比較"));
            % FB 検証のベクトル場：実測値・補正値・残差（残差 = 実測値 − 補正値）
            app.runRotationFeedback(splitKind="count", splitValue=3);
            % 図（Wafer 上・Shot を重ねる・1つの Shot）× 表示（ベクトル・X・Y・グリッド）。以前の view = "grid" も描ける
            testCase.verifyEqual(string(c.rotationFieldView.ItemsData), ["wafer", "stack", "shot"]);
            testCase.verifyEqual(string(c.rotationFieldMode.ItemsData), ["vector", "X", "Y", "grid"]);
            for view = ["wafer", "stack", "shot"]
                for mode = ["vector", "X", "Y", "grid"]
                    label = view + "・" + mode;
                    summary = app.drawRotationFeedbackFields([], view, mode);
                    testCase.verifyEqual(height(summary), 3, label);
                    for k = 1:3
                        drawn = findall(c.rotationFieldAxes(k), 'Type', 'scatter', '-or', 'Type', 'quiver', '-or', ...
                            'Type', 'line', '-or', 'Type', 'patch');   % 色の点は凡例に出さない（HandleVisibility off）
                        testCase.verifyNotEmpty(drawn, label + " の図 " + k);
                    end
                    testCase.verifyEqual(string(c.rotationFieldShot.Enable), string(ternaryOnOff(view == "shot")), label);
                end
            end
            shots = [c.rotationFieldShot.ItemsData{:}];
            summary = app.drawRotationFeedbackFields([], "shot", "vector", shots(end));
            testCase.verifyEqual(c.rotationFieldShot.Value, shots(end));
            testCase.verifyLessThan(max(summary.n), height(app.RotationRun.points), "1つの Shot の点だけ");
            app.drawRotationFeedbackFields([], "grid");
            testCase.verifyEqual(string(c.rotationFieldMode.Value), "grid");
            testCase.verifyEqual(string(c.rotationFieldView.Value), "wafer");
            wafer = string(c.rotationFieldWafer.Value);
            points = app.RotationRun.points(string(app.RotationRun.points.wafer) == wafer, :);
            testCase.verifyEqual(points.residualX, points.valueX - points.correctionX, 'AbsTol', 1e-12);
            % 計測マップを面内推定の評価に使う（Excel 取込の学習パターン。マップごとに1つ）
            layouts = app.useRotationMapsForEvaluation(1:maps.nMaps);
            testCase.verifyNumElements(alignest.parseLayoutPlans(app.Settings.sampling.layoutPlans), maps.nMaps);
            testCase.verifyTrue(any(app.Settings.sampling.method == "excel"));
            testCase.verifyEqual(app.Settings.sampling.layoutFile, "8. 計測Mapローテの計測マップ");
            testCase.verifyNotEmpty(layouts.lines);
        end
    end
end

function app = evaluatedApp(testCase)
% サンプルを読み込み、ランダム 20 Shot・XY 多項式で評価した画面（Overlay 補正の評価もする）
app = AlignmentEstimationApp(false);
app.loadFile(fullfile(testCase.Root, 'sample_data', 'sample_alignment.csv'));
app.applyMapping();
settings = app.Settings;
settings.sampling.method = "random";
[settings.sampling.nShots, settings.sampling.nShotsStart, settings.sampling.nShotsEnd] = deal(20, 20, 20);
settings.methods = alignest.recommendedMethods("none");
settings.methods.polynomial.enabled = true;
app.setSettings(settings);
app.runEvaluationNow(false);
end

function state = ternaryOnOff(value)
state = 'off';
if value
    state = 'on';
end
end
