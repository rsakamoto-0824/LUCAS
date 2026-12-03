function values = krigingVariogram(variogramName, params, distance, includeNugget)
%KRIGINGVARIOGRAM バリオグラムのモデル（PyKrige 1.7.3 の variogram_models.py と同じ式・同じ計算の順番。params の最後がナゲット）。
%   linear      : γ(d) = slope·d + nugget
%   power       : γ(d) = scale·d^exponent + nugget（0 < exponent < 2）
%   gaussian    : γ(d) = psill·(1 − exp(−d² / (range·4/7)²)) + nugget
%   exponential : γ(d) = psill·(1 − exp(−d / (range/3))) + nugget
%   spherical   : γ(d) = psill·(3d/(2·range) − d³/(2·range³)) + nugget（d ≤ range）、psill + nugget（d > range）
%                 球形モデルは説明変数が3次元までなら正定値が保証される
%   psill は sill − nugget（部分シル）。includeNugget = false ならナゲットを足さない（0 を足す）。
if nargin < 4
    includeNugget = true;
end
nugget = 0;
if includeNugget
    nugget = params(end);
end
switch variogramName
    case "linear"
        values = params(1) * distance + nugget;
    case "power"
        values = params(1) * distance .^ params(2) + nugget;
    case "gaussian"
        values = params(1) * (1 - exp(-(distance .^ 2) / (params(2) * 4 / 7) ^ 2)) + nugget;
    case "exponential"
        values = params(1) * (1 - exp(-distance / (params(2) / 3))) + nugget;
    case "spherical"
        range = params(2);
        values = zeros(size(distance)) + (params(1) + nugget);   % range より遠い点（頭打ち）
        inside = distance <= range;
        near = distance(inside);
        values(inside) = params(1) * ((3 * near) / (2 * range) - (near .^ 3) / (2 * range ^ 3)) + nugget;
    otherwise
        error('alignest:variogram', 'バリオグラムは linear・gaussian・power・exponential・spherical のいずれかです: %s', ...
            variogramName);
end
end
