classdef TestRotationPreviewAdditions < matlab.unittest.TestCase
    %TESTROTATIONPREVIEWADDITIONS 2026-12（5回目）に足した機能を確かめる：計測マップを通常版でも面内推定の評価に使う、
    %   列の対応を決めるときの読み込んだ表のプレビュー（先頭 10 行・値の例）、複数選べる一覧の高さを変える、
    %   SQL の大きな窓と予約語の色分け（Pro 版）。「8. 計測Mapローテ」のボタンの位置・色は TestAppConsistency、
    %   FB 検証の図・表示・Shot は TestResultsRotationAdditions で確かめる。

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
        function standardUsesRotationMapsForEvaluation(testCase)
            % 通常版：計測マップを「面内推定の評価に使う」と、計測点の選び方「Excel 取込」の学習パターンになり評価できる
            app = AlignmentEstimationApp(false, false, "standard");
            cleanup = onCleanup(@() delete(app));
            app.loadFile(fullfile(testCase.Root, 'sample_data', 'sample_alignment.csv'));
            app.applyMapping();
            c = app.Controls;
            testCase.verifyTrue(any(string(c.samplingMethod.ItemsData) == "excel"), "通常版も Excel 取込を選べる");
            testCase.verifyEqual(string(c.loadLayouts.Visible), "off", "Excel 取込を選ぶまで読み込みのボタンはしまう");
            app.setRotationInput("data");
            app.computeRotationVariability("shot");
            maps = app.makeRotationMaps();
            testCase.verifyEqual(string(c.rotationUseForEvaluation.Visible), "on");
            layouts = app.useRotationMapsForEvaluation(1:min(2, maps.nMaps));
            source = alignest.rotationLayoutSource();
            testCase.verifyEqual(app.Settings.sampling.layoutFile, source);
            testCase.verifyTrue(any(app.Settings.sampling.method == "excel"));
            testCase.verifyNumElements(alignest.parseLayoutPlans(app.Settings.sampling.layoutPlans), numel(layouts.lines));
            position = find(string(c.samplingMethod.ItemsData) == "excel");
            testCase.verifyNotEmpty(position, "選び方の一覧に出る");
            testCase.verifyEqual(string(c.samplingMethod.Items{position}), "Excel 取込");
            testCase.verifyTrue(any(string(c.samplingMethod.Value) == "excel"), "選んだ状態にする");
            testCase.verifyEqual(string(c.loadLayouts.Visible), "on", "通常版も Excel ファイルを読める");
            testCase.verifyTrue(contains(string(c.rotationMapInfo.Text), "「Excel 取込」の学習パターン"));
            % 設定を画面に写し直しても（通常版の設定の直し）残る
            [kept, changes] = alignest.editionSettings(app.Settings, "standard");
            testCase.verifyTrue(any(kept.sampling.method == "excel"));
            testCase.verifyEqual(kept.sampling.layoutPlans, app.Settings.sampling.layoutPlans);
            testCase.verifyEmpty(changes);
            % Excel ファイルから読んだ学習パターンも、通常版でそのまま使う
            other = app.Settings;
            other.sampling.layoutFile = "plans.xlsx";
            [kept, changes] = alignest.editionSettings(other, "standard");
            testCase.verifyTrue(any(kept.sampling.method == "excel"));
            testCase.verifyEqual(kept.sampling.layoutPlans, other.sampling.layoutPlans);
            testCase.verifyEmpty(changes);
            % 評価する（計測マップの学習パターンだけ・XY 多項式で推定できる）
            settings = app.Settings;
            settings.sampling.method = "excel";
            settings.methods = alignest.recommendedMethods("none");
            settings.methods.polynomial.enabled = true;
            app.setSettings(settings);
            testCase.verifyEqual(app.Settings.sampling.method, "excel", "設定を読み込み直しても残る");
            results = app.runEvaluationNow(false);
            testCase.verifyNotEmpty(results.groups);
        end

        function previewTableCellsFormats(testCase)
            % 表のプレビュー：数値は有効数字 6 桁、空・NaN・NaT・missing は空、先頭 n 行だけ
            raw = table([1.23456789; NaN; 3], ["a"; missing; "c"], datetime(2026, 12, [1; 2; 3]), ...
                categorical(["x"; "y"; missing]), {'p'; ''; 'r'}, 'VariableNames', ["num", "str", "time", "cat", "cell"]);
            raw.time(2) = NaT;
            cells = alignest.previewTableCells(raw, 2);
            testCase.verifySize(cells, [2, 5]);
            testCase.verifyEqual(cells(1, :), {'1.23457', 'a', '2026-12-01 00:00:00', 'x', 'p'});
            testCase.verifyEqual(cells(2, :), {'', '', '', 'y', ''});
            testCase.verifySize(alignest.previewTableCells(raw, 10), [3, 5], "行が少なければ全部");
        end

        function mappingShowsRawPreview(testCase)
            % 「② 列の対応」：読み込んだ表の先頭 10 行と、列の対応の表の「値の例」
            app = AlignmentEstimationApp(false);
            cleanup = onCleanup(@() delete(app));
            app.loadFile(fullfile(testCase.Root, 'sample_data', 'sample_alignment.csv'));
            c = app.Controls;
            raw = app.RawTable;
            testCase.verifySize(c.rawPreview.Data, [10, width(raw)]);
            testCase.verifyEqual(string(c.rawPreview.ColumnName), string(raw.Properties.VariableNames(:)));
            testCase.verifyTrue(contains(string(c.rawPreviewPanel.Title), "先頭 10 行"));
            testCase.verifyEqual(size(c.mapping.Data, 2), 5);
            % 選んだ列の値の例は、その列の先頭の値
            row = find(string(c.mapping.Data(:, 4)) ~= "（なし）", 1);
            column = string(c.mapping.Data{row, 4});
            expected = alignest.previewTableCells(raw(:, column), 1);
            testCase.verifyTrue(startsWith(string(c.mapping.Data{row, 5}), string(expected{1})));
            % 列を選び直すと値の例も変わる。対応を選んだ列は太字、表で選んだ項目の列は色付き
            other = string(raw.Properties.VariableNames{end});
            c.mapping.Data{row, 4} = char(other);
            c.mapping.CellEditCallback(c.mapping, struct("Indices", [row, 4]));
            sample = alignest.previewTableCells(raw(:, other), 1);
            testCase.verifyTrue(startsWith(string(c.mapping.Data{row, 5}), string(sample{1})));
            styles = c.rawPreview.StyleConfigurations;
            testCase.verifyGreaterThanOrEqual(height(styles), 2, "太字と色付き");
            c.mapping.CellSelectionCallback(c.mapping, struct("Indices", [1, 1]));
            testCase.verifyNotEmpty(c.rawPreview.StyleConfigurations);
            % 対応を変えたまま読み込める（currentMapping は 4 列目）
            c.mapping.Data{row, 4} = char(column);
            c.mapping.CellEditCallback(c.mapping, struct("Indices", [row, 4]));
            testCase.verifyWarningFree(@() app.applyMapping());
        end

        function listsCanBeResized(testCase)
            % 複数選べる一覧：右クリックの「広げる・狭める・元の高さに戻す」と setListHeight。後から作るタブの一覧も
            app = AlignmentEstimationApp(false, true);
            cleanup = onCleanup(@() delete(app));
            c = app.Controls;
            list = c.samplingMethod;
            testCase.verifyTrue(any(app.ResizableLists == list));
            testCase.verifyTrue(contains(strjoin(cellstr(list.Tooltip), ''), "ドラッグ"));
            grid = list.Parent;
            row = list.Layout.Row(end);
            original = grid.RowHeight{row};
            testCase.verifyEqual(app.setListHeight(list, 300), 300);
            testCase.verifyEqual(grid.RowHeight{row}, 300);
            testCase.verifyEqual(app.setListHeight(list, 5), 40, "下限");
            testCase.verifyEqual(app.setListHeight(list, 5000), 600, "上限");
            items = list.ContextMenu.Children;
            texts = string({items.Text});
            app.setListHeight(list, 200);
            items(texts == "一覧を広げる").MenuSelectedFcn(items(texts == "一覧を広げる"), []);
            testCase.verifyEqual(grid.RowHeight{row}, 240);
            items(texts == "一覧を狭める").MenuSelectedFcn(items(texts == "一覧を狭める"), []);
            testCase.verifyEqual(grid.RowHeight{row}, 200);
            items(texts == "元の高さに戻す").MenuSelectedFcn(items(texts == "元の高さに戻す"), []);
            testCase.verifyEqual(grid.RowHeight{row}, original);
            % 後から作るタブ（6. Shot高次補正）の Wafer の一覧
            app.openTab("highOrder");
            testCase.verifyTrue(any(app.ResizableLists == app.Controls.highOrderWafer));
            % 窓の中で押しても（一覧の端でなければ）ドラッグを始めない
            testCase.verifyWarningFree(@() app.Figure.WindowButtonDownFcn(app.Figure, []));
            testCase.verifyEmpty(app.ListDrag);
            % 複数選べる一覧はすべて変えられる
            lists = findall(app.Figure, 'Type', 'uilistbox', 'Multiselect', 'on');
            lists = lists(arrayfun(@(item) isa(item.Parent, 'matlab.ui.container.GridLayout'), lists));
            testCase.verifyTrue(all(ismember(lists, app.ResizableLists)));
        end

        function sqlHighlightColorsKeywords(testCase)
            % 予約語（大文字・小文字を問わない）・関数・文字列・数値・注釈の色分け。文字列・注釈の中の予約語は色を付けない
            sql = ["select Lot, COUNT(*) as n -- where は注釈"; "FROM t WHERE x < 3 AND name = 'from me' /* from */"];
            html = alignest.sqlHighlightHtml(sql);
            testCase.verifyTrue(contains(html, "<span class=""k"">select</span>"));
            testCase.verifyTrue(contains(html, "<span class=""k"">FROM</span>"));
            testCase.verifyTrue(contains(html, "<span class=""f"">COUNT</span>"));
            testCase.verifyTrue(contains(html, "<span class=""n"">3</span>"));
            testCase.verifyTrue(contains(html, "<span class=""s"">'from me'</span>"));
            testCase.verifyTrue(contains(html, "<span class=""c"">-- where は注釈</span>"));
            testCase.verifyTrue(contains(html, "<span class=""c"">/* from */</span>"));
            testCase.verifyTrue(contains(html, "x &lt; <span"), "< は文字として見せる");
            testCase.verifyFalse(contains(html, "<span class=""k"">Lot</span>"));
            dark = alignest.sqlHighlightHtml("SELECT 1", theme="dark", fontSize=20);
            testCase.verifyTrue(contains(dark, "#1e1e1e") && contains(dark, "font-size:20px"));
            testCase.verifyTrue(contains(alignest.sqlHighlightHtml(strings(0, 1)), "<pre></pre>"));
        end

        function sqlEditorWindow(testCase)
            % Pro 版：SQL を大きな窓で書く。書いた SQL は「1. データ読込」の欄にも入り、色分けが変わる。通常版は使えない
            app = AlignmentEstimationApp(false);
            cleanup = onCleanup(@() delete(app));
            c = app.Controls;
            c.dbQuery.Value = {'SELECT * FROM a'};
            editor = app.openSqlEditor();
            testCase.verifyEqual(string(editor.text.Value), "SELECT * FROM a");
            testCase.verifyEqual(string(editor.text.FontName), "Consolas", "等幅の文字");
            testCase.verifyTrue(contains(string(editor.preview.HTMLSource), "<span class=""k"">SELECT</span>"));
            editor.text.Value = {'select x'; 'from b where y = 1'};
            editor.text.ValueChangedFcn(editor.text, []);
            testCase.verifyEqual(string(c.dbQuery.Value), ["select x"; "from b where y = 1"]);
            testCase.verifyTrue(contains(string(editor.preview.HTMLSource), "<span class=""k"">where</span>"));
            again = app.openSqlEditor();
            testCase.verifyEqual(again.figure, editor.figure, "開いていれば同じ窓");
            editor.close.ButtonPushedFcn(editor.close, []);
            testCase.verifyFalse(isvalid(editor.figure));
            testCase.verifyEmpty(app.SqlEditor);
            standard = AlignmentEstimationApp(false, true, "standard");
            cleanupStandard = onCleanup(@() delete(standard));
            other = standard.openSqlEditor();   % 通常版も DB から読める
            testCase.verifyTrue(isvalid(other.figure));
            other.close.ButtonPushedFcn(other.close, []);
        end
    end
end
