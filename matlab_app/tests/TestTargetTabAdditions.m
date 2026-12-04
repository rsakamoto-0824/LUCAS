classdef TestTargetTabAdditions < matlab.unittest.TestCase
    %TESTTARGETTABADDITIONS 2026-12（3回目）に足した機能を確かめる：未知の座標の表の標準の列名、補正モデルの VIF と
    %   しきい値での項の選択、推定・補正値の計算の状況、「補正値を計算する」の後の「補正残差のマップ」への切り替え、
    %   グリッドの表示、マップの並べ方の初期値（3つの図）、起動画面の画像。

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
        function standardColumnNamesAreRead(testCase)
            % 標準の列名（FieldPosX など）でも、以前の列名（Xmm など）でも同じ点を読む
            folder = testCase.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
            standard = fullfile(folder, 'standard.csv');
            legacy = fullfile(folder, 'legacy.csv');
            writelines(["名前,FieldPosX,FieldPosY,TargetPosX,TargetPosY,MarkNo,ShotNo,Direction", ...
                "A,10,20,1.5,-2,3,7,1", "B,-30,40,0,0,,,"], standard);
            writelines(["名前,Xmm,Ymm,markXmm,markYmm,markNo,shotNo,Direction", ...
                "A,10,20,1.5,-2,3,7,1", "B,-30,40,0,0,,,"], legacy);
            [fromStandard, info] = alignest.readTargetPoints(standard);
            fromLegacy = alignest.readTargetPoints(legacy);
            testCase.verifyEqual(fromStandard, fromLegacy);
            testCase.verifyEqual(fromStandard.Xmm + fromStandard.markXmm, [11.5; -30]);
            testCase.verifyEqual(fromStandard.markNo, [3; NaN]);
            testCase.verifyTrue(any(info.columns == "FieldPosX"));
            % FieldPosX が無いと、標準の列名で知らせる
            missing = fullfile(folder, 'missing.csv');
            writelines(["名前,FieldPosY", "A,1"], missing);
            testCase.verifyError(@() alignest.readTargetPoints(missing), ?MException);
            try
                alignest.readTargetPoints(missing);
            catch err
                testCase.verifySubstring(err.message, "FieldPosX");
            end
            % 画面の表の列名
            app = AlignmentEstimationApp(false);
            cleanup = onCleanup(@() delete(app));
            testCase.verifyEqual(string(app.Controls.targetTable.ColumnName(:)).', ...
                ["名前", "FieldPosX", "FieldPosY", "TargetPosX", "TargetPosY", "MarkNo", "ShotNo", "Direction"]);
        end

        function correctionVifAndScreening(testCase)
            % 補正モデルの項ごとの VIF（全項・使う項）と、しきい値で2次以上の項を外す
            app = testCase.estimatedApp();
            cleanup = onCleanup(@() delete(app));
            c = app.Controls;
            testCase.verifyEqual(string(c.targetVifCompute.Enable), "on");
            app.setTargetCorrection(waferOrder=1, shotCommon="quadratic", perShot="linear");
            terms = app.computeTargetCorrectionVif();
            testCase.verifyTrue(all(ismember(["vifAll", "vifUsed", "vifRemoved", "removalOrder"], ...
                string(terms.Properties.VariableNames))));
            values = terms.vifAll(~isnan(terms.vifAll));
            testCase.verifyNotEmpty(values);
            testCase.verifyGreaterThanOrEqual(values, 1, "VIF は 1 以上（重なる項は Inf）");
            testCase.verifyTrue(all(terms.used), "選ぶ前は項を外さない");
            names = string(c.targetCorrectionTable.ColumnName);
            testCase.verifyTrue(all(ismember(["VIF（全項）", "VIF（使う項）"], names)));
            % 0次・1次の項は計算の土台なので外さない。外した後の使う項は、2次以上の VIF がしきい値より小さい
            threshold = 5;
            screened = app.computeTargetCorrectionVif(threshold);
            removed = screened.key(~screened.used);
            testCase.verifyNotEmpty(removed, "2次の項の VIF が 5 以上になる配置");
            testCase.verifyTrue(all(screened.order(~screened.used) >= 2));
            testCase.verifyEqual(sort(app.Settings.targetCorrection.excludedTerms), sort(reshape(removed, 1, [])));
            remaining = screened.used & screened.order >= 2 & ~isnan(screened.vifUsed);
            testCase.verifyLessThan(screened.vifUsed(remaining), threshold);
            testCase.verifySubstring(string(c.targetVifInfo.Text), "外しました");
            % VIF は点の位置だけで決まる：同じ点・同じ式なら、関数で直接求めた値と同じ
            [direct, info] = alignest.targetCorrectionVif(app.Data.units(1), app.TargetRun.results{1}.table, ...
                app.Settings);
            testCase.verifyEqual(direct.vifUsed, screened.vifUsed, 'AbsTol', 1e-9);
            testCase.verifyGreaterThan(info.points, [0, 0]);
            % 「すべての項を使う」で戻せる
            app.setTargetCorrectionTerms("all");
            testCase.verifyEmpty(app.Settings.targetCorrection.excludedTerms);
        end

        function statusButtonAndDefaults(testCase)
            % 状況の行、「補正値を計算する」の後に「補正残差のマップ」を開く、並べ方の初期値は3つの図
            app = AlignmentEstimationApp(false);
            cleanup = onCleanup(@() delete(app));
            c = app.Controls;
            testCase.verifySubstring(string(c.targetStatus.Text), "推定はまだ");
            testCase.verifyEqual(string(c.targetResidualArrange.Value), "side");
            testCase.verifyEqual(string(c.highOrderMapLayout.Value), "side");
            testCase.verifyEqual(string(c.targetOverlayRecompute.Text), "補正値を計算する");
            testCase.verifyEqual(string(c.targetOverlayButton.Text), "補正値を計算する");
            delete(app);
            app = testCase.estimatedApp();
            cleanup = onCleanup(@() delete(app));
            c = app.Controls;
            testCase.verifySubstring(string(c.targetStatus.Text), "推定：済み");
            testCase.verifySubstring(string(c.targetStatus.Text), "補正値：まだ計算していません");
            c.targetOverlayRecompute.ButtonPushedFcn(c.targetOverlayRecompute, []);
            testCase.verifyEqual(c.targetOutputs.SelectedTab, c.targetResidualTab);
            testCase.verifySubstring(string(c.targetStatus.Text), "補正値：計算済み");
            % 補正モデルを変えると、補正値が古いことを知らせる
            app.setTargetCorrection(perShot="quadratic");
            testCase.verifySubstring(string(c.targetStatus.Text), "⚠");
        end

        function gridDisplays(testCase)
            % 推定値の図と補正残差のマップをグリッド（Shot の枠の変形）で描く
            app = testCase.estimatedApp();
            cleanup = onCleanup(@() delete(app));
            c = app.Controls;
            testCase.verifyTrue(any(string(c.targetMode.ItemsData) == "grid"));
            testCase.verifyTrue(any(string(c.targetResidualMode.ItemsData) == "grid"));
            c.targetMode.Value = 'grid';
            c.targetMode.ValueChangedFcn(c.targetMode, []);
            testCase.verifyNotEmpty(findall(c.targetAxes, 'Type', 'line'), "Shot の枠の線");
            c.targetOverlayRecompute.ButtonPushedFcn(c.targetOverlayRecompute, []);
            for viewName = ["wafer", "stack"]
                summary = app.drawTargetCorrectionMap("residual", "all", "grid", "side", viewName);
                testCase.verifyGreaterThan([summary.n], 0, "3つの図（補正前・補正量・残差）");
                for k = 1:3
                    testCase.verifyNotEmpty(findall(c.targetResidualAxesList(k), 'Type', 'line'), viewName + " の図 " + k);
                end
            end
            % 描いた図の文字の位置はすべて有限（有限でないと、画面に出すときに SceneNode の警告が出る）
            testCase.verifyEmpty(nonFiniteTexts(app.Figure));
        end

        function splashImagesExist(testCase)
            % 起動画面の画像（通常版・Pro 版）。MATLAB Compiler は起動画面を 400 × 400 px に縮めて出すので、正方形で作る
            % （横長だと幅が縮んで見える）
            folder = fullfile(testCase.Root, 'build', 'branding');
            for name = ["lucas_splash.png", "lucas_pro_splash.png"]
                file = fullfile(folder, name);
                testCase.verifyTrue(isfile(file), name);
                info = imfinfo(file);
                testCase.verifyEqual([info.Width, info.Height], [400, 400], name);
            end
        end
    end

    methods (Access = private)
        function app = estimatedApp(testCase)
            % 見本のデータで、全 Shot の2つの位置を推定したアプリ
            app = AlignmentEstimationApp(false);
            app.loadFile(fullfile(testCase.Root, 'sample_data', 'sample_alignment.csv'));
            app.applyMapping();
            app.addTargetPoints("shots", 0, 0, NaN);
            app.addTargetPoints("shots", 5, 5, NaN);
            app.estimateTargets(1, "all", 1);
        end
    end
end

function bad = nonFiniteTexts(figure)
% 位置が有限でない文字（題名などを含む）
texts = findall(figure, 'Type', 'text');
bad = texts(arrayfun(@(t) ~all(isfinite(t.Position)), texts));
end
