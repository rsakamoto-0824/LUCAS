function metrics = categoryMetrics(estimates, levels)
%CATEGORYMETRICS 質的変数の水準（カテゴリ）ごとの推定の指標：RMSE・MAE・決定係数 R²（「3. 結果一覧」の「残差の箱ひげ図」の表）。
%   metrics = alignest.categoryMetrics(estimates, levels)
%   estimates：alignest.collectEstimates の表（methodLabel・measX・measY・estimateX・estimateY・residualX・residualY）。
%   levels：点ごとの水準（文字列。"" の点は使わない。alignest.residualFactors の levels）。
%   手法 × 軸（X・Y）× 水準ごとに、残差 = 計測値 − 推定値 から
%     RMSE = √(平均(残差²))、MAE = 平均(|残差|)、R² = 1 − Σ残差² / Σ(計測値 − 水準の計測値の平均)²
%   （計測値がすべて同じ水準・点が2点未満の R² は NaN）。1変数の推定（Y が無い）は X だけ。
%   metrics：method・axis・level・n・rmse・mae・r2 の表（手法・軸の順に、水準は数なら数の順、ほかは名前の順）。
arguments
    estimates table
    levels
end
levels = string(levels(:));
methods = string(estimates.methodLabel);
methodNames = unique(methods, 'stable');
names = unique(levels(levels ~= ""));
numbers = str2double(names);
if all(isfinite(numbers))
    [~, order] = sort(numbers);
    names = names(order);
end
parts = cell(0, 1);
for method = reshape(methodNames, 1, [])
    for axisName = ["X", "Y"]
        measured = double(estimates.("meas" + axisName));
        residual = double(estimates.("residual" + axisName));
        mine = methods == method & isfinite(measured) & isfinite(residual);
        if ~any(mine)
            continue   % 1変数の Y など、推定していない軸
        end
        for name = reshape(names, 1, [])
            rows = mine & levels == name;
            n = nnz(rows);
            [rmse, mae, r2] = deal(NaN);
            if n > 0
                rmse = sqrt(mean(residual(rows) .^ 2));
                mae = mean(abs(residual(rows)));
                spread = sum((measured(rows) - mean(measured(rows))) .^ 2);
                if n >= 2 && spread > 0
                    r2 = 1 - sum(residual(rows) .^ 2) / spread;
                end
            end
            parts{end + 1, 1} = table(method, axisName, name, n, rmse, mae, r2, 'VariableNames', ...
                ["method", "axis", "level", "n", "rmse", "mae", "r2"]); %#ok<AGROW>
        end
    end
end
if isempty(parts)
    metrics = table(strings(0, 1), strings(0, 1), strings(0, 1), zeros(0, 1), zeros(0, 1), zeros(0, 1), zeros(0, 1), ...
        'VariableNames', ["method", "axis", "level", "n", "rmse", "mae", "r2"]);
else
    metrics = vertcat(parts{:});
end
end
