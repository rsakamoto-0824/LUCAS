classdef (Abstract) HomeTab < appui.Core
    %HOMETAB 「Home」タブ（起動したときに開く）：アプリの機能の概要（タブごとに1行の説明と開くボタン）・使い方の流れ・
    %   版とバージョン。メニュー「設定」→「バージョン情報…」もここ。
    %   AlignmentEstimationApp（画面の本体）の一部。詳しい使い方はヘルプ（機能編・技術編）に書く。

    properties (Constant, Access = {?appui.Core})
        HOME_TABS = ["data", "settings", "results", "map", "target", "highOrder", "markLayout", "rotation"]   % Home に並べるタブ
        HOME_DESCRIPTIONS = ["計測データ（Excel・CSV・ほかのタブの表・DB）を読み、Wafer マップ・ばらつき分解で中身を確かめる", ...
            "計測点の選び方・比べる手法・Overlay 補正を決めて評価する", ...
            "手法と計測点の選び方を、表・グラフ・誤差の分析・補正で比べる", ...
            "計測値・推定値・残差を Wafer 上で見る。条件を並べて比べる", ...
            "計測していない点を推定し、高次の補正で重ね合わせがよくなるかを比べる", ...
            "Shot 高次補正の k パラメータを求め、補正の効果を評価する", ...
            "少ない Mark でどこまで補正できるか、配置と制御残差で見る", ...
            "ばらつきで計測の頻度を分け、ローテーションする計測マップを作って試す"]
        HOME_COLUMNS = 4                % Home のタブの説明の列の数
        HOME_LOGO_SIZE = 44             % Home の見出しに置くアイコンの一辺 [px]
        HOME_TEXT_HEIGHT = 48           % Home の説明の文の行の高さ [px]（2行。折り返す文は 'fit' だと高さが崩れるので決めておく）
        HOME_TITLE_HEIGHT = 30          % Home の見出しの行の高さ [px]
        HOME_CARD_TEXT_HEIGHT = 66      % タブの説明の文の高さ [px]（3行）
        HOME_BUTTON_HEIGHT = 32         % タブを開くボタンの高さ [px]
        HOME_CARDS_MARGIN = 4           % カードの並びの周りの余白 [px]（Windows で下の段の枠の線が見切れないように）
    end

    methods
        function info = showVersionInfo(app)
            %SHOWVERSIONINFO メニュー「ヘルプ」→「バージョン情報…」：アプリのバージョンと MATLAB Runtime（MATLAB の中で
            %   動かしているときは MATLAB）の版を知らせる。info は同じ内容の構造体（version・edition・matlab・runtime・text）。
            %   edition（版）は Home に出すので、ここには出さない
            info = versionInfo(app);
            if app.Figure.Visible == "on"
                uialert(app.Figure, char(info.text), 'バージョン情報', 'Icon', 'info');
            end
        end
    end

    methods (Access = {?appui.Core})
        function buildHomeTab(app)
            assetsFolder = fullfile(fileparts(mfilename('fullpath')), "assets");
            iconFolder = fullfile(assetsFolder, "home");
            navigationBackground = themePalette("light").button;
            nRows = ceil(numel(app.HOME_TABS) / app.HOME_COLUMNS);
            cardHeight = app.HOME_BUTTON_HEIGHT + app.HOME_CARD_TEXT_HEIGHT + 24;   % ボタン・文・内側の余白
            cardsHeight = nRows * cardHeight + (nRows - 1) * 10 + 2 * app.HOME_CARDS_MARGIN;
            % 使い方の流れの段は中身に合わせる（ヘルプのボタンの行を決まった高さにすると、Windows の文字や画面の拡大率で
            % ボタンの枠の下が切れるため）
            grid = uigridlayout(app.Tabs.home, [4, 1], 'RowHeight', {app.HOME_LOGO_SIZE, ...
                cardsHeight, 'fit', '1x'}, 'Padding', 18, 'RowSpacing', 10);
            header = uigridlayout(grid, [1, 2], 'ColumnWidth', {app.HOME_LOGO_SIZE, '1x'}, 'Padding', 0);
            place(header, 1, 1);
            place(uiimage(header, 'ImageSource', fullfile(assetsFolder, "lucas.png")), 1, 1);
            brand = uigridlayout(header, [2, 1], 'Padding', 0, 'RowSpacing', 0);
            place(brand, 1, 2);
            place(uilabel(brand, 'Text', app.APP_TITLE, 'FontWeight', 'bold'), 1, 1);
            place(uilabel(brand, 'Text', 'Lithography Utilities for Correction Analysis and Sampling Optimization', ...
                'FontColor', app.Palette.muted), 2, 1);
            cards = uigridlayout(grid, [nRows, app.HOME_COLUMNS], 'RowHeight', repmat({cardHeight}, 1, nRows), ...
                'ColumnWidth', repmat({'1x'}, 1, app.HOME_COLUMNS), 'Padding', app.HOME_CARDS_MARGIN, 'RowSpacing', 10, ...
                'ColumnSpacing', 10);   % 周りに余白：枠の線（パネルの縁）が格子の端で切れないように
            place(cards, 2, 1);
            app.Controls.homeButtons = gobjects(1, numel(app.HOME_TABS));
            for k = 1:numel(app.HOME_TABS)
                name = app.HOME_TABS(k);
                card = uipanel(cards);
                place(card, ceil(k / app.HOME_COLUMNS), mod(k - 1, app.HOME_COLUMNS) + 1);
                cardGrid = uigridlayout(card, [2, 1], 'RowHeight', {app.HOME_BUTTON_HEIGHT, app.HOME_CARD_TEXT_HEIGHT}, ...
                    'Padding', 8, 'RowSpacing', 4);
                button = uibutton(cardGrid, 'Text', app.Tabs.(name).Title, 'FontWeight', 'bold', ...
                    'Icon', fullfile(iconFolder, name + ".png"), 'IconAlignment', 'left', ...
                    'FontColor', app.NAVIGATION_TEXT_COLOR, 'BackgroundColor', navigationBackground, ...
                    'Tag', 'homeNavigation', 'Tooltip', 'このタブを開きます', ...
                    'ButtonPushedFcn', @(~, ~) app.openTab(name));
                place(button, 1, 1);
                app.Controls.homeButtons(k) = button;
                place(uilabel(cardGrid, 'Text', char(app.HOME_DESCRIPTIONS(k)), 'WordWrap', 'on'), 2, 1);
            end
            flow = uigridlayout(grid, [3, 1], 'RowHeight', {app.HOME_TITLE_HEIGHT, app.HOME_TEXT_HEIGHT, 'fit'}, ...
                'Padding', [0, 2, 0, 0], 'RowSpacing', 4);   % 下に 2 px：ボタンの枠の線が段の端で切れないように
            place(flow, 3, 1);
            place(uilabel(flow, 'Text', '使い方の流れ', 'FontWeight', 'bold'), 1, 1);
            place(uilabel(flow, 'Text', ['1 で読み込む → 2 で評価する → 3・4 で面内推定の結果を比べる。' ...
                '5 で計測していない点を推定する。6・7 で Shot 高次補正と Mark の配置を見る。' ...
                '8 で計測マップのローテーションを試す。'], 'WordWrap', 'on'), 2, 1);
            footer = uigridlayout(flow, [1, 3], 'ColumnWidth', {'fit', '1x', 'fit'}, 'RowHeight', {'fit'}, 'Padding', 0);
            place(footer, 3, 1);
            info = versionInfo(app);
            app.Controls.homeVersion = uilabel(footer, 'Text', char(strtrim(info.edition + "　バージョン " + info.version)), ...
                'FontColor', app.Palette.muted, 'UserData', "muted");
            place(app.Controls.homeVersion, 1, 1);
            if isPro(app)   % ヘルプは Pro 版だけ
                place(uibutton(footer, 'Text', 'ヘルプ（機能編・技術編）を開く', 'ButtonPushedFcn', @(~, ~) app.openHelp()), 1, 3);
            end
            place(uilabel(grid, 'Text', ''), 4, 1);   % 下の余り（空の行に何も置かないと、余りが上の行の間に配られるため）
        end

        function info = versionInfo(app)
            % バージョン情報（アプリのバージョンは alignest.appVersion）
            info.version = alignest.appVersion();
            info.edition = ternary(isPro(app), "Pro 版", "");   % 版は Pro 版だけ出す（通常版は版を出さない）
            % スタンドアローン版は MATLAB Runtime の版（MATLAB の中で動かしているときは MATLAB の版）
            release = string(version('-release'));
            info.runtime = ternary(isdeployed, "MATLAB Runtime", "MATLAB");
            info.matlab = info.runtime + " " + release;
            info.text = strjoin([app.APP_TITLE, "バージョン：" + info.version, info.runtime + "：" + "R" + release], newline);
        end
    end
end
