function cache = estimateCache(results)
% 評価で求めた評価点の推定値（results.pointEstimates）を、マップ・散布図・推定値の表で使い回す記憶に入れる
% （キーは 'Wafer|学習パターン|手法' の番号。推定をやり直さずに描ける）
cache = containers.Map('KeyType', 'char', 'ValueType', 'any');
if ~isfield(results, "pointEstimates")
    return
end
table_ = results.table;
for k = 1:height(table_)
    if ~isempty(results.pointEstimates{k})
        cache(sprintf('%d|%d|%d', table_.unitIndex(k), table_.planIndex(k), table_.methodIndex(k))) = ...
            results.pointEstimates{k};
    end
end
end
