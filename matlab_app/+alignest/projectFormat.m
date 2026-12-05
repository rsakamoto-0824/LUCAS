function value = projectFormat(item)
%PROJECTFORMAT 評価プロジェクトのファイル（alignest.saveProject）の目印と版（Issue #15）。
%   name = alignest.projectFormat()            目印の名前（"LUCAS 評価プロジェクト"）
%   version = alignest.projectFormat("version")  版の番号（中身の形を変えたら増やす。新しい版のファイルは古いアプリで開かない）
arguments
    item (1, 1) string = "name"
end
FORMAT_NAME = "LUCAS 評価プロジェクト";
FORMAT_VERSION = 1;
if item == "version"
    value = FORMAT_VERSION;
else
    value = FORMAT_NAME;
end
end
