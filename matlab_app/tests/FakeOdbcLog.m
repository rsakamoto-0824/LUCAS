classdef FakeOdbcLog < handle
    %FAKEODBCLOG 自動テストで ODBC の代わりの関数（TestHomeDataSources の fakeOdbc）に渡った接続文字列と SQL を覚える。
    properties
        ConnectionString = ""
        Queries = strings(1, 0)
    end
end
