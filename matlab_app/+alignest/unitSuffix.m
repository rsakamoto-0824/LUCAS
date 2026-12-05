function text = unitSuffix(unit, style)
%UNITSUFFIX 値の名前・数値の後ろに付ける単位の文字。単位が空なら ""（「[]」や「nm」を出さないため）。
%   text = alignest.unitSuffix(unit)              % " [µm]"（名前の後ろ。例：「膜厚 [µm]」）
%   text = alignest.unitSuffix(unit, "value")     % " µm"（数値の後ろ。例：「0.123 µm」）
%   text = alignest.unitSuffix(unit, "squared")   % " [µm²]"（分散など）
%   text = alignest.unitSuffix(unit, "note")      % "µm"（説明文の「単位 …」。空なら「なし」）
arguments
    unit
    style (1, 1) string {mustBeMember(style, ["bracket", "value", "squared", "note"])} = "bracket"
end
unit = strtrim(string(unit));
if isempty(unit) || ismissing(unit(1))
    unit = "";
end
unit = unit(1);
if unit == ""
    text = "";
    if style == "note"
        text = "なし";
    end
    return
end
switch style
    case "bracket"
        text = " [" + unit + "]";
    case "value"
        text = " " + unit;
    case "squared"
        text = " [" + unit + "²]";
    otherwise
        text = unit;
end
end
