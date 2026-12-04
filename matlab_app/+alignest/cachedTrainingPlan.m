function plan = cachedTrainingPlan(unit, spec, settings, planCache)
%CACHEDTRAININGPLAN 1つの Wafer の学習パターン（alignest.planTrainingShots）を作る。
%   plan = alignest.cachedTrainingPlan(unit, spec, settings, planCache)
%   同じレイアウトの Wafer では、同じ学習パターンを使い回す（planCache は呼ぶ側で作る containers.Map。手動はそのまま作る）。
%   レイアウトは Shot 単位の計画では全 Shot の中心と Scan 方向、Mark 単位の計画では全 Mark の座標と Scan 方向
%   （alignest.planLayoutKey。計測値の有無は見ない）。Shot・Mark は座標で対応づけ直す。値の欠けが違う Wafer で使い回すときは、
%   その Wafer で計測値の無い Shot・Mark を学習から外し、学習に使う Mark の数と I 基準・D 基準をその Wafer の Mark で
%   求め直す（交換法を解き直さないので、Wafer が多いと評価が速い。計測マップで Wafer を選び直しても作り直さない）。
%   使い回しの目印は alignest.planCacheKey（学習パターンの中身・作り方に効く設定・レイアウト）。設定を変えて戻したときや、
%   同じレイアウトの Wafer のデータを読み直したときも、planCache を消さなければ前に作った学習パターンを使い回す。
%   plan.seconds は学習パターンを作るのにかかった時間（使い回したときは 0、reused = true）。
MAX_CACHED_PLANS = 20000;   % 覚えておく学習パターンの数の上限（1つは数 KB。超えたら覚え直す）
timer = tic;
if spec.type == "manual"
    plan = alignest.planTrainingShots(unit, spec, settings.sampling, settings.data.waferRadiusMm);
    plan = addPlanFields(plan, toc(timer), false);
    return
end
level = alignest.planSpecLevel(spec);
usableLayout = alignest.planLayoutKey(unit, "usable");
key = alignest.planCacheKey(unit, spec, settings);
if planCache.Count >= MAX_CACHED_PLANS
    remove(planCache, keys(planCache));   % 長く使い続けてもメモリを使いすぎないように、多くなったら作り直す
end
shotKey = round([unit.shots.Xmm, unit.shots.Ymm], 3);
if isKey(planCache, key)
    cached = planCache(key);
    plan = cached.plan;
    [~, plan.shotIndex] = ismember(cached.coordinates, shotKey, 'rows');
    [~, plan.requiredShotIndex] = ismember(cached.requiredCoordinates, shotKey, 'rows');
    [~, plan.markIndex] = ismember(cached.markCoordinates, markKey(unit), 'rows');
    if ~strcmp(cached.usableLayout, usableLayout)
        plan = refitToWafer(plan, unit, spec, settings);
    end
    plan.shotNos = unit.shots.shotNo(plan.shotIndex);
    plan.seconds = 0;
    plan.reused = true;
    return
end
plan = alignest.planTrainingShots(unit, spec, settings.sampling, settings.data.waferRadiusMm);
plan = addPlanFields(plan, toc(timer), false);
markKeys = markKey(unit);
planCache(key) = struct("plan", plan, "coordinates", shotKey(plan.shotIndex, :), ...
    "requiredCoordinates", shotKey(plan.requiredShotIndex, :), "markCoordinates", markKeys(plan.markIndex, :), ...
    "usableLayout", usableLayout);
end

function plan = refitToWafer(plan, unit, spec, settings)
% 値の欠けが違う Wafer：計測値の無い Shot・Mark を学習から外し、Mark の数と I 基準・D 基準をこの Wafer で求め直す
shots = unit.shots;
marks = unit.marks;
candidate = shots.nValidX + shots.nValidY > 0;
usableMark = marks.validX | marks.validY;
nBefore = [numel(plan.shotIndex), numel(plan.markIndex)];
plan.requiredShotIndex = plan.requiredShotIndex(candidate(plan.requiredShotIndex));
if isempty(plan.markIndex)
    plan.shotIndex = plan.shotIndex(candidate(plan.shotIndex));
    evaluated = alignest.planTrainingShots(unit, spec, settings.sampling, settings.data.waferRadiusMm, plan.shotIndex);
else
    plan.markIndex = plan.markIndex(usableMark(plan.markIndex));
    plan.shotIndex = unique(marks.shotIndex(plan.markIndex));
    evaluated = alignest.planTrainingShots(unit, spec, settings.sampling, settings.data.waferRadiusMm, [], plan.markIndex);
end
plan.nShots = numel(plan.shotIndex);
plan.nMarks = evaluated.nMarks;
[plan.criterionI, plan.criterionD, plan.efficiencyI, plan.efficiencyD] = deal(evaluated.criterionI, ...
    evaluated.criterionD, evaluated.efficiencyI, evaluated.efficiencyD);
dropped = nBefore - [numel(plan.shotIndex), numel(plan.markIndex)];
if any(dropped > 0)
    what = ternary(nBefore(2) == 0, sprintf("Shot %d 個", dropped(1)), sprintf("Mark %d 点", dropped(2)));
    plan.message = strtrim(plan.message + " 同じレイアウトの学習パターンを使い、この Wafer で計測値の無い " + what + ...
        "を学習から外しました。");
end
plan.ok = plan.ok && ~isempty(plan.shotIndex);
end

function key = markKey(unit)
% Mark の座標（Mark 単位の計画を、同じ配置の Wafer で使い回すため）
key = round([unit.marks.x, unit.marks.y], 3);
end

function plan = addPlanFields(plan, seconds, reused)
plan.seconds = seconds;
plan.reused = reused;
plan.unitIndex = 0;
plan.unitLabel = "";
end

function value = ternary(condition, whenTrue, whenFalse)
if condition
    value = whenTrue;
else
    value = whenFalse;
end
end
