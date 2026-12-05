classdef (Abstract) MultiVariable < appui.Core
    %MULTIVARIABLE 複数の目的変数（列）の一括評価（Issue #14）。
    %   「1. データ読込」の「複数の列…」で2つ以上の列を選ぶと、列ごとに同じ設定で別々に推定して評価する
    %   （alignest.batchValueColumns。ほかの列の値は使わない）。「3. 結果一覧」と「4. Waferごとのマップ」の「変数」で、
    %   表・図に出す変数を切り替える（selectVariable）。「3. 結果一覧」の「変数の比較」で、変数ごとの精度の表と、同じ
    %   Wafer の図を変数ごとに並べて見る。Excel は1つのファイルに「変数」「単位」の列を付けて書き出す。

    properties (Constant, Access = {?appui.Core})
        MAX_VARIABLE_MAPS = 6            % 「変数の比較」で並べる図の数の上限（図が小さくなりすぎないように）
        VALUE_COLUMNS_DIALOG_SIZE = [620, 460]   % 「複数の列」の窓の大きさ [px]（標準の文字の大きさのとき）
        VARIABLE_MAP_CONTENTS = ["measured", "estimate", "residual"]   % 「変数の比較」の図の内容
        VARIABLE_MAP_CONTENT_LABELS = ["計測値", "推定値", "残差（計測値 − 推定値）"]
        VARIABLE_MAP_CONTENT_SHORT = ["計測値", "推定値", "残差"]   % 図の色の目盛りの名前（題名と重ならない短い名前）
    end

    methods
        function setValueColumns(app, columns, units)
            %SETVALUECOLUMNS 一括で推定する列と単位を決める（2つ以上で一括評価。空・1つなら一括をやめる）。
            %   1つ目の列を「推定する値」にする。読み込み直しが要るので、読み込んだデータと結果は消える。
            if nargin < 3
                units = strings(size(columns));
            end
            columns = reshape(strtrim(string(columns)), 1, []);
            units = reshape(strtrim(string(units)), 1, []);
            if numel(units) ~= numel(columns)
                error('alignest:valueColumns', '単位は列と同じ数にしてください（列 %d・単位 %d）。', numel(columns), numel(units));
            end
            if any(columns == "") || numel(unique(columns)) < numel(columns)
                error('alignest:valueColumns', '一括で推定する列の名前が空か、重なっています。');
            end
            if ~isempty(app.RawTable) && width(app.RawTable) > 0
                unknown = columns(~ismember(columns, string(app.RawTable.Properties.VariableNames)));
                if ~isempty(unknown)
                    error('alignest:valueColumns', '列「%s」は読み込んだファイルにありません。', unknown(1));
                end
            end
            if numel(columns) < 2
                app.Settings.data.valueColumns = strings(1, 0);
                app.Settings.data.valueUnits = strings(1, 0);
            else
                app.Settings.data.valueColumns = columns;
                app.Settings.data.valueUnits = units;
            end
            if ~isempty(columns)
                app.Settings.data.valueColumn = columns(1);
                app.Settings.data.valueUnit = units(1);
            end
            refreshValueColumns(app);
            c = app.Controls;
            c.valueUnit.Value = char(app.Settings.data.valueUnit);
            c.valueUnit.Enable = onOff(app.Settings.data.valueColumn ~= "");
            if ~isempty(app.RawTable) && width(app.RawTable) > 0
                fillMappingTable(app, currentMapping(app));   % 推定する値で必須の項目が変わる
            end
            invalidatePreparedData(app);
            updateEnabled(app);
        end

        function names = variableNames(app)
            %VARIABLENAMES 一括で評価した変数の名前（一括でなければ空）。
            names = strings(1, 0);
            if ~isempty(app.VariableRuns)
                names = string({app.VariableRuns.name});
            end
        end

        function selectVariable(app, name)
            %SELECTVARIABLE 「3. 結果一覧」・「4. Waferごとのマップ」などに出す変数を切り替える（一括で評価したときだけ）。
            %   name は列の名前。結果一覧の分析（推定値と誤差の分布など）は、変数を変えると消える（その変数でやり直す）。
            names = variableNames(app);
            index = find(names == string(name), 1);
            if isempty(index)
                error('alignest:variable', '変数「%s」は一括で評価した変数にありません（%s）。', name, strjoin(names, "、"));
            end
            runs = app.VariableRuns;
            filter = app.ResultFilter;
            status = app.Controls.runStatus.Text;
            clearResults(app);   % 前の変数の分析・図を消す（VariableRuns も消えるので戻す）
            app.VariableRuns = runs;
            app.ResultFilter = filter;
            app.Controls.runStatus.Text = status;
            activateVariable(app, index);
            clearTargetRun(app);
            clearRotation(app);
            highOrderInputChanged(app, "data");
            refreshResultControls(app);
            % 「1. データ読込」の図も選んだ変数で描き直す（見えていない図は、そのタブを開いたときに描く）
            app.ResizedCharts = union(app.ResizedCharts, ["preview", "variance"], 'stable');
            redrawShownResizedCharts(app);
        end

        function summary = showVariableSummary(app)
            %SHOWVARIABLESUMMARY 「変数の比較」の表：変数 × 手法 × 学習パターンの列ごとの精度（集計は結果一覧の上の「集計」）。
            ensureTab(app, "results");
            c = app.Controls;
            summary = table();
            if numel(app.VariableRuns) < 2
                c.variableTable.Data = table();
                return
            end
            summary = alignest.variableSummary(variableRunsForExport(app), string(c.statistic.Value));
            shown = summary;
            numericNames = ["RMSE", "MAE", "決定係数 R²", "平均値に対する改善率[%]"];
            for name = numericNames
                shown.(name) = round(shown.(name), 4);
            end
            c.variableTable.Data = shown;
            [~, statisticLabels] = alignest.statisticNames();
            statistics = alignest.statisticNames();
            c.variableInfo.Text = sprintf(['%d 個の変数を、列ごとに同じ設定で別々に推定しました。精度は Wafer ごとの値の%s' ...
                '（上の「集計」）。誤差の単位は「単位」の列。有効点数は値のある点の数（列ごとに欠けている点が違うことがある）。'], ...
                numel(app.VariableRuns), statisticLabels(statistics == string(c.statistic.Value)));
        end

        function maps = drawVariableMaps(app, unitIndex, group, methodIndex, content)
            %DRAWVARIABLEMAPS 「変数の比較」：同じ Wafer・学習パターンの列・手法の図を、変数ごとに並べて描く。
            %   content："measured"（計測値）・"estimate"（推定値）・"residual"（残差）。引数を省くと画面の選択。
            %   maps は変数ごとの描いた値（name・unit・points・values・rmse）。
            ensureTab(app, "results");
            c = app.Controls;
            if numel(app.VariableRuns) < 2
                error('alignest:variable', '複数の列を一括で評価した結果がありません（「1. データ読込」の「複数の列…」）。');
            end
            if nargin >= 2
                c.variableMapWafer.Value = unitIndex;
            end
            if nargin >= 3
                c.variableMapGroup.Value = char(group);
            end
            if nargin >= 4
                c.variableMapMethod.Value = methodIndex;
            end
            if nargin >= 5
                c.variableMapContent.Value = char(content);
            end
            unitIndex = c.variableMapWafer.Value;
            group = string(c.variableMapGroup.Value);
            methodIndex = c.variableMapMethod.Value;
            content = string(c.variableMapContent.Value);
            methodId = string(app.VariableRuns(1).baseResults.methods(methodIndex).id);
            runs = app.VariableRuns;
            nShown = min(numel(runs), app.MAX_VARIABLE_MAPS);
            maps = struct("name", {}, "unit", {}, "points", {}, "values", {}, "rmse", {});
            for k = 1:nShown
                maps(k) = withVariable(app, k, @() variableMapValues(app, unitIndex, group, methodId, content)); %#ok<AGROW>
            end
            axesList = variableMapAxes(app, nShown);
            radius = app.Settings.data.waferRadiusMm;
            contentLabel = app.VARIABLE_MAP_CONTENT_SHORT(app.VARIABLE_MAP_CONTENTS == content);
            rmseParts = strings(1, nShown);
            for k = 1:nShown
                ax = axesList(k);
                map = maps(k);
                values = [map.values, nan(size(map.values))];
                colorArgs = {'colorRange', valueRange(map.values)};
                if content == "residual"
                    % 残差は 0 を中心にした色（青・白・赤）
                    colorArgs = {'colorLimit', max([abs(map.values(isfinite(map.values))); eps])};
                end
                alignest.plot.waferMap(ax, map.points, values, 'mode', "X", 'waferRadiusMm', radius, colorArgs{:}, ...
                    'colorTitle', contentLabel + alignest.unitSuffix(map.unit), 'titleText', map.name, ...
                    'showLegend', false);
                ax.Visible = 'on';
                rmseParts(k) = sprintf("%s %.3f%s", map.name, map.rmse, alignest.unitSuffix(map.unit, "value"));
            end
            styleAxes(app, axesList, app.AXES_FONT_SIZE);
            labels = string(c.variableMapWafer.Items);
            info = sprintf("Wafer %s｜学習パターン %s｜手法 %s｜RMSE：%s", labels(cell2mat(c.variableMapWafer.ItemsData) == ...
                unitIndex), group, app.VariableRuns(1).baseResults.methods(methodIndex).label, strjoin(rmseParts, "、"));
            if numel(runs) > nShown
                info = info + sprintf("（図は先頭の %d 変数まで）", nShown);
            end
            c.variableMapInfo.Text = info;
        end

        function openValueColumnsDialog(app)
            %OPENVALUECOLUMNSDIALOG 「複数の列…」：一括で推定する列（数の列）と単位を選ぶ窓。
            if isempty(app.RawTable) || width(app.RawTable) == 0
                uialert(app.Figure, '先に「ファイルを選ぶ…」で計測データを読み込んでください。', '複数の列', 'Icon', 'warning');
                return
            end
            raw = app.RawTable;
            names = string(raw.Properties.VariableNames);
            numericColumns = names(arrayfun(@(name) isnumeric(raw.(name)) && isvector(raw.(name)), names));
            [chosen, chosenUnits] = alignest.batchValueColumns(app.Settings.data);
            use = ismember(numericColumns, chosen);
            units = strings(size(numericColumns));
            [found, position] = ismember(numericColumns, chosen);
            units(found) = chosenUnits(position(found));
            counts = arrayfun(@(name) nnz(isfinite(double(raw.(name)))), numericColumns);
            dialogSize = scaledPixels(app, app.VALUE_COLUMNS_DIALOG_SIZE);
            dialog = uifigure('Name', '一括で推定する列', 'WindowStyle', 'modal', 'Position', ...
                [app.Figure.Position(1:2) + 60, dialogSize]);
            grid = uigridlayout(dialog, [3, 1], 'RowHeight', {'fit', '1x', 'fit'}, 'Padding', 12, 'RowSpacing', 8);
            uilabel(grid, 'WordWrap', 'on', 'Text', ['一括で推定する列（2つ以上）に「使う」の印を付け、単位を書きます（単位は' ...
                '表示だけで換算しません。空欄なら単位を出しません）。列ごとに同じ設定で別々に推定します。選び終えたら' ...
                '「この対応で読み込む」で読み込み直してください。']);
            columnsTable = uitable(grid, 'Data', table(use(:), numericColumns(:), units(:), counts(:), 'VariableNames', ...
                ["使う", "列", "単位", "値のある点"]), 'ColumnEditable', [true, false, true, false], 'RowName', {});
            buttons = uigridlayout(grid, [1, 4], 'ColumnWidth', {'1x', 'fit', 'fit', 'fit'}, 'Padding', 0);
            uibutton(buttons, 'Text', '一括をやめる', 'ButtonPushedFcn', @(~, ~) finish(true));
            place(uibutton(buttons, 'Text', 'キャンセル', 'ButtonPushedFcn', @(~, ~) delete(dialog)), 1, 3);
            place(primaryButton(app, buttons, '決める', @(~, ~) finish(false)), 1, 4);

            function finish(clearAll)
                data = columnsTable.Data;
                selected = data.("使う");
                if clearAll
                    selected(:) = false;
                elseif nnz(selected) == 1
                    uialert(dialog, '一括で推定するときは、列を2つ以上選んでください（1つだけなら「推定する値」で選びます）。', ...
                        '一括で推定する列', 'Icon', 'warning');
                    return
                end
                try
                    app.setValueColumns(string(data.("列")(selected)), string(data.("単位")(selected)));
                catch err
                    uialert(dialog, err.message, '一括で推定する列', 'Icon', 'error');
                    return
                end
                delete(dialog);
            end
        end
    end

    methods (Access = {?appui.Core})
        function variableData = prepareVariableData(app, prepare, columns, units)
            % 一括で推定する列ごとに前処理する（prepare(列の名前) は alignest.prepareData の結果を返す関数）
            variableData = struct("name", {}, "unit", {}, "data", {});
            for k = 1:numel(columns)
                variableData(k) = struct("name", columns(k), "unit", units(k), "data", prepare(columns(k)));
            end
        end

        function lines = variableDataLines(app)
            % 「1. データ読込」の読み込みの要約に足す、一括で推定する列ごとの有効点数
            lines = strings(0, 1);
            if numel(app.VariableData) < 2
                return
            end
            parts = strings(1, numel(app.VariableData));
            for k = 1:numel(app.VariableData)
                variable = app.VariableData(k);
                nValid = sum(arrayfun(@(unit) nnz(unit.marks.validX), variable.data.units));
                nPoints = sum(arrayfun(@(unit) numel(unit.marks.validX), variable.data.units));
                parts(k) = sprintf("%s（単位 %s、値のある点 %d / %d）", variable.name, ...
                    alignest.unitSuffix(variable.unit, "note"), nValid, nPoints);
            end
            lines = "一括で推定する列（列ごとに同じ設定で別々に推定）：" + strjoin(parts, "、");
        end

        function results = evaluateVariables(app, progressFcn)
            % 一括で推定する列ごとに評価する（設定は同じで、推定する値の列と単位だけを変える）。途中で止めたら、
            % そこまでの変数の結果を残す。結果は VariableRuns に入れ、1つ目の変数を選んだ状態にする
            variables = app.VariableData;
            runs = struct("name", {}, "unit", {}, "data", {}, "baseResults", {}, "mapCache", {});
            if ~isa(app.VariableCaches, 'containers.Map')
                app.VariableCaches = containers.Map('KeyType', 'char', 'ValueType', 'any');
            end
            for k = 1:numel(variables)
                settings = app.Settings;
                settings.data.valueColumn = variables(k).name;
                settings.data.valueUnit = variables(k).unit;
                prefix = sprintf("変数 %d / %d（%s）：", k, numel(variables), variables(k).name);
                variableProgress = @(done, total, message) progressFcn(done, total, prefix + string(message));
                key = char(variables(k).name);
                if ~isKey(app.VariableCaches, key)
                    app.VariableCaches(key) = containers.Map('KeyType', 'char', 'ValueType', 'any');
                end
                result = alignest.runEvaluation(variables(k).data, settings, variableProgress, [], "resume", ...
                    app.VariableCaches(key));
                runs(k) = struct("name", variables(k).name, "unit", variables(k).unit, "data", variables(k).data, ...
                    "baseResults", result, "mapCache", estimateCache(result));
                if result.cancelled
                    break
                end
            end
            % 一括の評価は全部の変数で同じ評価ID（Excel・評価プロジェクトで、同じ評価の結果と分かるように。Issue #15）
            evaluationId = alignest.newEvaluationId();
            for k = 1:numel(runs)
                runs(k).baseResults.evaluationId = evaluationId;
            end
            app.VariableRuns = runs;
            activateVariable(app, 1);
            results = runs(1).baseResults;
        end

        function activateVariable(app, index)
            % 選んだ変数のデータ・結果を、画面が使う Data・BaseResults・Results・MapCache と設定の推定する値にする
            run = app.VariableRuns(index);
            app.Data = run.data;
            app.BaseResults = run.baseResults;
            app.Results = alignest.filterResults(run.baseResults, run.data, app.ResultFilter);
            app.MapCache = run.mapCache;
            app.Settings.data.valueColumn = run.name;
            app.Settings.data.valueUnit = run.unit;
            c = app.Controls;
            if any(strcmp(c.valueColumn.ItemsData, char(run.name)))
                c.valueColumn.Value = char(run.name);   % 読み込み直しの目印（dataOptions）と合わせる
            end
            c.valueUnit.Value = char(run.unit);
        end

        function value = withVariable(app, index, action)
            % 一時的に変数 index を選んだ状態で action() を実行し、元の変数に戻す（画面の表示は変えない）
            saved = {app.Data, app.BaseResults, app.Results, app.MapCache, app.Settings.data.valueColumn, ...
                app.Settings.data.valueUnit, app.Controls.valueColumn.Value, app.Controls.valueUnit.Value};
            restore = onCleanup(@() restoreVariableState(app, saved));
            activateVariable(app, index);
            value = action();
            clear restore
        end

        function runs = variableRunsForExport(app)
            % 書き出し・比較の表に使う変数ごとの結果（評価点の絞り込みは結果一覧と同じ）
            runs = struct("name", {}, "unit", {}, "data", {}, "results", {});
            for k = 1:numel(app.VariableRuns)
                run = app.VariableRuns(k);
                runs(k) = struct("name", run.name, "unit", run.unit, "data", run.data, ...
                    "results", alignest.filterResults(run.baseResults, run.data, app.ResultFilter));
            end
        end

        function map = variableMapValues(app, unitIndex, group, methodId, content)
            % 選んでいる変数の、1つの Wafer・学習パターンの列・手法の点ごとの値（最初の学習パターンだけ）
            results = app.Results;
            methodIndex = find(string({results.methods.id}) == methodId, 1);
            spec = resultSpec(app);
            map = struct("name", spec.name, "unit", spec.unit, "points", zeros(0, 2), "values", zeros(0, 1), "rmse", NaN);
            if isempty(methodIndex)
                return
            end
            selection = struct("methodIndex", methodIndex, "groups", group, "unitIndex", unitIndex);
            estimates = alignest.collectEstimates(app.Data, results, selection, cache=app.MapCache, ...
                includeTraining=content == "measured");
            if height(estimates) > 0
                estimates = estimates(estimates.plan == estimates.plan(1), :);
            end
            if content ~= "measured"
                estimates = estimates(estimates.role == "評価", :);
            end
            columns = struct("measured", "measX", "estimate", "estimateX", "residual", "residualX");
            map.points = [estimates.x, estimates.y];
            map.values = estimates.(columns.(content));
            rows = results.table(results.table.unitIndex == unitIndex & results.table.group == group & ...
                results.table.methodIndex == methodIndex, :);
            if height(rows) > 0
                map.rmse = rows.RMSE_XY(1);
            end
        end

        function axesList = variableMapAxes(app, count)
            % 「変数の比較」の図の枠（count 枚。足りなければ作り、余りはしまう）
            c = app.Controls;
            grid = c.variableMapGrid;
            existing = c.variableMapAxes;
            for k = numel(existing) + 1:count
                existing(k) = uiaxes(grid);
            end
            app.Controls.variableMapAxes = existing;
            grid.ColumnWidth = repmat({'1x'}, 1, max(count, 1));
            for k = 1:numel(existing)
                existing(k).Layout.Row = 1;
                existing(k).Layout.Column = min(k, max(count, 1));
                if k > count
                    cla(existing(k), 'reset');
                    existing(k).Visible = 'off';
                end
            end
            axesList = existing(1:count);
        end

        function bar = buildVariableBar(app, parent, key)
            % 「3. 結果一覧」・「4. Waferごとのマップ」の上の「変数」の欄（一括で評価したときだけ出す）
            bar = uigridlayout(parent, [1, 3], 'ColumnWidth', {'fit', 260, '1x'}, 'Padding', 0);
            label(bar, '変数', 1, 1);
            dropdown = uidropdown(bar, 'Items', {'—'}, 'Tooltip', ['一括で評価した変数（列）を切り替えます。表・図・' ...
                '書き出しはこの変数のもの（Excel の結果はすべての変数をまとめて書き出します）。'], ...
                'ValueChangedFcn', @(source, ~) app.onVariableSelected(source));
            place(dropdown, 1, 2);
            note = uilabel(bar, 'Text', '', 'WordWrap', 'on');
            place(note, 1, 3);
            app.Controls.(key + "Variable") = dropdown;
            app.Controls.(key + "VariableNote") = note;
            app.Controls.(key + "VariableBar") = bar;
        end

        function buildVariableCompareTab(app, group)
            % 「3. 結果一覧」の「推定手法比較」の中の「変数の比較」タブ（変数ごとの精度の表と、変数を並べた図）
            tab = uitab(group, 'Title', '変数の比較');
            grid = uigridlayout(tab, [5, 1], 'RowHeight', {'fit', '1x', 'fit', '1.5x', 'fit'}, 'Padding', 8, 'RowSpacing', 8);
            c = app.Controls;
            c.variableCompareTab = tab;
            c.variableInfo = uilabel(grid, 'WordWrap', 'on', 'Text', ['「1. データ読込」の「複数の列…」で2つ以上の列を選んで' ...
                '評価すると、変数ごとの精度をここに並べます。']);
            c.variableTable = uitable(grid, 'RowName', {}, 'Data', table());
            controls = uigridlayout(grid, [2, 5], 'ColumnWidth', {app.WAFER_SELECT_WIDTH, app.PLAN_SELECT_WIDTH, ...
                app.METHOD_SELECT_WIDTH, 200, 'fit'}, 'RowHeight', {'fit', 'fit'}, 'Padding', 0);
            label(controls, 'Wafer', 1, 1);
            label(controls, '学習パターンの列', 1, 2);
            label(controls, '手法', 1, 3);
            label(controls, '図の内容', 1, 4);
            c.variableMapWafer = uidropdown(controls, 'Items', {'—'}, 'ItemsData', {0});
            place(c.variableMapWafer, 2, 1);
            c.variableMapGroup = uidropdown(controls, 'Items', {'—'});
            place(c.variableMapGroup, 2, 2);
            c.variableMapMethod = uidropdown(controls, 'Items', {'—'}, 'ItemsData', {1});
            place(c.variableMapMethod, 2, 3);
            c.variableMapContent = uidropdown(controls, 'Items', cellstr(app.VARIABLE_MAP_CONTENT_LABELS), ...
                'ItemsData', cellstr(app.VARIABLE_MAP_CONTENTS), 'Value', 'residual');
            place(c.variableMapContent, 2, 4);
            c.variableMapButton = uibutton(controls, 'Text', '変数を並べて描く', 'Enable', 'off', ...
                'ButtonPushedFcn', @(~, ~) runWithAlert(app, @() app.drawVariableMaps(), '変数を並べた図を描けませんでした', ...
                'Wafer・学習パターンの列・手法を選び直して、もう一度試してください。'));
            place(c.variableMapButton, 2, 5);
            c.variableMapGrid = uigridlayout(grid, [1, 1], 'Padding', 0, 'ColumnSpacing', 8);
            c.variableMapAxes = gobjects(1, 0);
            c.variableMapInfo = uilabel(grid, 'WordWrap', 'on', 'Text', '');
            fields = string(fieldnames(c)).';
            for name = fields
                app.Controls.(name) = c.(name);
            end
        end

        function refreshVariableControls(app)
            % 「変数」の欄と「変数の比較」の選択肢を、一括で評価した結果に合わせる（一括でなければしまう）
            c = app.Controls;
            names = variableNames(app);
            batch = numel(names) >= 2;
            active = string(app.Settings.data.valueColumn);
            for key = ["results", "map"]
                if ~isfield(c, key + "Variable")
                    continue
                end
                dropdown = c.(key + "Variable");
                bar = c.(key + "VariableBar");
                bar.Parent.RowHeight{1} = ternary(batch, 'fit', 0);
                if batch
                    dropdown.Items = cellstr(names);
                    dropdown.Value = char(ternary(any(names == active), active, names(1)));
                    run = app.VariableRuns(names == string(dropdown.Value));
                    c.(key + "VariableNote").Text = sprintf("単位 %s｜%d 個の変数を一括で評価しました（「3. 結果一覧」の" + ...
                        "「推定手法比較」→「変数の比較」で並べて見られます）。", alignest.unitSuffix(run.unit, "note"), numel(names));
                else
                    dropdown.Items = {'—'};
                    c.(key + "VariableNote").Text = '';
                end
            end
            if ~isfield(c, "variableMapButton")
                return
            end
            c.variableMapButton.Enable = onOff(batch);
            if ~batch
                c.variableTable.Data = table();
                c.variableMapInfo.Text = '';
                return
            end
            results = app.VariableRuns(1).baseResults;
            evaluated = alignest.evaluatedUnits(results);
            setChoices(c.variableMapWafer, results.unitLabels(evaluated), num2cell(evaluated));
            c.variableMapGroup.Items = cellstr(results.groups);
            setChoices(c.variableMapMethod, string({results.methods.label}), num2cell(1:numel(results.methods)));
            showVariableSummary(app);
        end

        function onVariableSelected(app, source)
            runWithAlert(app, @() app.selectVariable(string(source.Value)), "変数を切り替えられませんでした", ...
                "「2. 面内推定の設定」で評価し直してください。");
        end

        function refreshValueColumnsButton(app)
            % 「複数の列…」のボタンの文字と説明（一括で推定する列の数と名前）
            c = app.Controls;
            if ~isfield(c, "valueColumnsButton")
                return
            end
            [columns, units] = alignest.batchValueColumns(app.Settings.data);
            if isempty(columns)
                c.valueColumnsButton.Text = '複数の列…';
                c.valueColumnsButton.Tooltip = ['2つ以上の列（膜厚・線幅など）を選び、列ごとに同じ設定で別々に推定して' ...
                    'まとめて評価します。'];
            else
                c.valueColumnsButton.Text = sprintf('複数の列（%d）…', numel(columns));
                parts = columns + "（" + arrayfun(@(unit) alignest.unitSuffix(unit, "note"), units) + "）";
                c.valueColumnsButton.Tooltip = char("一括で推定する列：" + strjoin(parts, "、"));
            end
        end
    end
end

function restoreVariableState(app, saved)
% withVariable の後で、元の変数のデータ・結果・設定の推定する値に戻す
[app.Data, app.BaseResults, app.Results, app.MapCache] = saved{1:4};
app.Settings.data.valueColumn = saved{5};
app.Settings.data.valueUnit = saved{6};
app.Controls.valueColumn.Value = saved{7};
app.Controls.valueUnit.Value = saved{8};
end
