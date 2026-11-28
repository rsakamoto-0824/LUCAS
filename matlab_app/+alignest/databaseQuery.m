function [raw, info] = databaseQuery(connection, password, sql, options)
%DATABASEQUERY DB に JDBC でつなぎ、SQL（結果の表を返すもの）を実行して、結果を表にする（「1. データ読込」の入力
%   「DB（SQL）」。Pro 版）。
%   [raw, info] = alignest.databaseQuery(connection, password, sql)
%   [~, info] = alignest.databaseQuery(connection, password, "", testOnly=true)   % つながるかだけを確かめる
%   connection：settings.database（driverPath・driverClass・url・user・maxRows・timeoutSeconds）。
%   password：パスワード（"" なら送らない。Windows 認証などで要らないとき）。この関数はパスワードを保存・表示しない。
%   DB は読むだけ：接続を読み取り専用にし、結果の表を返す SQL（SELECT など）だけを実行する（書き換える SQL は
%   ドライバーが止める。読むだけの権限のユーザーで使う）。結果は maxRows 行まで（超える分は読まない）。
%   raw：結果の表（列の名前は SQL の列の名前。数の列は double（空は NaN）、ほかの列は string（空は ""））。
%   info：rows（行の数）・columns（列の数）・truncated（maxRows 行で打ち切った）・seconds（かかった時間 [秒]）・
%   product（testOnly のとき DB の製品名）。
arguments
    connection struct
    password = ""
    sql (1, 1) string = ""
    options.testOnly (1, 1) logical = false
end
% 数として読む JDBC の型（java.sql.Types：BIT・TINYINT・SMALLINT・INTEGER・BIGINT・FLOAT・REAL・DOUBLE・NUMERIC・
% DECIMAL・BOOLEAN）
NUMERIC_TYPES = [-7, -6, 5, 4, -5, 6, 7, 8, 2, 3, 16];
GROW_ROWS = 10000;          % 結果を入れる配列を広げる行の数
started = tic;
connection = fillConnection(connection);
if connection.url == ""
    error('alignest:database', '接続 URL を入れてください（「設定」→「DB の接続…」）。');
end
if ~options.testOnly && strlength(strtrim(sql)) == 0
    error('alignest:database', 'SQL を入れてください。');
end
driver = alignest.databaseDriver(connection.driverPath, connection.driverClass);
properties = java.util.Properties();
if connection.user ~= ""
    properties.setProperty('user', char(connection.user));
end
if strlength(string(password)) > 0
    properties.setProperty('password', char(password));
end
try
    conn = driver.connect(char(connection.url), properties);
catch err
    error('alignest:database', 'DB につなげませんでした（%s）。URL・ユーザー名・パスワードを確かめてください。', ...
        javaMessage(err));
end
if isempty(conn)
    error('alignest:database', '接続 URL がドライバー「%s」の形ではありません（例：jdbc:sqlserver://…）。', ...
        connection.driverClass);
end
closeConnection = onCleanup(@() closeQuietly(conn));
try
    conn.setReadOnly(true);   % 読むだけ（ドライバーによっては書き換えも止める）
catch
end
info = struct("rows", 0, "columns", 0, "truncated", false, "seconds", 0, "product", "");
if options.testOnly
    try
        valid = conn.isValid(max(1, round(connection.timeoutSeconds)));
    catch
        valid = true;   % 古いドライバーは isValid を持たない（下の DB の名前で確かめる）
    end
    try
        info.product = string(conn.getMetaData().getDatabaseProductName());
    catch err
        error('alignest:database', 'DB につながりましたが、応答がありません（%s）。', javaMessage(err));
    end
    if ~valid
        error('alignest:database', 'DB につながりましたが、応答がありません。');
    end
    raw = table();
    info.seconds = toc(started);
    return
end
statement = conn.createStatement();
closeStatement = onCleanup(@() closeQuietly(statement));
statement.setQueryTimeout(max(1, round(connection.timeoutSeconds)));
statement.setMaxRows(max(1, round(connection.maxRows)));
try
    result = statement.executeQuery(char(sql));
catch err
    error('alignest:database', 'SQL を実行できませんでした（%s）。結果の表を返す SQL（SELECT など）にしてください。', ...
        javaMessage(err));
end
closeResult = onCleanup(@() closeQuietly(result));
meta = result.getMetaData();
nColumns = double(meta.getColumnCount());
names = strings(1, nColumns);
numeric = false(1, nColumns);
for k = 1:nColumns
    names(k) = string(meta.getColumnLabel(k));
    numeric(k) = ismember(double(meta.getColumnType(k)), NUMERIC_TYPES);
end
columns = cell(1, nColumns);
for k = 1:nColumns
    columns{k} = emptyColumn(numeric(k), GROW_ROWS);
end
nRows = 0;
while result.next()
    nRows = nRows + 1;
    if nRows > numel(columns{1})
        for k = 1:nColumns
            columns{k} = [columns{k}; emptyColumn(numeric(k), GROW_ROWS)];
        end
    end
    for k = 1:nColumns
        if numeric(k)
            value = result.getDouble(k);
            if result.wasNull()
                value = NaN;
            end
            columns{k}(nRows) = value;
        else
            value = result.getString(k);
            if ~isempty(value)
                columns{k}(nRows) = string(value);
            end
        end
    end
end
for k = 1:nColumns
    columns{k} = columns{k}(1:nRows);
end
names(names == "") = "Column" + find(names == "");
names = matlab.lang.makeUniqueStrings(names);
raw = table(columns{:}, 'VariableNames', cellstr(names));
info = struct("rows", nRows, "columns", nColumns, "truncated", nRows >= connection.maxRows, "seconds", toc(started), ...
    "product", "");
end

function connection = fillConnection(connection)
% 足りない項目は初期値（alignest.defaultSettings の database）。文字は前後の空白を除く
defaults = alignest.defaultSettings().database;
for name = string(fieldnames(defaults)).'
    if ~isfield(connection, name)
        connection.(name) = defaults.(name);
    end
end
for name = ["driverPath", "driverClass", "url", "user"]
    connection.(name) = strtrim(string(connection.(name)));
end
end

function column = emptyColumn(isNumeric, nRows)
if isNumeric
    column = nan(nRows, 1);
else
    column = repmat("", nRows, 1);
end
end

function closeQuietly(resource)
% 閉じられなくても止めない（閉じる前に DB 側で切れたときなど）
try
    resource.close();
catch
end
end

function text = javaMessage(err)
% Java の例外の知らせから、MATLAB が足す前置きを除いた短い文
text = string(err.message);
text = regexprep(text, "^Java exception occurred:\s*", "");
text = strtrim(extractBefore(text + newline, newline));
end
