function [isSample, column] = agaSampleShots(marks, attributeNames, nShots)
%AGASAMPLESHOTS 取り込んだデータの AGA_Sample_Shot の列（Bool）が True の Shot（論理ベクトル。nShots 行）。
%   [isSample, column] = alignest.agaSampleShots(unit.marks, unit.attributeNames, numel(unit.shots.Xmm))
%   AGA_Sample_Shot は標準の項目ではないので、その他の列（marks.attributes）に入っている。列の名前は大文字・小文字と
%   「_」・空白の違いを見ない（AGA_SAMPLE_SHOT・AGA Sample Shot も同じ）。値は 1・true（大文字・小文字は問わない）を
%   True とし、Shot の中の Mark のどれかが True なら、その Shot を True にする（Shot ごとに同じ値のはずだが、Mark ごとに
%   書いてあっても拾えるように）。column は見つけた列の名前（無ければ ""。そのときはすべて false）。
%   「AGA Sample Shot を計測必須にする」（設定 sampling.requireAgaSampleShots）で、必ず計測する Shot に足す
%   （alignest.requiredShotIndex）。
arguments
    marks struct
    attributeNames string
    nShots (1, 1) double {mustBeInteger, mustBeNonnegative}
end
COLUMN_KEY = "agasampleshot";        % 比べるときの列の名前（小文字・「_」と空白を除いた形）
TRUE_VALUES = ["1", "true"];         % True とみなす値（小文字にして比べる）
isSample = false(nShots, 1);
column = "";
keys = lower(regexprep(attributeNames, "[_\s]", ""));
position = find(keys == COLUMN_KEY, 1);
if isempty(position) || ~isfield(marks, "attributes") || size(marks.attributes, 2) < position
    return
end
column = attributeNames(position);
values = lower(strtrim(string(marks.attributes(:, position))));
flagged = ismember(values, TRUE_VALUES);
isSample = accumarray(marks.shotIndex(:), flagged(:), [nShots, 1], @any, false);
end
