function id = newEvaluationId()
%NEWEVALUATIONID 評価ID（Issue #15）：1回の評価を見分ける目印。結果・推定値の Excel と評価プロジェクトに書き、読み込むときに
%   同じ評価のファイルかを確かめる（Wafer・手法の名前が同じでも、別の評価のファイルを組み合わせないため）。
%   id = alignest.newEvaluationId()   % 例 "EV-20261205-153012-4b3c9a1e"（評価した日時＋重ならない8文字）
%   重ならない部分は tempname の名前（UUID）から取る（評価の乱数（学習パターンのランダムなど）を動かさないため、rand は使わない）。
SUFFIX_LENGTH = 8;
[~, name] = fileparts(tempname);
suffix = regexprep(lower(name), '[^0-9a-f]', '');
suffix = suffix(max(1, end - SUFFIX_LENGTH + 1):end);
id = "EV-" + string(datetime('now', 'Format', 'yyyyMMdd-HHmmss')) + "-" + string(suffix);
end
