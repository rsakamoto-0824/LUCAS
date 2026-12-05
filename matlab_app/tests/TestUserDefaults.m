classdef TestUserDefaults < matlab.unittest.TestCase
    %TESTUSERDEFAULTS メニュー「設定」→「既定値」（2026-12-05）：自分の既定値の保存・読み込み・編集・消去と、
    %   「初期設定に戻す」が既定値を使うこと。既定値のファイルは環境変数で一時ファイルにする（開発者の既定値を使わない）。

    properties
        Root
        File
        PreviousEnv
    end

    methods (TestClassSetup)
        function addAppPath(testCase)
            testCase.Root = fileparts(fileparts(mfilename('fullpath')));
            addpath(testCase.Root);
        end
    end

    methods (TestMethodSetup)
        function useTemporaryFile(testCase)
            testCase.PreviousEnv = getenv("ALIGNMENT_ESTIMATION_USER_DEFAULTS");
            folder = tempname;
            mkdir(folder);
            testCase.File = string(fullfile(folder, "user_defaults.json"));
            setenv("ALIGNMENT_ESTIMATION_USER_DEFAULTS", testCase.File);
            testCase.addTeardown(@() setenv("ALIGNMENT_ESTIMATION_USER_DEFAULTS", testCase.PreviousEnv));
            testCase.addTeardown(@() rmdir(folder, 's'));
        end
    end

    methods (Test)
        function everyItemHasLabel(testCase)
            defaults = alignest.defaultSettings();
            items = alignest.settingsItems(defaults, defaults);
            labels = alignest.settingsItemLabels();
            paths = string({items.path});
            testCase.verifyEmpty(paths(~isKey(labels, cellstr(paths))), "説明の無い項目");
            testCase.verifyFalse(any(ismember(paths, alignest.userDefaultsRules().dataSpecific)), "データごとの指定は出さない");
            testCase.verifyFalse(any(paths == "sampling.nShots"), "学習 Shot 数の並びは開始・終了・刻みから作る");
            testCase.verifyFalse(any([items.changed]));
            testCase.verifyEqual(string(items(1).groupName), "データ");
        end

        function itemTextRoundTrip(testCase)
            defaults = alignest.defaultSettings();
            items = alignest.settingsItems(defaults, defaults);
            paths = string({items.path});
            texts = string({items.text});
            testCase.verifyEqual(alignest.applySettingsItems(defaults, paths, texts, defaults), defaults);
            texts(paths == "sampling.nShotsStart") = "10";
            texts(paths == "sampling.method") = "ioptimal、random";
            texts(paths == "display.scan1Color") = "1 0 0";
            texts(paths == "evaluation.removeLinear") = "オン";
            changed = alignest.applySettingsItems(defaults, paths, texts, defaults);
            testCase.verifyEqual(changed.sampling.nShots, alignest.shotCountList(10, 80, 5), "並びを作り直す");
            testCase.verifyEqual(changed.sampling.method, ["ioptimal", "random"]);
            testCase.verifyEqual(changed.display.scan1Color, [1, 0, 0]);
            testCase.verifyTrue(changed.evaluation.removeLinear);
            testCase.verifyEqual(alignest.settingsItemText(true, "x"), "オン");
            testCase.verifyEqual(alignest.settingsItemText([0.15, 0.3], "x"), "0.15, 0.3");
        end

        function parseRejectsUnreadableValues(testCase)
            testCase.verifyError(@() alignest.parseSettingsItem("abc", 3, "data.outlierSigma", "異常値"), ...
                'alignest:settingsItem');
            testCase.verifyError(@() alignest.parseSettingsItem("たぶん", true, "data.excludeOutliers"), 'alignest:settingsItem');
            testCase.verifyError(@() alignest.parseSettingsItem("", 150, "data.waferRadiusMm"), 'alignest:settingsItem', ...
                "1つ以上の値の項目は空にできない");
            testCase.verifyEqual(alignest.parseSettingsItem("", zeros(1, 0), "highOrder.excludedTerms"), zeros(1, 0));
            % SQL などは「,」で区切らない
            sql = "SELECT a, b FROM t";
            testCase.verifyEqual(alignest.parseSettingsItem(sql, "", "database.query"), sql);
            testCase.verifyEqual(alignest.parseSettingsItem("XYR, XY", "XYR", "methods.featureSets"), ["XYR", "XY"]);
            % 列の向きの項目は列のまま
            testCase.verifyEqual(alignest.parseSettingsItem("a|b, c|d", strings(0, 1), "highOrder.termSets"), ["a|b"; "c|d"]);
        end

        function saveLeavesOutDataSpecificItems(testCase)
            defaults = alignest.defaultSettings();
            settings = defaults;
            settings.evaluation.outerRadiusMm = 100;
            settings.sampling.excludedShots = [1, 2];
            settings.sampling.layoutPlans = "shot|A|1 2 3";
            settings.sampling.method = ["ioptimal", "excel"];
            settings.database.password = "secret-not-saved";
            [file, saved] = alignest.saveUserDefaults(settings, defaults);
            testCase.verifyEqual(file, testCase.File);
            testCase.verifyEqual(saved.evaluation.outerRadiusMm, 100);
            testCase.verifyEmpty(saved.sampling.excludedShots);
            testCase.verifyEmpty(saved.sampling.layoutPlans);
            testCase.verifyEqual(saved.sampling.method, "ioptimal", "Excel 取込は外す");
            text = fileread(file);
            testCase.verifyFalse(contains(text, "secret-not-saved"), "DB のパスワードは保存しない");
        end

        function userDefaultsOverlaySiteDefaults(testCase)
            % 管理者の既定の設定ファイル（今のフォルダ）に自分の既定値を重ねる。自分の既定値に無い項目は管理者の値
            siteFolder = tempname;
            mkdir(siteFolder);
            testCase.addTeardown(@() rmdir(siteFolder, 's'));
            writeText(fullfile(siteFolder, "alignment_estimation_defaults.json"), ...
                '{"evaluation": {"outerRadiusMm": 110, "waferCount": 7}}');
            site = alignest.siteDefaults(siteFolder);
            writeText(testCase.File, '{"evaluation": {"outerRadiusMm": 90}}');
            [settings, source] = alignest.userDefaults(site);
            testCase.verifyEqual(source, testCase.File);
            testCase.verifyEqual(settings.evaluation.outerRadiusMm, 90);
            testCase.verifyEqual(settings.evaluation.waferCount, 7, "自分の既定値に無い項目は管理者の値");
            % loadSettings の base
            testCase.verifyEqual(alignest.loadSettings('{"evaluation": {"waferRate": 30}}', "text", site).evaluation.waferCount, 7);
            % 読めないファイルはエラー
            writeText(testCase.File, '{ broken');
            testCase.verifyError(@() alignest.userDefaults(site), 'alignest:userDefaults');
        end

        function appUsesUserDefaultsAtStartAndReset(testCase)
            app = AlignmentEstimationApp(false, true);
            cleanup = onCleanup(@() delete(app));
            testCase.verifyTrue(app.UseUserDefaults, "環境変数でファイルを指定したら使う");
            settings = app.Settings;
            settings.evaluation.outerRadiusMm = 105;
            settings.highOrder.lambda = 1e-3;
            app.setSettings(settings);
            file = app.saveCurrentAsDefaults();
            testCase.verifyTrue(isfile(file));
            testCase.verifyEqual(app.UserDefaultsSource, testCase.File);
            % 次に開いたときに使う
            reopened = AlignmentEstimationApp(false, true);
            cleanup2 = onCleanup(@() delete(reopened));
            testCase.verifyEqual(reopened.Settings.evaluation.outerRadiusMm, 105);
            testCase.verifyEqual(reopened.Settings.highOrder.lambda, 1e-3);
            testCase.verifyEqual(reopened.UserDefaultsSource, testCase.File);
            testCase.verifySubstring(char(strjoin(reopened.RunLog, newline)), '自分の既定値を読み込みました');
            % 「初期設定に戻す」は既定値に戻す
            settings = reopened.Settings;
            settings.evaluation.outerRadiusMm = 60;
            reopened.setSettings(settings);
            reopened.resetToDefaults();
            testCase.verifyEqual(reopened.Settings.evaluation.outerRadiusMm, 105);
            % 消すとアプリの初期設定に戻る
            testCase.verifyTrue(reopened.clearUserDefaults());
            testCase.verifyFalse(isfile(testCase.File));
            reopened.resetToDefaults();
            testCase.verifyEqual(reopened.Settings.evaluation.outerRadiusMm, alignest.defaultSettings().evaluation.outerRadiusMm);
            testCase.verifyFalse(reopened.clearUserDefaults(), "無ければ false");
        end

        function hiddenAppIgnoresDeveloperDefaults(testCase)
            % 自動テスト（画面を出さず、環境変数も無い）では自分の既定値を読まない
            writeText(testCase.File, '{"evaluation": {"outerRadiusMm": 77}}');
            setenv("ALIGNMENT_ESTIMATION_USER_DEFAULTS", "");
            app = AlignmentEstimationApp(false, true);
            cleanup = onCleanup(@() delete(app));
            testCase.verifyFalse(app.UseUserDefaults);
            testCase.verifyEqual(app.Settings.evaluation.outerRadiusMm, alignest.defaultSettings().evaluation.outerRadiusMm);
        end

        function editorSavesEditedItems(testCase)
            app = AlignmentEstimationApp(false, true);
            cleanup = onCleanup(@() delete(app));
            menuTexts = string(get(app.Controls.defaultsMenu.Children, 'Text'));
            testCase.verifyTrue(all(ismember(["今の設定を既定値にする…", "既定値を編集…", ...
                "既定値を消す（管理者の初期設定に戻す）…"], menuTexts)));
            dialog = app.openDefaultsEditor();
            cleanupDialog = onCleanup(@() delete(dialog));
            table_ = findobj(dialog, 'Tag', 'defaultsTable');
            testCase.verifyEqual(size(table_.Data, 2), 5);
            % 区分で絞る
            groupChoice = findobj(dialog, 'Type', 'uidropdown');
            groupChoice.Value = '評価';
            groupChoice.ValueChangedFcn(groupChoice, []);
            testCase.verifyTrue(all(strcmp(table_.Data(:, 1), '評価')));
            row = find(strcmp(table_.Data(:, 2), '外周とみなす Mark の半径 [mm]'));
            testCase.assertNumElements(row, 1);
            table_.CellEditCallback(table_, struct("Indices", [row, 3], "NewData", "115"));
            testCase.verifyEqual(table_.Data{row, 3}, '115');
            testCase.verifyEqual(table_.Data{row, 5}, '●', "管理者の初期設定と違う印");
            % 読めない値は元に戻す
            table_.CellEditCallback(table_, struct("Indices", [row, 3], "NewData", "abc"));
            testCase.verifyEqual(table_.Data{row, 3}, '115');
            testCase.verifyEqual(dialog.UserData.title, "値を読めません");
            saveButton = findobj(dialog, 'Tag', 'defaultsSave');
            saveButton.ButtonPushedFcn(saveButton, []);
            testCase.verifyEqual(dialog.UserData.title, "保存しました");
            testCase.verifyTrue(isfile(testCase.File));
            testCase.verifyEqual(alignest.userDefaults(alignest.defaultSettings()).evaluation.outerRadiusMm, 115);
            testCase.verifyEqual(app.Settings.evaluation.outerRadiusMm, alignest.defaultSettings().evaluation.outerRadiusMm, ...
                "今の画面の設定は変えない");
            % 選んだ項目を管理者の初期設定に戻す
            table_.CellSelectionCallback(table_, struct("Indices", [row, 3]));
            revert = findobj(dialog, 'Tag', 'defaultsRevert');
            revert.ButtonPushedFcn(revert, []);
            testCase.verifyEqual(table_.Data{row, 3}, '120');
        end

        function invalidDefaultsAreNotSaved(testCase)
            app = AlignmentEstimationApp(false, true);
            cleanup = onCleanup(@() delete(app));
            testCase.verifyError(@() app.saveDefaultsItems("sampling.exchangeStarts", "-3"), 'alignest:userDefaults');
            try
                app.saveDefaultsItems("data.directionRule", "xyz");
            catch err
                testCase.verifySubstring(err.message, 'Scan 方向を付ける規則');
                testCase.verifySubstring(err.message, 'xyz');
            end
            testCase.verifyError(@() app.saveDefaultsItems("sampling.method", "foo"), ?MException);
            testCase.verifyFalse(isfile(testCase.File), "使えない値は保存しない");
            app.saveDefaultsItems("sampling.exchangeStarts", "5");
            testCase.verifyEqual(alignest.userDefaults(alignest.defaultSettings()).sampling.exchangeStarts, 5);
        end

        function standardEditionKeepsItsLimits(testCase)
            % 通常版：Pro 版だけの手法を既定値にしても、開いたときに使える設定に直す
            writeText(testCase.File, '{"methods": {"gam": {"enabled": true}}}');
            app = AlignmentEstimationApp(false, true, "standard");
            cleanup = onCleanup(@() delete(app));
            testCase.verifyFalse(app.Settings.methods.gam.enabled);
        end
    end
end

function writeText(file, text)
fileId = fopen(file, 'w', 'n', 'UTF-8');
fprintf(fileId, '%s', text);
fclose(fileId);
end
