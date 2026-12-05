function file = userDefaultsFile()
%USERDEFAULTSFILE 「自分の既定値」のファイルの場所（メニュー「設定」→「既定値」で保存・編集する）。
%   file = alignest.userDefaultsFile()
%   ふつうは MATLAB の設定のフォルダ（prefdir。Windows は %APPDATA%\MathWorks\… の下）。PC の利用者ごとに分かれ、
%   exe を入れ直しても残る。環境変数 ENV_NAME にファイルの場所を書くと、そのファイルを使う（自動テスト・共有したいとき）。
ENV_NAME = "ALIGNMENT_ESTIMATION_USER_DEFAULTS";
FILE_NAME = "alignment_estimation_user_defaults.json";
override = strtrim(string(getenv(ENV_NAME)));
if override ~= ""
    file = override;
    return
end
file = string(fullfile(prefdir, FILE_NAME));
end
