classdef TestProjectFile < matlab.unittest.TestCase
    %TESTPROJECTFILE 評価プロジェクトの保存・復元と評価ID（Issue #15）を確かめる。
    %   評価プロジェクト（.mat）に設定・計測データ・結果（推定値を含む）を入れ、もとの計測ファイルが無くても開けること、
    %   評価ID が結果・推定値の Excel に入り、別の評価の推定値は読み込まないこと、評価ID の無いファイルは「確かめられて
    %   いない」と出して読み込むこと、一括の評価（Issue #14）も保存・復元できることを確かめる。

    properties (Constant)
        ID_PATTERN = "^EV-\d{8}-\d{6}-[0-9a-f]{8}$"   % alignest.newEvaluationId の形
        MISSING_EVERY = 7   % 一括の評価の2つ目の列（CD）は、この行おきに値を空にする
    end

    properties
        Root
        Folder   % 一時ファイルを置くフォルダ（終わったら消す）
    end

    methods (TestClassSetup)
        function addRoot(testCase)
            testCase.Root = fileparts(fileparts(mfilename('fullpath')));
            addpath(testCase.Root);
            testCase.Folder = tempname;
            mkdir(testCase.Folder);
        end
    end

    methods (TestClassTeardown)
        function removeFolder(testCase)
            if isfolder(testCase.Folder)
                rmdir(testCase.Folder, 's');
            end
        end
    end

    methods (Test)
        function evaluationIdFormat(testCase)
            first = alignest.newEvaluationId();
            second = alignest.newEvaluationId();
            testCase.verifyMatches(first, testCase.ID_PATTERN);
            testCase.verifyNotEqual(first, second, "評価のたびに違う ID");
            testCase.verifyEqual(alignest.evaluationIdOf(struct("table", table())), "", "以前の結果は空欄");
            testCase.verifyEqual(alignest.evaluationIdOf([]), "");
        end

        function projectRoundTrip(testCase)
            % 1変数の評価を保存し、もとの計測ファイルを消してから別の画面で開く
            source = copySample(testCase, "roundtrip.csv");
            app = makeApp(testCase, source);
            cleanup = onCleanup(@() delete(app));
            c = app.Controls;
            c.valueUnit.Value = 'µm';
            c.valueUnit.ValueChangedFcn([], []);
            app.applyMapping();
            setSmallEvaluation(app);
            results = app.runEvaluationNow(false);
            testCase.verifyMatches(results.evaluationId, testCase.ID_PATTERN);
            testCase.verifyTrue(contains(string(c.resultSource.Text), results.evaluationId), "結果一覧の上に評価ID");
            projectFile = fullfile(testCase.Folder, "roundtrip.mat");
            app.saveProjectTo(projectFile);
            testCase.verifyTrue(contains(string(c.resultSource.Text), projectFile), "保存した評価プロジェクトの名前");
            delete(source);   % もとの計測ファイルが無くても開ける

            opened = AlignmentEstimationApp(false);
            openedCleanup = onCleanup(@() delete(opened));
            project = opened.openProject(projectFile);
            testCase.verifyEqual(project.format, alignest.projectFormat());
            testCase.verifyEqual(project.evaluationId, results.evaluationId);
            testCase.verifyEqual(opened.Results.evaluationId, results.evaluationId);
            testCase.verifyEqual(opened.Results.table.RMSE_XY, results.table.RMSE_XY, "結果は保存したときと同じ");
            testCase.verifyEqual(opened.Settings.data.valueColumn, "Thickness_nm");
            testCase.verifyEqual(opened.Settings.data.valueUnit, "µm");
            testCase.verifyEqual(string({opened.Data.units.label}), reshape(string(results.unitLabels), 1, []));
            testCase.verifyGreaterThan(opened.MapCache.Count, 0, "推定値も戻る（マップを推定し直さずに描ける）");
            oc = opened.Controls;
            testCase.verifyTrue(contains(string(oc.runStatus.Text), "評価プロジェクトを開きました"));
            testCase.verifyTrue(contains(string(oc.resultSource.Text), results.evaluationId));
            opened.showMap(1, results.plans(1).label, 1, 'X', 'estimate');
            testCase.verifyTrue(contains(oc.mapInfo.Text, " µm"), oc.mapInfo.Text);
            % 結果の Excel の説明にも同じ評価ID
            file = fullfile(testCase.Folder, "roundtrip_results.xlsx");
            opened.exportResultsTo(file);
            testCase.verifyEqual(noteValue(file, "評価ID"), results.evaluationId);
            % 開いた後に評価し直すと新しい評価ID になり、プロジェクトの名前は出さない
            again = opened.runEvaluationNow(false);
            testCase.verifyNotEqual(again.evaluationId, results.evaluationId);
            testCase.verifyFalse(contains(string(oc.resultSource.Text), projectFile));
            clear openedCleanup
        end

        function excelIdCheck(testCase)
            % 結果と推定値の Excel に同じ評価ID。別の評価の推定値は読み込まない。ID の無いファイルは確かめられないと出す
            app = makeApp(testCase, fullfile(testCase.Root, 'sample_data', 'sample_thickness.csv'));
            cleanup = onCleanup(@() delete(app));
            app.applyMapping();
            setSmallEvaluation(app);
            first = app.runEvaluationNow(false);
            resultsFile = fullfile(testCase.Folder, "first_results.xlsx");
            estimatesFile = fullfile(testCase.Folder, "first_estimates.xlsx");
            app.exportResultsTo(resultsFile);
            app.exportEstimatesTo(estimatesFile, "all");
            testCase.verifyEqual(noteValue(estimatesFile, "評価ID"), first.evaluationId);
            second = app.runEvaluationNow(false);   % 同じ設定でも別の評価
            otherEstimates = fullfile(testCase.Folder, "second_estimates.xlsx");
            app.exportEstimatesTo(otherEstimates, "all");
            testCase.verifyNotEqual(second.evaluationId, first.evaluationId);

            viewer = AlignmentEstimationApp(false);
            viewerCleanup = onCleanup(@() delete(viewer));
            imported = viewer.importResultsFrom(resultsFile);
            testCase.verifyEqual(imported.evaluationId, first.evaluationId);
            testCase.verifyError(@() viewer.importEstimatesFrom(otherEstimates), 'alignest:evaluationIdMismatch');
            matched = viewer.importEstimatesFrom(estimatesFile);
            testCase.verifyTrue(matched.idMatched);
            testCase.verifyTrue(contains(string(viewer.Controls.resultSource.Text), "評価ID が一致"));
            testCase.verifyError(@() viewer.saveProjectTo(fullfile(testCase.Folder, "imported.mat")), 'alignest:noData');

            % 評価ID の無い推定値の Excel（以前の版）：読み込むが、確かめられていないと出す
            legacyFile = fullfile(testCase.Folder, "legacy_estimates.xlsx");
            points = alignest.importEstimates(estimatesFile).estimates;
            alignest.exportEstimates(points, alignest.residualAnalysis(points(points.role == "評価", :)), legacyFile);
            testCase.verifyEqual(alignest.importEstimates(legacyFile).evaluationId, "");
            legacy = viewer.importEstimatesFrom(legacyFile);
            testCase.verifyFalse(legacy.idMatched);
            testCase.verifyTrue(contains(string(viewer.Controls.resultSource.Text), "確かめられていません"));
            clear viewerCleanup
        end

        function batchProject(testCase)
            % 一括の評価（Issue #14）：全部の変数で同じ評価ID。保存・復元で変数ごとの結果と選んでいた変数が戻る
            source = fullfile(testCase.Folder, "batch.csv");
            raw = readtable(fullfile(testCase.Root, 'sample_data', 'sample_thickness.csv'), 'TextType', 'string');
            cd = 0.02 * raw.Thickness_nm + 0.001 * hypot(raw.FieldPosX, raw.FieldPosY);
            cd(1:testCase.MISSING_EVERY:end) = NaN;
            raw.CD = cd;
            writetable(raw, source);
            app = makeApp(testCase, source);
            cleanup = onCleanup(@() delete(app));
            app.setValueColumns(["Thickness_nm", "CD"], ["nm", "µm"]);
            app.applyMapping();
            setSmallEvaluation(app);
            app.runEvaluationNow(false);
            ids = arrayfun(@(run) string(run.baseResults.evaluationId), app.VariableRuns);
            testCase.verifyEqual(ids(1), ids(2), "一括の評価は同じ評価ID");
            app.selectVariable("CD");
            resultsFile = fullfile(testCase.Folder, "batch_results.xlsx");
            app.exportResultsTo(resultsFile);
            testCase.verifyError(@() alignest.importResults(resultsFile), 'alignest:importBatchResults');
            estimatesFile = fullfile(testCase.Folder, "batch_estimates.xlsx");
            app.exportEstimatesTo(estimatesFile, "all");
            testCase.verifyError(@() alignest.importEstimates(estimatesFile), 'alignest:importBatchEstimates');
            projectFile = fullfile(testCase.Folder, "batch.mat");
            app.saveProjectTo(projectFile);

            opened = AlignmentEstimationApp(false);
            openedCleanup = onCleanup(@() delete(opened));
            opened.openProject(projectFile);
            testCase.verifyEqual(opened.variableNames(), ["Thickness_nm", "CD"]);
            testCase.verifyEqual(opened.Settings.data.valueColumn, "CD", "選んでいた変数");
            testCase.verifyEqual(string(opened.Controls.resultsVariable.Value), "CD");
            for k = 1:2
                testCase.verifyEqual(opened.VariableRuns(k).baseResults.table.RMSE_XY, ...
                    app.VariableRuns(k).baseResults.table.RMSE_XY, app.VariableRuns(k).name);
                testCase.verifyEqual(string(opened.VariableRuns(k).baseResults.evaluationId), ids(1));
            end
            testCase.verifyLessThan(nnz(opened.VariableRuns(2).data.units(1).marks.validX), ...
                nnz(opened.VariableRuns(1).data.units(1).marks.validX), "CD の欠けている点も戻る");
            testCase.verifyError(@() opened.extendEvaluation(false), 'alignest:batchVariables');
            clear openedCleanup
        end

        function rejectsOtherFiles(testCase)
            other = fullfile(testCase.Folder, "other.mat");
            values = 1:3; %#ok<NASGU>
            save(other, 'values');
            testCase.verifyError(@() alignest.loadProject(other), 'alignest:projectLoad');
            testCase.verifyError(@() alignest.loadProject(fullfile(testCase.Folder, "none.mat")), 'alignest:projectLoad');
            newer = fullfile(testCase.Folder, "newer.mat");
            project = struct("format", alignest.projectFormat(), "version", alignest.projectFormat("version") + 1); %#ok<NASGU>
            save(newer, 'project');
            testCase.verifyError(@() alignest.loadProject(newer), 'alignest:projectVersion');
            testCase.verifyError(@() alignest.saveProject(struct(), fullfile(testCase.Folder, "x.mat")), ...
                'alignest:projectContent');
            testCase.verifyError(@() alignest.saveProject(struct(), fullfile(testCase.Folder, "x.xlsx")), ...
                'alignest:projectType');
            app = AlignmentEstimationApp(false);
            cleanup = onCleanup(@() delete(app));
            testCase.verifyError(@() app.saveProjectTo(fullfile(testCase.Folder, "empty.mat")), 'alignest:noData');
        end
    end

    methods
        function file = copySample(testCase, name)
            file = fullfile(testCase.Folder, name);
            copyfile(fullfile(testCase.Root, 'sample_data', 'sample_thickness.csv'), file);
        end
    end
end

function app = makeApp(~, file)
% 膜厚の見本（または同じ形のファイル）を読み、絶対座標・1変数（膜厚）にした画面
app = AlignmentEstimationApp(false);
app.loadFile(file);
c = app.Controls;
c.coordinateMode.Value = 'absolute';
c.coordinateMode.ValueChangedFcn([], []);
c.valueColumn.Value = 'Thickness_nm';
c.valueColumn.ValueChangedFcn([], []);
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

function value = noteValue(file, item)
% 「説明」シートの項目の内容（一括のファイルは「項目」「内容」の列で探す）
notes = readtable(file, 'Sheet', '説明', 'TextType', 'string', 'VariableNamingRule', 'preserve');
value = notes.("内容")(notes.("項目") == item);
value(ismissing(value)) = "";
end
