classdef TestStandardExpansion202612 < matlab.unittest.TestCase
    %TESTSTANDARDEXPANSION202612 2026-12-04 の追加を確かめる：「5. 未知の座標の推定」の Shot ごとの等間隔の点、
    %   Mark 単位の計画の「最外周の Mark をすべて必ず計測する」、AGA_Sample_Shot の列の Shot を必ず計測する
    %   （チェックボックス「AGA Sample Shot を計測必須にする」）、Home のヘルプのボタンの段の高さ（'fit'）、
    %   時間の目安の学習 Mark 数の見込み。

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
        function shotGridPlacesEqualCellCenters(testCase)
            unit = testCase.Data.units(1);
            nShots = numel(unit.shots.shotNo);
            targets = alignest.targetsShotGrid(unit, 3, 2);
            testCase.verifyEqual(numel(targets.Xmm), nShots * 6);
            sizeMm = unit.shotSizeMm;
            % 最初の Shot：上の行（Y が大きい）から左→右。区画の中心（Shot の幅 / 3、高さ / 2 の間隔）
            first = 1:6;
            testCase.verifyEqual(targets.markXmm(first).', sizeMm(1) * [-1, 0, 1, -1, 0, 1] / 3, 'AbsTol', 1e-9);
            testCase.verifyEqual(targets.markYmm(first).', sizeMm(2) * [1, 1, 1, -1, -1, -1] / 4, 'AbsTol', 1e-9);
            testCase.verifyEqual(targets.Xmm(first), repmat(unit.shots.Xmm(1), 6, 1));
            testCase.verifyTrue(all(isnan(targets.markNo)), "Mark 番号は無し");
            testCase.verifyEqual(targets.name(1:2).', "S" + unit.shots.shotNo(1) + "-" + [1, 2]);
            % 1 点なら Shot 中心
            center = alignest.targetsShotGrid(unit, 1, 1);
            testCase.verifyEqual([center.markXmm, center.markYmm], zeros(nShots, 2));
            testCase.verifyError(@() alignest.targetsShotGrid(unit, 20, 20), 'alignest:targetGrid', "点が多すぎる");
        end

        function appAddsShotGridTargets(testCase)
            app = AlignmentEstimationApp(false);
            cleanup = onCleanup(@() delete(app));
            app.loadFile(fullfile(testCase.Root, 'sample_data', 'sample_alignment.csv'));
            app.applyMapping();
            app.addTargetPoints("shotGrid", 2, 2);
            c = app.Controls;
            nShots = numel(app.Data.units(1).shots.shotNo);
            testCase.verifyEqual(size(c.targetTable.Data, 1), nShots * 4);
            testCase.verifyEqual(string(c.targetAddShotGrid.Enable), "on");
            testCase.verifyEqual([c.targetShotGridX.Value, c.targetShotGridY.Value], [3, 3], "初期値は 3 × 3 点");
        end

        function outerMarksFaceOutward(testCase)
            unit = testCase.Data.units(1);
            outer = alignest.outerMarks(unit);
            outerShots = find(alignest.outerShots(unit.shots));
            testCase.verifyTrue(any(outer));
            testCase.verifyTrue(all(ismember(unit.marks.shotIndex(outer), outerShots)), "最外周の Shot の Mark だけ");
            testCase.verifyLessThan(nnz(outer), nnz(ismember(unit.marks.shotIndex, outerShots)), ...
                "内側を向いた Mark は入れない");
            % Mark 単位の計画で必ず計測する Mark に入る
            sampling = alignest.defaultSettings().sampling;
            sampling.method = "mark";
            [without, ~] = alignest.markPlanFixedMarks(unit, sampling);
            sampling.requireOuterMarks = true;
            [with, details] = alignest.markPlanFixedMarks(unit, sampling);
            testCase.verifyEqual(sort(details.outerMarks), sort(find(outer)));
            testCase.verifyTrue(all(ismember(find(outer), with)));
            testCase.verifyGreaterThan(numel(with), numel(without));
            plan = alignest.planTrainingShots(unit, alignest.buildPlanSpecs(sampling), sampling, 150);
            testCase.verifyTrue(all(ismember(find(outer), plan.markIndex)), "学習パターンに最外周の Mark がすべて入る");
        end

        function agaSampleShotsAreRequired(testCase)
            file = agaFile(testCase, [3, 10, 25]);
            raw = alignest.readMeasurementFile(file);
            data = alignest.prepareData(raw, alignest.guessColumnMapping(raw.Properties.VariableNames));
            testCase.verifyTrue(data.summary.hasAgaSample);
            unit = data.units(1);
            testCase.verifyEqual(sort(unit.shots.shotNo(unit.shots.agaSample)).', [3, 10, 25]);
            testCase.verifyFalse(testCase.Data.summary.hasAgaSample, "列が無いデータ");
            sampling = alignest.defaultSettings().sampling;
            candidates = find(unit.shots.nValidX + unit.shots.nValidY > 0);
            [index, details] = alignest.requiredShotIndex(unit.shots, candidates, sampling);
            testCase.verifyEmpty(details.aga, "チェックしなければ足さない");
            sampling.requireAgaSampleShots = true;
            [withAga, details] = alignest.requiredShotIndex(unit.shots, candidates, sampling);
            testCase.verifyEqual(sort(unit.shots.shotNo(details.aga)).', [3, 10, 25]);
            testCase.verifyTrue(all(ismember(details.aga, withAga)));
            testCase.verifyGreaterThan(numel(withAga), numel(index));
            % I 最適の学習パターンに入る。必ず計測する Shot が違うので、学習パターンの目印も違う
            sampling.nShots = 20;
            plan = alignest.planTrainingShots(unit, alignest.buildPlanSpecs(sampling), sampling, 150);
            testCase.verifyTrue(all(ismember(details.aga, plan.shotIndex)));
            off = sampling;
            off.requireAgaSampleShots = false;
            testCase.verifyNotEqual(alignest.planLayoutKey(unit, "shot", sampling), alignest.planLayoutKey(unit, "shot", off));
            testCase.verifyEqual(alignest.planLayoutKey(unit, "shot", off), alignest.planLayoutKey(unit, "shot"));
            % 列の名前は大文字・小文字・「_」・空白を見ない。値は 1・true を True
            names = ["Other", "aga sample SHOT"];
            marks = struct("shotIndex", [1; 1; 2; 3], "attributes", ["x", "0"; "x", "TRUE"; "x", "false"; "x", "1"]);
            [isSample, column] = alignest.agaSampleShots(marks, names, 3);
            testCase.verifyEqual(isSample, [true; false; true]);
            testCase.verifyEqual(column, "aga sample SHOT");
        end

        function agaCheckboxEnabledOnlyWithColumn(testCase)
            app = AlignmentEstimationApp(false);
            cleanup = onCleanup(@() delete(app));
            app.loadFile(fullfile(testCase.Root, 'sample_data', 'sample_alignment.csv'));
            app.applyMapping();
            app.openTab("settings");
            c = app.Controls;
            testCase.verifyEqual(string(c.requireAgaSample.Text), "AGA Sample Shot を計測必須にする");
            testCase.verifyEqual(string(c.requireAgaSample.Enable), "off", "列が無ければ選べない");
            app.loadFile(agaFile(testCase, [5, 6]));
            app.applyMapping();
            app.openTab("settings");
            c = app.Controls;
            testCase.verifyEqual(string(c.requireAgaSample.Enable), "on");
            c.requireAgaSample.Value = true;
            c.requireAgaSample.ValueChangedFcn(c.requireAgaSample, []);
            testCase.verifyTrue(app.Settings.sampling.requireAgaSampleShots);
            % 最外周の Mark は Mark 単位の計画のときだけ選べる
            testCase.verifyEqual(string(c.requireOuterMarks.Enable), "off");
            settings = app.Settings;
            settings.sampling.method = "mark";
            app.setSettings(settings);
            testCase.verifyEqual(string(app.Controls.requireOuterMarks.Enable), "on");
        end

        function homeHelpButtonRowFitsTheButton(testCase)
            app = AlignmentEstimationApp(false);
            cleanup = onCleanup(@() delete(app));
            button = findobj(app.Figure, 'Type', 'uibutton', 'Text', 'ヘルプ（機能編・技術編）を開く');
            testCase.assertNumElements(button, 1);
            footer = button.Parent;
            flow = footer.Parent;
            testCase.verifyEqual(footer.RowHeight, {'fit'});
            testCase.verifyEqual(flow.RowHeight{end}, 'fit', "ボタンの段は中身に合わせる（Windows の文字の大きさでも切れない）");
        end

        function trainingMarkCountGuess(testCase)
            unit = testCase.Data.units(1);
            sampling = alignest.defaultSettings().sampling;
            sampling.method = "mark";
            sampling.markPerShot = 2;
            candidates = find(unit.shots.nValidX + unit.shots.nValidY > 0);
            spec = alignest.buildPlanSpecs(sampling);
            testCase.verifyEqual(alignest.planTrainingMarkCount(unit, spec(1)), 2 * numel(candidates));
            sampling.method = "ioptimal";
            sampling.countBy = "rate";
            sampling.rateStart = 50;
            sampling.rateEnd = 50;
            spec = alignest.buildPlanSpecs(sampling);
            nCandidateMarks = nnz(ismember(unit.marks.shotIndex, candidates) & (unit.marks.validX | unit.marks.validY));
            testCase.verifyEqual(alignest.planTrainingMarkCount(unit, spec(1)), ...
                round(round(0.5 * numel(candidates)) * nCandidateMarks / numel(candidates)));
        end
    end
end

function file = agaFile(testCase, sampleShotNos)
% サンプルデータに AGA_Sample_Shot の列（sampleShotNos の Shot だけ True）を足した CSV
raw = readtable(fullfile(testCase.Root, 'sample_data', 'sample_alignment.csv'), 'TextType', 'string');
raw.AGA_Sample_Shot = ismember(raw.ShotNo, sampleShotNos);
folder = tempname;
mkdir(folder);
testCase.addTeardown(@() rmdir(folder, 's'));
file = fullfile(folder, 'aga_sample.csv');
writetable(raw, file);
end
