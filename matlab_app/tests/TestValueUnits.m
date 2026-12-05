classdef TestValueUnits < matlab.unittest.TestCase
    %TESTVALUEUNITS 1変数の推定で、値の名前と単位が画面・Excel でそろうことを確かめる（Issue #17）。
    %   単位の初期値は空欄で、空欄なら単位を出さない（「nm」を出さない）。X・Y の評価は今までどおり nm。
    %   以前の設定ファイルに書いてある単位（nm など）はそのまま使う。

    properties (Constant)
        VALUE_COLUMN = "Thickness_nm"   % 見本の膜厚の列（列の名前に nm を含むので、単位の確認は「 nm」「[nm]」で見る）
    end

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
        function unitSuffixStyles(testCase)
            testCase.verifyEqual(alignest.unitSuffix("µm"), " [µm]");
            testCase.verifyEqual(alignest.unitSuffix("µm", "value"), " µm");
            testCase.verifyEqual(alignest.unitSuffix("µm", "squared"), " [µm²]");
            testCase.verifyEqual(alignest.unitSuffix("µm", "note"), "µm");
            testCase.verifyEqual(alignest.unitSuffix(""), "");
            testCase.verifyEqual(alignest.unitSuffix("", "value"), "");
            testCase.verifyEqual(alignest.unitSuffix("", "squared"), "");
            testCase.verifyEqual(alignest.unitSuffix("", "note"), "なし");
        end

        function defaultUnitIsEmpty(testCase)
            % 初期値は空欄、X・Y は nm、以前の設定ファイルの nm はそのまま
            defaults = alignest.defaultSettings();
            testCase.verifyEqual(defaults.data.valueUnit, "");
            testCase.verifyEqual(alignest.valueSpec(defaults.data).unit, "nm", "X・Y の評価は nm のまま");
            scalar = alignest.valueSpec(struct("valueColumn", testCase.VALUE_COLUMN));
            testCase.verifyEqual(scalar.unit, "", "単位の欄が無い1変数の設定は単位なし");
            old = defaults;
            old.data.valueColumn = testCase.VALUE_COLUMN;
            old.data.valueUnit = "nm";
            file = [tempname, '.json'];
            removeFile = onCleanup(@() delete(file));
            alignest.saveSettings(old, file);
            loaded = alignest.loadSettings(file);
            testCase.verifyEqual(loaded.data.valueUnit, "nm", "以前の設定ファイルの nm はそのまま");
            testCase.verifyEqual(alignest.valueSpec(loaded.data).unit, "nm");
        end

        function metricLabelsFollowTheUnit(testCase)
            [names, labels] = alignest.metricNames(false, false, struct("scalar", true, "name", "CD", "unit", "µm", ...
                "components", "X", "labels", "CD", "combinedLabel", "CD"));
            testCase.verifyEqual(labels(names == "RMSE_XY"), "RMSE [µm]（CD）");
            [names, labels] = alignest.metricNames(false, false, alignest.valueSpec(struct("valueColumn", "CD")));
            testCase.verifyEqual(labels(names == "RMSE_XY"), "RMSE（CD）", "単位が空欄なら単位を出さない");
            testCase.verifyFalse(any(contains(labels, "nm")));
            [names, labels] = alignest.metricNames();
            testCase.verifyEqual(labels(names == "RMSE_XY"), "RMSE [nm]（X・Y 合計）", "X・Y は今までどおり");
        end

        function estimatesExportUsesTheUnit(testCase)
            % 推定値の Excel：説明と「残差の検定」の見出しは単位に合わせ、「推定値」の見出しは読み戻し用に変えない
            residual = sin(1:40).';
            n = numel(residual);
            estimates = table(repmat("M", n, 1), repmat("m", n, 1), repmat("G", n, 1), residual, nan(n, 1), ...
                mod((1:n).', 2), mod((1:n).', 4) + 1, mod((1:n).', 2) + 1, strings(n, 1), strings(n, 1), ...
                strings(n, 1), repmat("W-01", n, 1), 'VariableNames', ["methodLabel", "methodId", "group", ...
                "residualX", "residualY", "direction", "markNo", "shotRowParity", "Operation", "EqpId", "LotID", "Wafer"]);
            analysis = alignest.residualAnalysis(estimates);
            for unit = ["µm", ""]
                file = [tempname, '.xlsx'];
                removeFile = onCleanup(@() delete(file));
                alignest.exportEstimates(estimates, analysis, file, unit=unit);
                notes = readtable(file, 'Sheet', '説明', 'TextType', 'string', 'VariableNamingRule', 'preserve');
                residualNote = notes.("内容")(notes.("項目") == "残差");
                tests = readcell(file, 'Sheet', '残差の検定');
                headers = string(tests(2, :));
                if unit == ""
                    testCase.verifyTrue(startsWith(residualNote, "残差 = 計測値 − 推定値。"));
                    testCase.verifyTrue(any(headers == "平均") && any(headers == "標準偏差"));
                else
                    testCase.verifyTrue(startsWith(residualNote, "残差 = 計測値 − 推定値 [µm]。"));
                    testCase.verifyTrue(any(headers == "平均[µm]") && any(headers == "標準偏差[µm]"));
                end
                testCase.verifyFalse(any(contains(headers, "nm")), unit);
                clear removeFile
            end
        end

        function appShowsTheNameAndUnit(testCase)
            % 画面：マップの説明・結果一覧の表・推定値の表・Excel が、選んだ列の名前と単位になる（空欄なら単位なし）
            app = AlignmentEstimationApp(false);
            cleanup = onCleanup(@() delete(app));
            app.loadFile(fullfile(testCase.Root, 'sample_data', 'sample_thickness.csv'));
            c = app.Controls;
            c.coordinateMode.Value = 'absolute';
            c.coordinateMode.ValueChangedFcn([], []);
            c.valueColumn.Value = char(testCase.VALUE_COLUMN);
            c.valueColumn.ValueChangedFcn([], []);
            testCase.verifyEqual(string(c.valueUnit.Value), "", "単位の欄の初期値は空欄");
            app.applyMapping();
            testCase.verifyFalse(hasNmUnit(c.previewInfo.Text));
            settings = app.Settings;
            settings.methods = alignest.recommendedMethods('none');
            settings.methods.polynomial.enabled = true;
            settings.sampling.method = "random";
            settings.sampling.randomRepeats = 1;
            [settings.sampling.nShotsStart, settings.sampling.nShotsEnd, settings.sampling.nShotsStep] = deal(30, 30, 10);
            app.setSettings(settings);

            % 単位が空欄：「nm」を出さない
            results = app.runEvaluationNow(false);
            app.showMap(1, results.plans(1).label, 1, 'X', 'estimate');
            testCase.verifyTrue(contains(c.mapInfo.Text, "RMSE（" + testCase.VALUE_COLUMN + "）"));
            testCase.verifyFalse(hasNmUnit(c.mapInfo.Text), c.mapInfo.Text);
            app.analyzeResiduals(1, results.groups(1), 0);
            testCase.verifyEqual(string(c.normalityTable.ColumnName(4:5)).', ["平均", "標準偏差"]);
            testCase.verifyFalse(any(hasNmUnit(string(c.metric.Items))));
            summary = app.drawResidualBoxplot(string(c.boxFactor.Items{1}));
            testCase.verifyNumElements(summary, 1, "1変数は箱ひげ図を1枚");
            testCase.verifyEqual(string(c.boxAxes(1).YLabel.String), "残差");
            testCase.verifyEqual(string(c.boxMetricTable.ColumnName(5)), "RMSE");

            % 単位を µm にして評価し直す：画面と Excel が µm になる
            c.valueUnit.Value = 'µm';
            c.valueUnit.ValueChangedFcn([], []);
            results = app.runEvaluationNow(false);
            app.showMap(1, results.plans(1).label, 1, 'X', 'estimate');
            testCase.verifyTrue(contains(c.mapInfo.Text, " µm"), c.mapInfo.Text);
            testCase.verifyFalse(hasNmUnit(c.mapInfo.Text), c.mapInfo.Text);
            testCase.verifyTrue(any(contains(string(c.metric.Items), "[µm]")));
            app.analyzeResiduals(1, results.groups(1), 0);
            testCase.verifyEqual(string(c.normalityTable.ColumnName(4:5)).', ["平均 [µm]", "標準偏差 [µm]"]);
            app.drawResidualBoxplot(string(c.boxFactor.Items{1}));
            testCase.verifyEqual(string(c.boxAxes(1).YLabel.String), "残差 [µm]");
            file = [tempname, '.xlsx'];
            removeFile = onCleanup(@() delete(file));
            app.exportResultsTo(file);
            notes = readtable(file, 'Sheet', '説明', 'TextType', 'string', 'VariableNamingRule', 'preserve');
            note = notes.("内容")(notes.("項目") == "推定した値");
            testCase.verifyTrue(contains(note, "（単位 µm）"), note);
            estimatesFile = [tempname, '.xlsx'];
            removeEstimates = onCleanup(@() delete(estimatesFile));
            app.exportEstimatesTo(estimatesFile, "selected");
            tests = readcell(estimatesFile, 'Sheet', '残差の検定');
            testCase.verifyTrue(any(string(tests(2, :)) == "平均[µm]"));
            app.addTargetPoints("grid", 50, 100);
            app.estimateTargets(1, "all", 1);
            testCase.verifyTrue(any(strcmp(c.targetResultTable.Data.Properties.VariableNames, ...
                char("推定値 " + testCase.VALUE_COLUMN + " [µm]"))));

            % X・Y の評価は今までどおり nm
            app.setSettings(alignest.defaultSettings());
            testCase.verifyEqual(alignest.valueSpec(app.Settings.data).unit, "nm");
        end
    end
end

function tf = hasNmUnit(text)
% 単位としての nm（「 nm」「[nm]」）を含むか（列の名前 Thickness_nm の nm は数えない）
tf = contains(string(text), [" nm", "[nm]"]);
end
