function driver = databaseDriver(driverPath, driverClass)
%DATABASEDRIVER JDBC ドライバー（java.sql.Driver）を作る（alignest.databaseQuery が使う）。
%   driver = alignest.databaseDriver(driverPath, driverClass)
%   driverPath：ドライバーの jar ファイルのパス（"" なら、MATLAB の Java のクラスパスにあるドライバーを使う）。
%   driverClass：ドライバーのクラス名（例：com.microsoft.sqlserver.jdbc.SQLServerDriver）。
%   jar は MATLAB の動的な Java のクラスパスに足して読む（javaaddpath。MATLAB は自前のクラスローダーで読んだクラスの
%   物を扱えないため）。同じ jar とクラスは作ったものを使い回す。
arguments
    driverPath (1, 1) string
    driverClass (1, 1) string
end
persistent cache
if isempty(cache)
    cache = containers.Map('KeyType', 'char', 'ValueType', 'any');
end
driverClass = strtrim(driverClass);
driverPath = strtrim(driverPath);
if driverClass == ""
    error('alignest:database', 'ドライバーのクラス名を入れてください（「設定」→「DB の接続…」）。');
end
key = char(driverPath + "|" + driverClass);
if isKey(cache, key)
    driver = cache(key);
    return
end
try
    if driverPath ~= ""
        if ~isfile(driverPath)
            error('alignest:database', 'ドライバーの jar ファイルが見つかりません：%s', driverPath);
        end
        if ~any(strcmp(javaclasspath('-dynamic'), char(driverPath)))
            javaaddpath(char(driverPath));
        end
    end
    driver = javaObject(char(driverClass));
catch err
    if err.identifier == "alignest:database"
        rethrow(err);
    end
    error('alignest:database', ['ドライバーのクラス「%s」を読めません。jar ファイルとクラス名を確かめてください' ...
        '（%s）。'], driverClass, javaMessage(err));
end
if ~isa(driver, 'java.sql.Driver')
    error('alignest:database', '「%s」は JDBC のドライバーではありません。', driverClass);
end
cache(key) = driver;
end

function text = javaMessage(err)
% Java の例外の知らせから、MATLAB が足す前置きを除いた短い文
text = string(err.message);
text = regexprep(text, "^Java exception occurred:\s*", "");
text = strtrim(extractBefore(text + newline, newline));
end
