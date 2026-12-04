function outer = outerMarks(unit)
%OUTERMARKS 最外周の Mark（論理ベクトル。unit.marks の行の数）。
%   outer = alignest.outerMarks(unit)
%   最外周の Shot（alignest.outerShots：上下左右の隣のどれかに Shot が無い Shot）の Mark のうち、隣の Shot が無い側の
%   端にある Mark（左に隣が無ければ Shot の中で Shot 内の X が最も小さい Mark、右なら最も大きい Mark、上なら Shot 内の
%   Y が最も大きい Mark、下なら最も小さい Mark）。Wafer の外側を向いた Mark だけを選び、内側を向いた Mark は入れない
%   （最外周の Shot の Mark すべては「最外周の Shot をすべて必ず計測する」）。Mark 単位の計画の「最外周の Mark を
%   すべて必ず計測する」（設定 sampling.requireOuterMarks。alignest.markPlanFixedMarks）で使う。
EDGE_TOLERANCE_MM = 1e-3;   % Shot 内の座標が端の値とみなす差 [mm]（座標の書き方の揺れ）
% 隣の向き（行は上から数えるので、行 − 1 が上）と、その向きの端の Mark の選び方（Shot 内の座標の列と、最大か最小か）
NEIGHBORS = [-1, 0; 1, 0; 0, -1; 0, 1];
EDGE_AXIS = ["markYmm", "markYmm", "markXmm", "markXmm"];   % 上・下・左・右
EDGE_IS_MAX = [true, false, false, true];
shots = unit.shots;
marks = unit.marks;
outer = false(numel(marks.x), 1);
position = [shots.row(:), shots.column(:)];
for k = 1:size(NEIGHBORS, 1)
    open = ~ismember(position + NEIGHBORS(k, :), position, 'rows');   % この向きに隣の Shot が無い Shot
    for s = find(open).'
        inShot = find(marks.shotIndex == s);
        if isempty(inShot)
            continue
        end
        values = marks.(EDGE_AXIS(k))(inShot);
        if EDGE_IS_MAX(k)
            edge = max(values);
        else
            edge = min(values);
        end
        outer(inShot(abs(values - edge) <= EDGE_TOLERANCE_MM)) = true;
    end
end
end
