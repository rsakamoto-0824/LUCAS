function text = odbcConnectionString(connection, password)
%ODBCCONNECTIONSTRING DB の接続（settings.database）から、ODBC の接続文字列を作る（alignest.databaseQuery が使う）。
%   text = alignest.odbcConnectionString(connection, password)
%   connection.connectionString が空でなければそれを使い、空なら「DSN=データソース名」にする。ユーザー名（UID）・
%   パスワード（PWD）は、接続文字列に書いていなければ足す（"" なら足さない。Windows 認証などで要らないとき）。
%   値に ; や { } があるときは { } で囲む（ODBC の書き方。} は }} にする）。
arguments
    connection struct
    password = ""
end
custom = strtrim(string(fieldOrEmpty(connection, "connectionString")));
dsn = strtrim(string(fieldOrEmpty(connection, "dsn")));
if custom == "" && dsn == ""
    error('alignest:database', 'データソース名（DSN）か接続文字列を入れてください（「設定」→「DB の接続…」）。');
end
if custom ~= ""
    text = custom;
else
    text = "DSN=" + quoteValue(dsn);
end
user = strtrim(string(fieldOrEmpty(connection, "user")));
if user ~= "" && ~hasKey(text, "UID")
    text = appendPart(text, "UID=" + quoteValue(user));
end
password = string(password);
if strlength(password) > 0 && ~hasKey(text, "PWD")
    text = appendPart(text, "PWD=" + quoteValue(password));
end
end

function value = fieldOrEmpty(connection, name)
value = "";
if isfield(connection, name)
    value = connection.(name);
end
end

function yes = hasKey(text, key)
% 接続文字列に key=（大文字・小文字は区別しない）があるか
yes = ~isempty(regexpi(text, "(^|;)\s*" + key + "\s*=", 'once'));
end

function text = appendPart(text, part)
if ~endsWith(strtrim(text), ";")
    text = text + ";";
end
text = text + part;
end

function value = quoteValue(value)
% ; { } を含む値は { } で囲む
if contains(value, [";", "{", "}"]) || startsWith(value, " ") || endsWith(value, " ")
    value = "{" + replace(value, "}", "}}") + "}";
end
end
