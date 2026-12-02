function columns = standardColumns(coordinateMode, valueColumn)
%STANDARDCOLUMNS アライメント計測テーブルの標準の項目（項目名・順序・意味）。
%   標準の列の並び：LotId, WaferId, Operation, EqpId, DateTime, ShotNo, FieldPosX, FieldPosY, FieldPosRadius, Direction,
%   MarkNo, TargetPosX, TargetPosY, MeasX, MeasY, StsX, StsY。columns(k).name が列名、columns(k).key が計算の中で使う名前
%   （列の対応 mapping のフィールド名。以前の列名 Wafer・shotNo・Xmm・markXmm・measX などと同じ）。
%   columns = alignest.standardColumns()                              % Shot 中心＋Shot 内の位置、X・Y 成分
%   columns = alignest.standardColumns(coordinateMode, valueColumn)   % 座標の定義・推定する値に合わせる
%   required が true の項目は必ず対応づける。false の項目は無くても動く（無いときの扱いは note）。
%   coordinateMode = "absolute"（Wafer 上の絶対座標だけ）なら、FieldPosX・FieldPosY は点の座標で、TargetPosX・TargetPosY は任意。
%   valueColumn が空でない（1つの列を1変数として推定する）なら、MeasX・MeasY・StsX・StsY は使わない（任意）。
arguments
    coordinateMode (1, 1) string {mustBeMember(coordinateMode, ["shotMark", "absolute"])} = "shotMark"
    valueColumn (1, 1) string = ""
end
% 標準の項目（画面・ファイルの列名。この順に並べる）と、計算の中で使う名前（key。設定・保存した列の対応もこの名前）。
% 以前の列名（aliases。key と同じ）のファイルもそのまま読める（alignest.guessColumnMapping）
names = ["LotId", "WaferId", "Operation", "EqpId", "DateTime", "ShotNo", "FieldPosX", "FieldPosY", "FieldPosRadius", ...
    "Direction", "MarkNo", "TargetPosX", "TargetPosY", "MeasX", "MeasY", "StsX", "StsY"];
keys = ["LotID", "Wafer", "Operation", "EqpId", "DateTime", "shotNo", "Xmm", "Ymm", "Radius", "Direction", "markNo", ...
    "markXmm", "markYmm", "measX", "measY", "StsX", "StsY"];
meanings = ["ロットID", "ウェハを識別するID", "工程名", "装置ID", "測定日時", "ウェハ上のショット番号", ...
    "ショット中心のX座標 [mm]", "ショット中心のY座標 [mm]", "ショット中心の半径位置 [mm]", "Scan方向の区分（1 または 2）", ...
    "ショット内のマーク番号", "ショット中心から見たマークX座標 [mm]", "ショット中心から見たマークY座標 [mm]", ...
    "マークのX方向測定値 [nm]", "マークのY方向測定値 [nm]", "X測定値のステータス（0 = 有効）", ...
    "Y測定値のステータス（0 = 有効）"];
required = [false, false, false, false, false, false, true, true, false, false, false, true, true, true, true, false, false];
notes = ["無ければ空。ロットが違えば別の計測として扱う（WaferId がロットごとに同じでも分かれる）", ...
    "無ければ全行を1枚とみなす", "無ければ空。工程が違えば別の計測として扱う", "無ければ空。装置が違えば別の計測として扱う", ...
    "無ければ空。同じ Wafer でも日時が違えば別の計測として扱う", ...
    "無ければ座標から番号を付ける（上の行から左→右）", "", "", "あれば FieldPosX・FieldPosY から計算した値と合うか確かめる", ...
    "無ければ「Scan 方向の付与」の規則で付ける（規則が「なし」なら使わない）", "無ければマーク座標から番号を付ける", ...
    "", "", "", "", "無ければ MeasX が空でない値を有効とする", "無ければ MeasY が空でない値を有効とする"];
columns = struct("name", cellstr(names), "key", cellstr(keys), "meaning", cellstr(meanings), ...
    "required", num2cell(required), "note", cellstr(notes));
if coordinateMode == "absolute"
    columns(keys == "Xmm").meaning = 'マークのX座標（Wafer 上の絶対座標）[mm]';
    columns(keys == "Ymm").meaning = 'マークのY座標（Wafer 上の絶対座標）[mm]';
    columns(keys == "Radius").meaning = 'マークの半径位置 [mm]';
    [columns(ismember(keys, ["markXmm", "markYmm"])).required] = deal(false);
    columns(keys == "markXmm").note = '無ければ Shot 内の位置は使わない（ShotNo があれば Shot の点の平均を Shot 中心にする）';
    columns(keys == "markYmm").note = '無ければ Shot 内の位置は使わない';
end
if valueColumn ~= ""
    [columns(ismember(keys, ["measX", "measY"])).required] = deal(false);
    [columns(ismember(keys, ["measX", "measY", "StsX", "StsY"])).note] = deal(char("使わない（推定する値は「" + ...
        valueColumn + "」の列）"));
end
end
