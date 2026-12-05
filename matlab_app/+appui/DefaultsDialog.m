classdef (Abstract) DefaultsDialog < appui.Core
    %DEFAULTSDIALOG メニュー「設定」→「既定値」：設定の既定値（アプリを開いたときと「初期設定に戻す」の値）を変える。
    %   既定値 = アプリの初期設定（alignest.defaultSettings）← 管理者の既定の設定ファイル（alignest.siteDefaults）←
    %   自分の既定値（alignest.userDefaults。利用者ごとのファイル alignest.userDefaultsFile）。ここで変えるのは自分の既定値。
    %   「今の設定を既定値にする」：今の画面の設定をそのまま保存する。
    %   「既定値を編集…」：項目ごとの表で値を変えて保存する（今の画面の設定は変わらない）。
    %   「既定値を消す」：自分の既定値のファイルを消す（管理者の初期設定に戻る）。
    %   データごとの指定（Shot・Mark の番号や座標、取り込んだ学習パターン）と DB のパスワードは既定値に入れない。

    properties (Constant, Access = {?appui.Core})
        DEFAULTS_EDITOR_SIZE = [1080, 640]   % 「既定値を編集」の窓の大きさ [px]（標準の文字の大きさのとき）
        DEFAULTS_GROUP_WIDTH = 120           % 表の「区分」の列の幅 [px]
        DEFAULTS_MARK_WIDTH = 46             % 表の「違い」（●）の列の幅 [px]
        DEFAULTS_CHANGED_MARK = "●"          % 管理者の初期設定と違う項目の印
        DEFAULTS_ALL_GROUPS = "すべての区分"  % 区分の絞り込みの「すべて」
    end

    methods
        function [settings, siteSettings] = appDefaults(app)
            %APPDEFAULTS 今の既定値（「初期設定に戻す」の値）と、その元の管理者の初期設定（alignest.siteDefaults）。
            siteSettings = alignest.siteDefaults();
            settings = siteSettings;
            if app.UseUserDefaults
                settings = alignest.userDefaults(siteSettings);
            end
        end

        function resetToDefaults(app)
            %RESETTODEFAULTS 「初期設定に戻す」：設定を既定値（appDefaults）にする。読めないときは理由を出す
            runWithAlert(app, @() app.setSettings(app.appDefaults()), "初期設定に戻せませんでした", ...
                "メニュー「設定」→「既定値」→「既定値を消す」で自分の既定値を消すか、既定の設定ファイルを直してください。");
        end

        function file = saveCurrentAsDefaults(app)
            %SAVECURRENTASDEFAULTS 今の画面の設定を自分の既定値にする（データごとの指定は入れない）
            controlsToSettings(app);
            file = saveDefaultsSettings(app, app.Settings);
        end

        function file = saveDefaultsItems(app, paths, texts)
            %SAVEDEFAULTSITEMS 「既定値を編集」の表の値（項目の場所 paths と文字 texts）を自分の既定値にする。
            %   書いていない項目は今の既定値のまま。使えない値はエラーにして保存しない（validateDefaults）。
            [current, siteSettings] = appDefaults(app);
            settings = alignest.applySettingsItems(current, paths, texts, siteSettings);
            file = saveDefaultsSettings(app, settings);
        end

        function removed = clearUserDefaults(app)
            %CLEARUSERDEFAULTS 自分の既定値のファイルを消す（無ければ removed = false）
            file = alignest.userDefaultsFile();
            removed = isfile(file);
            if removed
                delete(file);
            end
            app.UserDefaultsSource = "";
        end

        function dialog = openDefaultsEditor(app)
            %OPENDEFAULTSEDITOR 「既定値を編集」の窓（項目ごとの表）。窓を返す（自動テストで操作する）
            palette = app.Palette;
            [current, siteSettings] = appDefaults(app);
            items = alignest.settingsItems(current, siteSettings);
            paths = string({items.path});
            texts = string({items.text});
            shown = 1:numel(items);
            selectedRows = zeros(1, 0);
            windowSize = scaledPixels(app, app.DEFAULTS_EDITOR_SIZE);
            corner = app.Figure.Position(1:2) + (app.Figure.Position(3:4) - windowSize) / 2;
            dialog = uifigure('Name', '既定値を編集', 'Position', [corner, windowSize], 'Color', palette.background, ...
                'Visible', app.Figure.Visible, 'Tag', 'defaultsEditor');
            grid = uigridlayout(dialog, [4, 1], 'RowHeight', {'fit', 'fit', '1x', 'fit'}, 'Padding', 12, 'RowSpacing', 8, ...
                'BackgroundColor', palette.background);
            note = label(grid, char("アプリを開いたときと「2. 面内推定の設定」の「初期設定に戻す」で使う値です（今の画面の設定は" + ...
                "変わりません）。「既定値」の欄をダブルクリックして値を入れ、［保存］を押してください。複数の値は「,」で区切ります。" + ...
                app.DEFAULTS_CHANGED_MARK + " は管理者の初期設定と違う項目です。Shot・Mark の番号や座標などデータごとの指定と、" + ...
                "DB のパスワードは既定値に入れません。" + newline + "保存先：" + alignest.userDefaultsFile()), 1, 1);
            note.FontColor = palette.text;
            filterBar = uigridlayout(grid, [1, 4], 'ColumnWidth', {'fit', 220, '1x', 'fit'}, 'Padding', 0, ...
                'BackgroundColor', palette.background);
            groupNames = unique(string({items.groupName}), 'stable');
            groupChoice = uidropdown(filterBar, 'Items', cellstr([app.DEFAULTS_ALL_GROUPS, groupNames]), ...
                'ValueChangedFcn', @(~, ~) refreshTable(), 'BackgroundColor', palette.field, 'FontColor', palette.text);
            place(groupChoice, 1, 1);
            searchField = uieditfield(filterBar, 'text', 'Placeholder', '項目の説明・名前で探す', ...
                'ValueChangingFcn', @(~, event) refreshTable(string(event.Value)), 'BackgroundColor', palette.field, ...
                'FontColor', palette.text);
            place(searchField, 1, 2);
            changedOnly = uicheckbox(filterBar, 'Text', '管理者の初期設定と違う項目だけ', ...
                'ValueChangedFcn', @(~, ~) refreshTable(), 'FontColor', palette.text);
            place(changedOnly, 1, 4);
            table_ = uitable(grid, 'ColumnName', {'区分', '項目', '既定値', '管理者の初期設定', '違い'}, ...
                'ColumnEditable', [false, false, true, false, false], 'RowName', {}, ...
                'ColumnWidth', {scaledPixels(app, app.DEFAULTS_GROUP_WIDTH), '2x', '1x', '1x', ...
                scaledPixels(app, app.DEFAULTS_MARK_WIDTH)}, ...
                'CellEditCallback', @(~, event) onCellEdit(event), ...
                'CellSelectionCallback', @(~, event) onSelect(event), 'Tag', 'defaultsTable');
            place(table_, 3, 1);
            buttons = uigridlayout(grid, [1, 5], 'ColumnWidth', {'fit', 'fit', '1x', 'fit', 'fit'}, 'Padding', 0, ...
                'BackgroundColor', palette.background);
            fromCurrent = uibutton(buttons, 'Text', '今の設定の値を入れる', 'ButtonPushedFcn', @(~, ~) useCurrent(), ...
                'Tooltip', '今の画面の設定の値を表に入れます（保存するまで既定値は変わりません）。', ...
                'BackgroundColor', palette.button, 'FontColor', palette.text, 'Tag', 'defaultsFromCurrent');
            place(fromCurrent, 1, 1);
            revert = uibutton(buttons, 'Text', '選んだ項目を管理者の初期設定に戻す', 'ButtonPushedFcn', @(~, ~) revertSelected(), ...
                'BackgroundColor', palette.button, 'FontColor', palette.text, 'Tag', 'defaultsRevert');
            place(revert, 1, 2);
            saveButton = primaryButton(app, buttons, '保存', @(~, ~) saveAll());
            saveButton.Tag = 'defaultsSave';
            place(saveButton, 1, 4);
            closeButton = uibutton(buttons, 'Text', '閉じる', 'ButtonPushedFcn', @(~, ~) delete(dialog), ...
                'BackgroundColor', palette.button, 'FontColor', palette.text);
            place(closeButton, 1, 5);
            set(findall(dialog, '-property', 'FontSize'), 'FontSize', app.FontSize);
            refreshTable();

            function refreshTable(searchText)
                % 区分・探す文字・違う項目だけ で絞った行を表に出す（shown が表の行と items の対応）
                if nargin < 1
                    searchText = string(searchField.Value);
                end
                keep = true(1, numel(items));
                if string(groupChoice.Value) ~= app.DEFAULTS_ALL_GROUPS
                    keep = keep & string({items.groupName}) == string(groupChoice.Value);
                end
                searchText = strtrim(searchText);
                if searchText ~= ""
                    keep = keep & (contains(string({items.label}), searchText, 'IgnoreCase', true) | ...
                        contains(paths, searchText, 'IgnoreCase', true));
                end
                marks = changedMarks();
                if changedOnly.Value
                    keep = keep & marks ~= "";
                end
                shown = find(keep);
                table_.Data = [cellstr(string({items(shown).groupName}).'), cellstr(string({items(shown).label}).'), ...
                    cellstr(texts(shown).'), cellstr(string({items(shown).referenceText}).'), cellstr(marks(shown).')];
                selectedRows = zeros(1, 0);
            end

            function marks = changedMarks()
                marks = repmat("", 1, numel(items));
                marks(texts ~= string({items.referenceText})) = app.DEFAULTS_CHANGED_MARK;
            end

            function onCellEdit(event)
                % 入れた値をすぐに確かめる（読めなければ元の値に戻して理由を出す）。表の文字は読み直した形にそろえる
                k = shown(event.Indices(1));
                parts = split(paths(k), ".");
                template = getfield(current, parts{:}); %#ok<GFLD>
                try
                    value = alignest.parseSettingsItem(string(event.NewData), template, paths(k), items(k).label);
                    texts(k) = alignest.settingsItemText(value, paths(k));
                catch err
                    notify(err.message, '値を読めません', 'warning');
                end
                refreshTable();
            end

            function onSelect(event)
                if isempty(event.Indices)
                    selectedRows = zeros(1, 0);
                else
                    selectedRows = unique(event.Indices(:, 1)).';
                end
            end

            function useCurrent()
                controlsToSettings(app);
                now_ = alignest.settingsItems(app.Settings, siteSettings);
                [found, index] = ismember(paths, string({now_.path}));
                texts(found) = string({now_(index(found)).text});
                refreshTable();
            end

            function revertSelected()
                if isempty(selectedRows)
                    notify('戻す項目を表で選んでください。', '項目を選んでください', 'info');
                    return
                end
                rows = shown(selectedRows(selectedRows <= numel(shown)));
                texts(rows) = string({items(rows).referenceText});
                refreshTable();
            end

            function saveAll()
                try
                    file = saveDefaultsItems(app, paths, texts);
                catch err
                    notify(sprintf('既定値を保存できませんでした。\n\n理由：%s\n\n次にすること：値を直してから、もう一度［保存］を押してください。', ...
                        err.message), '保存できませんでした', 'error');
                    return
                end
                [current, ~] = appDefaults(app);
                items = alignest.settingsItems(current, siteSettings);
                texts = string({items.text});
                refreshTable();
                notify(char("既定値を保存しました：" + file + newline + ...
                    "今の画面に使うときは「2. 面内推定の設定」の「初期設定に戻す」を押してください。"), '保存しました', 'success');
            end

            function notify(message, titleText, icon)
                % 知らせの窓（画面を出さないとき＝自動テストは、窓の UserData に最後の知らせを残す）
                dialog.UserData = struct("message", string(message), "title", string(titleText), "icon", string(icon));
                if dialog.Visible == "on"
                    uialert(dialog, message, titleText, 'Icon', icon);
                end
            end
        end
    end

    methods (Access = {?appui.Core})
        function onSaveCurrentAsDefaults(app)
            % 確かめてから、今の設定を既定値にする
            answer = uiconfirm(app.Figure, ['今の「2. 面内推定の設定」などの設定を、既定値（アプリを開いたときと「初期設定に戻す」' ...
                'の値）にします。Shot・Mark の番号や座標などデータごとの指定と、DB のパスワードは入れません。'], ...
                '今の設定を既定値にする', 'Options', {'既定値にする', '取り消す'}, 'DefaultOption', 1, 'CancelOption', 2);
            if ~strcmp(answer, '既定値にする')
                return
            end
            file = "";
            if runWithAlert(app, @() saveAndKeep(), "既定値を保存できませんでした", ...
                    "設定の値を確かめてから、もう一度試してください。")
                uialert(app.Figure, char("既定値を保存しました：" + file), '保存しました', 'Icon', 'success');
            end

            function saveAndKeep()
                file = saveCurrentAsDefaults(app);
            end
        end

        function onClearUserDefaults(app)
            % 確かめてから、自分の既定値のファイルを消す
            file = alignest.userDefaultsFile();
            if ~isfile(file)
                uialert(app.Figure, '自分の既定値はありません（管理者の初期設定を使っています）。', '既定値を消す', 'Icon', 'info');
                return
            end
            answer = uiconfirm(app.Figure, char("自分の既定値を消して、管理者の初期設定に戻します。元に戻せません。" + ...
                newline + "ファイル：" + file), '既定値を消す', 'Options', {'消す', '取り消す'}, 'DefaultOption', 2, ...
                'CancelOption', 2, 'Icon', 'warning');
            if strcmp(answer, '消す') && runWithAlert(app, @() app.clearUserDefaults(), "既定値を消せませんでした", ...
                    "ファイルが開かれていないか確かめてから、もう一度試してください。")
                uialert(app.Figure, ['自分の既定値を消しました。今の画面に使うときは「2. 面内推定の設定」の' ...
                    '「初期設定に戻す」を押してください。'], '消しました', 'Icon', 'success');
            end
        end

        function file = saveDefaultsSettings(app, settings)
            % 既定値を確かめて（validateDefaults）保存する
            siteSettings = alignest.siteDefaults();
            validateDefaults(app, settings, siteSettings);
            [file, ~] = alignest.saveUserDefaults(settings, siteSettings);
            app.UserDefaultsSource = file;
        end

        function validateDefaults(app, settings, siteSettings)
            % 既定値が画面に入るか確かめる（使えない選び方・範囲の外の値で、開いたときに止まらないように）。
            % 同じ版の画面を見えないまま作って設定を入れてみる（今の画面とデータは変えない）。入らなければ、管理者の
            % 初期設定と違う項目を1つずつ入れてみて、使えない項目の名前と値を知らせる
            alignest.buildPlanSpecs(alignest.syncShotCounts(settings.sampling));
            alignest.activeMethods(settings);
            probe = AlignmentEstimationApp(false, true, app.Edition);
            cleanup = onCleanup(@() delete(probe));
            try
                probe.setSettings(settings);
            catch err
                items = alignest.settingsItems(settings, siteSettings);
                items = items([items.changed]);
                bad = strings(0, 1);
                for item = items
                    try
                        probe.setSettings(alignest.applySettingsItems(siteSettings, item.path, item.text, siteSettings));
                    catch
                        bad(end + 1, 1) = "・" + item.label + "（入れた値：" + item.text + "）"; %#ok<AGROW>
                    end
                end
                if isempty(bad)
                    error('alignest:userDefaults', '画面に入らない値があります（%s）。', err.message);
                end
                error('alignest:userDefaults', '%s', char(strjoin(["次の項目の値が、選べる値・範囲の外です。"; bad], newline)));
            end
        end
    end
end
