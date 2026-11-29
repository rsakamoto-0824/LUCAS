classdef TestHomeDataSources < matlab.unittest.TestCase
    %TESTHOMEDATASOURCES Home タブとバージョン情報、畳める欄（「1. データ読込」の①・5〜8 の左の欄）、乱数の種の初期値、
    %   処理時間の内訳のタブの段、「8. 計測Mapローテ」の左の欄の幅、「1. データ読込」の入力（ほかのタブで読み込んだ表・DB の
    %   SQL）を確かめる。DB は LibreOffice に入っている HSQLDB の JDBC ドライバーがあるときだけ、メモリの中の DB で確かめる。

    properties
        Root
    end

    properties (Constant)
        HSQLDB_JAR = "/Applications/LibreOffice.app/Contents/Resources/java/hsqldb.jar"   % テストだけに使うドライバー
        HSQLDB_CLASS = "org.hsqldb.jdbcDriver"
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
            testCase.verifyEqual(string(app.Figure.Name), "LUCAS");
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
            testCase.verifyEqual(standard.showVersionInfo().edition, "通常版");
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
            % DB（Pro 版）：SQL の結果を入力にする。数の列は double（空は NaN）、文字は string（空は ""）。行の上限で
            % 打ち切る。書き換える SQL・無いドライバー・形の違う URL は知らせる。パスワードは設定に入らない
            testCase.assumeTrue(isfile(testCase.HSQLDB_JAR), "HSQLDB の JDBC ドライバーが無いので DB の確かめは飛ばす");
            url = "jdbc:hsqldb:mem:alignTest" + string(randi(1e6));
            source = readtable(fullfile(testCase.Root, 'sample_data', 'sample_alignment.csv'), 'TextType', 'string');
            createTable(testCase, url, source);
            app = AlignmentEstimationApp(false);
            cleanup = onCleanup(@() delete(app));
            c = app.Controls;
            app.setDataSource("db");
            testCase.verifyEqual(string(c.dbRun.Enable), "off", "接続を決めるまで実行できない");
            testCase.verifyTrue(contains(string(c.dbInfo.Text), "DB の接続"));
            app.setDatabaseConnection(driverPath=testCase.HSQLDB_JAR, driverClass=testCase.HSQLDB_CLASS, url=url, user="sa");
            app.setDatabasePassword("");
            testCase.verifyEqual(string(c.dbRun.Enable), "on");
            testCase.verifyGreaterThan(app.testDatabaseConnection().seconds, 0);
            [raw, info] = app.runDataQuery("SELECT * FROM ALIGN");
            testCase.verifyEqual(info.rows, height(source));
            testCase.verifyEqual(width(raw), width(source));
            testCase.verifyClass(raw.MEASX, 'double');
            testCase.verifyClass(raw.WAFER, 'string');
            testCase.verifyEqual(raw.MEASX, source.measX, 'AbsTol', 1e-12);
            testCase.verifyEqual(app.DataSource, "db");
            testCase.verifyEqual(app.Settings.database.query, "SELECT * FROM ALIGN", "最後の SQL を覚える");
            app.applyMapping();
            testCase.verifyNumElements(app.Data.units, 5, "大文字の列名でも計測データとして読み込める");
            % 行の上限・空の値
            app.setDatabaseConnection(maxRows=10);
            [raw, info] = app.runDataQuery("SELECT WAFER, MEASX, CAST(NULL AS DOUBLE) AS EMPTYNUM, CAST(NULL AS VARCHAR(5)) AS EMPTYTEXT FROM ALIGN");
            testCase.verifyEqual(height(raw), 10);
            testCase.verifyTrue(info.truncated);
            testCase.verifyTrue(all(isnan(raw.EMPTYNUM)));
            testCase.verifyTrue(all(raw.EMPTYTEXT == ""));
            testCase.verifyTrue(contains(string(c.dbInfo.Text), "打ち切りました"));
            % DB は読むだけ・誤りは知らせる
            testCase.verifyError(@() app.runDataQuery("DELETE FROM ALIGN"), 'alignest:database');
            testCase.verifyEqual(height(alignest.databaseQuery(app.Settings.database, "", "SELECT * FROM ALIGN")), 10, ...
                "消していない（読むだけ）");
            testCase.verifyError(@() app.runDataQuery("SELECT * FROM NOTHING"), 'alignest:database');
            testCase.verifyError(@() app.runDataQuery(""), 'alignest:database');
            bad = app.Settings.database;
            bad.driverClass = "org.example.NoDriver";
            testCase.verifyError(@() alignest.databaseQuery(bad, "", "SELECT 1"), 'alignest:database');
            bad = app.Settings.database;
            bad.url = "jdbc:unknown:x";
            testCase.verifyError(@() alignest.databaseQuery(bad, "", "SELECT 1"), 'alignest:database');
            % パスワードは設定に入れない・設定ファイルにも書かない
            app.setDatabasePassword("secret-value");
            testCase.verifyFalse(isfield(app.Settings.database, "password"));
            settings = app.Settings;
            settings.database.password = "secret-value";
            file = [tempname, '.json'];
            removeFile = onCleanup(@() delete(file));
            alignest.saveSettings(settings, file);
            testCase.verifyFalse(contains(fileread(file), "secret-value"));
            testCase.verifyTrue(contains(fileread(file), url), "接続 URL は保存する");
            % 接続の窓（画面を出さない）：保存すると設定になり、パスワードはメモリだけ
            dialog = app.openDatabaseDialog();
            closeDialog = onCleanup(@() delete(dialog.figure(isvalid(dialog.figure))));
            dialog.user.Value = 'reader';
            dialog.maxRows.Value = 500;
            dialog.save.ButtonPushedFcn([], []);
            testCase.verifyFalse(isvalid(dialog.figure), "保存して閉じる");
            testCase.verifyEqual(app.Settings.database.user, "reader");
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

function createTable(testCase, url, source)
% メモリの中の DB に、サンプルの計測データと同じ列の表 ALIGN を作る（アプリと同じドライバーを使う）
driver = alignest.databaseDriver(testCase.HSQLDB_JAR, testCase.HSQLDB_CLASS);
properties = java.util.Properties();
properties.setProperty('user', 'sa');
conn = driver.connect(char(url), properties);
closeConn = onCleanup(@() conn.close());
names = string(source.Properties.VariableNames);
numeric = varfun(@isnumeric, source, 'OutputFormat', 'uniform');
types = repmat("VARCHAR(40)", 1, numel(names));
types(numeric) = "DOUBLE";
conn.createStatement().execute(char("CREATE TABLE ALIGN (" + strjoin(names + " " + types, ", ") + ")"));
insert = conn.prepareStatement(char("INSERT INTO ALIGN VALUES (" + strjoin(repmat("?", 1, numel(names)), ",") + ")"));
for row = 1:height(source)
    for k = 1:numel(names)
        if numeric(k)
            insert.setDouble(k, double(source{row, k}));
        else
            insert.setString(k, char(string(source{row, k})));
        end
    end
    insert.executeUpdate();
end
end
