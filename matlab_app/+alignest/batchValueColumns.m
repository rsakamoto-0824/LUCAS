function [columns, units] = batchValueColumns(dataSettings)
%BATCHVALUECOLUMNS 一括で推定する列と、その単位（Issue #14。設定 data.valueColumns・data.valueUnits）。
%   [columns, units] = alignest.batchValueColumns(settings.data)
%   2つ以上の列を選んだときだけ返す（1つ以下なら空。ふつうの1変数・X・Y 成分の評価）。空の名前と重なった名前は除き、
%   単位は列と同じ順（足りない分は ""＝単位を出さない）。列ごとに同じ設定で別々に推定する。
columns = strings(1, 0);
units = strings(1, 0);
if ~isfield(dataSettings, "valueColumns")
    return
end
names = reshape(strtrim(string(dataSettings.valueColumns)), 1, []);
unitList = strings(1, 0);
if isfield(dataSettings, "valueUnits")
    unitList = reshape(strtrim(string(dataSettings.valueUnits)), 1, []);
end
unitList(end + 1:numel(names)) = "";
keep = names ~= "" & ~ismissing(names);
[names, first] = unique(names(keep), 'stable');
unitList = unitList(keep);
unitList = unitList(first);
unitList(ismissing(unitList)) = "";
if numel(names) < 2
    return
end
columns = reshape(names, 1, []);
units = reshape(unitList, 1, []);
end
