function nMarks = planTrainingMarkCount(unit, spec)
%PLANTRAININGMARKCOUNT 学習パターン1つで学習に使う Mark の数の見込み（評価にかかる時間の目安で使う。学習パターンは作らない）。
%   nMarks = alignest.planTrainingMarkCount(unit, spec)   % spec は alignest.buildPlanSpecs の1つ
%   候補は X か Y の有効な計測値を持つ Shot・Mark（alignest.planTrainingShots と同じ）。
%   Shot 単位：学習 Shot 数（計測率なら 計測率 × 候補 Shot 数、Excel のパターンなら指定した Shot の数）×
%   候補 Shot 1 つあたりの平均の Mark 数。
%   Mark 単位：計測率なら 計測率 × 候補の Mark の数、数のスイープなら spec.markCount、Excel のパターンなら指定した Mark の数、
%   それ以外は 1 Shot あたりの Mark 数 × 候補 Shot 数。どれも 1 以上・候補の数以下。
shots = unit.shots;
candidateShots = find(shots.nValidX + shots.nValidY > 0);
nCandidateShots = numel(candidateShots);
marks = unit.marks;
nCandidateMarks = nnz(ismember(marks.shotIndex, candidateShots) & (marks.validX | marks.validY));
if nCandidateShots == 0 || nCandidateMarks == 0
    nMarks = 0;
    return
end
hasRate = isfield(spec, "rate") && isfinite(spec.rate);
if alignest.planSpecLevel(spec) == "mark"
    if spec.type == "manual"
        nMarks = numel(spec.markNos);
    elseif hasRate
        nMarks = round(spec.rate / 100 * nCandidateMarks);
    elseif isfield(spec, "markCount") && isfinite(spec.markCount)
        nMarks = round(spec.markCount);
    else
        nMarks = round(spec.markPerShot * nCandidateShots);
    end
else
    if spec.type == "manual"
        nShots = numel(spec.shotNos);
    elseif hasRate
        nShots = round(spec.rate / 100 * nCandidateShots);
    else
        nShots = spec.nShots;
    end
    nShots = min(max(1, nShots), nCandidateShots);
    nMarks = round(nShots * nCandidateMarks / nCandidateShots);
end
nMarks = min(max(1, nMarks), nCandidateMarks);
end
