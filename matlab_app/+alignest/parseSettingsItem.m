function value = parseSettingsItem(text, template, path, label)
%PARSESETTINGSITEM 「既定値を編集」の表の文字を設定の値に直す（alignest.settingsItemText の逆）。
%   value = alignest.parseSettingsItem(text, template, path, label)
%   template は同じ項目の今の値（型と向きを合わせる）。label はエラーに出す項目の名前。
%   オン・オフ：「オン」「オフ」（true・false・1・0 も読む）。数値：「,」・空白・「、」で区切る。文字：「,」・「、」で
%   区切る（alignest.userDefaultsRules の freeText の項目は区切らない）。初期値が1つ以上の項目は空にできない。
%   読めないときは、項目の名前と理由をエラーにする。
arguments
    text (1, 1) string
    template
    path (1, 1) string
    label (1, 1) string = path
end
SEPARATORS = [",", "、", "，"];
ON_WORDS = ["オン", "on", "true", "1", "はい"];
OFF_WORDS = ["オフ", "off", "false", "0", "いいえ"];
text = strtrim(text);
if islogical(template)
    if any(lower(text) == ON_WORDS)
        value = true;
    elseif any(lower(text) == OFF_WORDS)
        value = false;
    else
        error('alignest:settingsItem', '「%s」は「オン」か「オフ」で入れてください（入れた値：%s）。', label, text);
    end
    return
end
if isnumeric(template)
    words = split(text, [SEPARATORS, " ", "　"]);
    words = words(strtrim(words) ~= "");
    value = str2double(words);
    if any(isnan(value))
        error('alignest:settingsItem', '「%s」は数値で入れてください。複数のときは「,」で区切ります（入れた値：%s）。', ...
            label, text);
    end
    checkNotEmpty(value, template, label);
    value = orient(reshape(value, 1, []), template);
    return
end
if isstring(template) || ischar(template)
    if any(path == alignest.userDefaultsRules().freeText)
        value = orient(text, template);
        return
    end
    words = strtrim(split(text, SEPARATORS));
    value = reshape(words(words ~= ""), 1, []);
    if isempty(value) && numel(string(template)) == 1
        value = "";   % 1つの文字の項目は空の文字にする
    end
    checkNotEmpty(value, string(template), label);
    value = orient(value, string(template));
    return
end
error('alignest:settingsItem', '「%s」はこの表では変えられません。', label);
end

function checkNotEmpty(value, template, label)
if isempty(value) && ~isempty(template)
    error('alignest:settingsItem', '「%s」は空にできません。', label);
end
end

function value = orient(value, template)
% 初期値と同じ向き（行または列）にそろえる
if size(template, 2) == 1 && size(template, 1) ~= 1   % 列ベクトル（0 × 1 を含む）
    value = reshape(value, [], 1);
else
    value = reshape(value, 1, []);
end
end
