function saveProject(project, filePath)
%SAVEPROJECT 評価プロジェクト（設定・計測データ・評価の結果と推定値）を1つの MATLAB 形式のファイル（.mat）に保存する（Issue #15）。
%   alignest.saveProject(project, filePath)
%   project は構造体（AlignmentEstimationApp の saveProjectTo が作る）。次の項目を持つ：
%     settings      ：設定（alignest.defaultSettings と同じ形。DB のパスワードは設定に無いので保存しない）
%     source        ：計測データのもと（filePath・shownName・sheetName・dataSource）
%     rawTable      ：読み込んだ計測データの表（もとのファイルが無くても開けるように、表をそのまま入れる）
%     mapping       ：列の対応（alignest.guessColumnMapping と同じ形）
%     resultFilter  ：評価点の絞り込みの条件
%     results       ：評価の結果（1変数・X・Y。推定値 pointEstimates を含む。評価していなければ []）
%     variables     ：一括で評価した変数（name・unit・results の構造体配列。一括でなければ空）
%     activeVariable：画面で選んでいた変数（一括のとき）
%   ファイルには format・version・savedAt・evaluationId を足す。2 GB 近い大きさは -v7.3 で保存する（-v7 の上限のため）。
arguments
    project struct
    filePath (1, 1) string
end
V7_LIMIT_BYTES = 1.9e9;   % -v7 の MAT ファイルは変数1つあたり 2 GB まで。少し手前で -v7.3 にする
[~, ~, extension] = fileparts(filePath);
if ~strcmpi(extension, ".mat")
    error('alignest:projectType', '評価プロジェクトの保存先は .mat にしてください: %s', filePath);
end
required = ["settings", "source", "rawTable", "mapping", "resultFilter", "results", "variables", "activeVariable"];
missing = required(~isfield(project, required));
if ~isempty(missing)
    error('alignest:projectContent', '評価プロジェクトに必要な項目（%s）がありません。', strjoin(missing, "、"));
end
project.format = alignest.projectFormat();
project.version = alignest.projectFormat("version");
project.savedAt = string(datetime('now', 'Format', 'yyyy/MM/dd HH:mm:ss'));
project.evaluationId = projectEvaluationId(project);
info = whos('project');
version = '-v7';
if info.bytes > V7_LIMIT_BYTES
    version = '-v7.3';
end
try
    save(filePath, 'project', version);
catch err
    error('alignest:projectSave', '評価プロジェクトを保存できませんでした（%s）。理由: %s', filePath, err.message);
end
end

function id = projectEvaluationId(project)
% 評価ID（一括の評価は全部の変数で同じ。評価していなければ ""）
id = "";
if ~isempty(project.variables)
    id = alignest.evaluationIdOf(project.variables(1).results);
elseif ~isempty(project.results)
    id = alignest.evaluationIdOf(project.results);
end
end
