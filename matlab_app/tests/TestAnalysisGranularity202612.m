classdef TestAnalysisGranularity202612 < matlab.unittest.TestCase
    %TESTANALYSISGRANULARITY202612 2026-12-04 の追加を確かめる：誤差の分析で学習パターンを複数選ぶ、補正残差のばらつき分解
    %   （成分）で実測値と推定値の成分を比べる、学習パターン（計測マップ）の使い回し（設定を変えて戻したとき・同じデータを
    %   読み直したとき）、Shot 単位と Mark 単位を比べる、Excel の書き出しの見直し（シートをまとめる・内部の名前を外す・
    %   はい／いいえ）。

    properties
        Root
    end

    methods (TestClassSetup)
        function addRoot(testCase)
            testCase.Root = fileparts(fileparts(mfilename('fullpath')));
            addpath(testCase.Root);
        end
    end

    methods (Test)
        function errorAnalysisComparesSeveralPlans(testCase)
            % 誤差の分析：学習パターンを2つ選ぶと、手法と学習パターンの組ごとに並べる（名前は「手法｜学習パターン」）
            app = sampleApp(testCase, [15, 20]);
            cleanup = onCleanup(@() delete(app));
            app.runEvaluationNow(false);
            groups = string(app.Results.groups);
            testCase.verifyEqual(groups, ["15 Shot", "20 Shot"]);
            c = app.Controls;
            testCase.verifyEqual(string(c.analysisGroup.Multiselect), "on", "学習パターンも複数選べる");
            app.analyzeResiduals(1, groups, 0);
            labels = unique(app.Analysis.seriesEstimates.methodLabel);
            testCase.verifyNumElements(labels, 2);
            testCase.verifyTrue(all(contains(labels, "｜")));
            testCase.verifyEqual(c.normalityTable.ColumnName{1}, '手法｜学習パターン');
            testCase.verifyEqual(size(c.normalityTable.Data, 1), 2 * 2, "2つの組 × X・Y");
            % 1つだけ選べば、これまでどおり手法の名前だけ
            app.analyzeResiduals(1, groups(1), 0);
            testCase.verifyFalse(any(contains(unique(app.Analysis.seriesEstimates.methodLabel), "｜")));
            % 何も選ばなければエラー
            c.analysisGroup.Value = {};
            testCase.verifyError(@() app.analyzeResiduals(), 'alignest:analysisGroup');
            % Excel：正規性検定と ANOVA は1つのシート、手法の識別子は推定値の最後の列だけ
            app.analyzeResiduals(1, groups, 0);
            folder = tempname;
            mkdir(folder);
            folderCleanup = onCleanup(@() rmdir(folder, 's'));
            file = fullfile(folder, 'estimates.xlsx');
            app.exportEstimatesTo(file, "selected");
            sheets = string(sheetnames(file)).';
            testCase.verifyEqual(sheets(1:2), ["説明", "推定値"]);
            testCase.verifyTrue(any(sheets == "残差の検定"));
            testCase.verifyFalse(any(ismember(["正規性検定", "ANOVA"], sheets)), "正規性検定と ANOVA は1つのシート");
            points = readtable(file, 'Sheet', '推定値', 'VariableNamingRule', 'preserve');
            testCase.verifyEqual(string(points.Properties.VariableNames{end}), "手法の識別子");
            cells = readcell(file, 'Sheet', '残差の検定');
            testCase.verifyTrue(startsWith(string(cells{1, 1}), "正規性検定"));
            testCase.verifyFalse(any(strcmp(string(cells(2, :)), "手法の識別子")), "検定の表に内部の名前は書かない");
        end

        function correctionComponentsCompareActualAndEstimate(testCase)
            % 補正残差のばらつき分解（成分）：実測値・推定値の成分を並べ、Wafer ごとの差を表にする
            app = sampleApp(testCase, 20);
            cleanup = onCleanup(@() delete(app));
            app.runEvaluationNow(false);
            testCase.assumeTrue(app.Results.overlayEvaluated);
            app.compareEstimatedCorrection(1, app.Results.groups(1), 0);
            c = app.Controls;
            result = app.decomposeCorrectionVariance(c.correctionVarianceMethodPlan.Value, "すべての点", "components");
            testCase.verifyEqual(result.categories(1:2), ["実測値", "推定値"]);
            testCase.verifyFalse(any(result.categories == "補正前"), "成分では補正前の代わりに実測値と推定値");
            comparison = result.valueComparison;
            testCase.verifyEqual(width(comparison), 8);
            testCase.verifyEqual(unique(comparison.axis).', ["X", "Y"]);
            testCase.verifyEqual(comparison.differenceMean, comparison.estimateMean - comparison.actualMean, 'AbsTol', 1e-9);
            testCase.verifyGreaterThanOrEqual(comparison.differenceMaxAbs, abs(comparison.differenceMean) - 1e-12);
            testCase.verifyEqual(height(c.correctionValueComparisonTable.Data), height(comparison));
            testCase.verifyEqual(string(c.correctionValueComparisonTable.Data.Properties.VariableNames(1:2)), ["軸", "成分"]);
            % 推定値の表：学習した Mark は計測値と同じ
            points = app.EstimatedCorrection.points;
            testCase.verifyTrue(any(string(points.Properties.VariableNames) == "estimate"));
            % Excel の「表を保存…」：成分の比べも足す
            file = [tempname, '.xlsx'];
            fileCleanup = onCleanup(@() delete(file));
            app.exportVarianceTable("correction", file);
            testCase.verifyTrue(any(string(sheetnames(file)) == "実測値と推定値の成分"));
            % Lot・Wafer・Shot 間では比べない（表を空に）
            app.decomposeCorrectionVariance(c.correctionVarianceMethodPlan.Value, "すべての点", "nested");
            testCase.verifyEqual(height(c.correctionValueComparisonTable.Data), 0);
        end

        function plansAreReusedAcrossSettingsAndReloads(testCase)
            % 学習パターン（計測マップ）の使い回し：目印は中身・作り方の設定・レイアウト。並びだけを決める設定は目印に入れない
            app = sampleApp(testCase, 20);
            cleanup = onCleanup(@() delete(app));
            units = app.Data.units;
            settings = app.Settings;
            spec = alignest.buildPlanSpecs(settings.sampling);
            key = alignest.planCacheKey(units(1), spec(1), settings);
            wider = settings;
            wider.sampling.nShotsEnd = 40;   % 並びを広げても、20 Shot の学習パターンの目印は同じ
            testCase.verifyEqual(alignest.planCacheKey(units(1), spec(1), wider), key);
            seeded = settings;
            seeded.sampling.seed = settings.sampling.seed + 1;   % 作り方が変われば別の目印
            testCase.verifyNotEqual(alignest.planCacheKey(units(1), spec(1), seeded), key);
            % 計測マップで作り、設定を変えて戻しても使い回す
            app.drawMeasurementMap(1);
            testCase.verifyEqual(app.MeasurementCache.Count, uint64(1));
            app.setSettings(seeded);
            testCase.verifyEqual(app.MeasurementCache.Count, uint64(1), "設定を変えても消さない");
            app.setSettings(settings);
            [~, detail] = alignest.estimateRunSeconds(app.Data.units, app.Settings, app.MeasurementCache);
            testCase.verifyGreaterThan(detail.nCachedPlans, 0, "作った学習パターンは見込み時間に数えない");
            % 同じファイルを読み直しても使い回し、評価では作り直さない
            app.loadFile(fullfile(testCase.Root, 'sample_data', 'sample_alignment.csv'));
            app.applyMapping();
            app.setSettings(settings);
            testCase.verifyEqual(app.MeasurementCache.Count, uint64(1), "データを読み直しても消さない");
            results = app.runEvaluationNow(false);
            testCase.verifyTrue(all([results.plans.reused]), "前に作った学習パターンを使う");
        end

        function shotAndMarkGranularityAreCompared(testCase)
            % 「Shot 単位と Mark 単位を比べる」：同じアルゴリズムを両方の粒度・同じ計測率で作り、どちらが良いかを並べる
            sampling = alignest.defaultSettings().sampling;
            sampling.method = "ioptimal";
            sampling.compareUnits = true;
            [sampling.rateStart, sampling.rateEnd, sampling.rateStep] = deal(30, 30, 10);
            specs = alignest.buildPlanSpecs(sampling);
            testCase.verifyEqual(string({specs.label}), ["I最適 計測率 30%", "Mark最適 計測率 30%"]);
            % 判定（指標は小さいほど良い）
            comparison = table(["I最適 計測率 30%"; "Mark最適 計測率 30%"; "D最適 計測率 30%"; "MarkD最適 計測率 30%"], ...
                ["ioptimal"; "mark"; "doptimal"; "markd"], [100; 100; 100; 100], [2; 1; 1; 1.005], ...
                'VariableNames', ["group", "type", "nMarks", "value"]);
            comparison.Properties.UserData = struct("lowerIsBetter", true);
            [verdict, text] = alignest.granularityComparison(comparison);
            testCase.verifyEqual(verdict.better, ["Mark 単位"; "同じ"]);
            testCase.verifyEqual(verdict.size, ["計測率 30%"; "計測率 30%"]);
            testCase.verifySubstring(text, "Mark 単位で選ぶ方が良い組が多い");
            % 画面：① データの粒度で選ぶと、数は計測率だけで決める
            app = sampleApp(testCase, 20);
            cleanup = onCleanup(@() delete(app));
            c = app.Controls;
            c.samplingUnit.Value = 'both';
            c.samplingUnit.ValueChangedFcn(c.samplingUnit, []);
            testCase.verifyTrue(app.Settings.sampling.compareUnits);
            testCase.verifyEqual(c.countBy.ItemsData, {'rate'});
            testCase.verifyEqual(app.Settings.sampling.countBy, "rate");
            settings = app.Settings;
            [settings.sampling.rateStart, settings.sampling.rateEnd] = deal(30, 30);
            [settings.evaluation.waferSelection, settings.evaluation.waferCount] = deal("count", 3);
            app.setSettings(settings);
            testCase.verifyEqual(string(c.samplingUnit.Value), "both", "設定から画面に戻しても比べる");
            app.runEvaluationNow(false);
            app.drawLayoutComparison(1);
            table_ = c.granularityTable.Data;
            testCase.verifyEqual(height(table_), 1);
            testCase.verifyTrue(ismember(table_.("良い方"), ["Shot 単位", "Mark 単位", "同じ"]));
            testCase.verifySubstring(string(c.compareLayoutInfo.Text), "Shot 単位と Mark 単位の比較");
            % 比べない設定に戻すと、比べた結果の欄は空
            c.samplingUnit.Value = 'shot';
            c.samplingUnit.ValueChangedFcn(c.samplingUnit, []);
            testCase.verifyFalse(app.Settings.sampling.compareUnits);
        end

        function resultsExcelIsCompact(testCase)
            % 評価結果の Excel：集計は1つのシート、手法の識別子は「Waferごと」の最後だけ、はい／いいえ。読み戻しもできる
            app = sampleApp(testCase, 20);
            cleanup = onCleanup(@() delete(app));
            results = app.runEvaluationNow(false);
            file = [tempname, '.xlsx'];
            fileCleanup = onCleanup(@() delete(file));
            app.exportResultsTo(file);
            sheets = string(sheetnames(file)).';
            testCase.verifyEqual(sheets(1:2), ["説明", "集計"]);
            testCase.verifyFalse(any(startsWith(sheets, "集計_")));
            testCase.verifyTrue(all(ismember(["Waferごと", "学習パターン", "設定"], sheets)));
            for sheet = ["集計", "Waferのベスト・ワースト", "学習パターン"]
                headers = string(readcell(file, 'Sheet', sheet, 'Range', '1:1'));
                testCase.verifyFalse(any(headers == "手法の識別子"), sheet);
            end
            explanation = readtable(file, 'Sheet', '説明', 'VariableNamingRule', 'preserve', 'TextType', 'string');
            testCase.verifyEqual(explanation.("内容")(explanation.("項目") == "途中で止めたか"), "いいえ");
            imported = alignest.importResults(file);
            testCase.verifyEqual(imported.table.criterionI, results.table.criterionI, 'AbsTol', 1e-9);
            testCase.verifyFalse(imported.cancelled);
            % 以前の版の見出し（I基準tr(M⁻¹)）も読める
            cells = readcell(file, 'Sheet', 'Waferごと', 'Range', '1:1');
            column = find(strcmp(string(cells), "I基準"));
            writecell({'I基準tr(M⁻¹)'}, file, 'Sheet', 'Waferごと', 'Range', excelColumn(column) + "1");
            testCase.verifyEqual(alignest.importResults(file).table.criterionI, results.table.criterionI, 'AbsTol', 1e-9);
            % はい・いいえの列
            yesNo = [tempname, '.xlsx'];
            yesNoCleanup = onCleanup(@() delete(yesNo));
            alignest.writeExcelSheet(table([true; false], [1; 2], 'VariableNames', ["必ず計測", "値"]), yesNo, 'Sheet', '配置');
            sheet = readtable(yesNo, 'Sheet', '配置', 'VariableNamingRule', 'preserve', 'TextType', 'string');
            testCase.verifyEqual(sheet.("必ず計測"), ["はい"; "いいえ"]);
        end
    end
end

function app = sampleApp(testCase, nShots)
% サンプルのデータを読み込み、多項式だけ・I 最適・学習 Shot 数 nShots の設定にした画面
app = AlignmentEstimationApp(false);
app.loadFile(fullfile(testCase.Root, 'sample_data', 'sample_alignment.csv'));
app.applyMapping();
settings = app.Settings;
settings.methods = alignest.recommendedMethods("none");
settings.methods.polynomial.enabled = true;
settings.sampling.method = "ioptimal";
settings.sampling.nShots = nShots;
[settings.sampling.nShotsStart, settings.sampling.nShotsEnd] = deal(min(nShots), max(nShots));
settings.sampling.nShotsStep = max(1, max(nShots) - min(nShots));
settings.sampling.exchangeStarts = 2;
app.setSettings(settings);
end

function letters = excelColumn(index)
% Excel の列の番号を列の文字にする（1 → A、27 → AA）
letters = "";
while index > 0
    remainder = mod(index - 1, 26);
    letters = string(char('A' + remainder)) + letters;
    index = floor((index - 1) / 26);
end
end
