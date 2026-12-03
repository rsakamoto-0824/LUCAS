function layout = targetCorrectionLayout(unit, targetTable)
%TARGETCORRECTIONLAYOUT 「5. 未知の座標の推定」の補正に使う点の並び（Wafer の Mark と、未知の座標の点）。
%   layout = alignest.targetCorrectionLayout(unit, targetTable)
%   targetTable：alignest.predictTargets の result.table（Wafer の外の点 outsideWafer は除く）。
%   未知の座標の点の Shot：点を含む Shot（targetTable.shotIndex）。Shot 内の座標は点 − その Shot の中心。どの Shot にも
%   入らない点は、点そのものを Shot 中心とする1点だけの Shot として扱う。
%   layout.points：alignest.overlayDesign に渡す構造体（Xmm・Ymm・markXmm・markYmm・shotIndex。Mark → 未知の座標の順）、
%   layout.targets：使った未知の座標の点（Wafer の外を除いた表）、layout.nMarks：Mark の数、layout.located：未知の座標の
%   点が Shot に入るか、layout.shotNo：点ごとの Shot 番号（Shot に入らない点は NaN）、layout.names：点の名前（Mark は ""）、
%   layout.xy：点の Wafer 上の座標 [mm]。alignest.targetOverlayCorrection・alignest.targetCorrectionVif が使う。
marks = unit.marks;
shots = unit.shots;
nMarks = numel(marks.x);
targets = targetTable;
if any(string(targets.Properties.VariableNames) == "outsideWafer")
    targets = targets(~targets.outsideWafer, :);   % Wafer の外の点は推定していない
end
nTargets = height(targets);
located = targets.shotIndex > 0;
centerX = targets.x;
centerY = targets.y;
centerX(located) = shots.Xmm(targets.shotIndex(located));
centerY(located) = shots.Ymm(targets.shotIndex(located));
targetShot = targets.shotIndex;
targetShot(~located) = numel(shots.Xmm) + (1:nnz(~located));   % どの Shot にも入らない点は1点だけの Shot
layout.points = struct("Xmm", [marks.Xmm(:); centerX], "Ymm", [marks.Ymm(:); centerY], ...
    "markXmm", [marks.markXmm(:); targets.x - centerX], "markYmm", [marks.markYmm(:); targets.y - centerY], ...
    "shotIndex", [marks.shotIndex(:); targetShot]);
shotNo = [shots.shotNo(max(marks.shotIndex(:), 1)); nan(nTargets, 1)];
shotNo([marks.shotIndex(:) < 1; false(nTargets, 1)]) = NaN;
shotNo(nMarks + find(located)) = shots.shotNo(targets.shotIndex(located));
layout.targets = targets;
layout.nMarks = nMarks;
layout.located = located;
layout.shotNo = shotNo;
layout.names = [repmat("", nMarks, 1); targets.name];
layout.xy = [marks.x(:), marks.y(:); targets.x, targets.y];
end
