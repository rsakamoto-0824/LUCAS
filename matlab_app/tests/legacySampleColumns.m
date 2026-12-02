function raw = legacySampleColumns(raw)
%LEGACYSAMPLECOLUMNS 自動テスト用：標準の入力テーブルの列名（LotId・WaferId・FieldPosX など。alignest.standardColumns の name）を、
%   以前の列名（LotID・Wafer・Xmm など。key）に直す。サンプルの表を以前の列名で扱うテスト（列の中身を書き換えるテスト）が使う。
%   以前の列名のファイルもそのまま読めること（alignest.guessColumnMapping）を、このテストで確かめることにもなる。
columns = alignest.standardColumns();
names = string(raw.Properties.VariableNames);
for column = columns
    position = find(names == string(column.name), 1);
    if ~isempty(position)
        names(position) = string(column.key);
    end
end
raw.Properties.VariableNames = cellstr(names);
end
