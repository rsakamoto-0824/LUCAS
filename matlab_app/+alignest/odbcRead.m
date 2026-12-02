function result = odbcRead(connectionString, sql, options)
%ODBCREAD ODBC で DB につなぎ、SQL の結果を列ごとに読む（alignest.databaseQuery が使う。Windows だけ）。
%   result = alignest.odbcRead(connectionString, sql, maxRows=…, timeoutSeconds=…)
%   result = alignest.odbcRead(connectionString, "", testOnly=true)   % つながるかだけを確かめる
%   Windows の .NET（System.Data.Odbc）を使うので、MATLAB 本体（スタンドアローン版は MATLAB Runtime）だけで動き、
%   Database Toolbox は要らない。ODBC ドライバーとデータソース（DSN）は Windows の「ODBC データ ソース」で用意する。
%   result：names（列の名前）・numeric（数の列か）・columns（列ごとの値。数は double・空は NaN、ほかは string・空は ""）・
%   rows（行の数）・truncated（maxRows 行で打ち切った）・product（testOnly のとき DB の名前と版）。
arguments
    connectionString (1, 1) string
    sql (1, 1) string = ""
    options.maxRows (1, 1) double = 200000
    options.timeoutSeconds (1, 1) double = 60
    options.testOnly (1, 1) logical = false
end
% 数として読む .NET の型
NUMERIC_TYPES = ["System.Byte", "System.SByte", "System.Int16", "System.UInt16", "System.Int32", "System.UInt32", ...
    "System.Int64", "System.UInt64", "System.Single", "System.Double", "System.Decimal", "System.Boolean"];
GROW_ROWS = 10000;   % 結果を入れる配列を広げる行の数
if ~ispc
    error('alignest:database', 'ODBC での DB の読み込みは Windows で使えます（Windows の ODBC ドライバーを使うため）。');
end
try
    NET.addAssembly('System.Data');
catch err
    error('alignest:database', '.NET の ODBC（System.Data）を読めません（%s）。', netMessage(err));
end
result = struct("names", strings(1, 0), "numeric", false(1, 0), "columns", {{}}, "rows", 0, "truncated", false, ...
    "product", "");
connection = System.Data.Odbc.OdbcConnection(char(connectionString));
closeConnection = onCleanup(@() closeQuietly(connection));
try
    connection.ConnectionTimeout = int32(max(1, round(options.timeoutSeconds)));
catch
    % ドライバーによっては接続の待ち時間を変えられない（既定の待ち時間で続ける）
end
try
    connection.Open();
catch err
    error('alignest:database', ['DB につなげませんでした（%s）。データソース名（DSN）・接続文字列・ユーザー名・' ...
        'パスワードを確かめてください。'], netMessage(err));
end
if options.testOnly
    try
        result.product = strtrim(string(char(connection.Driver)) + " " + string(char(connection.ServerVersion)));
    catch err
        error('alignest:database', 'DB につながりましたが、応答がありません（%s）。', netMessage(err));
    end
    return
end
command = connection.CreateCommand();
command.CommandText = char(sql);
command.CommandTimeout = int32(max(1, round(options.timeoutSeconds)));
try
    reader = command.ExecuteReader();
catch err
    error('alignest:database', 'SQL を実行できませんでした（%s）。結果の表を返す SQL（SELECT など）にしてください。', ...
        netMessage(err));
end
closeReader = onCleanup(@() closeQuietly(reader));
nColumns = double(reader.FieldCount);
if nColumns == 0
    error('alignest:database', 'SQL の結果に表がありません。結果の表を返す SQL（SELECT など）にしてください。');
end
names = strings(1, nColumns);
numeric = false(1, nColumns);
for k = 1:nColumns
    names(k) = string(char(reader.GetName(k - 1)));
    numeric(k) = any(string(char(reader.GetFieldType(k - 1).FullName)) == NUMERIC_TYPES);
end
columns = cell(1, nColumns);
for k = 1:nColumns
    columns{k} = emptyColumn(numeric(k), GROW_ROWS);
end
maxRows = max(1, round(options.maxRows));
nRows = 0;
while nRows < maxRows && reader.Read()
    nRows = nRows + 1;
    if nRows > numel(columns{1})
        for k = 1:nColumns
            columns{k} = [columns{k}; emptyColumn(numeric(k), GROW_ROWS)];
        end
    end
    for k = 1:nColumns
        if reader.IsDBNull(k - 1)
            continue   % 空：数は NaN、文字は ""（作ったときの値のまま）
        end
        value = reader.GetValue(k - 1);
        if numeric(k)
            columns{k}(nRows) = System.Convert.ToDouble(value);
        else
            columns{k}(nRows) = string(char(value.ToString()));
        end
    end
end
for k = 1:nColumns
    columns{k} = columns{k}(1:nRows);
end
result.names = names;
result.numeric = numeric;
result.columns = columns;
result.rows = nRows;
result.truncated = nRows >= maxRows;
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
    resource.Close();
catch
end
end

function text = netMessage(err)
% .NET の例外の知らせから、MATLAB が足す前置きを除いた短い文
text = string(err.message);
text = regexprep(text, "^Message:\s*", "");
text = strtrim(extractBefore(text + newline, newline));
end
