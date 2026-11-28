classdef (Abstract) DataSourceTab < appui.Core
    %DATASOURCETAB 「1. データ読込」の入力の種類：Excel・CSV ファイルのほか、ほかのタブ（6.・7.・8.）で読み込んだ表と、
    %   DB の SQL の結果（Pro 版。メニュー「設定」→「DB の接続…」で接続を決める。alignest.databaseQuery）。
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
            %SETDATABASECONNECTION DB の接続を決める（「設定」→「DB の接続…」と同じ。Pro 版）。名前と値の組：driverPath
            %   （JDBC ドライバーの jar）・driverClass（ドライバーのクラス名）・url（接続 URL）・user（ユーザー名）・maxRows
            %   （読み込む行の上限）・timeoutSeconds（待ち時間の上限 [秒]）。パスワードは setDatabasePassword で別に入れる
            arguments
                app
                options.driverPath (1, 1) string
                options.driverClass (1, 1) string
                options.url (1, 1) string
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
            [~, info] = alignest.databaseQuery(app.Settings.database, app.DatabasePassword, "", testOnly=true);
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
            [raw, info] = alignest.databaseQuery(app.Settings.database, app.DatabasePassword, string(sql));
            app.Settings.database.query = strtrim(string(sql));
            acceptRawTable(app, raw, "DB：" + app.Settings.database.url, sprintf("DB の結果（%d 行）", info.rows), "", "", "db");
            text = sprintf('SQL の結果：%d 行・%d 列（%.1f 秒）。', info.rows, info.columns, info.seconds);
            if info.truncated
                text = [text sprintf('⚠ 上限の %d 行で打ち切りました（「設定」→「DB の接続…」で上限を変えられます）。', ...
                    app.Settings.database.maxRows)];
            end
            c.dbInfo.Text = text;
        end

        function dialog = openDatabaseDialog(app)
            %OPENDATABASEDIALOG メニュー「設定」→「DB の接続…」：JDBC ドライバー・接続 URL・ユーザー名・パスワード・行の上限・
            %   待ち時間を入れる窓（Pro 版）。パスワードは ● で隠し、保存しない。dialog は窓と欄の構造体（自動テスト用）
            requirePro(app);
            db = app.Settings.database;
            palette = app.Palette;
            size_ = scaledPixels(app, app.DB_DIALOG_SIZE);
            owner = app.Figure.Position;
            position = [owner(1) + (owner(3) - size_(1)) / 2, owner(2) + (owner(4) - size_(2)) / 2, size_];
            dialog.figure = uifigure('Name', 'DB の接続', 'Position', position, 'WindowStyle', 'modal', ...
                'Color', palette.background, 'Visible', 'off');
            row = scaledPixels(app, app.DB_DIALOG_ROW);
            grid = uigridlayout(dialog.figure, [9, 3], 'ColumnWidth', {scaledPixels(app, app.DB_DIALOG_LABEL_WIDTH), '1x', ...
                'fit'}, 'RowHeight', [repmat({row}, 1, 7), {'1x', row + 4}], 'Padding', 14, 'RowSpacing', 8, ...
                'BackgroundColor', palette.background);
            label(grid, 'ドライバーの jar', 1, 1);
            dialog.driverPath = uieditfield(grid, 'text', 'Value', char(db.driverPath), 'Tooltip', ['DB の JDBC ドライバー' ...
                '（.jar。DB の会社・社内の管理者が配るもの）。空なら MATLAB の Java のクラスパスにあるドライバー。']);
            place(dialog.driverPath, 1, 2);
            browse = uibutton(grid, 'Text', '参照…', 'ButtonPushedFcn', @(~, ~) pickJar(dialog));
            place(browse, 1, 3);
            label(grid, 'クラス名', 2, 1);
            dialog.driverClass = uieditfield(grid, 'text', 'Value', char(db.driverClass), 'Tooltip', ['例：SQL Server は ' ...
                'com.microsoft.sqlserver.jdbc.SQLServerDriver、Oracle は oracle.jdbc.OracleDriver、PostgreSQL は org.postgresql.Driver']);
            place(dialog.driverClass, 2, [2, 3]);
            label(grid, '接続 URL', 3, 1);
            dialog.url = uieditfield(grid, 'text', 'Value', char(db.url), 'Tooltip', ['例：jdbc:sqlserver://サーバー名:1433;' ...
                'databaseName=DB名、jdbc:oracle:thin:@サーバー名:1521/サービス名、jdbc:postgresql://サーバー名:5432/DB名']);
            place(dialog.url, 3, [2, 3]);
            label(grid, 'ユーザー名', 4, 1);
            dialog.user = uieditfield(grid, 'text', 'Value', char(db.user), 'Tooltip', '読むだけの権限のユーザーを使ってください。');
            place(dialog.user, 4, [2, 3]);
            label(grid, 'パスワード', 5, 1);
            dialog.password = uihtml(grid, 'HTMLSource', app.DB_PASSWORD_HTML, 'Data', '');
            place(dialog.password, 5, 2);
            passwordNote = ternary(app.DatabasePassword == "", '保存しません', '入れてあります（変えるときだけ入れる）');
            place(uilabel(grid, 'Text', passwordNote, 'FontColor', palette.muted), 5, 3);
            label(grid, '行の上限', 6, 1);
            dialog.maxRows = uieditfield(grid, 'numeric', 'Value', db.maxRows, 'Limits', [1, Inf], 'RoundFractionalValues', 'on', ...
                'ValueDisplayFormat', '%d', 'Tooltip', 'SQL の結果をこの行まで読みます（多すぎる結果で止まらないように）。');
            place(dialog.maxRows, 6, 2);
            label(grid, '待ち時間 [秒]', 7, 1);
            dialog.timeout = uieditfield(grid, 'numeric', 'Value', db.timeoutSeconds, 'Limits', [1, 3600], ...
                'Tooltip', 'SQL の答えをこの秒数まで待ちます。');
            place(dialog.timeout, 7, 2);
            dialog.status = uilabel(grid, 'Text', ['DB は読むだけで、書き換えません。パスワードは設定ファイルに保存せず、' ...
                'この窓（アプリ）を閉じるまで覚えます。'], 'WordWrap', 'on', 'FontColor', palette.muted);
            place(dialog.status, 8, [1, 3]);
            buttons = uigridlayout(grid, [1, 4], 'ColumnWidth', {'1x', 'fit', 'fit', 'fit'}, 'Padding', 0, ...
                'BackgroundColor', palette.background);
            place(buttons, 9, [1, 3]);
            dialog.test = uibutton(buttons, 'Text', '接続を試す', 'ButtonPushedFcn', @(~, ~) app.onTestDatabase(dialog));
            place(dialog.test, 1, 2);
            dialog.save = primaryButton(app, buttons, '保存して閉じる', @(~, ~) app.onSaveDatabase(dialog, true));
            place(dialog.save, 1, 3);
            dialog.cancel = uibutton(buttons, 'Text', '取り消す', 'ButtonPushedFcn', @(~, ~) delete(dialog.figure));
            place(dialog.cancel, 1, 4);
            set(findall(dialog.figure, '-property', 'FontSize'), 'FontSize', scaledPixels(app, app.FONT_SIZE));
            dialog.figure.Visible = app.Figure.Visible;   % 画面を出さない自動テストでは窓も出さない
        end
    end

    methods (Access = {?appui.Core})
        function onDataSourceChanged(app)
            % 入力の種類を変えた：ボタンの文字・押せるか、DB の SQL の欄を出すかを合わせる
            c = app.Controls;
            source = string(c.dataSource.Value);
            isDb = source == "db";
            heights = c.dataFileGrid.RowHeight;
            heights{6} = ternary(isDb, 'fit', 0);
            c.dataFileGrid.RowHeight = heights;
            set([c.dbQuery, c.dbRun, c.dbInfo], 'Visible', onOff(isDb));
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
            db = app.Settings.database;
            c.dbRun.Enable = onOff(strtrim(string(db.url)) ~= "");
            if strtrim(string(db.url)) == ""
                c.dbInfo.Text = '「設定」→「DB の接続…」で、つなぐ DB を決めてください。';
            elseif ~startsWith(string(c.dbInfo.Text), "SQL の結果")
                c.dbInfo.Text = char("接続：" + db.url + ternary(string(db.user) == "", "", "（" + db.user + "）") + ...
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
                [~, info] = alignest.databaseQuery(connection, password, "", testOnly=true);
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
            connection = app.Settings.database;
            connection.driverPath = strtrim(string(dialog.driverPath.Value));
            connection.driverClass = strtrim(string(dialog.driverClass.Value));
            connection.url = strtrim(string(dialog.url.Value));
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

function pickJar(dialog)
% 「参照…」：JDBC ドライバーの jar を選ぶ
[fileName, folder] = uigetfile({'*.jar', 'JDBC ドライバー (*.jar)'}, 'JDBC ドライバーを選ぶ');
figure(dialog.figure);
if ~isequal(fileName, 0)
    dialog.driverPath.Value = fullfile(folder, fileName);
end
end
