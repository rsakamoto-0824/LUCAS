function names = columnDisplayName(keys)
%COLUMNDISPLAYNAME 計算の中で使う列の名前（Xmm・markXmm・measX など。alignest.standardColumns の key）を、画面に出す標準の
%   列名（FieldPosX・TargetPosX・MeasX など）にする。標準の項目に無い名前はそのまま返す。
%   names = alignest.columnDisplayName(keys)
keys = string(keys);
columns = alignest.standardColumns();
[found, position] = ismember(keys, string({columns.key}));
names = keys;
standardNames = string({columns.name});
names(found) = standardNames(position(found));
end
