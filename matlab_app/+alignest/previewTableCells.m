function cells = previewTableCells(raw, nRows)
%PREVIEWTABLECELLS 読み込んだ表の先頭 nRows 行を、画面の表に出す文字（char の cell）にする（列の対応を決めるときの
%   プレビュー）。
%   cells = alignest.previewTableCells(raw, nRows)
%   数値は有効数字 6 桁、日時は yyyy-MM-dd HH:mm:ss、空・NaN・missing は空の文字。1つのセルに複数の値（行列の列）が
%   あれば空白で区切る。cells の大きさは min(nRows, height(raw)) × width(raw)。
arguments
    raw table
    nRows (1, 1) double {mustBeInteger, mustBeNonnegative}
end
DATETIME_FORMAT = 'yyyy-MM-dd HH:mm:ss';
nShown = min(nRows, height(raw));
cells = cell(nShown, width(raw));
for column = 1:width(raw)
    values = raw{1:nShown, column};
    for row = 1:nShown
        cells{row, column} = cellText(values(row, :), DATETIME_FORMAT);
    end
end
end

function text = cellText(value, datetimeFormat)
% 1つのセルの値を文字にする（空・NaN・NaT・missing は空の文字）
if iscell(value)
    value = value{1};
end
if ischar(value)
    text = strtrim(value);
    return
end
if isdatetime(value)
    value.Format = datetimeFormat;
end
if isnumeric(value) || islogical(value)
    parts = strings(1, numel(value));
    finite = isfinite(double(value));
    parts(finite) = compose("%.6g", double(value(finite)));
else
    parts = reshape(string(value), 1, []);   % 日時・時間・カテゴリ・文字列
    parts(ismissing(parts)) = "";
end
parts = parts(strlength(parts) > 0);
text = char(strjoin(parts, " "));
end
