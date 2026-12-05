function id = evaluationIdOf(results)
%EVALUATIONIDOF 評価の結果の評価ID（Issue #15）。以前の版で評価した結果や、評価ID の無い Excel から読み込んだ結果は "" 。
%   id = alignest.evaluationIdOf(results)
id = "";
if isstruct(results) && isfield(results, "evaluationId") && ~isempty(results.evaluationId)
    id = string(results.evaluationId);
    if ismissing(id)
        id = "";
    end
end
end
