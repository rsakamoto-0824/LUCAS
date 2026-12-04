function key = planLayoutKey(unit, level, sampling)
%PLANLAYOUTKEY Wafer の「配置の種類」の目印。同じ目印の Wafer は、同じ学習パターンを使い回す（alignest.cachedTrainingPlan）。
%   key = alignest.planLayoutKey(unit)            % Mark 単位の計画の目印（全 Mark の座標と Scan 方向）
%   key = alignest.planLayoutKey(unit, "shot")    % Shot 単位の計画の目印（全 Shot の中心の座標と Scan 方向）
%   key = alignest.planLayoutKey(unit, "usable")  % 値の欠けまで含めた目印（使える Mark の座標と Scan 方向）
%   key は文字の並び（char）。"mark"・"shot" は計測値の有無を見ない（同じレイアウトの Wafer は、値の欠けが Wafer ごとに
%   違っても同じ目印。学習パターンは1回だけ作り、ほかの Wafer では値の無い Shot・Mark を外して使う）。"usable" が違う
%   Wafer では、学習に使う Mark の数と I 基準・D 基準だけをその Wafer の Mark で求め直す。評価にかかる時間の目安
%   （alignest.estimateRunSeconds）でも、学習パターンを作る回数をこの目印の種類の数で数える。
%   key = alignest.planLayoutKey(unit, level, sampling)  % sampling.requireAgaSampleShots が true なら、AGA_Sample_Shot が
%         True の Shot（shots.agaSample）も目印に入れる（必ず計測する Shot が違う Wafer で学習パターンを使い回さないため）
arguments
    unit struct
    level (1, 1) string {mustBeMember(level, ["mark", "shot", "usable"])} = "mark"
    sampling struct = struct()
end
switch level
    case "shot"
        shots = unit.shots;
        key = sprintf('%.3f,', [shots.Xmm(:); shots.Ymm(:); shots.direction(:)]);
    case "mark"
        marks = unit.marks;
        key = sprintf('%.3f,', [marks.x(:); marks.y(:); marks.direction(:)]);
    otherwise
        marks = unit.marks;
        usable = marks.validX | marks.validY;
        key = sprintf('%.3f,', [marks.x(usable); marks.y(usable); marks.direction(usable)]);
end
if isfield(sampling, "requireAgaSampleShots") && sampling.requireAgaSampleShots && isfield(unit.shots, "agaSample")
    key = [key, '|aga:', sprintf('%.3f,', [unit.shots.Xmm(unit.shots.agaSample); unit.shots.Ymm(unit.shots.agaSample)])];
end
end
