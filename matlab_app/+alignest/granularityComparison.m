function [verdict, summaryText] = granularityComparison(comparison)
%GRANULARITYCOMPARISON 計測点を Shot 単位で選ぶのと Mark 単位で選ぶのと、どちらが良いかを比べる表。
%   [verdict, summaryText] = alignest.granularityComparison(comparison)
%   comparison は alignest.layoutComparison の表（1つの手法の、学習パターンの列ごとの指標）。同じアルゴリズム（I 最適と
%   Mark 単位の I 最適など）で、同じ大きさ（計測率・数。列の名前の選び方の後ろが同じ）の Shot 単位と Mark 単位の列を組にし、
%   指標を比べる。「2. 面内推定の設定」の ① データの粒度で「Shot 単位と Mark 単位を比べる」を選ぶと、両方の列が同じ計測率で
%   できる。
%   verdict は表：algorithm（アルゴリズムの名前）・size（計測率・数など、列の名前の後ろ）・shotGroup・markGroup（列）・
%   shotMarks・markMarks（計測する Mark の数の平均。同じ計測の手間か確かめる）・shotValue・markValue（指標）・
%   difference（Mark 単位 − Shot 単位）・changePercent（Shot 単位に対する変化 [%]）・better（"Shot 単位"・"Mark 単位"・
%   "同じ"）。組が無ければ 0 行。
%   summaryText は結果の一言（組が無ければ ""）。指標が小さいほど良いか（comparison.Properties.UserData.lowerIsBetter）で
%   どちらが良いかを決める。差が Shot 単位の値の TIE_PERCENT % 以内なら「同じ」にする。
arguments
    comparison table
end
TIE_PERCENT = 1;   % これより小さい差は「同じ」とみなす [%]（Wafer の選び方などで動く程度の差で決めないため）
% Shot 単位と Mark 単位で同じアルゴリズムの選び方と、列の名前の先頭（alignest.buildPlanSpecs の PREFIX と同じ）
pairs = [ ...
    "ioptimal", "mark", "I 最適", "I最適", "Mark最適"; ...
    "doptimal", "markd", "D 最適", "D最適", "MarkD最適"; ...
    "sobol", "marksobol", "Sobol 列", "Sobol", "MarkSobol"; ...
    "poisson", "markpoisson", "ポアソンディスク", "ポアソン", "Markポアソン"; ...
    "random", "markrandom", "ランダム", "ランダム", "Markランダム"];
lowerIsBetter = true;
if isstruct(comparison.Properties.UserData) && isfield(comparison.Properties.UserData, "lowerIsBetter")
    lowerIsBetter = logical(comparison.Properties.UserData.lowerIsBetter);
end
[algorithm, sizeText, shotGroup, markGroup, better] = deal(strings(0, 1));
values = zeros(0, 6);
for p = 1:size(pairs, 1)
    shotRows = find(comparison.type == pairs(p, 1));
    markRows = find(comparison.type == pairs(p, 2));
    if isempty(shotRows) || isempty(markRows)
        continue
    end
    markKeys = arrayfun(@(row) sizeKey(comparison.group(row), pairs(p, 5)), markRows);
    for row = reshape(shotRows, 1, [])
        key = sizeKey(comparison.group(row), pairs(p, 4));
        match = markRows(markKeys == key);
        if isempty(match)
            continue
        end
        match = match(1);
        [shotValue, markValue] = deal(comparison.value(row), comparison.value(match));
        difference = markValue - shotValue;
        change = 100 * difference / abs(shotValue);
        if ~isfinite(difference)
            judged = "—";
        elseif abs(change) <= TIE_PERCENT || difference == 0
            judged = "同じ";
        elseif (difference < 0) == lowerIsBetter
            judged = "Mark 単位";
        else
            judged = "Shot 単位";
        end
        algorithm(end + 1, 1) = pairs(p, 3); %#ok<AGROW>
        sizeText(end + 1, 1) = key; %#ok<AGROW>
        shotGroup(end + 1, 1) = comparison.group(row); %#ok<AGROW>
        markGroup(end + 1, 1) = comparison.group(match); %#ok<AGROW>
        better(end + 1, 1) = judged; %#ok<AGROW>
        values(end + 1, :) = [comparison.nMarks(row), comparison.nMarks(match), shotValue, markValue, difference, ...
            change]; %#ok<AGROW>
    end
end
verdict = table(algorithm, sizeText, shotGroup, markGroup, values(:, 1), values(:, 2), values(:, 3), values(:, 4), ...
    values(:, 5), values(:, 6), better, 'VariableNames', ["algorithm", "size", "shotGroup", "markGroup", "shotMarks", ...
    "markMarks", "shotValue", "markValue", "difference", "changePercent", "better"]);
summaryText = "";
if height(verdict) == 0
    return
end
nMark = nnz(verdict.better == "Mark 単位");
nShot = nnz(verdict.better == "Shot 単位");
nTie = nnz(verdict.better == "同じ");
if nMark > nShot
    lead = "Mark 単位で選ぶ方が良い組が多い";
elseif nShot > nMark
    lead = "Shot 単位で選ぶ方が良い組が多い";
else
    lead = "Shot 単位と Mark 単位で良い組の数は同じ";
end
summaryText = sprintf("Shot 単位と Mark 単位の比較（%d 組）：%s（Mark 単位 %d・Shot 単位 %d・同じ %d。差が %g%% 以内は同じ）。", ...
    height(verdict), lead, nMark, nShot, nTie, TIE_PERCENT);
end

function key = sizeKey(group, prefix)
% 列の名前から選び方の名前（先頭）を除いた残り（計測率・数・基準モデルの組）。選び方が1つのときは名前が付かないので
% そのまま
key = strtrim(string(group));
if startsWith(key, prefix)
    key = strtrim(extractAfter(key, strlength(prefix)));
end
end
