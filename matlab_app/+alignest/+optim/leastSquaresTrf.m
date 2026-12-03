function [x, info] = leastSquaresTrf(residualFunction, x0, lower, upper, options)
%LEASTSQUARESTRF 上下限つきの非線形最小二乗（SciPy 1.18 の least_squares、method="trf" を MATLAB に移したもの）。
%   [x, info] = alignest.optim.leastSquaresTrf(residualFunction, x0, lower, upper, options)
%   最小化する値：½ Σ ρ((f_i / fScale)²)·fScale²（f = residualFunction(x)。loss = "linear" なら ρ(z) = z）。
%   PyKrige 1.7.3 のバリオグラムの当てはめ（least_squares(..., bounds=..., loss="soft_l1")）と同じ点に止まるよう、
%   SciPy の既定の設定をそのまま使う：
%     - 信頼領域反射法（Trust Region Reflective）。信頼領域の部分問題は特異値分解で解く（tr_solver="exact"）
%     - ヤコビ行列は前進差分（jac="2-point"）。刻みは √eps·max(1, |x|)、上下限を越える刻みは向きを変える
%     - 変数の尺度は 1（x_scale=1.0）、止める条件は ftol = xtol = gtol = 1e-8、関数の評価は 100 × 変数の数まで
%   計算の順番も SciPy に合わせているので、同じ入力なら丸め誤差の範囲で同じ途中経過・同じ解になる。
%   info.cost：最後の損失、info.status：止まった理由（SciPy と同じ番号。0 回数の上限、1 勾配、2 損失の変化、
%   3 x の変化、4 損失と x の両方）、info.nfev・info.njev：残差・ヤコビ行列を求めた回数、
%   info.optimality：最後の尺度つき勾配の最大値。
arguments
    residualFunction (1, 1) function_handle
    x0 (:, 1) double
    lower (:, 1) double
    upper (:, 1) double
    options.loss (1, 1) string {mustBeMember(options.loss, ["linear", "soft_l1"])} = "soft_l1"
    options.fScale (1, 1) double {mustBePositive} = 1
    options.ftol (1, 1) double = 1e-8
    options.xtol (1, 1) double = 1e-8
    options.gtol (1, 1) double = 1e-8
    options.maxNfev double = []
end
STRICT_FEASIBLE_STEP = 1e-10;   % SciPy の make_strictly_feasible の既定（初期値を上下限から離す幅）
MIN_THETA = 0.995;              % 上下限の手前で止める割合の下限（SciPy と同じ）
if any(lower >= upper)
    error('alignest:leastSquaresBounds', '下限は上限より小さくしてください。');
end
if any(x0 < lower | x0 > upper)
    error('alignest:leastSquaresStart', '初期値が上下限の外にあります。');
end
nVariables = numel(x0);
maxNfev = options.maxNfev;
if isempty(maxNfev)
    maxNfev = 100 * nVariables;
end
lossOf = @(f) lossValues(f, options.loss, options.fScale);

x = makeStrictlyFeasible(x0, lower, upper, STRICT_FEASIBLE_STEP);
f = residualFunction(x);
f = f(:);
if ~all(isfinite(f))
    error('alignest:leastSquaresStart', '初期値で残差が有限の値になりません。');
end
J = forwardJacobian(residualFunction, x, f, lower, upper);
nfev = 1;
njev = 1;
[J, f, cost] = applyLoss(J, f, lossOf);
g = J.' * f;
scaleInverse = ones(nVariables, 1);   % x_scale = 1
[v, dv] = clScalingVector(x, g, lower, upper);
v(dv ~= 0) = v(dv ~= 0) .* scaleInverse(dv ~= 0);
delta = norm(x .* scaleInverse ./ sqrt(v));
if delta == 0
    delta = 1;
end
alpha = 0;
status = [];
gNorm = norm(g .* v, Inf);
while true
    [v, dv] = clScalingVector(x, g, lower, upper);
    gNorm = norm(g .* v, Inf);
    if gNorm < options.gtol
        status = 1;
    end
    if ~isempty(status) || nfev == maxNfev
        break
    end
    v(dv ~= 0) = v(dv ~= 0) .* scaleInverse(dv ~= 0);
    d = sqrt(v);                      % v**0.5 * scale（scale = 1）
    diagH = g .* dv;
    gH = d .* g;
    nResiduals = numel(f);
    JH = J .* d.';
    [U, S, V] = svd([JH; diag(sqrt(diagH))], 'econ');
    s = diag(S);
    uf = U.' * [f; zeros(nVariables, 1)];
    theta = max(MIN_THETA, 1 - gNorm);
    actualReduction = -1;
    while actualReduction <= 0 && nfev < maxNfev
        [pH, alpha] = solveLsqTrustRegion(nVariables, nResiduals, uf, s, V, delta, alpha);
        p = d .* pH;
        [step, stepH, predictedReduction] = selectStep(x, JH, diagH, gH, p, pH, d, delta, lower, upper, theta);
        xNew = makeStrictlyFeasible(x + step, lower, upper, 0);
        fNew = residualFunction(xNew);
        fNew = fNew(:);
        nfev = nfev + 1;
        stepHNorm = norm(stepH);
        if ~all(isfinite(fNew))
            delta = 0.25 * stepHNorm;
            continue
        end
        costNew = lossOf(fNew);
        actualReduction = cost - costNew;
        [deltaNew, ratio] = updateTrRadius(delta, actualReduction, predictedReduction, stepHNorm, stepHNorm > 0.95 * delta);
        status = checkTermination(actualReduction, cost, norm(step), norm(x), ratio, options.ftol, options.xtol);
        if ~isempty(status)
            break
        end
        alpha = alpha * delta / deltaNew;
        delta = deltaNew;
    end
    if actualReduction > 0
        x = xNew;
        J = forwardJacobian(residualFunction, x, fNew, lower, upper);
        njev = njev + 1;
        [J, f, cost] = applyLoss(J, fNew, lossOf);
        g = J.' * f;
    end
end
if isempty(status)
    status = 0;
end
info = struct("cost", cost, "status", status, "nfev", nfev, "njev", njev, "optimality", gNorm);
end

function [cost, rho] = lossValues(f, loss, fScale)
% SciPy の construct_loss_function（rho の1行目が ρ、2行目が ρ'、3行目が ρ''）
if loss == "linear"
    cost = 0.5 * (f.' * f);
    rho = [];
    return
end
z = (f / fScale) .^ 2;
t = 1 + z;
rho0 = 2 * (sqrt(t) - 1);
cost = 0.5 * fScale ^ 2 * sum(rho0);
if nargout > 1
    rho = [rho0 * fScale ^ 2, t .^ -0.5, -0.5 * t .^ -1.5 / fScale ^ 2];
end
end

function [J, f, cost] = applyLoss(J, f, lossOf)
% SciPy の scale_for_robust_loss_function（損失の重みを残差とヤコビ行列に掛ける）
[cost, rho] = lossOf(f);
if isempty(rho)
    return
end
jacobianScale = rho(:, 2) + 2 * rho(:, 3) .* f .^ 2;
jacobianScale(jacobianScale < eps) = eps;
jacobianScale = sqrt(jacobianScale);
f = f .* (rho(:, 2) ./ jacobianScale);
J = J .* jacobianScale;
end

function J = forwardJacobian(residualFunction, x0, f0, lower, upper)
% SciPy の approx_derivative(method="2-point")：刻み h = √eps·sign(x)·max(1, |x|)（x = 0 は +）。
% 上下限を越える刻みは向きを変え、どちらにも取れないときは広い側の端までにする（_adjust_scheme_to_bounds）。
h = sqrt(eps) * ((x0 >= 0) * 2 - 1) .* max(1, abs(x0));
if ~all(lower == -Inf & upper == Inf)
    lowerDistance = x0 - lower;
    upperDistance = upper - x0;
    moved = x0 + h;
    violated = moved < lower | moved > upper;
    fitting = abs(h) <= max(lowerDistance, upperDistance);
    h(violated & fitting) = -h(violated & fitting);
    forward = upperDistance >= lowerDistance & ~fitting;
    h(forward) = upperDistance(forward);
    backward = upperDistance < lowerDistance & ~fitting;
    h(backward) = -lowerDistance(backward);
end
J = zeros(numel(f0), numel(x0));
for k = 1:numel(x0)
    x1 = x0;
    x1(k) = x0(k) + h(k);
    f1 = residualFunction(x1);
    J(:, k) = (f1(:) - f0) / (x1(k) - x0(k));
end
end

function [v, dv] = clScalingVector(x, g, lower, upper)
% Coleman–Li の尺度（勾配の向きにある上下限までの距離）
v = ones(size(x));
dv = zeros(size(x));
mask = g < 0 & isfinite(upper);
v(mask) = upper(mask) - x(mask);
dv(mask) = -1;
mask = g > 0 & isfinite(lower);
v(mask) = x(mask) - lower(mask);
dv(mask) = 1;
end

function [p, alpha] = solveLsqTrustRegion(n, m, uf, s, V, delta, initialAlpha)
% 信頼領域の中で ‖J p + f‖ を最小にする p（Levenberg–Marquardt の α をニュートン法で決める。SciPy と同じ）
RELATIVE_TOLERANCE = 0.01;
MAX_ITERATIONS = 10;
suf = s .* uf;
fullRank = false;
if m >= n
    fullRank = s(end) > eps * m * s(1);
end
if fullRank
    p = -V * (uf ./ s);
    if norm(p) <= delta
        alpha = 0;
        return
    end
end
alphaUpper = norm(suf) / delta;
alphaLower = 0;
if fullRank
    [phi, phiPrime] = phiAndDerivative(0, suf, s, delta);
    alphaLower = -phi / phiPrime;
end
if ~fullRank && initialAlpha == 0
    alpha = max(0.001 * alphaUpper, sqrt(alphaLower * alphaUpper));
else
    alpha = initialAlpha;
end
for iteration = 1:MAX_ITERATIONS
    if alpha < alphaLower || alpha > alphaUpper
        alpha = max(0.001 * alphaUpper, sqrt(alphaLower * alphaUpper));
    end
    [phi, phiPrime] = phiAndDerivative(alpha, suf, s, delta);
    if phi < 0
        alphaUpper = alpha;
    end
    ratio = phi / phiPrime;
    alphaLower = max(alphaLower, alpha - ratio);
    alpha = alpha - (phi + delta) * ratio / delta;
    if abs(phi) < RELATIVE_TOLERANCE * delta
        break
    end
end
p = -V * (suf ./ (s .^ 2 + alpha));
p = p * (delta / norm(p));
end

function [phi, phiPrime] = phiAndDerivative(alpha, suf, s, delta)
denominator = s .^ 2 + alpha;
pNorm = norm(suf ./ denominator);
phi = pNorm - delta;
phiPrime = -sum(suf .^ 2 ./ denominator .^ 3) / pNorm;
end

function [step, stepH, reduction] = selectStep(x, JH, diagH, gH, p, pH, d, delta, lower, upper, theta)
% 信頼領域の解・上下限で反射した向き・勾配の向きのうち、2次近似の値が最も小さいものを選ぶ（SciPy と同じ）
if all(x + p >= lower & x + p <= upper)
    step = p;
    stepH = pH;
    reduction = -evaluateQuadratic(JH, gH, pH, diagH);
    return
end
[pStride, hits] = stepSizeToBound(x, p, lower, upper);
rH = pH;
rH(hits ~= 0) = -rH(hits ~= 0);
r = d .* rH;
p = p * pStride;
pH = pH * pStride;
xOnBound = x + p;
[~, toTrustRegion] = intersectTrustRegion(pH, rH, delta);
toBound = stepSizeToBound(xOnBound, r, lower, upper);
rStride = min(toBound, toTrustRegion);
if rStride > 0
    rStrideLower = (1 - theta) * pStride / rStride;
    if rStride == toBound
        rStrideUpper = theta * toBound;
    else
        rStrideUpper = toTrustRegion;
    end
else
    rStrideLower = 0;
    rStrideUpper = -1;
end
if rStrideLower <= rStrideUpper
    [a, b, c] = buildQuadratic1d(JH, gH, rH, diagH, pH);
    [rStride, rValue] = minimizeQuadratic1d(a, b, rStrideLower, rStrideUpper, c);
    rH = rH * rStride + pH;
    r = rH .* d;
else
    rValue = Inf;
end
p = p * theta;
pH = pH * theta;
pValue = evaluateQuadratic(JH, gH, pH, diagH);
agH = -gH;
ag = d .* agH;
toTrustRegion = delta / norm(agH);
toBound = stepSizeToBound(x, ag, lower, upper);
if toBound < toTrustRegion
    agStride = theta * toBound;
else
    agStride = toTrustRegion;
end
[a, b] = buildQuadratic1d(JH, gH, agH, diagH, []);
[agStride, agValue] = minimizeQuadratic1d(a, b, 0, agStride, 0);
agH = agH * agStride;
ag = ag * agStride;
if pValue < rValue && pValue < agValue
    step = p;
    stepH = pH;
    reduction = -pValue;
elseif rValue < pValue && rValue < agValue
    step = r;
    stepH = rH;
    reduction = -rValue;
else
    step = ag;
    stepH = agH;
    reduction = -agValue;
end
end

function [minStep, hits] = stepSizeToBound(x, s, lower, upper)
nonZero = s ~= 0;
steps = Inf(size(x));
steps(nonZero) = max((lower(nonZero) - x(nonZero)) ./ s(nonZero), (upper(nonZero) - x(nonZero)) ./ s(nonZero));
minStep = min(steps);
hits = (steps == minStep) .* sign(s);
end

function [t1, t2] = intersectTrustRegion(x, s, delta)
a = s.' * s;
if a == 0
    error('alignest:leastSquaresStep', '向きのベクトルが 0 です。');
end
b = x.' * s;
c = x.' * x - delta ^ 2;
if c > 0
    error('alignest:leastSquaresStep', '点が信頼領域の外にあります。');
end
dd = sqrt(b * b - a * c);
if b < 0 || (b == 0 && 1 / b < 0)   % copysign(dd, b)：b が −0 なら負
    dd = -dd;
end
q = -(b + dd);
t1 = q / a;
t2 = c / q;
if t1 >= t2
    [t1, t2] = deal(t2, t1);
end
end

function [a, b, c] = buildQuadratic1d(J, g, s, diagonal, s0)
v = J * s;
a = v.' * v;
a = a + (s .* diagonal).' * s;
a = 0.5 * a;
b = g.' * s;
c = 0;
if ~isempty(s0)
    u = J * s0;
    b = b + u.' * v;
    c = 0.5 * (u.' * u) + g.' * s0;
    b = b + (s0 .* diagonal).' * s;
    c = c + 0.5 * (s0 .* diagonal).' * s0;
end
end

function [tBest, yBest] = minimizeQuadratic1d(a, b, lowerT, upperT, c)
t = [lowerT, upperT];
if a ~= 0
    extremum = -0.5 * b / a;
    if lowerT < extremum && extremum < upperT
        t(end + 1) = extremum;
    end
end
y = t .* (a * t + b) + c;
[~, index] = min(y);
tBest = t(index);
yBest = y(index);
end

function value = evaluateQuadratic(J, g, s, diagonal)
Js = J * s;
q = Js.' * Js + (s .* diagonal).' * s;
value = 0.5 * q + s.' * g;
end

function [deltaNew, ratio] = updateTrRadius(delta, actualReduction, predictedReduction, stepNorm, boundHit)
if predictedReduction > 0
    ratio = actualReduction / predictedReduction;
elseif predictedReduction == 0 && actualReduction == 0
    ratio = 1;
else
    ratio = 0;
end
deltaNew = delta;
if ratio < 0.25
    deltaNew = 0.25 * stepNorm;
elseif ratio > 0.75 && boundHit
    deltaNew = delta * 2;
end
end

function status = checkTermination(dF, F, dxNorm, xNorm, ratio, ftol, xtol)
ftolSatisfied = dF < ftol * F && ratio > 0.25;
xtolSatisfied = dxNorm < xtol * (xtol + xNorm);
if ftolSatisfied && xtolSatisfied
    status = 4;
elseif ftolSatisfied
    status = 2;
elseif xtolSatisfied
    status = 3;
else
    status = [];
end
end

function xNew = makeStrictlyFeasible(x, lower, upper, relativeStep)
% 上下限の上（とそのごく近く）にある変数を内側へ少し動かす（SciPy の make_strictly_feasible）
xNew = x;
if relativeStep == 0
    lowerActive = x <= lower;
    upperActive = x >= upper;
else
    lowerDistance = x - lower;
    upperDistance = upper - x;
    lowerActive = isfinite(lower) & lowerDistance <= min(upperDistance, relativeStep * max(1, abs(lower)));
    upperActive = isfinite(upper) & upperDistance <= min(lowerDistance, relativeStep * max(1, abs(upper)));
end
lowerActive = lowerActive & ~upperActive;   % SciPy は上限の判定を後から書くので、両方なら上限
if relativeStep == 0
    xNew(lowerActive) = nextToward(lower(lowerActive), upper(lowerActive));
    xNew(upperActive) = nextToward(upper(upperActive), lower(upperActive));
else
    xNew(lowerActive) = lower(lowerActive) + relativeStep * max(1, abs(lower(lowerActive)));
    xNew(upperActive) = upper(upperActive) - relativeStep * max(1, abs(upper(upperActive)));
end
tight = xNew < lower | xNew > upper;
xNew(tight) = 0.5 * (lower(tight) + upper(tight));
end

function y = nextToward(x, target)
% C の nextafter(x, target)：x の隣の浮動小数点数（target の向き）
y = x;
for k = 1:numel(x)
    if x(k) == target(k) || isnan(x(k))
        continue
    end
    if x(k) == 0
        tiny = typecast(int64(1), 'double');
        y(k) = tiny * sign(target(k) - x(k));
        continue
    end
    bits = typecast(x(k), 'int64');
    if (target(k) > x(k)) == (x(k) > 0)
        bits = bits + 1;   % 絶対値が大きくなる向き
    else
        bits = bits - 1;
    end
    y(k) = typecast(bits, 'double');
end
end
