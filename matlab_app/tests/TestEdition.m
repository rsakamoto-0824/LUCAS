classdef TestEdition < matlab.unittest.TestCase
    %TESTEDITION 通常版（RT モデル・計測点の選び方・Overlay の式・表示・指標を絞った版）と Pro 版の違いを確かめる。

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
        function standardSettingsDropProOptions(testCase)
            % 通常版：RT モデル・GAM・Pro 版だけの計測点の選び方・Overlay の式を外し、外した項目を返す。Pro 版はそのまま
            settings = alignest.defaultSettings();
            settings.methods = alignest.recommendedMethods("all");
            settings.methods.gam.enabled = true;
            settings.methods.kriging.ordinary = true;
            settings.sampling.method = ["ioptimal", "doptimal", "sobol", "random", "excel"];
            settings.overlay.waferUseFormula = true;
            settings.overlay.shotCommon = "formula";
            settings.overlay.perShot = "formula";
            [pro, proChanges] = alignest.editionSettings(settings, "pro");
            testCase.verifyEqual(pro, settings);
            testCase.verifyEmpty(proChanges);
            [standard, changes] = alignest.editionSettings(settings, "standard");
            m = standard.methods;
            testCase.verifyFalse(m.rt.enabled, "RT モデルは Pro 版だけ");
            testCase.verifyFalse(m.gam.enabled, "GAM は Pro 版だけ");
            testCase.verifyTrue(all([m.gpr.enabled, m.tps.enabled, m.polynomial.enabled, m.rbf.enabled, m.kriging.ordinary, ...
                m.kriging.universal, m.zernike.enabled]), "RT モデル・GAM 以外の手法はそのまま");
            testCase.verifyEqual(m.gpr.kernels, settings.methods.gpr.kernels);
            testCase.verifyEqual(standard.sampling.method, ["ioptimal", "doptimal", "random", "excel"], ...
                "Excel 取込は通常版でも使える");
            testCase.verifyEqual(standard.sampling.unit, "shot");
            testCase.verifyFalse(standard.overlay.waferUseFormula);
            testCase.verifyEqual([standard.overlay.shotCommon, standard.overlay.perShot], ["none", "linear"]);
            testCase.verifyEqual(numel(changes), 4, "手法（RT モデル）・GPR の質的変数・計測点の選び方・Overlay の式");
            testCase.verifyTrue(contains(changes(1), "RT モデル") && contains(changes(1), "GAM") && ~contains(changes(1), "RBF"));
            testCase.verifyTrue(contains(changes(2), "加法カーネル"));
            testCase.verifyTrue(contains(changes(3), "Sobol 列") && ~contains(extractBefore(changes(3), "（"), "D 最適") && ...
                ~contains(extractBefore(changes(3), "（"), "Excel"), "D 最適・Excel 取込は通常版でも使える（外した選び方に入らない）");
            testCase.verifyEqual(alignest.editionSettings(standard, "standard"), standard, "直した設定はそのまま");
            % Mark 単位も通常版で使える（I 最適・D 最適・ランダム・Excel 取込）。残らなければ I 最適
            settings.sampling.unit = "mark";
            settings.sampling.method = ["markrandom", "markd", "markpoisson"];
            [standard, changes] = alignest.editionSettings(settings, "standard");
            testCase.verifyEqual(standard.sampling.unit, "mark");
            testCase.verifyEqual(standard.sampling.method, ["markrandom", "markd"]);
            testCase.verifyTrue(any(contains(changes, "ポアソンディスク")));
            settings.sampling.method = "marksobol";
            testCase.verifyEqual(alignest.editionSettings(settings, "standard").sampling.method, "mark");
            settings.sampling.unit = "shot";
            settings.sampling.method = "sobol";
            testCase.verifyEqual(alignest.editionSettings(settings, "standard").sampling.method, "ioptimal");
        end

        function standardAppBuildsFewerSettings(testCase)
            % 通常版の画面：RT モデルの欄を作らず、選べる計測点の選び方・Overlay の成分も絞る。ダークモード・凡例の位置は
            % メニューに出さない。評価はそのまま使える
            pro = AlignmentEstimationApp(false);   % すべてのタブを作る（Pro 版の「3. 結果一覧」の欄と比べる）
            cleanupPro = onCleanup(@() delete(pro));
            app = AlignmentEstimationApp(false, false, "standard");
            cleanup = onCleanup(@() delete(app));
            testCase.verifyEqual(app.Edition, "standard");
            testCase.verifyEqual(pro.Edition, "pro", "版を指定しなければ Pro 版");
            testCase.verifyEqual(string(app.Figure.Name), "LUCAS", "通常版は版の名前を出さない");
            testCase.verifyEqual(string(pro.Figure.Name), "LUCAS（Pro 版）");
            c = app.Controls;
            testCase.verifyFalse(any(isfield(c, ["rt", "rtOrders", "rtError"])), "RT モデルの欄は作らない");
            testCase.verifyTrue(all(isfield(c, ["rbf", "gam", "gamShapeChecks", "ordinaryKriging", "universalKriging", ...
                "variograms", "zernike"])), "RT モデル以外の手法の欄は通常版にもある");
            testCase.verifyEqual(string(c.gam.Parent.Visible), "off", "GAM は Pro 版だけ（欄はあるが見せない）");
            testCase.verifyFalse(c.gam.Value);
            testCase.verifyEqual(string(pro.Controls.gam.Parent.Visible), "on");
            testCase.verifyTrue(all(isfield(pro.Controls, ["rbf", "gam", "ordinaryKriging", "rt", "zernike"])));
            testCase.verifyEqual(string([c.themeLight.Visible, c.themeDark.Visible, c.legendMenu.Visible]), ...
                ["off", "off", "off"], "ダークモード・凡例の位置は Pro 版だけ");
            testCase.verifyEqual(string(pro.Controls.themeDark.Visible), "on");
            testCase.verifyError(@() app.setTheme("dark"), 'alignest:edition');
            testCase.verifyError(@() app.setLegendLocation("northeast"), 'alignest:edition');
            testCase.verifyLessThan(numel(findall(app.Tabs.settings)), numel(findall(pro.Tabs.settings)), ...
                "設定のタブの部品が少ない（起動が速い）");
            testCase.verifyEqual(string(c.samplingMethod.ItemsData), ["ioptimal", "doptimal", "random", "excel"]);
            testCase.verifyEqual(string(c.samplingUnit.ItemsData), ["shot", "mark", "both"], ...
                "Mark 単位も、Shot 単位と Mark 単位の比較も通常版で選べる");
            testCase.verifyTrue(any(strcmp(c.dataSource.ItemsData, 'db')), "DB からの読み込みは通常版でも使える");
            testCase.verifyEqual(string(c.databaseItem.Visible), "on");
            for item = [c.overlayWafer, c.overlayShotCommon, c.overlayPerShot]
                testCase.verifyFalse(any(strcmp(item.Items, '式を入力')), "Overlay の式は Pro 版だけ");
            end
            % Pro 版の設定を読み込むと、使える設定に直して知らせる
            settings = app.Settings;
            settings.methods = alignest.recommendedMethods("all");
            settings.sampling.method = ["ioptimal", "poisson"];
            changes = app.setSettings(settings);
            testCase.verifyNotEmpty(changes);
            testCase.verifyFalse(app.Settings.methods.rt.enabled, "RT モデルは使わない");
            testCase.verifyTrue(app.Settings.methods.rbf.enabled, "RBF は通常版でも使える");
            testCase.verifyEqual(app.Settings.sampling.method, "ioptimal");
            testCase.verifyEqual(string(c.samplingMethod.Value), "ioptimal");
            % 評価はそのまま使える（GPR・TPS・XY 多項式とランダム）
            app.loadFile(fullfile(testCase.Root, 'sample_data', 'sample_alignment.csv'));
            app.applyMapping();
            settings = app.Settings;
            settings.methods = alignest.recommendedMethods("none");
            settings.methods.polynomial.enabled = true;
            settings.sampling.method = "random";
            settings.sampling.nShots = 20;
            [settings.sampling.nShotsStart, settings.sampling.nShotsEnd, settings.sampling.nShotsStep] = deal(20, 20, 5);
            testCase.verifyEmpty(app.setSettings(settings), "通常版で使える設定は直さない");
            results = app.runEvaluationNow(false);
            testCase.verifyEqual(string({results.methods.family}), "XY", "XY 多項式");
            testCase.verifyNotEmpty(app.Controls.summaryTable.Data);
            % Waferベスト/ワーストは R² だけ（総合は X と Y の合計の R²）、補正の悪化の横軸に推定誤差 RMSE は無い
            testCase.verifyNotEmpty(app.WaferRanking.metrics);
            testCase.verifyTrue(all(startsWith(app.WaferRanking.metrics, "R2_")), "RMSE 以降の指標は Pro 版だけ");
            testCase.verifyEqual(app.WaferRanking.overallMetrics, "R2_XY");
            testCase.verifyEqual(string(app.Controls.degradationXAxis.ItemsData), ["shots", "marks", "rate"]);
            testCase.verifyEqual(string(pro.Controls.degradationXAxis.ItemsData), ["shots", "marks", "rate", "error"], ...
                "Pro 版は推定誤差 RMSE も。横軸の初期値は計測 Shot 数");
            testCase.verifyEqual(app.Controls.waferRankingTab.Title, 'Waferベスト/ワースト');
            % Pro 版だけ：質的変数の交互作用のタブ、計測を足す場所の GPR の推定の分散、Anderson–Darling・Jarque–Bera、
            % 計測マップを評価に使うボタン
            c = app.Controls;
            testCase.verifyEmpty(c.interactionTab.Parent, "通常版は質的変数の交互作用のタブを出さない");
            testCase.verifyEqual(pro.Controls.interactionTab.Parent, pro.Controls.dataTabs);
            testCase.verifyError(@() app.analyzeFactorInteractions(), 'alignest:proOnly');
            testCase.verifyEqual(string(c.candidateCriterion.ItemsData), ["error", "overlay"]);
            testCase.verifyEqual(string(pro.Controls.candidateCriterion.ItemsData), ["error", "overlay", "variance"]);
            testCase.verifyEqual(c.candidateCount.Value, 5, "上位 n の初期値は 5");
            testCase.verifyError(@() app.findMeasurementCandidates(criterion="variance"), 'alignest:edition');
            analysis = app.analyzeResiduals(1, results.groups(1), 0);   % すべての Wafer（5000 点を超える）
            testCase.verifyTrue(all(isnan(analysis.normality.adP)) && all(isnan(analysis.normality.jbP)), ...
                "通常版の正規性検定は Shapiro–Wilk だけ");
            testCase.verifyTrue(all(startsWith(analysis.normality.judgement(~isfinite(analysis.normality.swP)), ...
                "判定できない")), "Shapiro–Wilk の範囲外は判定しない（Anderson–Darling を使わない）");
            evaluated = alignest.evaluatedUnits(results);
            one = app.analyzeResiduals(1, results.groups(1), evaluated(1));   % 1枚（5000 点以下）
            testCase.verifyEqual(unique(one.normality.basis), "Shapiro–Wilk");
            testCase.verifyEqual(c.normalityTable.ColumnWidth(10:13), {0, 0, 0, 0});
            testCase.verifyEqual(string(c.rotationUseForEvaluation.Visible), "on", "通常版も計測マップを評価に使える");
            testCase.verifyError(@() AlignmentEstimationApp(false, false, "lite"), 'alignest:edition');
        end
    end
end
