function key = methodTimeClass(method)
%METHODTIMECLASS 推定にかかる時間の目安で使う、手法の「時間の種類」の名前（alignest.runTimeModel の classes）。
%   key = alignest.methodTimeClass(method)   % method は alignest.buildMethodList の1行（family・variant・factorMode）
%   key = "<family>|<variant>|<factorMode>"。説明変数の組（XY・XYR）は時間がほとんど変わらないので区別しない。
%   ν を指定した Matérn（matern_nu2・ardmatern_nu0.75・GAM の gp:…:matern_nu2）は ν を外して "matern_nu" にまとめ、
%   TPS の固定の λ（lambda:<値>）は "lambda" にまとめる（値で時間はほとんど変わらないため。測るのは ν = 2・λ の1つだけ）。
arguments
    method (1, 1) struct
end
variant = string(method.variant);
variant = regexprep(variant, "_nu[0-9.eE+-]+", "_nu");
variant = regexprep(variant, "^lambda:.*$", "lambda");
key = string(method.family) + "|" + variant + "|" + string(method.factorMode);
end
