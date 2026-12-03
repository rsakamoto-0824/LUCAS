function [source, active] = rotationLayoutSource(sampling)
%ROTATIONLAYOUTSOURCE 「8. 計測Mapローテ」の計測マップを「2. 面内推定の設定」の学習パターンにしたときの取り込み元の名前
%   （設定 sampling.layoutFile に入れる）。
%   source = alignest.rotationLayoutSource()
%   [source, active] = alignest.rotationLayoutSource(sampling)  active：sampling の学習パターン（Excel 取込）が計測マップ
%         から取り込んだもので、パターンがあるか。通常版は Excel ファイルを読めないが、計測マップから取り込んだ学習
%         パターンは使える（alignest.editionSettings）。
source = "8. 計測Mapローテの計測マップ";
active = false;
if nargin >= 1 && isstruct(sampling) && isfield(sampling, "layoutFile") && isfield(sampling, "layoutPlans")
    plans = string(sampling.layoutPlans);
    active = isscalar(string(sampling.layoutFile)) && string(sampling.layoutFile) == source && ...
        any(strlength(strtrim(plans)) > 0);
end
end
