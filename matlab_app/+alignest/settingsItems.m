function items = settingsItems(settings, reference)
%SETTINGSITEMS 設定を「既定値を編集」の表の行（項目ごと）に並べる。
%   items = alignest.settingsItems(settings, reference)
%   items は 1 行 1 項目の構造体の並び（区分の順・設定の順）：
%     path（"sampling.nShotsStart" など）、group（"sampling"）、groupName（「計測点の選び方」）、label（説明）、
%     text（settings の値を表に出す文字。alignest.settingsItemText）、referenceText（reference の値の文字）、
%     changed（text と referenceText が違う）。
%   reference はふつう管理者の初期設定（alignest.siteDefaults）。データごとの指定・ほかの項目から決まる項目
%   （alignest.userDefaultsRules）は出さない。
[labels, groupNames] = alignest.settingsItemLabels();
rules = alignest.userDefaultsRules();
hidden = [rules.dataSpecific, rules.derived];
items = struct("path", {}, "group", {}, "groupName", {}, "label", {}, "text", {}, "referenceText", {}, "changed", {});
groups = string(keys(groupNames));
order = string(fieldnames(settings)).';
for group = [order(ismember(order, groups)), order(~ismember(order, groups))]
    paths = leafPaths(settings.(group), group);
    for path = paths(~ismember(paths, hidden))
        parts = split(path, ".");
        value = getfield(settings, parts{:}); %#ok<GFLD>
        referenceValue = value;
        if hasPath(reference, parts)
            referenceValue = getfield(reference, parts{:}); %#ok<GFLD>
        end
        label = path;
        if isKey(labels, char(path))
            label = string(labels(char(path)));
        end
        groupName = group;
        if isKey(groupNames, char(group))
            groupName = string(groupNames(char(group)));
        end
        text = alignest.settingsItemText(value, path);
        referenceText = alignest.settingsItemText(referenceValue, path);
        items(end + 1) = struct("path", path, "group", group, "groupName", groupName, "label", label, ...
            "text", text, "referenceText", referenceText, "changed", text ~= referenceText); %#ok<AGROW>
    end
end
end

function paths = leafPaths(value, prefix)
% 構造体の中の値の場所（"a.b.c"）。値は1つの構造体の中だけをたどる
if ~(isstruct(value) && isscalar(value))
    paths = string(prefix);
    return
end
paths = strings(1, 0);
for name = string(fieldnames(value)).'
    paths = [paths, leafPaths(value.(name), prefix + "." + name)]; %#ok<AGROW>
end
end

function found = hasPath(value, parts)
found = true;
for k = 1:numel(parts)
    if ~(isstruct(value) && isscalar(value) && isfield(value, parts{k}))
        found = false;
        return
    end
    value = value.(parts{k});
end
end
