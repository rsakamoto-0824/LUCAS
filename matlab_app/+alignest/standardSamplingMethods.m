function methods = standardSamplingMethods()
%STANDARDSAMPLINGMETHODS 通常版で使える計測点の選び方（I 最適・D 最適・ランダム・Excel 取込。Shot 単位の値で返す。
%   Mark 単位は alignest.convertSamplingMethods で同じアルゴリズムの Mark 単位の値にする）。
%   methods = alignest.standardSamplingMethods()
%   alignest.editionSettings（設定を直す）と「2. 面内推定の設定」のアルゴリズムの一覧（通常版）で使う。
methods = ["ioptimal", "doptimal", "random", "excel"];
end
