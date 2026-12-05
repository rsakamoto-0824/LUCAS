function settings = applySettingsItems(settings, paths, texts, base)
%APPLYSETTINGSITEMS 「既定値を編集」の表の文字（alignest.settingsItems の path と text）を設定に入れる。
%   settings = alignest.applySettingsItems(settings, paths, texts, base)
%   文字は alignest.parseSettingsItem で値に直す（読めない項目があればエラー）。学習 Shot 数の並び（nShots）は
%   開始・終了・刻みから作り直す。最後に JSON にして base に重ね直し（alignest.loadSettings）、読み込んだ設定と同じ形にする。
arguments
    settings struct
    paths string
    texts string
    base struct = alignest.defaultSettings()
end
if numel(paths) ~= numel(texts)
    error('alignest:settingsItem', '項目の数と値の数が違います。');
end
labels = alignest.settingsItemLabels();
for k = 1:numel(paths)
    parts = split(paths(k), ".");
    template = getfield(settings, parts{:}); %#ok<GFLD>
    label = paths(k);
    if isKey(labels, char(paths(k)))
        label = string(labels(char(paths(k))));
    end
    settings = setfield(settings, parts{:}, alignest.parseSettingsItem(texts(k), template, paths(k), label)); %#ok<SFLD>
end
try
    settings.sampling.nShots = alignest.shotCountList(settings.sampling.nShotsStart, settings.sampling.nShotsEnd, ...
        settings.sampling.nShotsStep);
catch err
    error('alignest:settingsItem', '学習 Shot 数の開始・終了・刻みを直してください（%s）。', err.message);
end
settings = alignest.loadSettings(string(jsonencode(settings)), "text", base);
end
