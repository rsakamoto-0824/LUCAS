function targets = targetsShotGrid(unit, nX, nY)
%TARGETSSHOTGRID すべての Shot に、Shot 内で X 方向 nX 点・Y 方向 nY 点の等間隔の点を置く。
%   targets = alignest.targetsShotGrid(unit, nX, nY)
%   Shot の大きさ（alignest.shotSize。Shot 中心の間隔から求める）を X は nX 個、Y は nY 個の同じ大きさの区画に分け、
%   区画の中心に点を置く（間隔は Shot の幅 / nX・高さ / nY。Shot の縁には置かないので、隣の Shot の点と重ならない。
%   1 点なら Shot 中心）。Shot 中心・shotNo・Scan 方向は unit.shots から取り、Mark 番号は無し（NaN）。
%   点は Shot の順に、Shot の中では上の行（Y が大きい）から左→右の順。名前は "S<shotNo>-<Shot の中の番号>"。
%   targets は alignest.targetTemplate の形。点が MAX_POINTS を超える指定は止める。
arguments
    unit struct
    nX (1, 1) double {mustBeInteger, mustBePositive}
    nY (1, 1) double {mustBeInteger, mustBePositive}
end
MAX_POINTS = 20000;   % 画面の表と推定の時間が長くなりすぎない点の数（alignest.targetGrid と同じ）
shots = unit.shots;
nShots = numel(shots.Xmm);
nPerShot = nX * nY;
if nShots * nPerShot > MAX_POINTS
    error('alignest:targetGrid', '点が多すぎます（%d Shot × %d 点 = %d 点）。点の数を減らしてください（上限 %d 点）。', ...
        nShots, nPerShot, nShots * nPerShot, MAX_POINTS);
end
if nShots == 0
    targets = alignest.targetTemplate(0);
    return
end
if isfield(unit, "shotSizeMm") && all(isfinite(unit.shotSizeMm))
    sizeMm = unit.shotSizeMm;   % 読み込んだときに求めた大きさ（alignest.prepareData）
else
    sizeMm = alignest.shotSize(shots.Xmm, shots.Ymm, unit.marks.markXmm, unit.marks.markYmm);
end
offsetX = ((1:nX) - 0.5) * sizeMm(1) / nX - sizeMm(1) / 2;   % 区画の中心（Shot 中心から）
offsetY = ((1:nY) - 0.5) * sizeMm(2) / nY - sizeMm(2) / 2;
[gridX, gridY] = meshgrid(offsetX, flip(offsetY));   % 上の行（Y が大きい）から
gridX = reshape(gridX.', 1, []);
gridY = reshape(gridY.', 1, []);
targets = alignest.targetTemplate(nShots * nPerShot);
shotIndex = repelem((1:nShots).', nPerShot);
targets.Xmm = reshape(shots.Xmm(shotIndex), [], 1);
targets.Ymm = reshape(shots.Ymm(shotIndex), [], 1);
targets.markXmm = reshape(repmat(gridX, nShots, 1).', [], 1);
targets.markYmm = reshape(repmat(gridY, nShots, 1).', [], 1);
targets.markNo(:) = NaN;
targets.shotNo = reshape(shots.shotNo(shotIndex), [], 1);
targets.direction = reshape(shots.direction(shotIndex), [], 1);
withinShot = repmat((1:nPerShot).', nShots, 1);
targets.name = "S" + string(targets.shotNo) + "-" + string(withinShot);
end
