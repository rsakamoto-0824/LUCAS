function mapping = guessColumnMapping(columnNames)
%GUESSCOLUMNMAPPING ファイルの列名から、標準の項目への対応を推定する。
%   1. 標準の列名（alignest.standardColumns の name。LotId・WaferId・FieldPosX など）と完全に一致する列、2. 大文字・小文字
%   だけ違う列、3. 以前の列名（key。LotID・Wafer・Xmm・markXmm・measX など）と大文字・小文字を除いて一致する列、の順に探す。
%   見つからなければ ""。mapping は計算の中で使う名前（key）をフィールド名、ファイルの列名を値に持つ構造体。
columnNames = string(columnNames);
mapping = struct();
for column = alignest.standardColumns()
    name = string(column.name);
    match = columnNames(columnNames == name);
    if isempty(match)
        match = columnNames(strcmpi(columnNames, name));
    end
    if isempty(match)
        match = columnNames(strcmpi(columnNames, column.key));   % 以前の列名のファイル
    end
    if isempty(match)
        mapping.(column.key) = "";
    else
        mapping.(column.key) = match(1);
    end
end
end
