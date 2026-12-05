function project = loadProject(filePath)
%LOADPROJECT 評価プロジェクトのファイル（alignest.saveProject）を読む（Issue #15）。
%   project = alignest.loadProject(filePath)
%   中身は alignest.saveProject の project と同じ（format・version・savedAt・evaluationId を含む）。
%   このアプリの評価プロジェクトでないファイルや、新しい版のアプリで保存したファイルは読まない。
arguments
    filePath (1, 1) string
end
if ~isfile(filePath)
    error('alignest:projectLoad', 'ファイルが見つかりません: %s', filePath);
end
try
    contents = load(filePath, 'project');
catch err
    error('alignest:projectLoad', '評価プロジェクトのファイルとして読めません: %s（%s）', filePath, err.message);
end
if ~isfield(contents, 'project') || ~isstruct(contents.project) || ~isfield(contents.project, 'format') || ...
        string(contents.project.format) ~= alignest.projectFormat()
    error('alignest:projectLoad', ['このアプリの「評価プロジェクトを保存…」で保存したファイルではありません: %s'], filePath);
end
project = contents.project;
if project.version > alignest.projectFormat("version")
    error('alignest:projectVersion', ['新しい版のアプリで保存した評価プロジェクトです（版 %d。このアプリは版 %d まで）。' ...
        'アプリを新しくしてから開いてください: %s'], project.version, alignest.projectFormat("version"), filePath);
end
required = ["settings", "source", "rawTable", "mapping", "resultFilter", "results", "variables", "activeVariable"];
missing = required(~isfield(project, required));
if ~isempty(missing)
    error('alignest:projectLoad', '評価プロジェクトに必要な項目（%s）がありません: %s', strjoin(missing, "、"), filePath);
end
end
