function [settings, source] = userDefaults(base, file)
%USERDEFAULTS 初期設定 base に「自分の既定値」のファイル（alignest.userDefaultsFile）を重ねる。
%   [settings, source] = alignest.userDefaults(base)
%   [settings, source] = alignest.userDefaults(base, file)
%   base はふつう alignest.siteDefaults（アプリの初期設定に管理者の既定の設定ファイルを重ねたもの）。ファイルに無い項目
%   （新しい版で足した項目など）と、データごとの指定（alignest.userDefaultsRules の dataSpecific）は base の値にする。
%   source は読んだファイル（無ければ ""）。読めないファイルはエラーにする（間違った既定値で評価しないため）。
if nargin < 2
    file = alignest.userDefaultsFile();
end
settings = base;
source = "";
if ~isfile(file)
    return
end
try
    settings = alignest.loadSettings(file, "file", base);
catch err
    error('alignest:userDefaults', ['自分の既定値のファイルを読めません: %s（%s）。メニュー「設定」→「既定値」→' ...
        '「既定値を消す」で消すか、ファイルを直してください。'], file, err.message);
end
settings = keepBase(settings, base);
source = string(file);
end

function settings = keepBase(settings, base)
% データごとの指定は base の値にする
for path = alignest.userDefaultsRules().dataSpecific
    parts = split(path, ".");
    settings = setfield(settings, parts{:}, getfield(base, parts{:})); %#ok<GFLD,SFLD>
end
end
