classdef TestScreenImprovements202612 < matlab.unittest.TestCase
    %TESTSCREENIMPROVEMENTS202612 2026-12-04 の画面の手直しを確かめる：同じレイアウトの Wafer での学習パターンの使い回し
    %   （値の欠けが違っても作り直さない・計測マップと評価で共通）、計測マップを並べて比べる、その他の列の型、
    %   結果一覧（タブの名前・グラフの横軸の学習 Mark 数と計測率・グラフの一覧の高さ・計測Mapの比較・処理時間の内訳の
    %   学習パターンの3つの一覧・手法と学習パターンの欄の幅）、計測Mapローテの ②・③ の欄の幅、Mark 番号ごとの計測数の
    %   「指定しない」。

    properties
        Root
        Data
    end

    methods (TestClassSetup)
        function loadSample(testCase)
            testCase.Root = fileparts(fileparts(mfilename('fullpath')));
            addpath(testCase.Root);
            raw = alignest.readMeasurementFile(fullfile(testCase.Root, 'sample_data', 'sample_alignment.csv'));
            testCase.Data = alignest.prepareData(raw, alignest.guessColumnMapping(raw.Properties.VariableNames));
        end
    end

    methods (Test)
        function markPlanIsReusedWhenValuesAreMissing(testCase)
            % Mark 単位の計画：Mark の値の欠けが違っても同じレイアウトなら作り直さず、値の無い Mark を学習から外して
            % I 基準・D 基準をその Wafer の Mark で求め直す
            [first, second, settings] = twoWafers(testCase);
            specs = alignest.buildPlanSpecs(settings.sampling);
            spec = specs(1);
            cache = containers.Map('KeyType', 'char', 'ValueType', 'any');
            plan1 = alignest.cachedTrainingPlan(first, spec, settings, cache);
            dropped = plan1.markIndex(1);   % 1つ目の Wafer で学習に選んだ Mark の値を、2つ目の Wafer で欠けにする
            [second.marks.validX(dropped), second.marks.validY(dropped)] = deal(false);
            testCase.verifyEqual(alignest.planLayoutKey(first), alignest.planLayoutKey(second), "レイアウトは同じ");
            testCase.verifyNotEqual(alignest.planLayoutKey(first, "usable"), alignest.planLayoutKey(second, "usable"));
            plan2 = alignest.cachedTrainingPlan(second, spec, settings, cache);
            testCase.verifyFalse(plan1.reused);
            testCase.verifyTrue(plan2.reused, "作り直さない");
            testCase.verifyEqual(plan2.markIndex, setdiff(plan1.markIndex, dropped), "値の無い Mark を外す");
            testCase.verifyEqual(plan2.nMarks, plan1.nMarks - 1);
            testCase.verifySubstring(plan2.message, "計測値の無い Mark 1 点");
            fresh = alignest.planTrainingShots(second, spec, settings.sampling, settings.data.waferRadiusMm, [], plan2.markIndex);
            testCase.verifyEqual([plan2.criterionI, plan2.criterionD], [fresh.criterionI, fresh.criterionD], 'RelTol', 1e-12);
        end

        function shotPlanIsReusedWhenShotHasNoValues(testCase)
            % Shot 単位の計画：Shot の値がすべて無い Wafer でも同じレイアウトなら使い回し、その Shot を学習から外す
            [first, second, settings] = twoWafers(testCase);
            settings.sampling.method = "ioptimal";
            spec = alignest.buildPlanSpecs(settings.sampling);
            spec = spec(1);
            cache = containers.Map('KeyType', 'char', 'ValueType', 'any');
            plan1 = alignest.cachedTrainingPlan(first, spec, settings, cache);
            shot = plan1.shotIndex(end);
            inShot = second.marks.shotIndex == shot;
            [second.marks.validX(inShot), second.marks.validY(inShot)] = deal(false);
            second.shots.nValidX(shot) = 0;
            second.shots.nValidY(shot) = 0;
            testCase.verifyEqual(alignest.planLayoutKey(first, "shot"), alignest.planLayoutKey(second, "shot"));
            plan2 = alignest.cachedTrainingPlan(second, spec, settings, cache);
            testCase.verifyTrue(plan2.reused);
            testCase.verifyEqual(plan2.shotIndex, setdiff(plan1.shotIndex, shot));
            testCase.verifyEqual(plan2.nShots, plan1.nShots - 1);
            testCase.verifySubstring(plan2.message, "計測値の無い Shot 1 個");
        end

        function measurementMapSharesPlansWithEvaluation(testCase)
            % 計測マップで Wafer を選び直しても、同じレイアウトなら学習パターンを作り直さない。作るのは評価と同じ Wafer
            % （評価に使う最初の Wafer）からで、評価もその学習パターンを使う
            app = sampleApp(testCase);
            cleanup = onCleanup(@() delete(app));
            app.drawMeasurementMap(3);
            testCase.verifyEqual(app.MeasurementCache.Count, uint64(1), "1つの学習パターンだけ作る");
            cached = values(app.MeasurementCache);
            fromFirst = alignest.cachedTrainingPlan(app.Data.units(1), alignest.buildPlanSpecs(app.Settings.sampling), ...
                app.Settings, containers.Map('KeyType', 'char', 'ValueType', 'any'));
            testCase.verifyEqual(cached{1}.plan.shotIndex, fromFirst.shotIndex, "評価と同じく1枚目の Wafer で作る");
            app.drawMeasurementMap(2);
            testCase.verifyEqual(app.MeasurementCache.Count, uint64(1), "Wafer を選び直しても作り直さない");
            results = app.runEvaluationNow(false);
            testCase.verifyTrue(all([results.plans.reused]), "計測マップで作った学習パターンを評価でも使う");
            testCase.verifyEqual(results.plans(1).shotIndex, fromFirst.shotIndex);
        end

        function measurementMapsCanBeComparedSideBySide(testCase)
            % 「並べて比べる」：一覧で選んだ Wafer × 学習パターンの計測マップを並べる
            app = sampleApp(testCase, ["ioptimal", "sobol"]);
            cleanup = onCleanup(@() delete(app));
            c = app.Controls;
            testCase.verifyEqual(c.measureMapGrid.RowHeight{2}, 0, "初めは一覧を出さない");
            c.measureCompare.Value = true;
            c.measureCompare.ValueChangedFcn([], []);
            testCase.verifyEqual(c.measureMapGrid.RowHeight{2}, 'fit');
            c.measureCompareWafers.Value = {1, 2};
            c.measureComparePlans.Value = c.measureComparePlans.Items(1:2);
            plans = app.drawMeasurementMap();
            testCase.verifyEqual(numel(plans), 4, "2 Wafer × 2 学習パターン");
            testCase.verifyEqual(numel(app.Controls.measureAxes), 4);
            testCase.verifyEqual(size(app.Controls.measureStatistics.Data, 1) > 0, true);
            c.measureCompare.Value = false;
            c.measureCompare.ValueChangedFcn([], []);
            testCase.verifyEqual(numel(app.Controls.measureAxes), 1, "オフに戻すと上のプルダウンの1枚");
        end

        function otherColumnsGetTypesFromValues(testCase)
            % その他の列の型：Bool（0・1・true・false）、連続値、水準の少ない整数は質的変数、日時、文字は質的変数
            values = ["0", "1.25", "3", "2026/10/17 09:00:00", "A"; "1", "2.5", "1", "2026/10/18 10:30:00", "B"; ...
                "true", "", "2", "", "A"; "false", "7.75", "3", "2026/10/19 08:00:00", ""];
            [types, labels] = alignest.attributeTypes(values);
            testCase.verifyEqual(types, ["bool", "continuous", "categorical", "datetime", "categorical"]);
            testCase.verifyEqual(labels, ["Bool", "連続値", "質的変数", "日時", "質的変数"]);
            % 読み込んだデータでも型を付け、連続値の列だけを説明変数に足す候補にする
            raw = alignest.readMeasurementFile(fullfile(testCase.Root, 'sample_data', 'sample_alignment.csv'));
            raw.Signal = raw.MeasX * 0.5 + 0.01;
            raw.Chamber = mod(raw.ShotNo, 3);
            raw.Flag = mod(raw.ShotNo, 2) == 0;
            raw.When = datetime(2026, 10, 17) + days(mod(raw.ShotNo, 4));
            data = alignest.prepareData(raw, alignest.guessColumnMapping(raw.Properties.VariableNames));
            [~, position] = ismember(["Signal", "Chamber", "Flag", "When"], data.attributeNames);
            testCase.verifyEqual(data.attributeTypes(position), ["continuous", "categorical", "bool", "datetime"]);
            testCase.verifyEqual(alignest.numericColumns(data.units), "Signal");
        end

        function planNamesAreSplitIntoParts(testCase)
            % 学習パターンの名前をアルゴリズム・計測数・その他の条件に分ける
            results = struct("groups", ["I最適 20 Shot", "ランダム 20 Shot", "Mark最適 計測率 20%"], ...
                "table", table(strings(0, 1), 'VariableNames', "group"), "plans", struct("label", ...
                {"I最適 20 Shot", "ランダム 20 Shot #1", "ランダム 20 Shot #2", "Mark最適 計測率 20%"}, "group", ...
                {"I最適 20 Shot", "ランダム 20 Shot", "ランダム 20 Shot", "Mark最適 計測率 20%"}));
            parts = alignest.planLabelParts(results);
            testCase.verifyEqual(parts.algorithm, ["I 最適"; "ランダム"; "ランダム"; "Mark 単位の I 最適"]);
            testCase.verifyEqual(parts.count, ["20 Shot"; "20 Shot"; "20 Shot"; "計測率 20%"]);
            testCase.verifyEqual(parts.other, ["—"; "#1"; "#2"; "—"]);
        end

        function resultsScreenAdditions(testCase)
            app = sampleApp(testCase, ["ioptimal", "random"]);
            cleanup = onCleanup(@() delete(app));
            settings = app.Settings;
            [settings.sampling.nShotsStart, settings.sampling.nShotsEnd, settings.sampling.nShotsStep] = deal(15, 20, 5);
            settings.sampling.nShots = [15, 20];
            settings.sampling.randomRepeats = 2;
            app.setSettings(settings);
            results = app.runEvaluationNow(false);
            c = app.Controls;
            % タブの名前
            testCase.verifyEqual(string({c.resultTabs.Children(1:2).Title}), ["推定手法比較", "計測の評価"]);
            testCase.verifyTrue(any(string({c.resultCategoryGroups(2).Children.Title}) == "計測Mapの比較"));
            % グラフ：右の2つの一覧は同じ高さ、横軸に学習 Mark 数・計測率
            testCase.verifyEqual(c.chartTypes.Parent.RowHeight([1, 3]), {'1x', '1x'});
            testCase.verifyTrue(all(ismember(["marks", "rate"], string(c.chartXAxis.ItemsData))));
            c.chartXAxis.Value = 'marks';
            c.chartXAxis.ValueChangedFcn([], []);
            lines = findobj(c.chartAxes, 'Type', 'line');
            testCase.verifyNotEmpty(lines);
            marks = alignest.planCountValues(results, "marks");
            testCase.verifyEqual(sort(unique(lines(1).XData)), sort(unique(mean(marks(:, ...
                ismember(results.groups, results.groups(contains(results.groups, "I最適")))), 1, 'omitnan'))), 'AbsTol', 1e-9);
            c.chartXAxis.Value = 'rate';
            c.chartXAxis.ValueChangedFcn([], []);
            rate = alignest.planCountValues(results, "rate", app.Data.units);
            unit = app.Data.units(1);
            testCase.verifyEqual(rate(1, 1), 100 * marks(1, 1) / nnz(unit.marks.validX | unit.marks.validY), 'AbsTol', 1e-9);
            testCase.verifySubstring(string(c.chartAxes.XLabel.String), "計測率");
            % 計測Mapの比較：選び方ごとに並べる（ランダムは1つ目）
            c.planMapTab.Parent.SelectedTab = c.planMapTab;
            c.planMapCount.Value = '20 Shot';
            plans = app.drawPlanMaps();
            testCase.verifyEqual(string({plans.label}), ["I最適 20 Shot", "ランダム 20 Shot #1"]);
            testCase.verifyEqual(numel(app.Controls.planMapAxes), 2);
            % 処理時間の内訳：アルゴリズム・計測数・その他の条件の3つの一覧で選ぶ
            testCase.verifyFalse(isfield(c, 'timingPlan'));
            testCase.verifyEqual(string(c.timingCounts.Items), ["15 Shot", "20 Shot"]);
            c.timingAlgorithms.Value = {'ランダム'};
            c.timingCounts.Value = {'20 Shot'};
            c.timingOthers.Value = c.timingOthers.Items;
            c.timingOthers.ValueChangedFcn([], []);
            testCase.verifySubstring(string(c.timingInfo.Text), "測る学習パターン（2）：ランダム 20 Shot #1");
            breakdown = app.measureTiming(1, "I最適 15 Shot", 1, 1);
            testCase.verifyEqual(breakdown.table.planLabel, "I最適 15 Shot");
            testCase.verifyEqual(string(c.timingAlgorithms.Value), "I 最適", "渡した学習パターンに一覧を合わせる");
            % 手法・学習パターンの欄の幅（AlignmentEstimationApp の METHOD_SELECT_WIDTH・PLAN_SELECT_WIDTH）
            % （学習パターンの欄は窓の幅に合わせて狭める欄なので、以前の 150 px・140 px より広いことを確かめる）
            testCase.verifyEqual(c.analysisGroup.Parent.ColumnWidth{1}, 260, "手法の欄は広げすぎない");
            testCase.verifyGreaterThan(c.analysisGroup.Parent.ColumnWidth{2}, 200);
            testCase.verifyGreaterThan(c.mapPlan.Parent.ColumnWidth{2}, 200);
        end

        function rotationAndSettingsLabels(testCase)
            app = AlignmentEstimationApp(false);   % すべてのタブを作る
            cleanup = onCleanup(@() delete(app));
            c = app.Controls;
            % ②・③ の入力欄は決まった幅（ROTATION_FIELD_WIDTH）で2つずつ横に並べる
            testCase.verifyEqual(c.rotationLevel.Parent.ColumnWidth{2}, 150);
            testCase.verifyEqual(c.rotationMetric.Parent.ColumnWidth([2, 4]), {150, 150});
            testCase.verifyEqual(c.rotationThresholdKind.Layout.Row, c.rotationThresholds.Layout.Row);
            % Mark 番号ごとの計測数：そろえないときの表記は「指定しない」
            testCase.verifyEqual(string(c.markBalance.Items{1}), "指定しない");
        end
    end
end

function [first, second, settings] = twoWafers(testCase)
% 同じレイアウトの2つの Wafer と、Mark 単位の I 最適の設定
first = testCase.Data.units(1);
second = testCase.Data.units(2);
settings = alignest.defaultSettings();
settings.sampling.method = "mark";
settings.sampling.exchangeStarts = 2;
settings.data.waferRadiusMm = 150;
end

function app = sampleApp(testCase, methods)
% サンプルのデータを読み込み、多項式だけ・学習 Shot 数 20 の設定にした画面
if nargin < 2
    methods = "ioptimal";
end
app = AlignmentEstimationApp(false);
app.loadFile(fullfile(testCase.Root, 'sample_data', 'sample_alignment.csv'));
app.applyMapping();
settings = app.Settings;
settings.methods = alignest.recommendedMethods("none");
settings.methods.polynomial.enabled = true;
settings.sampling.method = methods;
[settings.sampling.nShots, settings.sampling.nShotsStart, settings.sampling.nShotsEnd] = deal(20, 20, 20);
settings.sampling.exchangeStarts = 2;
app.setSettings(settings);
end
