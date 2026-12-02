function values = horizontalLineValues(text)
% 「水平線 [nm]」の欄の値（空白・カンマで区切った数。空欄なら空）
[values, ok] = parseNumbers(text);
if ~ok || any(~isfinite(values))
    error('alignest:horizontalLine', '水平線の値は数を空白かカンマで区切って入れてください（空欄なら引きません）：%s', ...
        string(text));
end
values = unique(reshape(values, 1, []));
end
