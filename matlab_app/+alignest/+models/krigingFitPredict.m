function result = krigingFitPredict(model, y, options)
%KRIGINGFITPREDICT バリオグラムを当てはめ、Kriging で評価点を推定する（前計算は krigingSetup。PyKrige 1.7.3 と同じ計算）。
%   経験バリオグラムは計測値そのもの（通常・Universal とも）から求め、krigingFitVariogram で当てはめる。
%   連立方程式も PyKrige と同じ形で作る（a は n + ドリフトの数 + 1 の正方行列）：
%       a = [ −γ(d_ij)（対角は 0）, ドリフト（Universal は各座標）, 1 ;  ドリフトᵀ, 0, 0 ;  1ᵀ, 0, 0 ]
%       b = [ −γ(d_i0), 評価点のドリフト, 1 ]、重み = a⁻¹ b、推定値 = Σ 重み_i · y_i
%   γ はナゲットを含む。評価点が学習点と重なるとき（距離 ≤ 1e-10）、exactValues = true（PyKrige の既定）なら
%   b の −γ を 0 にして計測値をそのまま返し、false ならナゲットを測定誤差とみなして平滑化する。
%   a⁻¹ は PyKrige の既定（pseudo_inv=False）と同じく通常の逆行列。options.pseudoInv = true なら PyKrige の
%   pseudo_inv=True と同じ擬似逆行列（特異値の打ち切りは max(行, 列)·eps·最大特異値。scipy.linalg.pinv の既定）。
%
%   数値の安定化（LUCAS 独自。PyKrige には無い）：a の逆条件数が STABILIZE_RCOND より小さいとき
%   （ナゲットが 0 に近い Gaussian など。倍精度で 6 桁ほどしか残らず、PyKrige でも推定値が大きく崩れる）、
%   ナゲットに a の中の γ の最大値の JITTER_RELATIVE 倍を足して解き直す（以前の版と同じ大きさ）。
%   このとき result.stabilized = true、result.jitter に足した値を返す（PyKrige の結果とは違う）。
%   options.stabilize = false なら安定化しない（PyKrige とそのまま比べるとき）。
%   それでも逆行列が有限にならないときは擬似逆行列に切り替える（result.solver = "pinv"）。
%
%   有効自由度（result.edf）は LUCAS 独自の値で、学習点を exactValues = false で推定する平滑化行列のトレース。
%   options.fixedParams を与えるとバリオグラムを当てはめずにその値を使う（PyKrige の variogram_parameters と同じ
%   順番：linear [slope, nugget]、power [scale, exponent, nugget]、そのほか [psill, range, nugget]）。
arguments
    model struct
    y (:, 1) double
    options.fixedParams double = []
    options.returnSmoother (1, 1) logical = false
    options.exactValues (1, 1) logical = true
    options.pseudoInv (1, 1) logical = false
    options.stabilize (1, 1) logical = true
end
STABILIZE_RCOND = 1e-10;     % これより逆条件数が小さい連立方程式は安定化する
JITTER_RELATIVE = 1e-6;      % 安定化でナゲットに足す値（γ の最大値に対する割合）
n = model.n;
[lags, semivariance] = alignest.models.krigingEmpiricalVariogram(model, y);
fit = struct("cost", NaN, "status", NaN, "nfev", 0, "njev", 0, "optimality", NaN, "guarded", false);
if isempty(options.fixedParams)
    [params, fit] = alignest.models.krigingFitVariogram(model.variogramName, lags, semivariance);
else
    params = options.fixedParams(:);
end
solveParams = params;
[a, gammaMax] = systemMatrix(model, solveParams);
conditionReciprocal = rcond(a);
jitter = 0;
if options.stabilize && ~options.pseudoInv && ~(conditionReciprocal >= STABILIZE_RCOND)
    jitter = JITTER_RELATIVE * max(gammaMax, eps);
    solveParams(end) = solveParams(end) + jitter;
    a = systemMatrix(model, solveParams);
end
[inverse, solver] = invertSystem(a, options.pseudoInv);
variogram = @(distance) alignest.models.krigingVariogram(model.variogramName, solveParams, distance);
% 評価点の右辺（列が評価点）
gammaTest = variogram(model.distanceTest);
if options.exactValues
    gammaTest(model.coincident) = 0;
end
weightsTest = inverse * [-gammaTest.'; model.driftTest.'; ones(1, size(gammaTest, 1))];
result.prediction = sum(weightsTest(1:n, :) .* y, 1).';
% 学習点の平滑化行列（exactValues = false：自分自身との γ はナゲット）。有効自由度・Backfitting で使う。
gammaSelf = variogram(model.distance);
gammaSelf(1:n + 1:end) = solveParams(end);
weightsTrain = inverse * [-gammaSelf; model.drift.'; ones(1, n)];
smoother = weightsTrain(1:n, :).';
result.edf = trace(smoother);
result.params = params;
result.nugget = params(end);
result.lags = lags;
result.semivariance = semivariance;
result.fit = fit;
result.solver = solver;
result.conditionReciprocal = conditionReciprocal;
result.stabilized = jitter > 0 || (solver == "pinv" && ~options.pseudoInv);
result.jitter = jitter;
if options.returnSmoother
    result.smoother = smoother;
    result.predictionMatrix = weightsTest(1:n, :).';
end
end

function [a, gammaMax] = systemMatrix(model, params)
% PyKrige の _get_kriging_matrix と同じ並び（学習点、ドリフト、不偏の条件）
n = model.n;
nDrift = size(model.drift, 2);
gammaTrain = alignest.models.krigingVariogram(model.variogramName, params, model.distance);
gammaTrain(1:n + 1:end) = 0;   % np.fill_diagonal(a, 0.0)
gammaMax = max(gammaTrain(:));
a = zeros(n + nDrift + 1);
a(1:n, 1:n) = -gammaTrain;
a(1:n, n + (1:nDrift)) = model.drift;
a(n + (1:nDrift), 1:n) = model.drift.';
a(1:n, end) = 1;
a(end, 1:n) = 1;
end

function [inverse, solver] = invertSystem(a, pseudoInv)
% PyKrige の既定は scipy.linalg.inv、pseudo_inv=True なら scipy.linalg.pinv（打ち切り max(行, 列)·eps·最大特異値）
inverse = [];
if ~pseudoInv
    warningState = [warning('off', 'MATLAB:nearlySingularMatrix'), warning('off', 'MATLAB:singularMatrix')];
    cleanup = onCleanup(@() warning(warningState));
    inverse = inv(a);
end
if isempty(inverse) || any(~isfinite(inverse(:)))
    inverse = pinv(a, max(size(a)) * eps * max(svd(a)));
    solver = "pinv";
else
    solver = "inv";
end
end
