classdef (Abstract) ProjectFile < appui.Core
    %PROJECTFILE 評価プロジェクトの保存・復元（Issue #15）。
    %   メニュー「ファイル」の「評価プロジェクトを保存…」で、設定・読み込んだ計測データ・列の対応・評価の結果（推定値を
    %   含む）・評価点の絞り込みを1つの MATLAB 形式のファイル（.mat）に保存する（alignest.saveProject）。
    %   「評価プロジェクトを開く…」で、計測データの読み込み・列の対応・設定・結果を元に戻す。もとの計測ファイルが無くても
    %   開ける。評価ごとに評価ID（alignest.newEvaluationId）を付け、結果・推定値の Excel にも同じ ID を書くので、
    %   Excel を読み込むときに同じ評価か確かめられる。

    properties (Constant, Access = {?appui.Core})
        ID_UNCONFIRMED_TEXT = "評価ID が無いので、同じ評価か確かめられていません（以前の版で書き出したファイル）。"
        PROJECT_DEFAULT_NAME = 'lucas_project.mat'   % 「評価プロジェクトを保存…」の初めのファイル名
    end

    methods
        function project = saveProjectTo(app, filePath)
            %SAVEPROJECTTO 評価プロジェクトを filePath（.mat）に保存する。評価していなければ、データと設定だけを保存する。
            if isempty(app.RawTable) || width(app.RawTable) == 0
                error('alignest:noData', '先に「1. データ読込」で計測データを読み込んでください。');
            end
            if isImportedResults(app.BaseResults)
                error('alignest:importedResults', ['Excel から読み込んだ結果は評価プロジェクトに保存できません（計測データと' ...
                    '推定値が無いため）。計測ファイルを読み込んで評価してから保存してください。']);
            end
            mapping = app.AppliedMapping;
            if isempty(app.Data) || isempty(fieldnames(mapping))
                mapping = currentMapping(app);   % まだ「この対応で読み込む」を押していない（結果も無い）
            end
            project = struct();
            project.settings = app.Settings;
            project.source = struct("filePath", app.FilePath, "shownName", string(app.Controls.filePath.Text), ...
                "sheetName", app.SheetName, "dataSource", string(app.DataSource));
            project.rawTable = app.RawTable;
            project.mapping = mapping;
            project.resultFilter = app.ResultFilter;
            project.results = [];
            project.variables = struct("name", {}, "unit", {}, "results", {});
            project.activeVariable = "";
            if numel(app.VariableRuns) >= 2
                for k = 1:numel(app.VariableRuns)
                    run = app.VariableRuns(k);
                    project.variables(k) = struct("name", run.name, "unit", run.unit, "results", run.baseResults);
                end
                project.activeVariable = string(app.Settings.data.valueColumn);
            elseif ~isempty(app.BaseResults)
                project.results = app.BaseResults;
            end
            alignest.saveProject(project, filePath);
            rememberProject(app, filePath);
            refreshProjectSource(app);
        end

        function project = openProject(app, filePath)
            %OPENPROJECT 評価プロジェクト（.mat）を開き、計測データ・列の対応・設定・評価の結果を元に戻す。
            project = alignest.loadProject(filePath);
            source = project.source;
            if source.dataSource == "file"
                setDataSourceControl(app, "file");
            end
            sheets = ternary(source.sheetName == "", "", source.sheetName);
            acceptRawTable(app, project.rawTable, source.filePath, source.shownName, sheets, source.sheetName, ...
                source.dataSource);
            setSettings(app, project.settings);
            fillMappingTable(app, project.mapping);
            hasResults = ~isempty(project.results) || ~isempty(project.variables);
            if hasResults
                applyMapping(app);
                restoreProjectResults(app, project);
            end
            rememberProject(app, filePath);
            if hasResults
                ensureTab(app, "results");
                refreshResultControls(app);
                app.TabGroup.SelectedTab = app.Tabs.results;
            end
            c = app.Controls;
            c.runStatus.Text = sprintf('評価プロジェクトを開きました：%s（%s に保存）。', filePath, project.savedAt);
            c.runStatus.FontColor = app.Palette.text;
            app.RunLog = string(c.runStatus.Text);
            if hasResults
                app.RunLog = [app.RunLog; reshape(string(app.BaseResults.log), [], 1)];
            end
        end

        function text = evaluatedSourceText(app, results)
            %EVALUATEDSOURCETEXT 「3. 結果一覧」の上に出す、評価した結果の評価ID（と開いた評価プロジェクト）。
            text = "";
            id = alignest.evaluationIdOf(results);
            if id == ""
                return
            end
            text = "評価ID " + id + "（結果・推定値の Excel にも同じ ID を書きます）。";
            if app.ProjectFile ~= "" && app.ProjectEvaluationId == id   % 開いた・保存した後に評価し直した結果には出さない
                text = text + "評価プロジェクト：" + app.ProjectFile + "。";
            end
        end
    end

    methods (Access = {?appui.Core})
        function restoreProjectResults(app, project)
            % 評価の結果を画面の結果にする（一括なら変数ごとの結果。データは読み込み直したものと合わせる）
            filter = project.resultFilter;
            if ~isempty(project.variables)
                names = string({app.VariableData.name});
                runs = struct("name", {}, "unit", {}, "data", {}, "baseResults", {}, "mapCache", {});
                for k = 1:numel(project.variables)
                    variable = project.variables(k);
                    index = find(names == variable.name, 1);
                    if isempty(index)
                        error('alignest:projectData', '評価プロジェクトの変数「%s」を計測データから読み込めませんでした。', ...
                            variable.name);
                    end
                    data = app.VariableData(index).data;
                    checkProjectData(variable.results, data, variable.name);
                    runs(k) = struct("name", variable.name, "unit", variable.unit, "data", data, ...
                        "baseResults", variable.results, "mapCache", estimateCache(variable.results));
                end
                app.VariableRuns = runs;
                app.ResultFilter = filter;
                active = max([find(string({runs.name}) == project.activeVariable, 1), 1]);
                activateVariable(app, active);
                c = app.Controls;
                set([c.resumeRun, c.extendRun], 'Enable', 'off');   % 一括の評価は続きから再開・条件の追加ができない
            else
                results = project.results;
                checkProjectData(results, app.Data, "");
                app.BaseResults = results;
                app.ResultFilter = filter;
                app.Results = alignest.filterResults(results, app.Data, filter);
                app.MapCache = estimateCache(results);
                c = app.Controls;
                c.resumeRun.Enable = onOff(results.cancelled);
                c.extendRun.Enable = 'on';
            end
            showRunButtons(app);
        end

        function rememberProject(app, filePath)
            % 開いた・保存した評価プロジェクトと、そのときの評価ID（評価し直したら、結果一覧にプロジェクトの名前を出さない）
            app.ProjectFile = string(filePath);
            app.ProjectEvaluationId = alignest.evaluationIdOf(app.BaseResults);
        end

        function refreshProjectSource(app)
            % 保存した評価プロジェクトの名前を、結果一覧の上の知らせに出し直す
            if ~isTabBuilt(app, "results") || isempty(app.Results) || isImportedResults(app.Results)
                return
            end
            c = app.Controls;
            c.resultSource.Text = char(evaluatedSourceText(app, app.Results));
            c.resultControls.RowHeight{3} = ternary(strlength(string(c.resultSource.Text)) > 0, 'fit', 0);
        end

        function onSaveProject(app)
            [fileName, folder] = uiputfile({'*.mat', '評価プロジェクト (*.mat)'}, '評価プロジェクトを保存', ...
                app.PROJECT_DEFAULT_NAME);
            figure(app.Figure);
            if isequal(fileName, 0)
                return
            end
            runWithAlert(app, @() app.saveProjectTo(fullfile(folder, fileName)), "評価プロジェクトを保存できませんでした", ...
                "計測データを読み込んでから保存してください。");
        end

        function onOpenProject(app)
            [fileName, folder] = uigetfile({'*.mat', '評価プロジェクト (*.mat)'}, '評価プロジェクトを開く');
            figure(app.Figure);
            if isequal(fileName, 0)
                return
            end
            runWithAlert(app, @() app.openProject(fullfile(folder, fileName)), "評価プロジェクトを開けませんでした", ...
                "このアプリの「評価プロジェクトを保存…」で保存したファイル（.mat）を選んでください。");
        end
    end
end

function checkProjectData(results, data, name)
% 結果の Wafer と読み込み直した計測データの Wafer がそろうか（そろわなければ、結果を別のデータに当てないように止める）
labels = string({data.units.label});
if ~isequal(reshape(string(results.unitLabels), 1, []), labels)
    where = ternary(name == "", "", "（変数「" + name + "」）");
    error('alignest:projectData', ['評価プロジェクトの結果の Wafer%s が、読み込み直した計測データの Wafer とそろいません' ...
        '（結果 %d 枚、データ %d 枚）。保存したときと同じアプリの版で開いてください。'], where, ...
        numel(results.unitLabels), numel(labels));
end
end
