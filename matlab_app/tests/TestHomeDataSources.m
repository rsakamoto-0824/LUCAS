classdef TestHomeDataSources < matlab.unittest.TestCase
    %TESTHOMEDATASOURCES Home タブとバージョン情報、畳める欄（「1. データ読込」の①・5〜8 の左の欄）、乱数の種の初期値、
    %   処理時間の内訳のタブの段、「8. 計測Mapローテ」の左の欄の幅、「1. データ読込」の入力（ほかのタブで読み込んだ表・DB の
    %   SQL）を確かめる。DB（ODBC）は、ODBC で読む関数を表を返す偽物に差し替えて確かめる（ODBC は Windows だけのため）。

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
        function homeNavigationUsesBlackTextAndIcons(testCase)
            app = AlignmentEstimationApp(false, true);
            cleanup = onCleanup(@() delete(app));
            testCase.verifyEqual(string(app.Figure.Name), "LUCAS（Pro 版）");
            versionLines = splitlines(app.showVersionInfo().text);
            testCase.verifyEqual(versionLines(1), "LUCAS");
            labels = string(get(findall(app.Tabs.home, 'Type', 'uilabel'), {'Text'}));
            englishName = "Lithography Utilities for Correction Analysis and Sampling Optimization";
            testCase.verifyTrue(any(labels == "LUCAS"));
            testCase.verifyTrue(any(labels == englishName));
            testCase.verifyFalse(any(contains(versionLines, englishName)));
            testCase.verifyFalse(any(contains(labels, "アライメント計測を減らしても")));
            logo = findall(app.Tabs.home, 'Type', 'uiimage');
            testCase.assertNumElements(logo, 1);
            testCase.verifyTrue(isfile(logo.ImageSource));

            buttons = app.Controls.homeButtons;
            icons = string(get(buttons, {'Icon'}));
            testCase.verifyNumElements(unique(icons), 8);
            testCase.verifyTrue(all(isfile(icons)));
            background = get(buttons, {'BackgroundColor'});
            black = [0, 0, 0];
            for theme = ["light", "dark", "light"]
                app.setTheme(theme);
                tabs = app.TabGroup.Children;
                testCase.verifyEqual(get(tabs, {'ForegroundColor'}), repmat({black}, numel(tabs), 1));
                testCase.verifyEqual(get(buttons, {'FontColor'}), repmat({black}, numel(buttons), 1));
                testCase.verifyEqual(get(buttons, {'BackgroundColor'}), background);
                testCase.verifyEqual(string(get(buttons, {'Icon'})), icons);
            end
            buttons(1).ButtonPushedFcn([], []);
            testCase.verifyEqual(app.TabGroup.SelectedTab, app.Tabs.data);
        end

        function homeTabVersionSeedAndTiming(testCase)
            % Home は一番左で起動したときに開く。タブを開くボタン・版とバージョン。バージョン情報は alignest.appVersion。
            % 乱数の種の初期値は 42。処理時間の内訳はまとまりと同じ段のタブ
            app = AlignmentEstimationApp(false);
            cleanup = onCleanup(@() delete(app));
            c = app.Controls;
            testCase.verifyEqual(app.TabGroup.Children(1), app.Tabs.home);
            testCase.verifyEqual(app.TabGroup.SelectedTab, app.Tabs.home, "起動したときは Home");
            testCase.verifyNumElements(c.homeButtons, 8);
            c.homeButtons(6).ButtonPushedFcn([], []);
            testCase.verifyEqual(app.TabGroup.SelectedTab, app.Tabs.highOrder, "ボタンでそのタブを開く");
            info = app.showVersionInfo();
            testCase.verifyEqual(info.version, alignest.appVersion());
            testCase.verifyMatches(alignest.appVersion(), "^\d+\.\d+\.\d+$");
            testCase.verifyEqual(info.edition, "Pro 版");
            testCase.verifyTrue(contains(info.text, "バージョン：" + alignest.appVersion()));
            testCase.verifyTrue(contains(string(c.homeVersion.Text), alignest.appVersion()));
            testCase.verifyEqual(string(c.versionItem.Parent.Text), "設定", "メニュー「設定」の中");
            testCase.verifyEqual(alignest.defaultSettings().sampling.seed, 42);
            testCase.verifyEqual(app.Settings.sampling.seed, 42);
            testCase.verifyEqual(c.timingTab.Parent, c.resultTabs);
            testCase.verifyEqual(c.resultTabs.Children(end), c.timingTab);
            app.loadFile(fullfile(testCase.Root, 'sample_data', 'sample_alignment.csv'));
            testCase.verifyEqual(app.TabGroup.SelectedTab, app.Tabs.highOrder, "Home 以外を開いているときはそのまま");
            standard = AlignmentEstimationApp(false, true, "standard");
            cleanupStandard = onCleanup(@() delete(standard));
            testCase.verifyEqual(standard.showVersionInfo().edition, "", "通常版は版の名前を出さない");
            testCase.verifyEqual(string(standard.Figure.Name), "LUCAS");
            testCase.verifyEqual(string(standard.Controls.databaseItem.Visible), "off", "DB の接続は Pro 版だけ");
            standard.loadFile(fullfile(testCase.Root, 'sample_data', 'sample_alignment.csv'));
            testCase.verifyEqual(standard.TabGroup.SelectedTab, standard.Tabs.data, "Home から読み込むとデータ読込に移る");
        end

        function panelsCollapse(testCase)
            % 5〜8 の左の欄は畳むと細い列だけになり、開くと元の幅。窓の幅・文字の大きさを変えても畳んだまま。
            % 「1. データ読込」の①は畳むと見出しの行だけ（読み込んだ表の名前を出す）。「8.」の左の欄の幅は「6.」と同じ
            app = AlignmentEstimationApp(false);
            cleanup = onCleanup(@() delete(app));
            panels = app.CollapsiblePanels;
            testCase.verifyEqual(panels.rotation.baseWidth, panels.highOrder.baseWidth, "8. の左の欄は 6. と同じ幅");
            testCase.verifyEqual(panels.markLayout.baseWidth, panels.highOrder.baseWidth);
            for name = ["target", "highOrder", "markLayout", "rotation"]
                panel = app.CollapsiblePanels.(name);
                opened = panel.outer.ColumnWidth{1};
                app.setPanelCollapsed(name, true);
                testCase.verifyLessThan(panel.outer.ColumnWidth{1}, 40, name + "：畳むと細い列だけ");
                testCase.verifyEqual(panel.host.ColumnWidth{1}, 0);
                testCase.verifyEqual(string(panel.button.Text), "▶");
                app.setFontSize(18);
                testCase.verifyLessThan(panel.outer.ColumnWidth{1}, 40, name + "：文字の大きさを変えても畳んだまま");
                app.setFontSize(16);
                app.setPanelCollapsed(name);   % 切り替える
                testCase.verifyEqual(panel.outer.ColumnWidth{1}, opened, name + "：開くと元の幅");
                testCase.verifyEqual(panel.host.ColumnWidth{1}, '1x');
                testCase.verifyEqual(string(panel.button.Text), "◀");
            end
            app.loadFile(fullfile(testCase.Root, 'sample_data', 'sample_alignment.csv'));
            data = app.CollapsiblePanels.data;
            data.button.ButtonPushedFcn([], []);
            testCase.verifyEqual(data.outer.RowHeight{2}, 0);
            testCase.verifyEqual(string(data.content.Visible), "off");
            testCase.verifyEqual(string(data.summary.Visible), "on");
            testCase.verifyTrue(contains(string(data.summary.Text), "sample_alignment.csv"), "畳むと読み込んだ表の名前");
            app.setPanelCollapsed("data", false);
            testCase.verifyEqual(data.outer.RowHeight{2}, 'fit');
            testCase.verifyEqual(string(data.content.Visible), "on");
            testCase.verifyError(@() app.setPanelCollapsed("results", true), 'alignest:panel');
        end

        function dataFromOtherTabs(testCase)
            % 6.・7.・8. で読み込んだ Excel・CSV の表を、「1. データ読込」の入力にできる（列の対応は ② で選ぶ）
            app = AlignmentEstimationApp(false);
            cleanup = onCleanup(@() delete(app));
            c = app.Controls;
            file = fullfile(testCase.Root, 'sample_data', 'sample_alignment.csv');
            app.setDataSource("highOrder");
            testCase.verifyEqual(string(c.chooseFile.Text), "この表を使う");
            testCase.verifyEqual(string(c.chooseFile.Enable), "off", "まだ読み込んでいなければ押せない");
            testCase.verifyError(@() app.useTabTable("highOrder"), 'alignest:noTabTable');
            raw = readtable(file, 'TextType', 'string');
            for source = ["highOrder", "markLayout", "rotation"]
                switch source
                    case "highOrder"
                        app.loadHighOrderFile(file);
                    case "markLayout"
                        app.loadMarkLayoutFile(file);
                    otherwise
                        app.loadRotationFile(file);
                end
                app.setDataSource(source);
                testCase.verifyEqual(string(c.chooseFile.Enable), "on", source);
                table_ = app.useTabTable(source);
                testCase.verifyEqual(height(table_), height(raw), source);
                testCase.verifyEqual(app.DataSource, source);
                testCase.verifyTrue(contains(string(c.filePath.Text), "sample_alignment.csv"));
                app.applyMapping();
                testCase.verifyNumElements(app.Data.units, 5, source + "：計測データとして読み込める");
            end
            app.setDataSource("file");
            testCase.verifyEqual(string(c.chooseFile.Text), "ファイルを選ぶ…");
            testCase.verifyError(@() app.setDataSource("excel"), 'alignest:dataSource');
        end

        function databaseQueryReadsOnly(testCase)
            % DB（Pro 版。ODBC）：SQL の結果を入力にする。数の列は double（空は NaN）、文字は string（空は ""）。行の上限で
            % 打ち切る。書き換える SQL・つながらない DB は知らせる。接続文字列は DSN・ユーザー名・パスワードから作る。
            % パスワードは設定に入らない
            source = readtable(fullfile(testCase.Root, 'sample_data', 'sample_alignment.csv'), 'TextType', 'string');
            source.Properties.VariableNames = upper(source.Properties.VariableNames);   % DB の列名は大文字のことが多い
            log = FakeOdbcLog();
            app = AlignmentEstimationApp(false);
            cleanup = onCleanup(@() delete(app));
            app.DatabaseReader = @(varargin) fakeOdbc(source, log, varargin{:});
            c = app.Controls;
            app.setDataSource("db");
            testCase.verifyEqual(string(c.dbRun.Enable), "off", "接続を決めるまで実行できない");
            testCase.verifyTrue(contains(string(c.dbInfo.Text), "DB の接続"));
            app.setDatabaseConnection(dsn="ALIGN_DB", user="reader");
            app.setDatabasePassword("pa;ss");
            testCase.verifyEqual(string(c.dbRun.Enable), "on");
            testCase.verifyTrue(contains(string(c.dbInfo.Text), "ODBC"));
            testCase.verifyEqual(app.testDatabaseConnection().product, "Fake ODBC 1.0");
            testCase.verifyEqual(log.ConnectionString, "DSN=ALIGN_DB;UID=reader;PWD={pa;ss}", ...
                "; を含むパスワードは { } で囲む");
            [raw, info] = app.runDataQuery("SELECT * FROM ALIGN");
            testCase.verifyEqual(info.rows, height(source));
            testCase.verifyEqual(width(raw), width(source));
            testCase.verifyClass(raw.MEASX, 'double');
            testCase.verifyClass(raw.WAFERID, 'string');
            testCase.verifyEqual(raw.MEASX, source.MEASX, 'AbsTol', 1e-12);
            testCase.verifyEqual(app.DataSource, "db");
            testCase.verifyEqual(app.Settings.database.query, "SELECT * FROM ALIGN", "最後の SQL を覚える");
            app.applyMapping();
            testCase.verifyNumElements(app.Data.units, 5, "大文字の列名でも計測データとして読み込める");
            % 行の上限
            app.setDatabaseConnection(maxRows=10);
            [raw, info] = app.runDataQuery("-- 先頭のコメント" + newline + "select * from ALIGN;");
            testCase.verifyEqual(height(raw), 10);
            testCase.verifyTrue(info.truncated);
            testCase.verifyTrue(contains(string(c.dbInfo.Text), "打ち切りました"));
            % DB は読むだけ・誤りは知らせる（書き換える SQL は DB に送らない）
            sent = log.Queries;
            testCase.verifyError(@() app.runDataQuery("DELETE FROM ALIGN"), 'alignest:database');
            testCase.verifyError(@() app.runDataQuery("SELECT 1; DROP TABLE ALIGN"), 'alignest:database');
            testCase.verifyEqual(log.Queries, sent, "書き換える SQL は ODBC に渡さない");
            testCase.verifyError(@() app.runDataQuery("SELECT * FROM NOTHING"), 'alignest:database');
            testCase.verifyError(@() app.runDataQuery(""), 'alignest:database');
            empty = app.Settings.database;
            empty.dsn = "";
            testCase.verifyError(@() alignest.databaseQuery(empty, "", "SELECT 1", reader=app.DatabaseReader), ...
                'alignest:database', "DSN も接続文字列も無い");
            % 接続文字列を入れると DSN より優先。UID・PWD が書いてあれば足さない
            custom = app.Settings.database;
            custom.connectionString = "Driver={ODBC Driver 17 for SQL Server};Server=srv;Trusted_Connection=yes";
            testCase.verifyEqual(alignest.odbcConnectionString(custom, ""), custom.connectionString + ";UID=reader");
            custom.connectionString = "DSN=X;uid=me;pwd=p";
            testCase.verifyEqual(alignest.odbcConnectionString(custom, "other"), custom.connectionString);
            if ~ispc
                testCase.verifyError(@() alignest.odbcRead("DSN=X", "SELECT 1"), 'alignest:database', ...
                    "ODBC は Windows だけ");
            end
            % パスワードは設定に入れない・設定ファイルにも書かない
            app.setDatabasePassword("secret-value");
            testCase.verifyFalse(isfield(app.Settings.database, "password"));
            settings = app.Settings;
            settings.database.password = "secret-value";
            file = [tempname, '.json'];
            removeFile = onCleanup(@() delete(file));
            alignest.saveSettings(settings, file);
            testCase.verifyFalse(contains(fileread(file), "secret-value"));
            testCase.verifyTrue(contains(fileread(file), "ALIGN_DB"), "DSN は保存する");
            % 接続の窓（画面を出さない）：保存すると設定になり、パスワードはメモリだけ
            dialog = app.openDatabaseDialog();
            closeDialog = onCleanup(@() delete(dialog.figure(isvalid(dialog.figure))));
            testCase.verifyEqual(string(dialog.dsn.Value), "ALIGN_DB");
            dialog.user.Value = 'reader2';
            dialog.maxRows.Value = 500;
            dialog.save.ButtonPushedFcn([], []);
            testCase.verifyFalse(isvalid(dialog.figure), "保存して閉じる");
            testCase.verifyEqual(app.Settings.database.user, "reader2");
            testCase.verifyEqual(app.Settings.database.maxRows, 500);
            % 通常版は使えない
            standard = AlignmentEstimationApp(false, true, "standard");
            cleanupStandard = onCleanup(@() delete(standard));
            testCase.verifyFalse(any(string(standard.Controls.dataSource.ItemsData) == "db"));
            testCase.verifyError(@() standard.runDataQuery("SELECT 1"), 'alignest:edition');
            testCase.verifyError(@() standard.setDataSource("db"), 'alignest:edition');
        end
    end
end

function result = fakeOdbc(source, log, connectionString, sql, options)
% alignest.odbcRead の代わり：表 source を ALIGN という表として返す（SELECT * FROM ALIGN だけ読める）
arguments
    source table
    log
    connectionString (1, 1) string
    sql (1, 1) string = ""
    options.maxRows (1, 1) double = 200000
    options.timeoutSeconds (1, 1) double = 60
    options.testOnly (1, 1) logical = false
end
log.ConnectionString = connectionString;
result = struct("names", strings(1, 0), "numeric", false(1, 0), "columns", {{}}, "rows", 0, "truncated", false, ...
    "product", "Fake ODBC 1.0");
if options.testOnly
    return
end
log.Queries(end + 1) = sql;
if ~contains(upper(sql), "FROM ALIGN")
    error('alignest:database', 'SQL を実行できませんでした（表がありません）。');
end
n = min(height(source), options.maxRows);
names = string(source.Properties.VariableNames);
columns = cell(1, numel(names));
numeric = false(1, numel(names));
for k = 1:numel(names)
    values = source.(names(k));
    numeric(k) = isnumeric(values);
    if numeric(k)
        columns{k} = double(values(1:n));
    else
        columns{k} = string(values(1:n));
    end
end
result = struct("names", names, "numeric", numeric, "columns", {columns}, "rows", n, "truncated", n >= options.maxRows, ...
    "product", "");
end
