classdef (Abstract) DataSourceTab < appui.Core
    %DATASOURCETAB 「1. データ読込」の入力の種類：Excel・CSV ファイルのほか、ほかのタブ（6.・7.・8.）で読み込んだ表と、
    %   DB の SQL の結果（Pro 版。ODBC で接続する。メニュー「設定」→「DB の接続…」で接続を決める。alignest.databaseQuery）。
    %   どの入力も、読んだ表を「② 列の対応・座標の単位」で計測データの項目に対応づけて読み込む（acceptRawTable）。
    %   DB のパスワードは設定ファイル・getpref・記録に書かず、この窓を閉じるまでメモリにだけ持つ。

    properties (Constant, Access = {?appui.Core})
        TAB_SOURCES = ["highOrder", "markLayout", "rotation"]   % ほかのタブで読み込んだ表の入力
        TAB_SOURCE_LABELS = ["6. Shot高次補正", "7. Mark配置最適化", "8. 計測Mapローテ"]
        DB_DIALOG_SIZE = [660, 460]     % 「DB の接続」の窓の大きさ [px]
        DB_DIALOG_ROW = 30              % その窓の欄の行の高さ [px]
        DB_DIALOG_LABEL_WIDTH = 140     % その窓の左の見出しの幅 [px]
        DB_PASSWORD_HTML = ['<input id="pw" type="password" autocomplete="off" style="width:100%;height:26px;' ...
            'box-sizing:border-box;font-size:14px">' ...
            '<script>function setup(h){var e=document.getElementById("pw");' ...
            'e.addEventListener("input",function(){h.Data=e.value;});}</script>']   % 入れた文字を ● で隠す欄
    end

    methods
        function setDataSource(app, source)
            %SETDATASOURCE 「1. データ読込」の入力の種類を選ぶ（画面で選ぶのと同じ）：source = "file"（Excel・CSV ファイル）・
            %   "highOrder"・"markLayout"・"rotation"（そのタブで読み込んだ表）・"db"（DB の SQL。Pro 版）
            source = string(source);
            if source == "db" && ~isPro(app)
                error('alignest:edition', 'DB からの読み込みは Pro 版の機能です。');
            end
            if ~any(source == string(app.Controls.dataSource.ItemsData))
                error('alignest:dataSource', '入力の種類は file・highOrder・markLayout・rotation・db のどれかです：%s', source);
            end
            setDataSourceControl(app, source);
        end

        function raw = useTabTable(app, source)
            %USETABTABLE ほかのタブ（source = "highOrder"・"markLayout"・"rotation"）で読み込んだ Excel・CSV の表を、
            %   「1. データ読込」の入力にする（列の対応は ② で選ぶ。ファイルは読み直さない）。raw はその表
            source = string(source);
            position = find(app.TAB_SOURCES == source, 1);
            if isempty(position)
                error('alignest:dataSource', 'ほかのタブの表は highOrder・markLayout・rotation のどれかです：%s', source);
            end
            ensureTab(app, source);
            file = tabFile(app, source);
            if isempty(file)
                error('alignest:noTabTable', '「%s」で、まだ Excel・CSV を読み込んでいません。', app.TAB_SOURCE_LABELS(position));
            end
            raw = file.raw;
            setDataSourceControl(app, source);
            acceptRawTable(app, raw, string(file.info.path), app.TAB_SOURCE_LABELS(position) + "：" + file.info.file, ...
                "", string(file.info.sheet), source);
        end

        function setDatabaseConnection(app, options)
            %SETDATABASECONNECTION DB の接続を決める（「設定」→「DB の接続…」と同じ。Pro 版）。名前と値の組：dsn（ODBC の
            %   データソース名）・connectionString（DSN の代わりの ODBC の接続文字列）・user（ユーザー名）・maxRows
            %   （読み込む行の上限）・timeoutSeconds（待ち時間の上限 [秒]）。パスワードは setDatabasePassword で別に入れる
            arguments
                app
                options.dsn (1, 1) string
                options.connectionString (1, 1) string
                options.user (1, 1) string
                options.maxRows (1, 1) double {mustBeInteger, mustBePositive}
                options.timeoutSeconds (1, 1) double {mustBePositive}
            end
            requirePro(app);
            for name = string(fieldnames(options)).'
                app.Settings.database.(name) = options.(name);
            end
            refreshDatabaseInfo(app);
        end

        function setDatabasePassword(app, password)
            %SETDATABASEPASSWORD DB のパスワードを入れる（この窓を閉じるまでメモリにだけ持つ。設定ファイルには書かない）
            requirePro(app);
            app.DatabasePassword = string(password);
            refreshDatabaseInfo(app);
        end

        function info = testDatabaseConnection(app)
            %TESTDATABASECONNECTION 今の接続で DB につながるかを確かめる（「接続を試す」と同じ）。info はかかった時間など
            requirePro(app);
            [~, info] = alignest.databaseQuery(app.Settings.database, app.DatabasePassword, "", testOnly=true, ...
                reader=app.DatabaseReader);
        end

        function [raw, info] = runDataQuery(app, sql)
            %RUNDATAQUERY 「SQL を実行」：SQL の結果を「1. データ読込」の入力にする（列の対応は ② で選ぶ。Pro 版）。
            %   sql を省略すると画面の SQL の欄。info は行・列の数、上限で打ち切ったか、かかった時間
            requirePro(app);
            c = app.Controls;
            if nargin < 2
                sql = strjoin(string(c.dbQuery.Value), newline);
            else
                c.dbQuery.Value = cellstr(splitlines(string(sql)));
            end
            setDataSourceControl(app, "db");
            restore = busyPointer(app);   % 画面を出していないときは描き直さない
            [raw, info] = alignest.databaseQuery(app.Settings.database, app.DatabasePassword, string(sql), ...
                reader=app.DatabaseReader);
            app.Settings.database.query = strtrim(string(sql));
            acceptRawTable(app, raw, "DB：" + databaseName(databaseSettings(app)), sprintf("DB の結果（%d 行）", info.rows), "", "", "db");
            text = sprintf('SQL の結果：%d 行・%d 列（%.1f 秒）。', info.rows, info.columns, info.seconds);
            if info.truncated
                text = [text sprintf('⚠ 上限の %d 行で打ち切りました（「設定」→「DB の接続…」で上限を変えられます）。', ...
                    app.Settings.database.maxRows)];
            end
            c.dbInfo.Text = text;
        end

        function dialog = openDatabaseDialog(app)
            %OPENDATABASEDIALOG メニュー「設定」→「DB の接続…」：ODBC のデータソース名（DSN）か接続文字列・ユーザー名・
            %   パスワード・行の上限・待ち時間を入れる窓（Pro 版）。パスワードは ● で隠し、保存しない。dialog は窓と欄の
            %   構造体（自動テスト用）
            requirePro(app);
            db = databaseSettings(app);
            palette = app.Palette;
            size_ = scaledPixels(app, app.DB_DIALOG_SIZE);
            owner = app.Figure.Position;
            position = [owner(1) + (owner(3) - size_(1)) / 2, owner(2) + (owner(4) - size_(2)) / 2, size_];
            dialog.figure = uifigure('Name', 'DB の接続（ODBC）', 'Position', position, 'WindowStyle', 'modal', ...
                'Color', palette.background, 'Visible', 'off');
            row = scaledPixels(app, app.DB_DIALOG_ROW);
            grid = uigridlayout(dialog.figure, [8, 3], 'ColumnWidth', {scaledPixels(app, app.DB_DIALOG_LABEL_WIDTH), '1x', ...
                'fit'}, 'RowHeight', [repmat({row}, 1, 6), {'1x', row + 4}], 'Padding', 14, 'RowSpacing', 8, ...
                'BackgroundColor', palette.background);
            label(grid, 'データソース名（DSN）', 1, 1);
            dialog.dsn = uieditfield(grid, 'text', 'Value', char(db.dsn), 'Tooltip', ['Windows の「ODBC データ ソース」' ...
                '（64 ビット）で登録したデータソース名。登録は社内の管理者の案内に従ってください。']);
            place(dialog.dsn, 1, [2, 3]);
            label(grid, '接続文字列（任意）', 2, 1);
            dialog.connectionString = uieditfield(grid, 'text', 'Value', char(db.connectionString), 'Tooltip', ['DSN を' ...
                '登録しないときの ODBC の接続文字列（入れると DSN より優先）。例：Driver={ODBC Driver 17 for SQL Server};' ...
                'Server=サーバー名;Database=DB名;Trusted_Connection=yes']);
            place(dialog.connectionString, 2, [2, 3]);
            label(grid, 'ユーザー名', 3, 1);
            dialog.user = uieditfield(grid, 'text', 'Value', char(db.user), 'Tooltip', ['読むだけの権限のユーザーを' ...
                '使ってください。Windows 認証なら空のまま。']);
            place(dialog.user, 3, [2, 3]);
            label(grid, 'パスワード', 4, 1);
            dialog.password = uihtml(grid, 'HTMLSource', app.DB_PASSWORD_HTML, 'Data', '');
            place(dialog.password, 4, 2);
            passwordNote = ternary(app.DatabasePassword == "", '保存しません', '入れてあります（変えるときだけ入れる）');
            place(uilabel(grid, 'Text', passwordNote, 'FontColor', palette.muted), 4, 3);
            label(grid, '行の上限', 5, 1);
            dialog.maxRows = uieditfield(grid, 'numeric', 'Value', db.maxRows, 'Limits', [1, Inf], 'RoundFractionalValues', 'on', ...
                'ValueDisplayFormat', '%d', 'Tooltip', 'SQL の結果をこの行まで読みます（多すぎる結果で止まらないように）。');
            place(dialog.maxRows, 5, 2);
            label(grid, '待ち時間 [秒]', 6, 1);
            dialog.timeout = uieditfield(grid, 'numeric', 'Value', db.timeoutSeconds, 'Limits', [1, 3600], ...
                'Tooltip', '接続と SQL の答えを、この秒数まで待ちます。');
            place(dialog.timeout, 6, 2);
            dialog.status = uilabel(grid, 'Text', ['ODBC（Windows の ODBC ドライバー）でつなぎます。DB は読むだけで、' ...
                '書き換えません。パスワードは設定ファイルに保存せず、この窓（アプリ）を閉じるまで覚えます。'], 'WordWrap', 'on', ...
                'FontColor', palette.muted);
            place(dialog.status, 7, [1, 3]);
            buttons = uigridlayout(grid, [1, 4], 'ColumnWidth', {'1x', 'fit', 'fit', 'fit'}, 'Padding', 0, ...
                'BackgroundColor', palette.background);
            place(buttons, 8, [1, 3]);
            dialog.test = uibutton(buttons, 'Text', '接続を試す', 'ButtonPushedFcn', @(~, ~) app.onTestDatabase(dialog));
            place(dialog.test, 1, 2);
            dialog.save = primaryButton(app, buttons, '保存して閉じる', @(~, ~) app.onSaveDatabase(dialog, true));
            place(dialog.save, 1, 3);
            dialog.cancel = uibutton(buttons, 'Text', '取り消す', 'ButtonPushedFcn', @(~, ~) delete(dialog.figure));
            place(dialog.cancel, 1, 4);
            set(findall(dialog.figure, '-property', 'FontSize'), 'FontSize', scaledPixels(app, app.FONT_SIZE));
            dialog.figure.Visible = app.Figure.Visible;   % 画面を出さない自動テストでは窓も出さない
        end

        function editor = openSqlEditor(app)
            %OPENSQLEDITOR 「大きな窓で編集…」：SQL を別の窓の広い欄で書く（Pro 版）。上は書く欄（等幅の文字）、下は予約語・
            %   関数・文字列・数値・注釈を色分けした SQL（alignest.sqlHighlightHtml。書くたびに変わる）。書いた SQL は
            %   「1. データ読込」の SQL の欄にも入る。開いていれば前に出す。editor は窓と欄の構造体（自動テスト用）
            requirePro(app);
            if ~isempty(app.SqlEditor) && isvalid(app.SqlEditor.figure)
                editor = app.SqlEditor;
                figure(editor.figure);
                return
            end
            palette = app.Palette;
            size_ = scaledPixels(app, app.SQL_EDITOR_SIZE);
            owner = app.Figure.Position;
            position = [owner(1) + (owner(3) - size_(1)) / 2, owner(2) + (owner(4) - size_(2)) / 2, size_];
            editor.figure = uifigure('Name', 'SQL の編集（DB）', 'Position', position, 'Color', palette.background, ...
                'Visible', 'off', 'CloseRequestFcn', @(~, ~) app.closeSqlEditor());
            grid = uigridlayout(editor.figure, [5, 1], 'RowHeight', {'fit', '1.3x', 'fit', '1x', 'fit'}, 'Padding', 12, ...
                'RowSpacing', 6, 'BackgroundColor', palette.background);
            hint = uilabel(grid, 'WordWrap', 'on', 'FontColor', palette.muted, 'Text', ['結果の列が計測データの列になり' ...
                'ます（列の対応は「② 列の対応」で選びます）。DB は読むだけで、書き換えません。書いた SQL は' ...
                '「1. データ読込」の SQL の欄にも入ります。']);
            place(hint, 1, 1);
            editor.text = uitextarea(grid, 'Value', app.Controls.dbQuery.Value, 'FontName', app.SQL_EDITOR_FONT, ...
                'ValueChangingFcn', @(~, event) app.onSqlEditorChanging(event.Value), ...
                'ValueChangedFcn', @(source, ~) app.onSqlEditorChanging(source.Value));
            place(editor.text, 2, 1);
            previewTitle = uilabel(grid, 'Text', '色分けした SQL（予約語：青・関数：紫・文字列：赤・数値：茶・注釈：灰色）', ...
                'FontWeight', 'bold');
            place(previewTitle, 3, 1);
            editor.preview = uihtml(grid, 'HTMLSource', '');
            place(editor.preview, 4, 1);
            buttons = uigridlayout(grid, [1, 4], 'ColumnWidth', {'1x', 'fit', 'fit', 'fit'}, 'Padding', 0, ...
                'BackgroundColor', palette.background);
            place(buttons, 5, 1);
            editor.status = uilabel(buttons, 'Text', '', 'WordWrap', 'on', 'FontColor', palette.muted);
            place(editor.status, 1, 1);
            editor.run = primaryButton(app, buttons, 'SQL を実行', @(~, ~) app.onRunSqlEditor());
            place(editor.run, 1, 2);
            editor.close = uibutton(buttons, 'Text', '閉じる', 'ButtonPushedFcn', @(~, ~) app.closeSqlEditor());
            place(editor.close, 1, 4);
            set(findall(editor.figure, '-property', 'FontSize'), 'FontSize', scaledPixels(app, app.FONT_SIZE));
            app.SqlEditor = editor;
            updateSqlPreview(app);
            editor.figure.Visible = app.Figure.Visible;   % 画面を出さない自動テストでは窓も出さない
        end
    end

    methods (Access = {?appui.Core})
        function onSqlEditorChanging(app, value)
            % SQL の窓で書いている：「1. データ読込」の SQL の欄に写し、色分けを書き直す
            app.Controls.dbQuery.Value = cellstr(value);
            updateSqlPreview(app);
        end

        function updateSqlPreview(app)
            % SQL の窓の下の色分けした SQL（alignest.sqlHighlightHtml）を、今の SQL・画面の色・文字の大きさにする
            editor = app.SqlEditor;
            if isempty(editor) || ~isvalid(editor.figure)
                return
            end
            editor.preview.HTMLSource = char(alignest.sqlHighlightHtml(string(editor.text.Value), ...
                theme=app.Theme, fontSize=scaledPixels(app, app.FONT_SIZE)));
        end

        function onRunSqlEditor(app)
            % SQL の窓の「SQL を実行」：「1. データ読込」の「SQL を実行」と同じ（結果の行・列の数を窓にも出す）
            editor = app.SqlEditor;
            onSqlEditorChanging(app, editor.text.Value);
            onRunDataQuery(app);
            if isvalid(editor.figure)
                editor.status.Text = app.Controls.dbInfo.Text;
            end
        end

        function closeSqlEditor(app)
            % SQL の窓を閉じる（書いた SQL は「1. データ読込」の欄に入っている）
            if ~isempty(app.SqlEditor) && isvalid(app.SqlEditor.figure)
                delete(app.SqlEditor.figure);
            end
            app.SqlEditor = [];
        end

        function onDataSourceChanged(app)
            % 入力の種類を変えた：ボタンの文字・押せるか、DB の SQL の欄を出すかを合わせる
            c = app.Controls;
            source = string(c.dataSource.Value);
            isDb = source == "db";
            heights = c.dataFileGrid.RowHeight;
            heights{6} = ternary(isDb, 'fit', 0);
            c.dataFileGrid.RowHeight = heights;
            set([c.dbQuery, c.dbRun, c.dbEditor, c.dbInfo], 'Visible', onOff(isDb));
            c.chooseFile.Visible = onOff(~isDb);
            if source == "file"
                set(c.chooseFile, 'Text', 'ファイルを選ぶ…', 'Enable', 'on', 'Tooltip', 'Excel（.xlsx など）か CSV を選びます。');
            elseif ~isDb
                position = find(app.TAB_SOURCES == source, 1);
                available = ~isempty(tabFile(app, source));
                set(c.chooseFile, 'Text', 'この表を使う', 'Enable', onOff(available), 'Tooltip', char(ternary(available, ...
                    "「" + app.TAB_SOURCE_LABELS(position) + "」で読み込んだ表を、計測データとして読み込みます。", ...
                    "「" + app.TAB_SOURCE_LABELS(position) + "」で、まだ Excel・CSV を読み込んでいません。")));
            end
            refreshDatabaseInfo(app);
        end

        function setDataSourceControl(app, source)
            % 入力の種類の欄を source にする（欄の出し方も合わせる）
            if string(app.Controls.dataSource.Value) ~= string(source)
                app.Controls.dataSource.Value = char(source);
            end
            onDataSourceChanged(app);
        end

        function onDataInputButton(app)
            % 「ファイルを選ぶ…」・「この表を使う」
            source = string(app.Controls.dataSource.Value);
            if source == "file"
                onChooseFile(app);
            else
                runWithAlert(app, @() app.useTabTable(source), "表を読み込めませんでした", ...
                    "そのタブで Excel・CSV を読み込んでから、もう一度試してください。");
            end
        end

        function onRunDataQuery(app)
            runWithAlert(app, @() app.runDataQuery(), "SQL を実行できませんでした", ...
                "「設定」→「DB の接続…」で接続を確かめ、結果の表を返す SQL（SELECT など）にしてください。");
        end

        function refreshDatabaseInfo(app)
            % DB の SQL の欄の下に、今の接続（URL・ユーザー名。パスワードは出さない）を出す
            c = app.Controls;
            if ~isfield(c, 'dbInfo') || ~isPro(app)
                return
            end
            db = databaseSettings(app);
            name = databaseName(db);
            c.dbRun.Enable = onOff(name ~= "");
            if name == ""
                c.dbInfo.Text = '「設定」→「DB の接続…」で、つなぐ DB（ODBC のデータソース名か接続文字列）を決めてください。';
            elseif ~startsWith(string(c.dbInfo.Text), "SQL の結果")
                c.dbInfo.Text = char("接続（ODBC）：" + name + ternary(string(db.user) == "", "", "（" + db.user + "）") + ...
                    ternary(app.DatabasePassword == "", "。パスワードは未入力", "") + "。");
            end
        end

        function refreshDatabaseControls(app)
            % 設定（読み込んだ設定ファイルなど）の SQL と接続を、画面に写す
            c = app.Controls;
            if isfield(c, 'dbQuery')
                c.dbQuery.Value = cellstr(splitlines(string(app.Settings.database.query)));
                c.dbInfo.Text = '';
                refreshDatabaseInfo(app);
            end
        end

        function updateDataPanelSummary(app)
            % ① を畳んだときに見出しの右に出す、読み込んだ表の名前
            c = app.Controls;
            c.dataPanelSummary.Text = char("入力：" + string(c.filePath.Text));
        end

        function onTestDatabase(app, dialog)
            % 「接続を試す」：窓の値で DB につながるかを確かめる（設定はまだ変えない）
            [connection, password] = dialogConnection(app, dialog);
            try
                [~, info] = alignest.databaseQuery(connection, password, "", testOnly=true, reader=app.DatabaseReader);
                set(dialog.status, 'Text', sprintf('つながりました（%.1f 秒）。', info.seconds), 'FontColor', app.Palette.text);
            catch err
                set(dialog.status, 'Text', ['⚠ ' err.message], 'FontColor', app.Palette.error);
            end
        end

        function onSaveDatabase(app, dialog, closeAfter)
            % 「保存して閉じる」：窓の値を設定にする（パスワードはメモリにだけ）
            [connection, password] = dialogConnection(app, dialog);
            app.Settings.database = mergeStruct(app.Settings.database, rmfield(connection, "query"));
            app.DatabasePassword = password;
            c = app.Controls;
            c.dbInfo.Text = '';
            refreshDatabaseInfo(app);
            if closeAfter
                delete(dialog.figure);
            end
        end

        function [connection, password] = dialogConnection(app, dialog)
            % 窓の欄の値（パスワードは入れ直していなければ今のもの）
            connection = databaseSettings(app);
            connection.dsn = strtrim(string(dialog.dsn.Value));
            connection.connectionString = strtrim(string(dialog.connectionString.Value));
            connection.user = strtrim(string(dialog.user.Value));
            connection.maxRows = dialog.maxRows.Value;
            connection.timeoutSeconds = dialog.timeout.Value;
            password = string(dialog.password.Data);
            if password == ""
                password = app.DatabasePassword;
            end
        end

        function requirePro(app)
            if ~isPro(app)
                error('alignest:edition', 'DB からの読み込みは Pro 版の機能です。');
            end
        end

        function file = tabFile(app, source)
            % ほかのタブで読み込んだ表（読み込んでいなければ []）
            switch string(source)
                case "highOrder"
                    file = app.HighOrderFile;
                case "markLayout"
                    file = app.MarkLayoutFile;
                case "rotation"
                    file = app.RotationFile;
                otherwise
                    file = [];
            end
            if ~isempty(file) && (~isfield(file, "raw") || isempty(file.raw))
                file = [];
            end
        end
    end
end

function db = databaseSettings(app)
% 今の DB の接続（以前の設定（JDBC）で足りない項目は初期値）
db = app.Settings.database;
defaults = alignest.defaultSettings().database;
for name = string(fieldnames(defaults)).'
    if ~isfield(db, name)
        db.(name) = defaults.(name);
    end
end
end

function name = databaseName(db)
% 画面に出す接続先：DSN、無ければ接続文字列（パスワードは出さない）。どちらも無ければ ""
name = strtrim(string(db.dsn));
if name == "" && isfield(db, "connectionString")
    name = regexprep(strtrim(string(db.connectionString)), '(?i)PWD\s*=\s*(\{[^}]*\}|[^;]*)', 'PWD=***');
end
end
