function split = designValidationSplit(wafers, options)
%DESIGNVALIDATIONSPLIT 「8. 計測Mapローテ」の Wafer を、計測マップを設計する Wafer と、決めたマップを検証する Wafer に分ける（Issue #13）。
%   split = alignest.designValidationSplit(wafers)
%   split = alignest.designValidationSplit(wafers, mode="order", order="dateTime", kind="ratio", value=0.5)
%   split = alignest.designValidationSplit(wafers, mode="dateTime", boundary="2026/11/15 00:00")
%   split = alignest.designValidationSplit(wafers, mode="lot", lots=["L1", "L2"])
%   wafers は label・lot・dateTime を持つ構造体配列（RotationTab の rotationWafers）。
%   mode：
%     "order"   ：order（"dateTime"・"lot"・"input"。alignest.waferOrder）で並べ、前から value 枚（kind = "count"）、または
%                 全体の value の割合（kind = "ratio"。四捨五入）を設計用、残りを検証用にする
%     "dateTime"：boundary より前の日時の Wafer を設計用、boundary 以後を検証用にする（日時が読めない Wafer があれば止める）
%     "lot"     ：lots の LotID の Wafer を設計用、ほかを検証用にする
%     "none"    ：分けない（すべての Wafer で設計し、同じ Wafer で検証する。以前の版と同じ。検証の値が計測マップの選定に入る）
%   ばらつき（3σ）は Wafer 間で求めるので設計用は2枚以上、検証用は FB 側と検証側に分けるので2枚以上にする（"none" は除く）。
%   split.designIndex・validationIndex：wafers の番号（列。並べた順）。split.designText・validationText：枚数・期間・Lot の説明。
%   split.description：両方をつないだ説明（画面・Excel・条件の比較に出す）。split.table：Wafer・LotID・日時・役割（設計・検証）。
%   split.mode・options：使った分け方。
arguments
    wafers struct
    options.mode (1, 1) string {mustBeMember(options.mode, ["order", "dateTime", "lot", "none"])} = "order"
    options.order (1, 1) string {mustBeMember(options.order, ["dateTime", "lot", "input"])} = "dateTime"
    options.kind (1, 1) string {mustBeMember(options.kind, ["ratio", "count"])} = "ratio"
    options.value (1, 1) double = 0.5
    options.boundary (1, 1) string = ""
    options.lots string = strings(1, 0)
end
MIN_DESIGN_WAFERS = 2;       % 3σ を求めるには Wafer が2枚以上要る
MIN_VALIDATION_WAFERS = 2;   % 検証用は FB 側と検証側に分けるので2枚以上要る
nWafers = numel(wafers);
if nWafers == 0
    error('alignest:designSplit', '分ける Wafer がありません。');
end
lots = string({wafers.lot}).';
lots(ismissing(lots)) = "";
times = alignest.parseDateTimes(string({wafers.dateTime}));
switch options.mode
    case "none"
        designIndex = (1:nWafers).';
        validationIndex = designIndex;
    case "order"
        order = alignest.waferOrder(wafers, options.order);
        nDesign = designCount(nWafers, options.kind, options.value);
        designIndex = order(1:nDesign);
        validationIndex = order(nDesign + 1:end);
    case "dateTime"
        boundary = alignest.parseDateTimes(options.boundary);
        if isnat(boundary)
            error('alignest:designSplit', ['境の日時を読めません：「%s」。「2026/11/15 00:00」のように年/月/日 時:分 で' ...
                '入れてください。'], options.boundary);
        end
        if any(isnat(times))
            error('alignest:designSplit', ['日時が読めない Wafer があるので、境の日時では分けられません（%s など）。' ...
                '並び順か Lot で分けてください。'], wafers(find(isnat(times), 1)).label);
        end
        order = alignest.waferOrder(wafers, "dateTime");
        isDesign = times(order) < boundary;
        designIndex = order(isDesign);
        validationIndex = order(~isDesign);
    otherwise
        chosen = unique(strtrim(reshape(options.lots, 1, [])));
        chosen = chosen(chosen ~= "");
        if isempty(chosen)
            error('alignest:designSplit', '設計用の Lot を1つ以上選んでください。');
        end
        unknown = chosen(~ismember(chosen, lots));
        if ~isempty(unknown)
            error('alignest:designSplit', 'Lot「%s」は入力の Wafer にありません。', unknown(1));
        end
        order = alignest.waferOrder(wafers, "dateTime");
        isDesign = ismember(lots(order), chosen);
        designIndex = order(isDesign);
        validationIndex = order(~isDesign);
end
if options.mode ~= "none"
    if numel(designIndex) < MIN_DESIGN_WAFERS || numel(validationIndex) < MIN_VALIDATION_WAFERS
        error('alignest:designSplit', ['設計用 %d 枚・検証用 %d 枚になります。設計用は %d 枚以上（ばらつきを求めるため）、' ...
            '検証用は %d 枚以上（FB 側と検証側に分けるため）になるように選んでください（全体 %d 枚）。'], ...
            numel(designIndex), numel(validationIndex), MIN_DESIGN_WAFERS, MIN_VALIDATION_WAFERS, nWafers);
    end
end
designText = "設計用 " + setText(wafers, designIndex, lots, times);
validationText = "検証用 " + setText(wafers, validationIndex, lots, times);
if options.mode == "none"
    description = sprintf("設計用と検証用を分けない（全 %d 枚で計測マップを設計し、同じ Wafer で検証。検証の値が" + ...
        "マップの選定に入る）。", nWafers) + extractAfter(designText, "設計用 ");
else
    description = methodText(options) + "：" + designText + "、" + validationText;
end
roles = repmat("検証", nWafers, 1);
roles(designIndex) = "設計";
if options.mode == "none"
    roles(:) = "設計・検証";
end
shownOrder = [designIndex; setdiff(validationIndex, designIndex, 'stable')];
table_ = table(string({wafers(shownOrder).label}).', lots(shownOrder), string({wafers(shownOrder).dateTime}).', ...
    roles(shownOrder), 'VariableNames', ["Wafer", "LotID", "日時", "役割"]);
split = struct("mode", options.mode, "options", options, "designIndex", designIndex, ...
    "validationIndex", validationIndex, "designText", designText, "validationText", validationText, ...
    "description", description, "table", table_);
end

function n = designCount(total, kind, value)
% 設計用の枚数（並び順で分けるとき）
if kind == "count"
    if ~(isfinite(value) && value == round(value) && value >= 1)
        error('alignest:designSplit', '設計用の枚数は 1 以上の整数にしてください。');
    end
    n = min(value, total);
else
    if ~(isfinite(value) && value > 0 && value < 1)
        error('alignest:designSplit', '設計用の割合は 0 より大きく 1 より小さい数にしてください（例：0.5）。');
    end
    n = round(total * value);
end
end

function text = setText(wafers, index, lots, times)
% 「N 枚（期間 a〜b、Lot L1・L2）」：Wafer の集まりの説明（期間は読める日時だけ、Lot は空でないものだけ）
MAX_LOTS_SHOWN = 6;   % Lot を並べて書く数の上限（多いときは「ほか n 個」）
text = sprintf("%d 枚", numel(index));
parts = strings(1, 0);
shownTimes = times(index);
shownTimes = shownTimes(~isnat(shownTimes));
if ~isempty(shownTimes)
    format = 'yyyy/MM/dd HH:mm';
    parts(end + 1) = "期間 " + string(min(shownTimes), format) + "〜" + string(max(shownTimes), format);
end
setLots = unique(lots(index), 'stable');
setLots = setLots(setLots ~= "");
if ~isempty(setLots)
    lotText = strjoin(setLots(1:min(end, MAX_LOTS_SHOWN)), "・");
    if numel(setLots) > MAX_LOTS_SHOWN
        lotText = lotText + sprintf(" ほか %d 個", numel(setLots) - MAX_LOTS_SHOWN);
    end
    parts(end + 1) = "Lot " + lotText;
end
if ~isempty(parts)
    text = text + "（" + strjoin(parts, "、") + "）";
end
if ~isempty(wafers) && isempty(index)
    text = "0 枚";
end
end

function text = methodText(options)
% 分け方の説明
orderNames = struct("dateTime", "日時の古い順", "lot", "LotID の順", "input", "読み込みの順");
switch options.mode
    case "order"
        if options.kind == "count"
            text = sprintf("%sに並べて前から %d 枚を設計用", orderNames.(options.order), options.value);
        else
            text = sprintf("%sに並べて前から %g%% を設計用", orderNames.(options.order), 100 * options.value);
        end
    case "dateTime"
        text = "境の日時 " + options.boundary + " より前を設計用";
    otherwise
        text = "Lot（" + strjoin(unique(options.lots, 'stable'), "・") + "）を設計用";
end
end
