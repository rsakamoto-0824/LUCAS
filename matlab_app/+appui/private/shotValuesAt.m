function [dx, dy] = shotValuesAt(points, values, shots, local)
% 点の値（点の数 × 2 [nm]）を Shot ごとに内挿して、Shot 内の位置 local [mm] の値にする（Shot の数 × 位置の数の dx・dy）。
% 点の外は最も近い点の値。同じ位置の点は平均、3点以上で面を決められない Shot は NaN（グリッドを描かない）
[dx, dy] = deal(nan(height(shots), size(local, 1)));
for s = 1:height(shots)
    rows = points.shotNo == shots.shotNo(s) & all(isfinite(values), 2);
    [positions, ~, index] = unique([points.localX(rows), points.localY(rows)], 'rows');
    if size(positions, 1) < 3 || rank(positions - mean(positions, 1)) < 2
        continue
    end
    interpolantX = scatteredInterpolant(positions, accumarray(index, values(rows, 1), [], @mean), 'linear', 'nearest');
    interpolantY = scatteredInterpolant(positions, accumarray(index, values(rows, 2), [], @mean), 'linear', 'nearest');
    dx(s, :) = reshape(interpolantX(local), 1, []);
    dy(s, :) = reshape(interpolantY(local), 1, []);
end
end
