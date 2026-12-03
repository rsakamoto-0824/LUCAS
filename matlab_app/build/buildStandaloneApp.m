function results = buildStandaloneApp(options)
%BUILDSTANDALONEAPP スタンドアローンのアプリを作る（Windows では .exe）。MATLAB Compiler が必要。
%   使い方（MATLAB で matlab_app フォルダを開いて）
%       addpath build
%       buildStandaloneApp                         % 実行ファイルだけ作る（Pro 版）
%       buildStandaloneApp(edition="standard")     % 通常版（比べる手法・計測点の選び方・Overlay の式を絞った版）を作る
%       buildStandaloneApp(makeInstaller=true)     % インストーラーも作る（MATLAB Runtime をネットから入れる形）
%       buildStandaloneApp(makeInstaller=true, runtimeDelivery="installer")
%                                                  % インストーラーに MATLAB Runtime を入れる（ネットに出られない PC 用。数 GB になる）
%   出力は build/output/<OS の種類>/<版>/（版は pro・standard）。Windows では画面だけのアプリ（コマンド画面を出さない）
%   として作る。実行ファイル・インストーラーの名前とインストール先のフォルダは、通常版が LUCAS・LUCAS_Installer・
%   C:\Program Files\LUCAS、Pro 版が LUCAS_Pro・LUCAS_Pro_Installer・C:\Program Files\LUCAS_Pro（日本語を含めない。
%   インストール先に日本語があるとインストールで止まるため）。入口は runAlignmentEstimationAppStandard（通常版）・
%   runAlignmentEstimationApp（Pro 版）。起動中の画面とアイコンは build/branding の LUCAS の画像
%   （作り直しは build/branding/_src/make_branding.py）。
%   使う PC には、作った MATLAB と同じ版の MATLAB Runtime（無料）が必要（インストーラーを使うと一緒に入る）。
%   MATLAB 本体だけで動く作りなので、ほかの Toolbox は不要。
arguments
    options.makeInstaller (1, 1) logical = false
    options.outputFolder (1, 1) string = ""
    options.runtimeDelivery (1, 1) string {mustBeMember(options.runtimeDelivery, ["web", "installer"])} = "web"
    options.edition (1, 1) string {mustBeMember(options.edition, ["pro", "standard"])} = "pro"
end
% 名前は英数字だけにする（インストール先のフォルダ名にも使う。日本語があるとインストーラーが止まる）
if options.edition == "standard"
    APP_NAME = "LUCAS";                  % 通常版：実行ファイル・インストーラー・フォルダの名前に版を入れない
    MAIN_FILE = "runAlignmentEstimationAppStandard.m";
    SPLASH_FILE = "lucas_splash.png";
else
    APP_NAME = "LUCAS_Pro";              % Pro 版：名前に Pro を入れる
    MAIN_FILE = "runAlignmentEstimationApp.m";
    SPLASH_FILE = "lucas_pro_splash.png";
end
DEFAULT_PROGRAM_FILES = "C:\Program Files";   % 環境変数 ProgramFiles が無いとき
root = fileparts(fileparts(mfilename('fullpath')));
addpath(root);
APP_VERSION = alignest.appVersion();   % 画面の「バージョン情報…」と同じ値
if ~license('test', 'Compiler') || isempty(which('compiler.build.standaloneApplication'))
    error('alignest:noCompiler', ['MATLAB Compiler が使えません（ライセンスまたはインストールがありません）。' ...
        'MATLAB Compiler の入った PC で実行してください。MATLAB の中で使うだけなら runAlignmentEstimationApp で起動できます。']);
end
outputFolder = options.outputFolder;
if outputFolder == ""
    outputFolder = fullfile(root, "build", "output", computer('arch'), options.edition);
end
mainFile = fullfile(root, MAIN_FILE);
brandingFolder = fullfile(root, "build", "branding");
splashFile = fullfile(brandingFolder, SPLASH_FILE);   % exe を起動して画面が出るまでの画像（既定の MATLAB の画像の代わり）
iconFile = fullfile(brandingFolder, "lucas_icon.png");
if ~isfile(splashFile) || ~isfile(iconFile)
    error('alignest:branding', '起動画面・アイコンの画像がありません：%s（build/branding/_src/make_branding.py で作ります）', ...
        brandingFolder);
end
% 画面はタブごとのファイル（+appui）に分けてある。MATLAB Compiler の一覧・パスの指定は文字ベクトル（の cell 配列）で
% 渡す（fullfile に string を渡すと string になり、string を並べた cell 配列は AdditionalFiles で受け付けられない）
% ヘルプ（help フォルダ）は Pro 版の機能なので、通常版には入れない
additionalFiles = cellstr([fullfile(root, "AlignmentEstimationApp.m"), fullfile(root, "+appui"), ...
    fullfile(root, "+alignest")]);
if options.edition == "pro"
    additionalFiles{end + 1} = char(fullfile(root, "help"));
end
[mainFile, splashFile, iconFile, outputFolder] = convertStringsToChars(mainFile, splashFile, iconFile, outputFolder);
[appName, appVersion] = convertStringsToChars(APP_NAME, APP_VERSION);
fprintf('作成を始めます：%s（数分かかります）\n', outputFolder);
if ispc
    results = compiler.build.standaloneWindowsApplication(mainFile, 'ExecutableName', appName, ...
        'ExecutableVersion', appVersion, 'ExecutableSplashScreen', splashFile, 'ExecutableIcon', iconFile, ...
        'AdditionalFiles', additionalFiles, 'OutputDir', outputFolder, 'Verbose', 'on');
else
    results = compiler.build.standaloneApplication(mainFile, 'ExecutableName', appName, ...
        'ExecutableIcon', iconFile, 'AdditionalFiles', additionalFiles, 'OutputDir', outputFolder, 'Verbose', 'on');
end
fprintf('作成しました：%s\n', strjoin(string(results.Files), newline));
if options.makeInstaller
    installerFolder = char(fullfile(outputFolder, "installer"));
    installArguments = {};
    if ispc
        programFiles = string(getenv("ProgramFiles"));
        if programFiles == ""
            programFiles = DEFAULT_PROGRAM_FILES;
        end
        installArguments = {'DefaultInstallationDir', char(fullfile(programFiles, APP_NAME))};
    end
    compiler.package.installer(results, 'InstallerName', [appName, '_Installer'], 'Version', appVersion, ...
        'ApplicationName', appName, 'RuntimeDelivery', char(options.runtimeDelivery), ...
        'InstallerSplash', splashFile, 'InstallerIcon', iconFile, installArguments{:}, 'OutputDir', installerFolder);
    fprintf('インストーラーを作りました：%s\n', installerFolder);
end
end
