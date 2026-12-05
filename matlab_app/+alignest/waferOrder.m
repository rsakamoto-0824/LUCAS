function order = waferOrder(wafers, kind)
%WAFERORDER 「8. 計測Mapローテ」の Wafer の並び（前から設計用・FB 側を取る）。
%   order = alignest.waferOrder(wafers, kind)
%   wafers は lot・dateTime を持つ構造体配列。kind："dateTime"（日時の古い順。読めない日時は後ろに、読み込みの順）・
%   "lot"（LotID の順）・"input"（読み込みの順）。order は wafers の番号（列）。
arguments
    wafers struct
    kind (1, 1) string {mustBeMember(kind, ["dateTime", "lot", "input"])}
end
n = numel(wafers);
inputOrder = (1:n).';
switch kind
    case "dateTime"
        times = alignest.parseDateTimes(string({wafers.dateTime}));
        seconds_ = posixtime(times);
        seconds_(isnat(times)) = Inf;   % 読めない日時は後ろに
        [~, order] = sortrows([seconds_, inputOrder]);
    case "lot"
        lots = string({wafers.lot}).';
        lots(ismissing(lots)) = "";
        [~, ~, lotRank] = unique(lots);
        [~, order] = sortrows([lotRank, inputOrder]);
    otherwise
        order = inputOrder;
end
end
