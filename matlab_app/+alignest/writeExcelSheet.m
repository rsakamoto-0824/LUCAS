function writeExcelSheet(data, filePath, varargin)
%WRITEEXCELSHEET 表を Excel のシートに書く（writetable と同じ引数）。はい・いいえの列（logical）は、1・0 や TRUE・FALSE
%   ではなく「はい」「いいえ」で書く（Excel で読みやすく、フィルターで選びやすいように）。
%   alignest.writeExcelSheet(data, filePath, 'Sheet', '配置')
%   読み戻すシート（評価結果の「Waferごと」・計測マップなど 1・0 で読むもの）には使わない。
arguments
    data table
    filePath (1, 1) string
end
arguments (Repeating)
    varargin
end
YES = "はい";
NO = "いいえ";
for name = string(data.Properties.VariableNames)
    column = data.(name);
    if islogical(column)
        text = repmat(NO, size(column));
        text(column) = YES;
        data.(name) = text;
    end
end
writetable(data, filePath, varargin{:});
end
