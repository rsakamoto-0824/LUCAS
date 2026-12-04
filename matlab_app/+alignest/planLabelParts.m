function parts = planLabelParts(results, labels)
%PLANLABELPARTS 学習パターンの名前を、アルゴリズム・計測数・その他の条件に分ける（結果一覧で学習パターンを選ぶ欄用）。
%   parts = alignest.planLabelParts(results)           % results.plans の学習パターン（名前の重複なし、出てきた順）
%   parts = alignest.planLabelParts(results, labels)   % 指定した学習パターンの名前
%   parts は labels と同じ数の行の table：
%     label     ：学習パターンの名前（例 "I最適 20 Shot"・"ランダム 20 Shot #2"・"Mark最適 計測率 20%"）
%     algorithm ：計測点の選び方（alignest.groupSelectionTypes の名前。例「I 最適」「ランダム」「Excel のパターン」）
%     count     ：計測数（例 "20 Shot"・"計測率 20%"・"1 点/Shot"・"120 点"。読めなければ "—"）
%     other     ：そのほかの条件（ランダムの繰り返し "#2"、Excel の名前など。無ければ "—"）
%   名前の先頭の選び方（I最適・ランダムなど）と、基準モデルの組（「（5次 XY半径）」。アルゴリズムに含める）は other に入れない。
arguments
    results struct
    labels string = strings(0, 1)
end
PREFIXES = "^(MarkD最適|Mark最適|Markランダム|MarkSobol|Markポアソン|I最適|D最適|ランダム|Sobol|ポアソン|優先順)\s*";
COUNT_PATTERN = "計測率\s*[\d.]+\s*%|\d+\s*点/Shot|\d+\s*点|\d+\s*Shot|\d+\s*Mark";
plans = results.plans;
planLabels = string({plans.label});
planGroups = string({plans.group});
if nargin < 2 || isempty(labels)
    labels = unique(planLabels, 'stable');
end
labels = reshape(string(labels), [], 1);
[~, typeLabels] = alignest.groupSelectionTypes(results);
groups = reshape(string(results.groups), [], 1);
algorithm = repmat("（不明）", numel(labels), 1);
count = repmat("—", numel(labels), 1);
other = repmat("—", numel(labels), 1);
for k = 1:numel(labels)
    first = find(planLabels == labels(k), 1);
    if ~isempty(first)
        position = find(groups == planGroups(first), 1);
        if ~isempty(position)
            algorithm(k) = typeLabels(position);
        end
    end
    rest = regexprep(labels(k), "（\d+次 [^）]+）", "");   % 基準モデルの組はアルゴリズムの名前に入っている
    rest = regexprep(rest, PREFIXES, "");
    found = regexp(rest, COUNT_PATTERN, 'match', 'once');
    if strlength(string(found)) > 0
        count(k) = regexprep(string(found), "\s+", " ");
        rest = replace(rest, string(found), "");
    end
    rest = strtrim(regexprep(rest, "[（）()]|\s+", " "));
    rest = strtrim(regexprep(rest, "\s+", " "));
    if strlength(rest) > 0
        other(k) = rest;
    end
end
parts = table(labels, algorithm, count, other, 'VariableNames', ["label", "algorithm", "count", "other"]);
end
