function model = krigingSetup(trainFeatures, testFeatures, krigingType, variogramName, nLags)
%KRIGINGSETUP 通常 Kriging（ordinary）と Universal Kriging（universal）の前計算（PyKrige 1.7.3 と同じ作り）。
%   説明変数が2列（XY）なら PyKrige の OrdinaryKriging・UniversalKriging、3列（XYR）なら OrdinaryKriging3D・
%   UniversalKriging3D と同じ計算になる（等方・ユークリッド距離・全学習点。4列以上は同じ式を広げたもの）。
%   - 座標：PyKrige と同じく、学習点の各列の (最大 + 最小)/2 を引いて足し戻した座標を使う（異方性なしの補正。
%     値は変わらないが、丸め誤差まで PyKrige と同じ距離にするため）。評価点も同じ中心で補正する。
%   - 通常      ：ドリフトは定数（不偏の条件だけ）。
%   - Universal ：ドリフトは regional_linear（各座標の1次の項）＋定数。経験バリオグラムは PyKrige と同じく
%     計測値そのもので求める（以前の版はドリフトを除いた残差で求めていた）。
%   経験バリオグラムは PyKrige と同じく、最小〜最大距離を nLags 等分した区間の平均（最後の端は +0.001）。
%   model.coincident：評価点と学習点の距離が PyKrige の eps（1e-10）以下の組（exact_values で使う）。
if nargin < 5
    nLags = 6;
end
krigingType = string(krigingType);
variogramName = string(variogramName);
if ~any(krigingType == ["ordinary", "universal"])
    error('alignest:krigingType', 'Kriging の種類は ordinary・universal のいずれかです: %s', krigingType);
end
ZERO_DISTANCE = 1e-10;   % PyKrige の eps（評価点が学習点と重なるとみなす距離）
n = size(trainFeatures, 1);
center = (max(trainFeatures, [], 1) + min(trainFeatures, [], 1)) / 2;
train = (trainFeatures - center) + center;
test = (testFeatures - center) + center;
model.krigingType = krigingType;
model.variogramName = variogramName;
model.n = n;
model.train = train;
model.test = test;
model.distance = euclideanDistance(train, train);
model.distanceTest = euclideanDistance(test, train);
model.coincident = model.distanceTest <= ZERO_DISTANCE;
if krigingType == "ordinary"
    model.drift = zeros(n, 0);
    model.driftTest = zeros(size(test, 1), 0);
else
    model.drift = train;
    model.driftTest = test;
end
mask = triu(true(n), 1);
[model.pairI, model.pairJ] = find(mask);
model.pairDistance = model.distance(mask);
minimum = min(model.pairDistance);
maximum = max(model.pairDistance);
edges = minimum + (maximum - minimum) / nLags * (0:nLags);
edges(end) = maximum + 0.001;
model.pairBin = discretize(model.pairDistance, edges);
model.nLags = nLags;
end

function distance = euclideanDistance(rowPoints, columnPoints)
% scipy.spatial.distance.cdist(..., "euclidean") と同じく、差の2乗を列の順に足して平方根をとる
squared = zeros(size(rowPoints, 1), size(columnPoints, 1));
for column = 1:size(rowPoints, 2)
    squared = squared + (rowPoints(:, column) - columnPoints(:, column).') .^ 2;
end
distance = sqrt(squared);
end
