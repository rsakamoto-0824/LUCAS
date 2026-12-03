classdef TestVarianceDesignAdditions < matlab.unittest.TestCase
    %TESTVARIANCEDESIGNADDITIONS 2026-12（2回目）に足した機能を確かめる：最適計画の次数・説明変数を複数比べる、
    %   ばらつき分解の「3σ（段ごとに 3√分散）」、成分の図の凡例と「描く成分」、未知の座標の推定の補正で点が足りない
    %   Shot だけ項を減らす、保存・コピーのボタンを足した図。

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
        function designModelsAreExpanded(testCase)
            % 次数 3・5 × 説明変数 XY・XY半径 の4つのモデルで、I 最適の学習パターンを1つずつ作る（次数の小さい順、XY → XY半径）
            sampling = alignest.defaultSettings().sampling;
            sampling.designOrder = [5, 3];
            sampling.designFeatures = ["XYR", "XY"];
            [orders, features, labels] = alignest.designModels(sampling);
            testCase.verifyEqual(orders, [3, 3, 5, 5]);
            testCase.verifyEqual(features, ["XY", "XYR", "XY", "XYR"]);
            testCase.verifyEqual(labels, ["3次 XY", "3次 XY半径", "5次 XY", "5次 XY半径"]);
            bad = sampling;
            bad.designOrder = 9;
            testCase.verifyError(@() alignest.designModels(bad), 'alignest:designOrder');
            settings = alignest.defaultSettings();
            settings.sampling = sampling;
            settings.sampling.method = "ioptimal";
            [settings.sampling.nShots, settings.sampling.nShotsStart, settings.sampling.nShotsEnd] = deal(20, 20, 20);
            specs = alignest.buildPlanSpecs(settings.sampling);
            testCase.verifyNumElements(specs, 4);
            testCase.verifyEqual([specs.designOrder], [3, 3, 5, 5]);
            testCase.verifyTrue(all(contains(string({specs.label}), "（" + labels + "）")));
            % モデルが1つなら、これまでどおりの名前（モデルの名前を付けない）
            settings.sampling.designOrder = 5;
            settings.sampling.designFeatures = "XYR";
            single = alignest.buildPlanSpecs(settings.sampling);
            testCase.verifyNumElements(single, 1);
            testCase.verifyFalse(contains(string(single.label), "次"));
        end

        function designModelsInTheApp(testCase)
            % 画面：次数の欄に「3 5」（空白区切り）、説明変数「XY と XY半径を比べる」で評価すると、4つのモデルの I 最適が結果に並ぶ
            app = loadedApp(testCase);
            cleanup = onCleanup(@() delete(app));
            settings = app.Settings;
            settings.sampling.method = "ioptimal";
            [settings.sampling.nShots, settings.sampling.nShotsStart, settings.sampling.nShotsEnd] = deal(20, 20, 20);
            settings.sampling.designOrder = [3, 5];
            settings.sampling.designFeatures = ["XY", "XYR"];
            settings.methods = alignest.recommendedMethods("none");
            settings.methods.polynomial.enabled = true;
            app.setSettings(settings);
            c = app.Controls;
            testCase.verifyEqual(string(c.designOrder.Value), "3 5");
            testCase.verifyEqual(string(c.designFeatures.Value), "both");
            app.runEvaluationNow(false);
            groups = string(app.Results.groups);
            testCase.verifyNumElements(groups, 4);
            testCase.verifyTrue(any(contains(groups, "3次 XY）")) && any(contains(groups, "5次 XY半径")));
            % 欄に戻した値を読み直しても同じ（間違った次数は前の値のまま）
            c.designOrder.Value = '4 2';
            c.designOrder.ValueChangedFcn(c.designOrder, []);
            testCase.verifyEqual(app.Settings.sampling.designOrder, [2, 4]);
            c.designOrder.Value = '12';
            c.designOrder.ValueChangedFcn(c.designOrder, []);
            testCase.verifyEqual(app.Settings.sampling.designOrder, [2, 4], "1〜8 の外は使わない");
        end

        function sigma3EachAndComponentLegend(testCase)
            % 縦軸「3σ（段ごとに 3√分散）」：表は段ごとの 3√分散。成分の図は8つを同じ大きさで並べ、凡例は右の列の1か所
            app = loadedApp(testCase);
            cleanup = onCleanup(@() delete(app));
            c = app.Controls;
            result = app.decomposeDataVariance("", "nested");
            app.setVarianceQuantity("data", "sigma3Each");
            data = c.varianceTable.Data;
            column = string(data.Properties.VariableNames(4));
            testCase.verifyTrue(startsWith(column, "3σ（3√分散）"));
            parts = result.table(result.table.axis == "X", :);
            shown = data(data.("軸") == "X" & data.("ばらつき") ~= "全体", :);
            testCase.verifyEqual(sort(shown.(column)), sort(round(3 * sqrt(parts.variance), 4)), 'AbsTol', 1e-4);
            bars = findobj(c.varianceAxes(1), 'Type', 'bar');
            testCase.verifyNotEmpty(bars);
            testCase.verifyEqual(max([bars.YData]), max(3 * sqrt(parts.variance)), 'RelTol', 1e-9, ...
                "段ごとの棒（積み上げない）");
            app.setVarianceQuantity("data", "sigma3");
            components = app.decomposeDataVariance("", "components");
            testCase.verifyNumElements(components.components, 8);
            testCase.verifyNotEmpty(c.coefficientLegendAxes.Legend, "凡例は右の列の凡例だけの図に出す");
            testCase.verifyTrue(all(arrayfun(@(ax) isempty(ax.Legend) || strcmp(ax.Legend.Visible, 'off'), ...
                c.coefficientAxes)), "成分の図には凡例を出さない（図の大きさをそろえる）");
        end

        function correctionComponentChoice(testCase)
            % 補正の比較の「補正残差のばらつき分解」：分け方「成分」で、表の値の列（成分）を選ぶとその成分だけを大きく描く
            app = loadedApp(testCase);
            cleanup = onCleanup(@() delete(app));
            settings = app.Settings;
            settings.sampling.method = "random";
            [settings.sampling.nShots, settings.sampling.nShotsStart, settings.sampling.nShotsEnd] = deal(20, 20, 20);
            settings.methods = alignest.recommendedMethods("none");
            settings.methods.polynomial.enabled = true;
            app.setSettings(settings);
            app.runEvaluationNow(false);
            app.compareEstimatedCorrection(1, app.Results.groups(1), 0);
            c = app.Controls;
            app.decomposeCorrectionVariance(c.correctionVarianceMethodPlan.Value, "すべての点", "components");
            testCase.verifyEqual(string(c.correctionVarianceComponent.Enable), "on");
            testCase.verifyNumElements(c.correctionVarianceComponent.ItemsData, 9, "すべて＋8つの成分");
            drawn = arrayfun(@(ax) ~isempty(allchild(ax)), c.correctionCoefficientAxes);
            testCase.verifyEqual(nnz(drawn), 8);
            app.setCorrectionVarianceComponent("Wafer 倍率");
            drawn = arrayfun(@(ax) ~isempty(allchild(ax)), c.correctionCoefficientAxes);
            testCase.verifyEqual(nnz(drawn), 1, "選んだ成分だけ");
            only = c.correctionCoefficientAxes(drawn);
            testCase.verifyEqual(string(only.Title.String), "Wafer 倍率 [nm/mm]");
            testCase.verifyEqual(only.Layout.Column, [1, 4], "大きく描く");
            app.setCorrectionVarianceComponent("");
            drawn = arrayfun(@(ax) ~isempty(allchild(ax)), c.correctionCoefficientAxes);
            testCase.verifyEqual(nnz(drawn), 8, "すべてに戻す");
        end

        function perShotTermsAreReducedOnlyWhereShort(testCase)
            % Shot ごとの成分（1次：dx = k1 + k3·x + k5·y の3項）。点が3点未満の Shot だけ、次数を下げる（定数だけ）
            settings = alignest.defaultSettings();
            testCase.verifyEqual(settings.targetCorrection.shortage, "reduce");
            settings.targetCorrection.waferOrder = 0;
            settings.targetCorrection.shotCommon = "none";
            settings.targetCorrection.perShot = "linear";
            choice = alignest.targetCorrectionChoice(settings);
            testCase.verifyTrue(choice.perShotReduce);
            counts = [6, 3, 1, 2];
            shotIndex = repelem((1:4).', counts.');
            n = numel(shotIndex);
            marks = struct('Xmm', shotIndex * 20, 'Ymm', zeros(n, 1), 'markXmm', mod((1:n).', 3) - 1, ...
                'markYmm', mod((1:n).', 2) - 0.5, 'shotIndex', shotIndex);
            [design, terms, reduced] = alignest.overlayDesign(marks, choice, 150, 1, 1:n);
            testCase.verifyEqual(reduced.shot, [3; 4]);
            testCase.verifyEqual(reduced.nPoints, [1; 2]);
            testCase.verifyEqual(reduced.maxOrder, [0; 0], "定数（0次）だけ");
            testCase.verifyEqual(size(design, 2), 3 + 3 + 1 + 1);
            testCase.verifyEqual(groupcounts(terms.shot), [3; 3; 1; 1]);
            settings.targetCorrection.shortage = "none";
            choice = alignest.targetCorrectionChoice(settings);
            [design, ~, reduced] = alignest.overlayDesign(marks, choice, 150, 1, 1:n);
            testCase.verifyEqual(size(design, 2), 12);
            testCase.verifyEqual(height(reduced), 0);
            bad = settings;
            bad.targetCorrection.shortage = "drop";
            testCase.verifyError(@() alignest.targetCorrectionChoice(bad), 'alignest:targetCorrection');
            % 画面：補正モデルの「点が足りない Shot」
            app = AlignmentEstimationApp(false);
            cleanup = onCleanup(@() delete(app));
            app.setTargetCorrection(shortage="none");
            testCase.verifyEqual(app.Settings.targetCorrection.shortage, "none");
            app.setTargetCorrection(shortage="reduce");
            testCase.verifyEqual(app.Settings.targetCorrection.shortage, "reduce");
        end

        function newFigureButtons(testCase)
            % 保存・コピーのボタンを足した図：名前から図が分かる（画面を出していないので、図を探した後のエラーになる）
            app = loadedApp(testCase);
            cleanup = onCleanup(@() delete(app));
            names = ["dataPreview", "dataLayout", "shotOverlay", "interaction", "candidate", "layoutCompare", ...
                "degradation", "timing", "highOrderCompare", "highOrderWafer", "highOrderHistory", "highOrderSweep", ...
                "markLayoutCandidate", "markLayoutShape", "rotationSpread", "rotationMap", "rotationAssign", ...
                "rotationRun", "rotationCompare"];
            file = [tempname, '.png'];
            for name = names
                testCase.verifyError(@() app.saveFigureImage(name, file), 'alignest:hiddenFigure', name);
            end
            % ボタン：図の保存・コピーのボタンが、足した図の数だけ増えている（Mark 配置の形の図はコピーだけ）
            copies = findall(app.Figure, 'Type', 'uibutton', 'Text', '図をコピー');
            testCase.verifyGreaterThanOrEqual(numel(copies), numel(names) + 10);
            testCase.verifyNotEmpty(app.Controls.markOptCopyShape);
        end
    end
end

function app = loadedApp(testCase)
% サンプルを読み込んだ画面
app = AlignmentEstimationApp(false);
app.loadFile(fullfile(testCase.Root, 'sample_data', 'sample_alignment.csv'));
app.applyMapping();
end
