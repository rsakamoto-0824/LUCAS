function [file, saved] = saveUserDefaults(settings, base, file)
%SAVEUSERDEFAULTS settings を「自分の既定値」として保存する（alignest.userDefaultsFile）。
%   [file, saved] = alignest.saveUserDefaults(settings, base)
%   [file, saved] = alignest.saveUserDefaults(settings, base, file)
%   データごとの指定（alignest.userDefaultsRules の dataSpecific：Shot・Mark の番号や座標、取り込んだ学習パターン）は
%   保存せず base の値にする。学習パターンを入れないので、計測点の選び方の「Excel 取込」（excel）も外す（ほかに選び方が
%   無ければ base の選び方）。DB のパスワードは保存しない（alignest.saveSettings）。フォルダが無ければ作る。
%   saved は保存した設定（読み直したときと同じ値）。
if nargin < 3
    file = alignest.userDefaultsFile();
end
file = string(file);
for path = alignest.userDefaultsRules().dataSpecific
    parts = split(path, ".");
    settings = setfield(settings, parts{:}, getfield(base, parts{:})); %#ok<GFLD,SFLD>
end
methods = reshape(string(settings.sampling.method), 1, []);
methods = methods(methods ~= "excel");
if isempty(methods)
    methods = reshape(string(base.sampling.method), 1, []);
    methods = methods(methods ~= "excel");
end
if isempty(methods)
    methods = alignest.defaultSettings().sampling.method;
end
settings.sampling.method = methods;
folder = fileparts(file);
if folder ~= "" && ~isfolder(folder)
    [ok, message] = mkdir(folder);
    if ~ok
        error('alignest:saveUserDefaults', '既定値を保存するフォルダを作れません: %s（%s）', folder, message);
    end
end
alignest.saveSettings(settings, file);
saved = alignest.userDefaults(base, file);
end
