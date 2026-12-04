function [types, labels] = attributeTypes(values)
%ATTRIBUTETYPES 標準の項目にしなかった列（その他の列）の型を、値の中身から決める。
%   [types, labels] = alignest.attributeTypes(values)
%   values は行 × 列の文字列（alignest.prepareData の marks.attributes と同じ。空は ""）。types・labels は列ごとの
%   行ベクトル。空でない値だけで判断する（すべて空の列は質的変数）。
%     "bool"        （Bool）    ：値が 0・1・true・false（大文字・小文字は問わない）だけの列
%     "continuous"  （連続値）  ：MIN_NUMERIC_RATIO 以上が数として読め、整数だけで水準が MAX_CODE_LEVELS 以下の列を除く
%                               （水準の少ない整数は、装置のチャンバー番号のような区分とみなす）
%     "datetime"    （日時）    ：MIN_NUMERIC_RATIO 以上が日時（DATETIME_FORMATS のどれか）として読める列
%     "categorical" （質的変数）：そのほか（文字の列、水準の少ない整数の列）
%   連続値の列は説明変数に足す連続値の候補（alignest.numericColumns）、質的変数・Bool の列は質的変数の候補になる。
arguments
    values string
end
MIN_NUMERIC_RATIO = 0.9;   % 数・日時として読める値の割合の下限（入力の誤りが少し混ざっていてもよい）
MAX_CODE_LEVELS = 10;      % 整数だけの列で、これ以下の水準なら区分（質的変数）とみなす
DATETIME_FORMATS = ["yyyy/MM/dd HH:mm:ss", "yyyy-MM-dd HH:mm:ss", "yyyy/MM/dd HH:mm", "yyyy-MM-dd HH:mm", ...
    "yyyy-MM-dd'T'HH:mm:ss", "yyyy/MM/dd", "yyyy-MM-dd"];
NAMES = ["continuous", "categorical", "bool", "datetime"];
LABELS = ["連続値", "質的変数", "Bool", "日時"];
nColumns = size(values, 2);
types = repmat("categorical", 1, nColumns);
for k = 1:nColumns
    column = strtrim(values(:, k));
    column = column(strlength(column) > 0 & ~ismissing(column));
    if isempty(column)
        continue
    end
    if all(ismember(lower(column), ["0", "1", "true", "false"]))
        types(k) = "bool";
        continue
    end
    numbers = str2double(column);
    known = isfinite(numbers);
    if mean(known) >= MIN_NUMERIC_RATIO
        integerCodes = all(numbers(known) == round(numbers(known))) && numel(unique(numbers(known))) <= MAX_CODE_LEVELS;
        if ~integerCodes
            types(k) = "continuous";
        end
        continue
    end
    if mean(readsAsDatetime(unique(column), DATETIME_FORMATS)) >= MIN_NUMERIC_RATIO
        types(k) = "datetime";
    end
end
[~, position] = ismember(types, NAMES);
labels = LABELS(position);
end

function ok = readsAsDatetime(text, formats)
% 文字列ごとに、どれかの書き方で日時として読めるか
ok = false(size(text));
for format = formats
    rest = ~ok;
    if ~any(rest)
        break
    end
    try
        parsed = datetime(text(rest), 'InputFormat', format, 'Format', format);
        ok(rest) = ~isnat(parsed);
    catch
        % この書き方では1つも読めない
    end
end
end
