classdef TestMultiVariable < matlab.unittest.TestCase
    %TESTMULTIVARIABLE 複数の目的変数（列）の一括評価（Issue #14）を確かめる。
    %   2つの列（欠けている点が違う）を一括で評価し、列ごとに1変数で評価した結果と同じになること、変数ごとの
    %   有効点数・切り替え・変数の比較の表と図・1つの Excel（「変数」「単位」の列）を確かめる。

    properties (Constant)
        MISSING_EVERY = 7   % 2つ目の列（CD）は、この行おきに値を空にする（列によって欠けている点が違うデータにする）
    end

    properties
        Root
        File     % 膜厚の見本に CD の列を足した一時ファイル
    end

    methods (TestClassSetup)
        function makeFile(testCase)
            testCase.Root = fileparts(fileparts(mfilename('fullpath')));
            addpath(testCase.Root);
            raw = readtable(fullfile(testCase.Root, 'sample_data', 'sample_thickness.csv'), 'TextType', 'string');
            cd = 0.02 * raw.Thickness_nm + 0.001 * hypot(raw.FieldPosX, raw.FieldPosY);
            cd(1:testCase.MISSING_EVERY:end) = NaN;
            raw.CD = cd;
            testCase.File = [tempname, '.csv'];
            writetable(raw, testCase.File);
        end
    end

    methods (TestClassTeardown)
        function removeFile(testCase)
            if isfile(testCase.File)
                delete(testCase.File);
            end
        end
    end

    methods (Test)
        function batchColumnsNeedTwoOrMore(testCase)
            [columns, units] = alignest.batchValueColumns(struct("valueColumns", ["A", "", "B", "A"], "valueUnits", "nm"));
            testCase.verifyEqual(columns, ["A", "B"]);
            testCase.verifyEqual(units, ["nm", ""], "足りない単位は空欄");
            [columns, units] = alignest.batchValueColumns(struct("valueColumns", "A", "valueUnits", "nm"));
            testCase.verifyEmpty(columns, "1つだけなら一括にしない");
            testCase.verifyEmpty(units);
            testCase.verifyEmpty(alignest.batchValueColumns(alignest.defaultSettings().data));
        end

        function batchMatchesSingleRuns(testCase)
            app = makeApp(testCase);
            cleanup = onCleanup(@() delete(app));
            c = app.Controls;
            app.setValueColumns(["Thickness_nm", "CD"], ["nm", "µm"]);
            testCase.verifyEqual(string(c.valueColumnsButton.Text), "複数の列（2）…");
            app.applyMapping();
            testCase.verifyNumElements(app.VariableData, 2);
            counts = arrayfun(@(variable) sum(arrayfun(@(unit) nnz(unit.marks.validX), variable.data.units)), ...
                app.VariableData);
            testCase.verifyLessThan(counts(2), counts(1), "CD は欠けている点の分だけ有効点数が少ない");
            testCase.verifyTrue(any(contains(string(c.summary.Value), "一括で推定する列")));
            setSmallEvaluation(app);
            app.runEvaluationNow(false);
            testCase.verifyEqual(app.variableNames(), ["Thickness_nm", "CD"]);
            testCase.verifyEqual(app.Results.settings.data.valueColumn, "Thickness_nm", "初めは1つ目の変数を出す");
            testCase.verifyEqual(string(c.resultsVariable.Items), ["Thickness_nm", "CD"]);
            testCase.verifyEqual(c.resultsVariableBar.Parent.RowHeight{1}, 'fit');
            batchTables = arrayfun(@(run) run.baseResults.table, app.VariableRuns, 'UniformOutput', false);

            % 同じ設定で列ごとに1変数として評価した結果と同じ
            for k = 1:2
                single = makeApp(testCase);
                singleCleanup = onCleanup(@() delete(single));
                single.Controls.valueColumn.Value = char(app.VariableRuns(k).name);
                single.Controls.valueColumn.ValueChangedFcn([], []);
                single.applyMapping();
                setSmallEvaluation(single);
                results = single.runEvaluationNow(false);
                testCase.verifyEqual(batchTables{k}.RMSE_XY, results.table.RMSE_XY, 'AbsTol', 1e-10, app.VariableRuns(k).name);
                testCase.verifyEqual(batchTables{k}.planIndex, results.table.planIndex);
                clear singleCleanup
            end
        end

        function switchCompareAndExport(testCase)
            app = makeApp(testCase);
            cleanup = onCleanup(@() delete(app));
            c = app.Controls;
            app.setValueColumns(["Thickness_nm", "CD"], ["nm", "µm"]);
            app.applyMapping();
            setSmallEvaluation(app);
            results = app.runEvaluationNow(false);
            % 変数の切り替え：結果・マップ・単位がその変数になる
            app.selectVariable("CD");
            testCase.verifyEqual(app.Results.settings.data.valueColumn, "CD");
            testCase.verifyEqual(string(c.resultsVariable.Value), "CD");
            testCase.verifyTrue(any(contains(string(c.metric.Items), "[µm]")));
            app.showMap(1, results.plans(1).label, 1, 'X', 'estimate');
            testCase.verifyTrue(contains(c.mapInfo.Text, "RMSE（CD）"), c.mapInfo.Text);
            testCase.verifyEqual(string(c.mapVariable.Value), "CD");
            testCase.verifyError(@() app.selectVariable("NoSuchColumn"), 'alignest:variable');
            % 変数の比較：表と、同じ Wafer を変数ごとに並べた図
            summary = app.showVariableSummary();
            testCase.verifyEqual(unique(summary.("変数"), 'stable'), ["Thickness_nm"; "CD"]);
            testCase.verifyEqual(unique(summary.("単位"), 'stable'), ["nm"; "µm"]);
            testCase.verifyGreaterThan(summary.("有効点数")(1), summary.("有効点数")(end));
            evaluated = alignest.evaluatedUnits(results);
            maps = app.drawVariableMaps(evaluated(1), results.groups(1), 1, "residual");
            testCase.verifyNumElements(maps, 2);
            testCase.verifyEqual([maps.name], ["Thickness_nm", "CD"]);
            testCase.verifyTrue(all(isfinite([maps.rmse])));
            testCase.verifyTrue(contains(c.variableMapInfo.Text, "CD"));
            testCase.verifyEqual(string(app.Results.settings.data.valueColumn), "CD", "並べて描いても選んでいる変数は変えない");
            % Excel：1つのファイルに「変数」「単位」の列
            file = [tempname, '.xlsx'];
            removeFile = onCleanup(@() delete(file));
            app.exportResultsTo(file);
            sheets = string(sheetnames(file));
            testCase.verifyTrue(all(ismember(["説明", "変数の比較", "集計", "Waferごと"], sheets)));
            perWafer = readtable(file, 'Sheet', 'Waferごと', 'TextType', 'string', 'VariableNamingRule', 'preserve');
            testCase.verifyEqual(unique(perWafer.("変数"), 'stable'), ["Thickness_nm"; "CD"]);
            testCase.verifyEqual(unique(perWafer.("単位"), 'stable'), ["nm"; "µm"]);
            estimatesFile = [tempname, '.xlsx'];
            removeEstimates = onCleanup(@() delete(estimatesFile));
            app.exportEstimatesTo(estimatesFile, "all");
            points = readtable(estimatesFile, 'Sheet', '推定値', 'TextType', 'string', 'VariableNamingRule', 'preserve');
            testCase.verifyEqual(unique(points.("変数"), 'stable'), ["Thickness_nm"; "CD"]);
            testCase.verifyEqual(string(app.Results.settings.data.valueColumn), "CD", "書き出しても選んでいる変数は変えない");
            % 一括の評価は続きから再開・条件の追加ができない
            testCase.verifyError(@() app.extendEvaluation(false), 'alignest:batchVariables');
            % 「推定する値」で列を選び直すと、一括の選択は外れる
            c.valueColumn.Value = 'Thickness_nm';
            c.valueColumn.ValueChangedFcn([], []);
            testCase.verifyEmpty(alignest.batchValueColumns(app.Settings.data));
            testCase.verifyEmpty(app.variableNames());
            testCase.verifyEqual(string(c.valueColumnsButton.Text), "複数の列…");
        end
    end

    methods
        function app = makeApp(testCase)
            % 膜厚の見本＋CD の列を読み、絶対座標・1変数（膜厚）にした画面
            app = AlignmentEstimationApp(false);
            app.loadFile(testCase.File);
            c = app.Controls;
            c.coordinateMode.Value = 'absolute';
            c.coordinateMode.ValueChangedFcn([], []);
            c.valueColumn.Value = 'Thickness_nm';
            c.valueColumn.ValueChangedFcn([], []);
        end
    end
end

function setSmallEvaluation(app)
% 速く終わる評価の設定（多項式だけ、ランダム1回、学習 Shot 30）
settings = app.Settings;
settings.methods = alignest.recommendedMethods('none');
settings.methods.polynomial.enabled = true;
settings.sampling.method = "random";
settings.sampling.randomRepeats = 1;
[settings.sampling.nShotsStart, settings.sampling.nShotsEnd, settings.sampling.nShotsStep] = deal(30, 30, 10);
app.setSettings(settings);
end
