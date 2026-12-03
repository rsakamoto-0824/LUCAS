function [params, info] = krigingFitVariogram(variogramName, lags, semivariance)
%KRIGINGFITVARIOGRAM 経験バリオグラムにモデルを当てはめる（PyKrige 1.7.3 の _calculate_variogram_model と同じ）。
%   初期値と上下限は PyKrige と同じ（s は経験バリオグラム、h は区間の距離）：
%     linear      : [ (max s − min s)/(max h − min h), min s ]、        下限 [0, 0]、       上限 [∞, max s]
%     power       : [ (max s − min s)/(max h − min h), 1.1, min s ]、   下限 [0, 0.001, 0]、上限 [∞, 1.999, max s]
%     そのほか    : [ max s − min s, 0.25·max h, min s ]、             下限 [0, 0, 0]、    上限 [10·max s, max h, max s]
%   最小化する値は ½ Σ ρ(f_i²)、ρ(z) = 2(√(1+z) − 1)、f_i = モデル − 経験値（重みなし。weight=False）。
%   解き方は SciPy の least_squares（信頼領域反射法、soft_l1）を移した alignest.optim.leastSquaresTrf で、
%   PyKrige と同じ1つの初期値から解く（以前の版は初期値を複数試して損失の最も小さい解を選んでいたが、
%   PyKrige と別の局所解を選ぶことがあったのでやめた）。
%   info.cost：損失（SciPy と同じ ½ Σ ρ）、info.status・nfev：止まった理由と残差を求めた回数、
%   info.guarded：経験バリオグラムが縮退していて（区間が1つ・値がすべて 0）PyKrige では当てはめられない
%   ため、初期値・上下限を補って解いたとき true（PyKrige と同じ結果にはならない）。
variogramName = string(variogramName);
lags = lags(:);
semivariance = semivariance(:);
DEGENERATE_SCALE = 1e-12;   % 区間の幅・経験バリオグラムの最大値が 0 のときに使う小さな値（0 で割らないため）
semivarianceMin = min(semivariance);
semivarianceMax = max(semivariance);
lagSpan = max(lags) - min(lags);
guarded = ~(lagSpan > 0) || ~(semivarianceMax > 0);
if guarded
    lagSpan = max(lagSpan, DEGENERATE_SCALE);
    semivarianceMax = max(semivarianceMax, DEGENERATE_SCALE);
end
switch variogramName
    case "linear"
        start = [(semivarianceMax - semivarianceMin) / lagSpan; semivarianceMin];
        lower = [0; 0];
        upper = [Inf; semivarianceMax];
    case "power"
        start = [(semivarianceMax - semivarianceMin) / lagSpan; 1.1; semivarianceMin];
        lower = [0; 0.001; 0];
        upper = [Inf; 1.999; semivarianceMax];
    case {"gaussian", "exponential", "spherical"}
        start = [semivarianceMax - semivarianceMin; 0.25 * max(lags); semivarianceMin];
        lower = [0; 0; 0];
        upper = [10 * semivarianceMax; max(max(lags), DEGENERATE_SCALE); semivarianceMax];
    otherwise
        error('alignest:variogram', 'バリオグラムは linear・gaussian・power・exponential・spherical のいずれかです: %s', ...
            variogramName);
end
start = min(max(start, lower), upper);   % 縮退していなければ PyKrige の初期値はもともと範囲の中
residual = @(p) alignest.models.krigingVariogram(variogramName, p, lags) - semivariance;
[params, info] = alignest.optim.leastSquaresTrf(residual, start, lower, upper, loss="soft_l1");
info.guarded = guarded;
end
