function [raw, info] = databaseQuery(connection, password, sql, options)
%DATABASEQUERY DB に ODBC でつなぎ、SQL（結果の表を返すもの）を実行して、結果を表にする（「1. データ読込」の入力
%   「DB（SQL）」。Pro 版）。
%   [raw, info] = alignest.databaseQuery(connection, password, sql)
%   [~, info] = alignest.databaseQuery(connection, password, "", testOnly=true)   % つながるかだけを確かめる
%   connection：settings.database（dsn・connectionString・user・maxRows・timeoutSeconds）。接続文字列は
%   alignest.odbcConnectionString（DSN か接続文字列に、ユーザー名・パスワードを足す）。
%   password：パスワード（"" なら送らない。Windows 認証などで要らないとき）。この関数はパスワードを保存・表示しない。
%   DB は読むだけ：結果の表を返す SQL（SELECT・WITH で始まる1つの文）だけを実行する（書き換える SQL は実行前に止める。
%   読むだけの権限のユーザーで使う）。結果は maxRows 行まで（超える分は読まない）。
%   reader：ODBC で読む関数（既定は alignest.odbcRead。Windows だけ）。自動テストで差し替える。
%   raw：結果の表（列の名前は SQL の列の名前。数の列は double（空は NaN）、ほかの列は string（空は ""））。
%   info：rows（行の数）・columns（列の数）・truncated（maxRows 行で打ち切った）・seconds（かかった時間 [秒]）・
%   product（testOnly のとき DB の名前）。
arguments
    connection struct
    password = ""
    sql (1, 1) string = ""
    options.testOnly (1, 1) logical = false
    options.reader (1, 1) function_handle = @alignest.odbcRead
end
started = tic;
connection = fillConnection(connection);
if ~options.testOnly
    checkReadOnlySql(sql);
end
connectionString = alignest.odbcConnectionString(connection, password);
result = options.reader(connectionString, sql, maxRows=connection.maxRows, timeoutSeconds=connection.timeoutSeconds, ...
    testOnly=options.testOnly);
info = struct("rows", 0, "columns", 0, "truncated", false, "seconds", 0, "product", "");
if options.testOnly
    raw = table();
    info.product = string(result.product);
    info.seconds = toc(started);
    return
end
names = string(result.names);
names(names == "") = "Column" + find(names == "");
names = matlab.lang.makeValidName(names);
names = matlab.lang.makeUniqueStrings(names);
raw = table(result.columns{:}, 'VariableNames', cellstr(names));
info = struct("rows", result.rows, "columns", numel(names), "truncated", logical(result.truncated), ...
    "seconds", toc(started), "product", "");
end

function connection = fillConnection(connection)
% 足りない項目は初期値（alignest.defaultSettings の database）。文字は前後の空白を除く
defaults = alignest.defaultSettings().database;
for name = string(fieldnames(defaults)).'
    if ~isfield(connection, name)
        connection.(name) = defaults.(name);
    end
end
for name = ["dsn", "connectionString", "user"]
    connection.(name) = strtrim(string(connection.(name)));
end
end

function checkReadOnlySql(sql)
% 読むだけの SQL か：先頭（コメントを除く）が SELECT・WITH の1つの文だけ。書き換える SQL は実行しない
text = strtrim(sql);
if strlength(text) == 0
    error('alignest:database', 'SQL を入れてください。');
end
text = regexprep(text, '/\*.*?\*/', ' ');              % /* … */ のコメント
text = regexprep(text, '--[^\n]*', ' ');               % -- の行のコメント
text = strtrim(regexprep(text, ';\s*$', ''));          % 最後の ; は1つまでよい
first = lower(string(regexp(text, '^\w+', 'match', 'once')));
if ~any(first == ["select", "with"]) || contains(text, ";")
    error('alignest:database', ['DB は読むだけです。結果の表を返す SQL（SELECT・WITH で始まる1つの文）にしてください' ...
        '（書き換える SQL は実行しません）。']);
end
end
