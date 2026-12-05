function text = settingsItemText(value, path)
%SETTINGSITEMTEXT 設定の値を「既定値を編集」の表に出す文字にする（alignest.parseSettingsItem の逆）。
%   text = alignest.settingsItemText(value, path)
%   オン・オフ：「オン」「オフ」。数値：「20, 25, 30」（「,」で区切る。有効数字 10 桁）。文字：「,」で区切る
%   （alignest.userDefaultsRules の freeText の項目はそのまま）。空なら ""。
SEPARATOR = ", ";
NUMBER_FORMAT = '%.10g';
if islogical(value)
    words = ["オフ", "オン"];
    text = strjoin(words(double(reshape(value, 1, [])) + 1), SEPARATOR);
elseif isnumeric(value)
    text = strjoin(compose(string(NUMBER_FORMAT), double(reshape(value, 1, []))), SEPARATOR);
elseif isstring(value) || ischar(value) || iscellstr(value)
    value = reshape(string(value), 1, []);
    if any(path == alignest.userDefaultsRules().freeText)
        text = strjoin(value, newline);
    else
        text = strjoin(value, SEPARATOR);
    end
else
    text = string(jsonencode(value));
end
if isempty(text) || ismissing(text)
    text = "";
end
end
